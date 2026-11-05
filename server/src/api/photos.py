from pathlib import Path
import uuid
from fastapi import APIRouter, Depends, File, HTTPException, Request, UploadFile
from pydantic import BaseModel, Field, model_validator
from sqlalchemy import or_
from sqlalchemy.orm import Session
from typing import List, Literal
from starlette.concurrency import run_in_threadpool
import json
from ..config import settings
from ..database import get_db
from ..models.user import User
from ..models.pet import Pet
from ..models.photo import Photo
from ..schemas.photo import PhotoCreate, PhotoUpdate, PhotoResponse
from ..utils.auth import get_current_user
from ..websocket_manager import ws_manager
from ..services.photo_sync import next_photo_timestamp
from ..services.media_image_safety import passive_svg
from ..services.photo_index import (
    append_photo_change,
    attachment_urls,
    media_type,
    reconcile_record_photos,
    record_for_projection,
    serialize_photo,
    visible_photos,
)
from ..services.media_pipeline import (
    MEDIA_LIMITS,
    enforce_media_limit,
    generate_video_thumbnail,
    process_image,
)
from ..services.media_upload_sessions import MediaUploadSessions, UPLOAD_CHUNK_BYTES

router = APIRouter(prefix="/api/v1/pets/{pet_id}/photos", tags=["photos"])
media_router = APIRouter(prefix="/api/v1/pets/{pet_id}/media", tags=["media"])

ALLOWED_MEDIA_PREFIXES = ("image/", "video/", "audio/")
ALLOWED_AUDIO_SUFFIXES = {".mp3", ".m4a", ".aac", ".wav", ".ogg", ".flac"}
ALLOWED_IMAGE_SUFFIXES = {".jpg", ".jpeg", ".png", ".webp", ".gif", ".heic", ".svg"}
ALLOWED_VIDEO_SUFFIXES = {".mp4", ".mov", ".webm", ".avi", ".mkv"}
MAX_UPLOAD_BYTES = max(MEDIA_LIMITS.values())


class UploadSessionCreate(BaseModel):
    filename: str = Field(min_length=1, max_length=255)
    content_type: str
    size_bytes: int = Field(gt=0, le=MAX_UPLOAD_BYTES)
    upload_key: str | None = Field(default=None, min_length=64, max_length=64, pattern=r"^[0-9a-fA-F]{64}$")
    sha256: str | None = Field(default=None, min_length=64, max_length=64, pattern=r"^[0-9a-f]{64}$")

    @model_validator(mode="after")
    def validate_upload_identity(self):
        if (self.upload_key is None) != (self.sha256 is None):
            raise ValueError("upload_key and sha256 must be supplied together")
        if self.upload_key is not None:
            self.upload_key = self.upload_key.lower()
        return self


def _media_identity(filename: str, content_type: str) -> tuple[str, str, str]:
    suffix = Path(filename).suffix.lower()
    media_type = content_type.split("/", 1)[0]
    if media_type == "application" and suffix in ALLOWED_IMAGE_SUFFIXES:
        media_type = "image"
        content_type = {".png": "image/png", ".svg": "image/svg+xml"}.get(suffix, "image/jpeg")
    if media_type == "application" and suffix in ALLOWED_VIDEO_SUFFIXES:
        media_type = "video"
        content_type = "video/webm" if suffix == ".webm" else "video/mp4"
    if media_type == "application" and suffix in ALLOWED_AUDIO_SUFFIXES:
        media_type = "audio"
        content_type = "audio/mpeg" if suffix == ".mp3" else f"audio/{suffix.lstrip('.')}"
    if not content_type.startswith(ALLOWED_MEDIA_PREFIXES) and suffix not in ALLOWED_AUDIO_SUFFIXES:
        raise HTTPException(status_code=400, detail="Unsupported media type")
    if suffix == ".svg" and media_type == "image":
        content_type = "image/svg+xml"
    return media_type, content_type, suffix


