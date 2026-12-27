"""Maintain record attachment projections in the existing Photo catalog."""

import json
import mimetypes
from pathlib import Path
from urllib.parse import urlsplit
import uuid

from fastapi import HTTPException
from sqlalchemy import event
from sqlalchemy.orm import Session, object_session

from ..config import settings
from ..models.event import EventRecord
from ..models.expense import ExpenseRecord
from ..models.pet import Pet
from ..models.photo import Photo
from ..models.weight import WeightRecord
from ..schemas.photo import PhotoResponse
from ..schemas.media_reference import is_device_media_reference
from ..utils.time import utc_now
from .catalog_sync import effective_catalog_timestamp, next_catalog_timestamp
from .sync_changes import append_sync_change


RECORD_MODELS = {"weight": WeightRecord, "expense": ExpenseRecord, "event": EventRecord}
_PENDING_RECORDS = "photo_index_pending_records"
_ACTIVE = "record_attachment_active"


def _json_value(value, expected_type):
    if isinstance(value, str):
        try:
            value = json.loads(value)
        except (ValueError, TypeError):
            return expected_type()
    return value if isinstance(value, expected_type) else expected_type()


def attachment_urls(record) -> list[str]:
    return list(dict.fromkeys(
        url.strip() for url in _json_value(record.images, list)
        if isinstance(url, str) and url.strip()
    ))


def media_type(url: str, declared: str = "image", mime_type: str | None = None) -> str:
    family = (mime_type or "").split("/", 1)[0].lower()
    if family in {"image", "video", "audio"}:
        return family
    if declared in {"audio", "video"}:
        return declared
    parsed = urlsplit(url)
    mime = (parsed.path.split(";", 1)[0] if parsed.scheme == "data"
            else mimetypes.guess_type(parsed.path.lower())[0])
    return mime.split("/", 1)[0] if mime else declared


def serialize_photo(photo: Photo) -> PhotoResponse:
    data = {column.key: getattr(photo, column.key) for column in Photo.__mapper__.column_attrs}
    data["tags"] = _json_value(photo.tags, list) if photo.tags else None
    data["metadata_json"] = _json_value(photo.metadata_json, dict) if photo.metadata_json else None
    data["type"] = media_type(photo.url, photo.type, photo.mime_type)
    db = object_session(photo)
    if db is not None:
        with db.no_autoflush:
            pet = db.get(Pet, photo.pet_id)
        if pet is not None:
            data["updated_at"] = effective_catalog_timestamp(db, photo, "photo", user_id=pet.user_id)
    return PhotoResponse.model_validate(data)


def append_photo_change(db: Session, photo: Photo, user_id: str, action: str) -> None:
    payload = serialize_photo(photo).model_dump(mode="json")
    payload["updated_at"] = photo.updated_at.isoformat()
    append_sync_change(
        db,
        user_id=user_id, entity_type="photo", entity_id=photo.id, action=action,
        data=payload, updated_at=photo.updated_at,
    )


def record_for_projection(db: Session, pet_id: str, record_type: str, record_id: str):
    model = RECORD_MODELS.get(record_type)
    if model is None or not record_id:
        raise HTTPException(status_code=400, detail="Invalid record attachment reference")
    record = db.query(model).filter(model.id == record_id, model.pet_id == pet_id).first()
    if record is None:
        raise HTTPException(status_code=404, detail="Record not found")
    return record


def visible_photos(db: Session, pet_id: str, requested_type: str | None = None) -> list[PhotoResponse]:
    photos = db.query(Photo).filter(Photo.pet_id == pet_id).order_by(Photo.created_at, Photo.id).all()
    references = {}
    for record_type, model in RECORD_MODELS.items():
        ids = {photo.record_id for photo in photos if photo.source == "record" and photo.record_type == record_type}
        if ids:
            references.update({
                (record_type, record.id): set(attachment_urls(record))
                for record in db.query(model).filter(model.pet_id == pet_id, model.id.in_(ids)).all()
            })
    result, seen = [], set()
    for photo in photos:
        if photo.source == "record":
            url = photo.url.strip()
            key = (photo.record_type, photo.record_id, url)
            if url not in references.get(key[:2], set()) or key in seen:
                continue
            seen.add(key)
        data = serialize_photo(photo)
        allowed = {"image", "video"} if requested_type == "visual" else {requested_type}
        if requested_type is None or data.type in allowed:
            result.append(data)
    return sorted(result, key=lambda row: (row.created_at, row.id), reverse=True)


