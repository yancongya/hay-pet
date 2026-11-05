"""Commit ordinary record mutations and their existing sync/photo projections."""

import hashlib
import json
import math
from datetime import datetime, timedelta, timezone

from pydantic import TypeAdapter
from sqlalchemy import func
from sqlalchemy.orm import Session

from ..models.event import EventRecord
from ..models.expense import ExpenseRecord
from ..models.pet import Pet
from ..models.sync import SyncChange
from ..models.weight import WeightRecord
from ..schemas.event import EventResponse, EventSyncPayload
from ..schemas.expense import ExpenseCreate, ExpenseResponse
from ..schemas.weight import WeightCreate, WeightResponse
from ..utils.time import utc_now
from ..websocket_manager import ws_manager
from .pet_lifecycle import verified_parent_deletion
from .sync_changes import append_sync_change


RECORD_CONTRACTS = {
    WeightRecord: ("weight", WeightResponse),
    ExpenseRecord: ("expense", ExpenseResponse),
    EventRecord: ("event", EventResponse),
}
RECORD_INPUTS = {
    "weight": (WeightRecord, WeightCreate),
    "expense": (ExpenseRecord, ExpenseCreate),
    "event": (EventRecord, EventSyncPayload),
}


class RecordSyncError(Exception):
    def __init__(self, detail: str, status: str = "rejected"):
        super().__init__(detail)
        self.detail = detail
        self.status = status


def record_request_fingerprint(user_id: str, request: dict) -> str:
    """Hash the full submitted item, including its unmodified version string."""
    try:
        canonical = json.dumps(
            {"user_id": user_id, **request}, sort_keys=True, separators=(",", ":"),
            ensure_ascii=True, allow_nan=False,
        )
    except (TypeError, ValueError) as error:
        raise RecordSyncError("invalid_record_payload") from error
    return hashlib.sha256(canonical.encode("utf-8")).hexdigest()


def project_record_change(
    db: Session, *, user_id: str, entity_type: str, entity_id: str,
    action: str, data: dict | None, updated_at: datetime, device_id: str | None,
    request_fingerprint: str,
) -> list[dict]:
    """Project one accepted outbox item without committing its outer batch."""
    model, schema = RECORD_INPUTS[entity_type]
    payload = dict(data or {})
    if payload.get("id") not in (None, entity_id):
        raise RecordSyncError("entity_id_mismatch")
    if payload.get("user_id") not in (None, user_id):
        raise RecordSyncError("account_mismatch")
    record = db.get(model, entity_id)
    history = db.query(SyncChange).filter(
        SyncChange.entity_type == entity_type, SyncChange.entity_id == entity_id,
    )
    receipt = history.filter(
        SyncChange.user_id == user_id,
        SyncChange.request_fingerprint == request_fingerprint,
    ).first()

    def owned_parent(pet_id):
        parent = db.get(Pet, pet_id) if isinstance(pet_id, str) and pet_id else None
        if parent is None:
            if (record is None and receipt is not None and isinstance(pet_id, str) and pet_id
                    and verified_parent_deletion(db, pet_id, user_id)):
                return None
            raise RecordSyncError("pet_not_found")
        if parent.user_id != user_id or db.query(SyncChange.id).filter(
            SyncChange.entity_type == "pet", SyncChange.entity_id == pet_id,
            SyncChange.user_id != user_id,
        ).first() is not None:
            raise RecordSyncError("pet_not_found")
        return parent

    pet = None
    known_pet_id = record.pet_id if record is not None else payload.get("pet_id")
    if record is not None:
        pet = db.get(Pet, record.pet_id)
        if pet is None or pet.user_id != user_id:
            raise RecordSyncError("record_not_found")
        owned_parent(record.pet_id)
        if "pet_id" in payload and payload["pet_id"] != record.pet_id:
            raise RecordSyncError("pet_id_mismatch")
    elif "pet_id" in payload:
        pet = owned_parent(payload["pet_id"])

    # Record IDs are global even after physical deletion. Foreign history is
    # only an ownership guard, never a source of another user's receipts.
    if history.filter(SyncChange.user_id != user_id).first() is not None:
        raise RecordSyncError("record_not_found")
    history = history.filter(SyncChange.user_id == user_id)
    logs = history.all()
    has_parent_history = False
    for log in logs:
        if log.data is None:
            continue
        try:
            snapshot = json.loads(log.data)
        except (TypeError, ValueError) as error:
            raise RecordSyncError("record_not_found") from error
        if not isinstance(snapshot, dict) or snapshot.get("user_id") not in (None, user_id):
            raise RecordSyncError("record_not_found")
        historical_pet_id = snapshot.get("pet_id")
        if historical_pet_id:
            owned_parent(historical_pet_id)
            if known_pet_id is not None and historical_pet_id != known_pet_id:
                raise RecordSyncError("pet_id_mismatch")
            known_pet_id = historical_pet_id
            has_parent_history = True
    # A supplied parent cannot repair unproven legacy history, even on an exact
    # retry. New offline create/delete items need an explicitly owned parent.
    if record is None and (known_pet_id is None or (logs and not has_parent_history)):
        raise RecordSyncError("pet_not_found")
    if receipt is not None:
        raise RecordSyncError("idempotent", status="skipped")

    existing = history.order_by(SyncChange.updated_at.desc(), SyncChange.change_id.desc()).first()
    if existing is not None:
        if updated_at < existing.updated_at:
            raise RecordSyncError("older_than_existing")
        if updated_at == existing.updated_at:
            # Old/REST logs have no exact receipt; retain their timestamp-only
            # compatibility. New push logs must not acknowledge another request.
            if existing.request_fingerprint is None:
                raise RecordSyncError("idempotent", status="skipped")
            raise RecordSyncError("version_conflict")
    if record is not None and record.updated_at is not None:
        if updated_at < record.updated_at:
            raise RecordSyncError("older_than_existing")
        if updated_at == record.updated_at:
            if existing is None or existing.request_fingerprint is None:
                raise RecordSyncError("idempotent", status="skipped")
            raise RecordSyncError("version_conflict")
    if action != "delete" and history.filter(SyncChange.action == "delete").first() is not None:
        raise RecordSyncError("record_deleted")
    if record is None and action != "delete" and pet is None:
        raise RecordSyncError("pet_not_found")

    if action == "delete":
        if record is not None:
            record.updated_at = updated_at
            db.delete(record)
    else:
        if data is None:
            raise RecordSyncError("invalid_record_payload")
        # Outbox compaction can replace create with update. A missing row requires
        # a complete snapshot; an existing row may accept only changed fields.
        merged = {} if record is None else serialize_record(record).model_dump(mode="json")
        merged.update(payload)
        if entity_type == "event" and merged.get("tag_ids") is None:
            merged["tag_ids"] = []
        values = schema.model_validate(merged, context={"media_update_fields": payload.keys()}).model_dump()
        for field in ("weight", "amount"):
            if field in values and not math.isfinite(values[field]):
                raise RecordSyncError("invalid_record_payload")
        for field in ("images", "metadata", "tag_ids"):
            if field in values:
                value = values.pop(field)
                try:
                    values["metadata_json" if field == "metadata" else field] = (
                        json.dumps(value, allow_nan=False) if value else None
                    )
                except ValueError as error:
                    raise RecordSyncError("invalid_record_payload") from error
        if record is None:
            created_at = TypeAdapter(datetime).validate_python(payload.get("created_at", updated_at))
            if created_at.tzinfo is not None:
                created_at = created_at.astimezone(timezone.utc).replace(tzinfo=None)
            record = model(id=entity_id, pet_id=pet.id, created_at=min(created_at, updated_at))
            db.add(record)
        for key, value in values.items():
            setattr(record, key, value)
        record.updated_at = updated_at

    db.flush()
    snapshot = {"pet_id": known_pet_id} if action == "delete" else {
        **serialize_record(record).model_dump(mode="json"),
        "updated_at": updated_at.isoformat(),
    }
    append_sync_change(
        db, user_id=user_id, entity_type=entity_type, entity_id=entity_id,
        action=action, data=snapshot, updated_at=updated_at, device_id=device_id,
        request_fingerprint=request_fingerprint,
    )
    return pending_record_notifications(db)