def _store_media_content(
    *, user_id: str, pet_id: str, filename: str, content_type: str, content: bytes,
    output_dir: Path | None = None, storage_id: str | None = None,
) -> dict:
    media_type, content_type, suffix = _media_identity(filename, content_type)
    enforce_media_limit(media_type, len(content))
    if suffix == ".svg" and (media_type != "image" or not passive_svg(content)):
        raise HTTPException(status_code=400, detail="Invalid or unsafe SVG image")
    upload_dir = output_dir if output_dir is not None else Path(settings.DATA_DIR) / "uploads" / user_id / pet_id
    upload_dir.mkdir(parents=True, exist_ok=True)
    processed = process_image(content, suffix) if media_type == "image" and suffix != ".svg" else None
    original_size = len(content)
    if processed:
        content, suffix, content_type = processed.content, processed.suffix, processed.mime_type
    storage_name = f"{storage_id or uuid.uuid4().hex}{suffix}"
    storage_path = upload_dir / storage_name
    storage_path.write_bytes(content)
    storage_key = f"{user_id}/{pet_id}/{storage_name}"
    thumbnail_key = None
    thumbnail = processed.thumbnail if processed else (
        generate_video_thumbnail(storage_path) if media_type == "video" else None
    )
    if thumbnail:
        thumbnail_name = f"{Path(storage_name).stem}.thumb.jpg"
        (upload_dir / thumbnail_name).write_bytes(thumbnail)
        thumbnail_key = f"{user_id}/{pet_id}/{thumbnail_name}"
    return {
        "name": filename,
        "url": f"/uploads/{storage_key}",
        "type": media_type,
        "mime_type": content_type,
        "size_bytes": len(content),
        "storage_key": storage_key,
        "thumbnail_url": f"/uploads/{thumbnail_key}" if thumbnail_key else None,
        "thumbnail_storage_key": thumbnail_key,
        "original_size_bytes": original_size,
        "compressed": processed.compressed if processed else False,
        "width": processed.width if processed else None,
        "height": processed.height if processed else None,
    }


def verify_pet_owner(pet_id: str, user: User, db: Session) -> Pet:
    pet = db.query(Pet).filter(Pet.id == pet_id, Pet.user_id == user.id).first()
    if not pet:
        raise HTTPException(status_code=404, detail="Pet not found")
    return pet