def _file_metadata(photo: Photo, user_id: str) -> None:
    path = urlsplit(photo.url)
    prefix = f"/uploads/{user_id}/{photo.pet_id}/"
    if path.scheme or path.netloc or not path.path.startswith(prefix):
        return
    key = path.path.removeprefix("/uploads/")
    if ".." in Path(key).parts:
        return
    target = Path(settings.DATA_DIR) / "uploads" / key
    if target.is_file():
        photo.storage_key = key
        photo.size_bytes = target.stat().st_size
        photo.mime_type = mimetypes.guess_type(path.path)[0]
        thumbnail = target.with_name(f"{target.stem}.thumb.jpg")
        if thumbnail.is_file():
            metadata = _json_value(photo.metadata_json, dict)
            thumbnail_key = Path(key).with_name(thumbnail.name).as_posix()
            metadata.update(thumbnail_url=f"/uploads/{thumbnail_key}",
                            thumbnail_storage_key=thumbnail_key)
            photo.metadata_json = json.dumps(metadata)


def reconcile_record_photos(db: Session, record, *, deleted: bool = False) -> list[Photo]:
    record_type = next(key for key, model in RECORD_MODELS.items() if isinstance(record, model))
    pet = db.query(Pet).filter(Pet.id == record.pet_id).first()
    if pet is None:
        return []
    urls = [] if deleted else [url for url in attachment_urls(record) if media_type(url) in {"image", "video"}]
    photos = db.query(Photo).filter(
        Photo.pet_id == record.pet_id, Photo.source == "record",
        Photo.record_type == record_type, Photo.record_id == record.id,
    ).order_by(Photo.created_at, Photo.id).all()
    canonical = {}
    for photo in photos:
        canonical.setdefault(photo.url.strip(), photo)
    now = utc_now()
    category = getattr(record, "category", None) or getattr(record, "record_type", None)
    for url in urls:
        if is_device_media_reference(url):
            continue
        photo = canonical.get(url)
        if photo is None:
            tags = [record_type] + ([category] if category else [])
            photo = Photo(
                id=str(uuid.uuid4()), pet_id=record.pet_id, name=f"{record_type} record",
                url=url, type=media_type(url), source="record", record_type=record_type,
                record_id=record.id, category=category, tags=json.dumps(tags),
                metadata_json=json.dumps({_ACTIVE: True}), is_favorite=False,
                taken_at=record.date, created_at=record.created_at, updated_at=now,
            )
            _file_metadata(photo, pet.user_id)
            db.add(photo)
            canonical[url] = photo
            append_photo_change(db, photo, pet.user_id, "create")
        else:
            metadata = _json_value(photo.metadata_json, dict)
            active = metadata.get(_ACTIVE, True)
            if not active or photo.category != category or photo.taken_at != record.date:
                metadata[_ACTIVE] = True
                photo.metadata_json = json.dumps(metadata)
                photo.category = category
                photo.taken_at = record.date
                photo.updated_at = next_catalog_timestamp(db, photo, "photo", now=now, user_id=pet.user_id)
                append_photo_change(db, photo, pet.user_id, "update" if active else "create")
    for photo in photos:
        metadata = _json_value(photo.metadata_json, dict)
        if (photo.url.strip() not in urls or canonical[photo.url.strip()] is not photo) and metadata.get(_ACTIVE, True):
            metadata[_ACTIVE] = False
            photo.metadata_json = json.dumps(metadata)
            photo.updated_at = next_catalog_timestamp(db, photo, "photo", now=now, user_id=pet.user_id)
            append_photo_change(db, photo, pet.user_id, "delete")
    return [canonical[url] for url in urls if url in canonical]


@event.listens_for(Session, "before_flush")
def _capture_record_changes(db: Session, flush_context, instances) -> None:
    models = tuple(RECORD_MODELS.values())
    records = set(db.new).union(db.dirty, db.deleted)
    db.info[_PENDING_RECORDS] = [
        (record, record in db.deleted) for record in records if isinstance(record, models)
    ]


@event.listens_for(Session, "after_flush_postexec")
def _reconcile_flushed_records(db: Session, flush_context) -> None:
    # IDs/defaults now exist; ORM changes below join the same transaction's next flush.
    for record, deleted in db.info.pop(_PENDING_RECORDS, []):
        reconcile_record_photos(db, record, deleted=deleted)