def pending_record_notifications(db: Session) -> list[dict]:
    # The record flush hook also queued attachment changes in this transaction.
    return [
        {"user_id": row.user_id, "entity_type": row.entity_type,
         "entity_id": row.entity_id, "action": row.action, "device_id": row.device_id}
        for row in sorted(
            (row for row in db.new if isinstance(row, SyncChange)),
            key=lambda row: row.change_id,
        )
    ]


def serialize_record(record):
    _, schema = RECORD_CONTRACTS[type(record)]
    data = {
        column.key: getattr(record, column.key)
        for column in record.__mapper__.column_attrs
    }
    # Legacy rows may predate update tracking; reads must stay deterministic.
    if data.get("updated_at") is None:
        data["updated_at"] = record.created_at
    for field in ("images", "metadata_json", "tag_ids"):
        if field in data and isinstance(data[field], str):
            data[field] = json.loads(data[field])
    if "tag_ids" in data and data["tag_ids"] is None:
        data["tag_ids"] = []
    return schema.model_validate(data)


async def commit_record_change(db: Session, record, user_id: str, action: str):
    entity_type, _ = RECORD_CONTRACTS[type(record)]
    try:
        with db.no_autoflush:
            previous = db.query(func.max(SyncChange.updated_at)).filter(
                SyncChange.user_id == user_id,
                SyncChange.entity_type == entity_type,
                SyncChange.entity_id == record.id,
            ).scalar() if record.id else None
        # A preceding push may be up to five seconds ahead of the server clock.
        # REST edits must also advance when the clock stalls or moves backwards.
        timestamps = [utc_now()]
        timestamps.extend(
            stamp + timedelta(microseconds=1)
            for stamp in (previous, record.updated_at) if stamp is not None
        )
        record.updated_at = max(timestamps)
        if record.created_at is None:
            record.created_at = timestamps[0]
        db.flush()
        response = None if action == "delete" else serialize_record(record)
        payload = {"pet_id": record.pet_id} if response is None else {
            **response.model_dump(mode="json"),
            "updated_at": record.updated_at.isoformat(),
        }
        append_sync_change(
            db, user_id=user_id, entity_type=entity_type, entity_id=record.id,
            action=action, data=payload, updated_at=record.updated_at,
        )
        # The flush hook has queued attachment events in this same transaction.
        # Copy scalar notification fields before commit expires ORM instances.
        notifications = pending_record_notifications(db)
        db.commit()
    except Exception:
        db.rollback()
        raise

    for notification in notifications:
        await ws_manager.broadcast_sync_change(**notification)
    return response