@router.get("", response_model=List[PhotoResponse])
def list_photos(
    pet_id: str,
    media_type: Literal["visual", "image", "video", "audio"] | None = None,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    verify_pet_owner(pet_id, user, db)
    return visible_photos(db, pet_id, media_type)


@router.post("", response_model=PhotoResponse)
async def create_photo(
    pet_id: str,
    data: PhotoCreate,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    verify_pet_owner(pet_id, user, db)
    if data.source == "record":
        origin = record_for_projection(db, pet_id, data.record_type, data.record_id)
        if data.url.strip() not in attachment_urls(origin) or media_type(data.url) not in {"image", "video"}:
            raise HTTPException(status_code=400, detail="Media is not a current visual record attachment")
        photos = reconcile_record_photos(db, origin)
        record = next(photo for photo in photos if photo.url.strip() == data.url.strip())
        db.commit()
        return serialize_photo(record)
    record = Photo(
        pet_id=pet_id,
        name=data.name,
        url=data.url,
        type=data.type,
        source=data.source,
        record_id=data.record_id,
        record_type=data.record_type,
        category=data.category,
        tags=json.dumps(data.tags) if data.tags else None,
        mime_type=data.mime_type,
        size_bytes=data.size_bytes,
        duration_seconds=data.duration_seconds,
        storage_key=data.storage_key,
        metadata_json=json.dumps(data.metadata) if data.metadata else None,
        is_favorite=data.is_favorite,
        taken_at=data.taken_at,
    )
    db.add(record)
    db.flush()
    append_photo_change(db, record, user.id, "create")
    db.commit()
    db.refresh(record)
    await ws_manager.broadcast_sync_change(
        user_id=user.id, entity_type="photo", entity_id=record.id,
        action="create", device_id=None,
    )
    return serialize_photo(record)


@router.get("/{photo_id}", response_model=PhotoResponse)
def get_photo(
    pet_id: str,
    photo_id: str,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    verify_pet_owner(pet_id, user, db)
    record = (
        db.query(Photo).filter(Photo.id == photo_id, Photo.pet_id == pet_id).first()
    )
    if not record:
        raise HTTPException(status_code=404, detail="Photo not found")
    return serialize_photo(record)


@router.put("/{photo_id}", response_model=PhotoResponse)
async def update_photo(
    pet_id: str,
    photo_id: str,
    data: PhotoUpdate,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    verify_pet_owner(pet_id, user, db)
    record = (
        db.query(Photo).filter(Photo.id == photo_id, Photo.pet_id == pet_id).first()
    )
    if not record:
        raise HTTPException(status_code=404, detail="Photo not found")
    if record.source == "record":
        origin = record_for_projection(db, pet_id, record.record_type, record.record_id)
        if record.url.strip() not in attachment_urls(origin):
            raise HTTPException(status_code=409, detail="Record attachment was removed")

    update_data = data.model_dump(exclude_unset=True)
    if "tags" in update_data:
        update_data["tags"] = (
            json.dumps(update_data["tags"]) if update_data["tags"] else None
        )
    if "metadata" in update_data:
        if record.source == "record":
            update_data["metadata"] = {
                **(update_data["metadata"] or {}), "record_attachment_active": True,
            }
        update_data["metadata_json"] = (
            json.dumps(update_data["metadata"]) if update_data["metadata"] else None
        )
        del update_data["metadata"]

    for key, value in update_data.items():
        setattr(record, key, value)

    record.updated_at = next_photo_timestamp(db, record, user.id)
    db.flush()
    append_photo_change(db, record, user.id, "update")
    db.commit()
    db.refresh(record)
    await ws_manager.broadcast_sync_change(
        user_id=user.id, entity_type="photo", entity_id=record.id,
        action="update", device_id=None,
    )
    return serialize_photo(record)


@router.delete("/{photo_id}")
async def delete_photo(
    pet_id: str,
    photo_id: str,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    verify_pet_owner(pet_id, user, db)
    record = (
        db.query(Photo).filter(Photo.id == photo_id, Photo.pet_id == pet_id).first()
    )
    if not record:
        raise HTTPException(status_code=404, detail="Photo not found")
    if record.source == "record":
        raise HTTPException(status_code=409, detail="Remove attachments from their record")

    owned_prefixes = (f"{user.id}/", f"accounts/{user.id}/")
    keys = [record.storage_key]
    if record.metadata_json:
        try:
            metadata = json.loads(record.metadata_json)
            keys.append(metadata.get("thumbnail_storage_key"))
        except (TypeError, json.JSONDecodeError):
            pass
    references = [Photo.url == record.url]
    if record.storage_key:
        references.append(Photo.storage_key == record.storage_key)
    shared = db.query(Photo.id).filter(Photo.id != record.id, or_(*references)).first()
    record.updated_at = next_photo_timestamp(db, record, user.id)
    append_photo_change(db, record, user.id, "delete")
    db.delete(record)
    db.commit()
    if not shared:
        for key in keys:
            if key and str(key).startswith(owned_prefixes) and ".." not in Path(key).parts:
                (Path(settings.DATA_DIR) / "uploads" / str(key)).unlink(missing_ok=True)
    await ws_manager.broadcast_sync_change(
        user_id=user.id, entity_type="photo", entity_id=photo_id,
        action="delete", device_id=None,
    )
    return {"message": "Photo deleted"}


@media_router.post("/upload")
def upload_media(
    pet_id: str,
    file: UploadFile = File(...),
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    verify_pet_owner(pet_id, user, db)
    content_type = file.content_type or "application/octet-stream"
    _media_identity(file.filename or "media", content_type)

    size = 0
    chunks = []
    while chunk := file.file.read(1024 * 1024):
        size += len(chunk)
        if size > MAX_UPLOAD_BYTES:
            raise HTTPException(status_code=413, detail="Media file is too large")
        chunks.append(chunk)
    content = b"".join(chunks)

    return _store_media_content(
        user_id=str(user.id),
        pet_id=pet_id,
        filename=file.filename or "media",
        content_type=content_type,
        content=content,
    )


def _upload_sessions(user: User, pet_id: str) -> MediaUploadSessions:
    return MediaUploadSessions(Path(settings.DATA_DIR), str(user.id), pet_id)


@media_router.post("/upload-sessions")
def create_upload_session(
    pet_id: str,
    data: UploadSessionCreate,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    verify_pet_owner(pet_id, user, db)

    def validate() -> None:
        media_type, _, _ = _media_identity(data.filename, data.content_type)
        enforce_media_limit(media_type, data.size_bytes)

    return _upload_sessions(user, pet_id).create(**data.model_dump(), validate=validate)


@media_router.get("/upload-sessions/{session_id}")
def get_upload_session(
    pet_id: str,
    session_id: str,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    verify_pet_owner(pet_id, user, db)
    return _upload_sessions(user, pet_id).get(session_id)


@media_router.put("/upload-sessions/{session_id}/chunks/{index}")
async def upload_session_chunk(
    pet_id: str,
    session_id: str,
    index: int,
    request: Request,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    verify_pet_owner(pet_id, user, db)
    sessions = _upload_sessions(user, pet_id)
    await run_in_threadpool(sessions.get, session_id)
    content = bytearray()
    async for chunk in request.stream():
        if len(content) + len(chunk) > UPLOAD_CHUNK_BYTES:
            raise HTTPException(status_code=413, detail="Invalid upload chunk size")
        content.extend(chunk)
    return await run_in_threadpool(sessions.put, session_id, index, bytes(content))


@media_router.post("/upload-sessions/{session_id}/complete")
def complete_upload_session(
    pet_id: str,
    session_id: str,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    verify_pet_owner(pet_id, user, db)
    def process(content: bytes, output_dir: Path, storage_id: str, metadata: dict) -> dict:
        return _store_media_content(
            user_id=str(user.id), pet_id=pet_id, filename=metadata["filename"],
            content_type=metadata["content_type"], content=content,
            output_dir=output_dir, storage_id=storage_id,
        )

    return _upload_sessions(user, pet_id).complete(session_id, process)
