from pathlib import Path
import uuid
from fastapi import APIRouter, Depends, File, HTTPException, Request, UploadFile
from pydantic import BaseModel, Field
from sqlalchemy import or_
from sqlalchemy.orm import Session
from typing import List, Literal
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

router = APIRouter(prefix="/api/v1/pets/{pet_id}/photos", tags=["photos"])
media_router = APIRouter(prefix="/api/v1/pets/{pet_id}/media", tags=["media"])

ALLOWED_MEDIA_PREFIXES = ("image/", "video/", "audio/")
ALLOWED_AUDIO_SUFFIXES = {".mp3", ".m4a", ".aac", ".wav", ".ogg", ".flac"}
ALLOWED_IMAGE_SUFFIXES = {".jpg", ".jpeg", ".png", ".webp", ".gif", ".heic", ".svg"}
ALLOWED_VIDEO_SUFFIXES = {".mp4", ".mov", ".webm", ".avi", ".mkv"}
MAX_UPLOAD_BYTES = max(MEDIA_LIMITS.values())
UPLOAD_CHUNK_BYTES = 5 * 1024 * 1024


class UploadSessionCreate(BaseModel):
    filename: str = Field(min_length=1, max_length=255)
    content_type: str
    size_bytes: int = Field(gt=0, le=MAX_UPLOAD_BYTES)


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
    *, user_id: str, pet_id: str, filename: str, content_type: str, content: bytes
) -> dict:
    media_type, content_type, suffix = _media_identity(filename, content_type)
    enforce_media_limit(media_type, len(content))
    if suffix == ".svg" and (media_type != "image" or not passive_svg(content)):
        raise HTTPException(status_code=400, detail="Invalid or unsafe SVG image")
    upload_dir = Path(settings.DATA_DIR) / "uploads" / user_id / pet_id
    upload_dir.mkdir(parents=True, exist_ok=True)
    processed = process_image(content, suffix) if media_type == "image" and suffix != ".svg" else None
    original_size = len(content)
    if processed:
        content, suffix, content_type = processed.content, processed.suffix, processed.mime_type
    storage_name = f"{uuid.uuid4().hex}{suffix}"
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


def _session_dir(user_id: str, pet_id: str, session_id: str) -> Path:
    if not session_id.isalnum():
        raise HTTPException(status_code=400, detail="Invalid upload session")
    return Path(settings.DATA_DIR) / "upload-sessions" / user_id / pet_id / session_id


@media_router.post("/upload-sessions")
def create_upload_session(
    pet_id: str,
    data: UploadSessionCreate,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    verify_pet_owner(pet_id, user, db)
    media_type, normalized_type, _ = _media_identity(data.filename, data.content_type)
    enforce_media_limit(media_type, data.size_bytes)
    session_id = uuid.uuid4().hex
    directory = _session_dir(str(user.id), pet_id, session_id)
    directory.mkdir(parents=True)
    (directory / "session.json").write_text(
        json.dumps({
            "filename": data.filename,
            "content_type": normalized_type,
            "size_bytes": data.size_bytes,
        }),
        encoding="utf-8",
    )
    return {"id": session_id, "chunk_size": UPLOAD_CHUNK_BYTES, "received": []}


@media_router.get("/upload-sessions/{session_id}")
def get_upload_session(
    pet_id: str,
    session_id: str,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    verify_pet_owner(pet_id, user, db)
    directory = _session_dir(str(user.id), pet_id, session_id)
    if not (directory / "session.json").is_file():
        raise HTTPException(status_code=404, detail="Upload session not found")
    received = sorted(int(path.stem) for path in directory.glob("*.part"))
    return {"id": session_id, "chunk_size": UPLOAD_CHUNK_BYTES, "received": received}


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
    if index < 0:
        raise HTTPException(status_code=400, detail="Invalid chunk index")
    directory = _session_dir(str(user.id), pet_id, session_id)
    if not (directory / "session.json").is_file():
        raise HTTPException(status_code=404, detail="Upload session not found")
    content = await request.body()
    if not content or len(content) > UPLOAD_CHUNK_BYTES:
        raise HTTPException(status_code=413, detail="Invalid upload chunk size")
    (directory / f"{index}.part").write_bytes(content)
    return {"index": index, "size_bytes": len(content)}


@media_router.post("/upload-sessions/{session_id}/complete")
def complete_upload_session(
    pet_id: str,
    session_id: str,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    verify_pet_owner(pet_id, user, db)
    directory = _session_dir(str(user.id), pet_id, session_id)
    metadata_path = directory / "session.json"
    if not metadata_path.is_file():
        raise HTTPException(status_code=404, detail="Upload session not found")
    metadata = json.loads(metadata_path.read_text(encoding="utf-8"))
    parts = sorted(directory.glob("*.part"), key=lambda path: int(path.stem))
    if [int(path.stem) for path in parts] != list(range(len(parts))):
        raise HTTPException(status_code=409, detail="Upload chunks are incomplete")
    content = b"".join(path.read_bytes() for path in parts)
    if len(content) != metadata["size_bytes"]:
        raise HTTPException(status_code=409, detail="Uploaded size does not match session")
    result = _store_media_content(
        user_id=str(user.id),
        pet_id=pet_id,
        filename=metadata["filename"],
        content_type=metadata["content_type"],
        content=content,
    )
    import shutil
    shutil.rmtree(directory, ignore_errors=True)
    return result
