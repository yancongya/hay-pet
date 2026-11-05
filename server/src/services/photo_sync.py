"""Project photo outbox items into the existing catalog and change stream."""

import ipaddress
import json
from datetime import datetime, timedelta, timezone
from pathlib import Path
from urllib.parse import unquote, urlsplit

from pydantic import TypeAdapter
from sqlalchemy.orm import Session

from ..config import settings
from ..models.pet import Pet
from ..models.photo import Photo
from ..models.sync import SyncChange
from ..schemas.photo import PhotoCreate, PhotoUpdate
from ..schemas.media_reference import is_device_media_reference
from ..utils.time import utc_now
from .photo_index import RECORD_MODELS, attachment_urls, media_type, serialize_photo
from .catalog_sync import next_catalog_timestamp, version_precondition_reason
from .pet_lifecycle import verified_parent_deletion
from .record_sync import RecordSyncError
from .sync_changes import append_sync_change


def next_photo_timestamp(db: Session, photo: Photo, user_id: str) -> datetime:
    """Use the same monotonic REST version policy as commit_record_change."""
    return next_catalog_timestamp(db, photo, "photo", now=utc_now(), user_id=user_id)


def _timestamp(value) -> datetime:
    stamp = TypeAdapter(datetime).validate_python(value)
    return stamp.astimezone(timezone.utc).replace(tzinfo=None) if stamp.tzinfo else stamp


def _owned_pet(db: Session, pet_id: str | None, user_id: str) -> Pet:
    pet = db.get(Pet, pet_id) if isinstance(pet_id, str) and pet_id else None
    if pet is None or pet.user_id != user_id:
        raise RecordSyncError("pet_not_found")
    return pet


def _syncable_media(values: dict, user_id: str, pet_id: str) -> None:
    url = values["url"]
    if not url or url != url.strip() or "\\" in url:
        raise RecordSyncError("photo_url_not_syncable")
    try:
        parsed = urlsplit(url)
        hostname = parsed.hostname
        parsed.port
    except ValueError as error:
        raise RecordSyncError("photo_url_not_syncable") from error
    if parsed.scheme in {"http", "https"} and hostname and not parsed.username and not parsed.password:
        if hostname.lower() in {"localhost", "localhost.localdomain"} or hostname.lower().endswith(".localhost"):
            raise RecordSyncError("photo_url_not_syncable")
        try:
            address = ipaddress.ip_address(hostname)
        except ValueError:
            address = None
        if address is not None and (address.is_loopback or address.is_unspecified):
            raise RecordSyncError("photo_url_not_syncable")
        if values["storage_key"] is not None:
            raise RecordSyncError("photo_storage_key_mismatch")
        return
    prefix = f"/uploads/{user_id}/{pet_id}/"
    path = unquote(parsed.path)
    if parsed.scheme or parsed.netloc or not path.startswith(prefix) or ".." in Path(path).parts:
        raise RecordSyncError("photo_url_not_syncable")
    key = path.removeprefix("/uploads/")
    if values["storage_key"] not in (None, key):
        raise RecordSyncError("photo_storage_key_mismatch")
    root = (Path(settings.DATA_DIR) / "uploads" / user_id / pet_id).resolve()
    target = (Path(settings.DATA_DIR) / "uploads" / key).resolve()
    if not target.is_relative_to(root) or not target.is_file():
        raise RecordSyncError("photo_media_not_found")


def _record_origin(db: Session, values: dict, pet_id: str, entity_id: str):
    model = RECORD_MODELS.get(values["record_type"])
    origin = db.get(model, values["record_id"]) if model and values["record_id"] else None
    if origin is None or origin.pet_id != pet_id:
        raise RecordSyncError("record_not_found")
    url = values["url"].strip()
    if url not in attachment_urls(origin) or media_type(url) not in {"image", "video"}:
        raise RecordSyncError("photo_not_record_attachment")
    # Match the catalog's canonical ordering, including retained inactive rows.
    candidates = db.query(Photo).filter_by(
        pet_id=pet_id, source="record", record_type=values["record_type"],
        record_id=values["record_id"],
    ).order_by(Photo.created_at, Photo.id).all()
    canonical = next((photo for photo in candidates if photo.url.strip() == url), None)
    if canonical is not None and canonical.id != entity_id:
        raise RecordSyncError("photo_canonical_id_mismatch")
    return origin


def project_photo_change(
    db: Session, *, user_id: str, entity_id: str, action: str,
    data: dict | None, updated_at: datetime, device_id: str | None,
    request_fingerprint: str,
) -> list[dict]:
    """Apply inside the caller's savepoint; never commit or delete media files."""
    if not entity_id.strip():
        raise RecordSyncError("invalid_photo_payload")
    payload = dict(data or {})
    if payload.get("id") not in (None, entity_id):
        raise RecordSyncError("entity_id_mismatch")
    if payload.get("user_id") not in (None, user_id):
        raise RecordSyncError("account_mismatch")
    photo = db.get(Photo, entity_id)
    history = db.query(SyncChange).filter_by(entity_type="photo", entity_id=entity_id)
    receipt = history.filter(
        SyncChange.user_id == user_id,
        SyncChange.request_fingerprint == request_fingerprint,
    ).first()
    deleted_parent = False

    def owned_parent(pet_id):
        nonlocal deleted_parent
        if (photo is None and receipt is not None and isinstance(pet_id, str) and pet_id
                and verified_parent_deletion(db, pet_id, user_id)):
            deleted_parent = True
            return None
        parent = _owned_pet(db, pet_id, user_id)
        if db.query(SyncChange.id).filter(
            SyncChange.entity_type == "pet", SyncChange.entity_id == pet_id,
            SyncChange.user_id != user_id,
        ).first() is not None:
            raise RecordSyncError("pet_not_found")
        return parent

    pet = owned_parent(photo.pet_id) if photo is not None else None
    known_pet_id = photo.pet_id if photo is not None else payload.get("pet_id")
    if "pet_id" in payload:
        requested_pet = owned_parent(payload["pet_id"])
        if known_pet_id is not None and payload["pet_id"] != known_pet_id:
            raise RecordSyncError("pet_id_mismatch")
        pet = requested_pet

    if history.filter(SyncChange.user_id != user_id).first() is not None:
        raise RecordSyncError("photo_not_found")
    history = history.filter(SyncChange.user_id == user_id)
    logs = history.order_by(SyncChange.updated_at.desc(), SyncChange.change_id.desc()).all()
    record_source = photo is not None and photo.source == "record"
    has_parent_history = False
    # Recheck historical pet ownership before consulting receipts, including
    # partial retries and tombstones whose original photo no longer exists.
    for log in logs:
        try:
            snapshot = json.loads(log.data) if log.data else {}
        except (TypeError, ValueError) as error:
            raise RecordSyncError("photo_projection_missing") from error
        if not isinstance(snapshot, dict):
            raise RecordSyncError("photo_projection_missing")
        if snapshot.get("user_id") not in (None, user_id):
            raise RecordSyncError("photo_not_found")
        historical_pet = snapshot.get("pet_id")
        if historical_pet:
            owner = owned_parent(historical_pet)
            if known_pet_id is not None and historical_pet != known_pet_id:
                raise RecordSyncError("pet_id_mismatch")
            known_pet_id = historical_pet
            has_parent_history = True
            pet = owner
        record_source = record_source or snapshot.get("source") == "record"
    if action == "delete" and (record_source or payload.get("source") == "record"):
        raise RecordSyncError("record_attachment_delete_forbidden")

    latest = logs[0] if logs else None
    last_operation = max(logs, key=lambda log: log.change_id) if logs else None
    # A log-only create/update never proved that the catalog was materialized.
    # Leave these old outbox items pending for explicit reconciliation.
    if (photo is None and last_operation is not None
            and (last_operation.action != "delete" or (record_source and not deleted_parent))):
        raise RecordSyncError("photo_projection_missing")
    # Request data cannot claim ownership of a tombstone with no provenance.
    if (photo is None and (action == "delete" or logs)
            and (known_pet_id is None or (logs and not has_parent_history))):
        raise RecordSyncError("pet_not_found")
    if receipt is not None:
        raise RecordSyncError("idempotent", status="skipped")

    versions = [latest.updated_at] if latest is not None else []
    if photo is not None:
        versions.append(photo.updated_at or photo.created_at)
    version = max(versions) if versions else None
    reason = version_precondition_reason(
        payload, action=action, current=version if photo is not None else None, entity_type="photo",
    )
    if reason is not None:
        raise RecordSyncError(reason)
    pristine = payload.get("require_unmodified_record_attachment", False)
    if (type(pristine) is not bool or (pristine and
            (action != "update" or "expected_updated_at" not in payload))):
        raise RecordSyncError("invalid_photo_payload")
    if pristine:
        initial = logs[0] if len(logs) == 1 else None
        initial_data = json.loads(initial.data) if initial is not None and initial.data else {}
        if (photo is None or photo.source != "record" or initial is None
                or initial.action != "create" or initial.request_fingerprint is not None
                or initial.device_id is not None or initial.change_id <= 0
                or version != initial.updated_at or initial_data.get("source") != "record"
                or any(initial_data.get(field) != getattr(photo, field)
                       for field in ("id", "pet_id", "record_id", "record_type", "url"))):
            raise RecordSyncError("version_conflict")
    if "expected_updated_at" in payload:
        # A successful compare-and-set must advance even past legacy future clocks.
        updated_at = max(updated_at, version + timedelta(microseconds=1))
    if versions:
        if updated_at < version:
            raise RecordSyncError("older_than_existing")
        if updated_at == version:
            # NULL legacy/REST receipts are not evidence of this exact request.
            raise RecordSyncError("version_conflict")
    if action != "delete" and not record_source and any(log.action == "delete" for log in logs):
        raise RecordSyncError("photo_deleted")

    if action == "delete":
        snapshot = {"pet_id": pet.id} if pet is not None else None
        if photo is not None:
            snapshot = {**serialize_photo(photo).model_dump(mode="json"),
                        "updated_at": updated_at.isoformat()}
            db.delete(photo)
    else:
        if data is None:
            raise RecordSyncError("invalid_photo_payload")
        if pet is None:
            raise RecordSyncError("pet_not_found")
        if is_device_media_reference(payload.get("url")):
            raise RecordSyncError("photo_url_not_syncable")
        current = serialize_photo(photo).model_dump(mode="json") if photo is not None else {}
        values = PhotoCreate.model_validate(
            {**current, **payload}, context={"media_update_fields": payload.keys()},
        ).model_dump()
        if photo is not None:
            immutable = PhotoCreate.model_fields.keys() - PhotoUpdate.model_fields.keys()
            if any(values[field] != current[field] for field in immutable):
                raise RecordSyncError("photo_identity_mismatch")
            if "created_at" in payload and _timestamp(payload["created_at"]) != photo.created_at:
                raise RecordSyncError("photo_identity_mismatch")
        origin = None
        if values["source"] == "record":
            origin = _record_origin(db, values, pet.id, entity_id)
        else:
            if values["record_id"] is not None or values["record_type"] is not None:
                raise RecordSyncError("invalid_photo_payload")
            if (photo is None or "url" in payload or "storage_key" in payload
                    or not is_device_media_reference(values["url"])):
                _syncable_media(values, user_id, pet.id)
        if photo is None:
            created_at = _timestamp(payload.get("created_at", updated_at))
            if origin is not None:
                values.update(
                    url=values["url"].strip(), type=media_type(values["url"]),
                    category=getattr(origin, "category", None) or getattr(origin, "record_type", None),
                    taken_at=origin.date,
                )
                created_at = origin.created_at
            photo = Photo(id=entity_id, pet_id=pet.id, created_at=min(created_at, updated_at))
            db.add(photo)
        else:
            values = PhotoUpdate.model_validate(payload).model_dump(exclude_unset=True)
        if photo.source == "record" or origin is not None:
            values["metadata"] = {
                **(values.get("metadata", current.get("metadata")) or {}),
                "record_attachment_active": True,
            }
        for field in ("tags", "metadata"):
            if field in values:
                value = values.pop(field)
                values["metadata_json" if field == "metadata" else field] = (
                    json.dumps(value, allow_nan=False) if value else None
                )
        for key, value in values.items():
            setattr(photo, key, value)
        photo.updated_at = updated_at
        db.flush()
        snapshot = {**serialize_photo(photo).model_dump(mode="json"),
                    "updated_at": updated_at.isoformat()}

    append_sync_change(
        db, user_id=user_id, entity_type="photo", entity_id=entity_id,
        action=action, data=snapshot, updated_at=updated_at, device_id=device_id,
        request_fingerprint=request_fingerprint,
    )
    db.flush()
    return [{"user_id": user_id, "entity_type": "photo", "entity_id": entity_id,
             "action": action, "device_id": device_id}]
