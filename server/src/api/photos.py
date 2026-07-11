from pathlib import Path
import uuid
from fastapi import APIRouter, Depends, File, HTTPException, UploadFile
from sqlalchemy.orm import Session
from typing import List
import json
from ..config import settings
from ..database import get_db
from ..models.user import User
from ..models.pet import Pet
from ..models.photo import Photo
from ..schemas.photo import PhotoCreate, PhotoUpdate, PhotoResponse
from ..utils.auth import get_current_user

router = APIRouter(prefix="/api/v1/pets/{pet_id}/photos", tags=["photos"])
media_router = APIRouter(prefix="/api/v1/pets/{pet_id}/media", tags=["media"])

ALLOWED_MEDIA_PREFIXES = ("image/", "video/", "audio/")
ALLOWED_AUDIO_SUFFIXES = {".mp3", ".m4a", ".aac", ".wav", ".ogg", ".flac"}
MAX_UPLOAD_BYTES = 100 * 1024 * 1024


def verify_pet_owner(pet_id: str, user: User, db: Session) -> Pet:
    pet = db.query(Pet).filter(Pet.id == pet_id, Pet.user_id == user.id).first()
    if not pet:
        raise HTTPException(status_code=404, detail="Pet not found")
    return pet


@router.get("", response_model=List[PhotoResponse])
def list_photos(
    pet_id: str,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    verify_pet_owner(pet_id, user, db)
    records = (
        db.query(Photo)
        .filter(Photo.pet_id == pet_id)
        .order_by(Photo.created_at.desc())
        .all()
    )
    for r in records:
        if r.tags:
            r.tags = json.loads(r.tags)
        if r.metadata_json:
            r.metadata_json = json.loads(r.metadata_json)
    return records


@router.post("", response_model=PhotoResponse)
def create_photo(
    pet_id: str,
    data: PhotoCreate,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    verify_pet_owner(pet_id, user, db)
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
    db.commit()
    db.refresh(record)
    if record.tags:
        record.tags = json.loads(record.tags)
    if record.metadata_json:
        record.metadata_json = json.loads(record.metadata_json)
    return record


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
    if record.tags:
        record.tags = json.loads(record.tags)
    if record.metadata_json:
        record.metadata_json = json.loads(record.metadata_json)
    return record


@router.put("/{photo_id}", response_model=PhotoResponse)
def update_photo(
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

    update_data = data.model_dump(exclude_unset=True)
    if "tags" in update_data:
        update_data["tags"] = (
            json.dumps(update_data["tags"]) if update_data["tags"] else None
        )
    if "metadata" in update_data:
        update_data["metadata_json"] = (
            json.dumps(update_data["metadata"]) if update_data["metadata"] else None
        )
        del update_data["metadata"]

    for key, value in update_data.items():
        setattr(record, key, value)

    db.commit()
    db.refresh(record)
    if record.tags:
        record.tags = json.loads(record.tags)
    if record.metadata_json:
        record.metadata_json = json.loads(record.metadata_json)
    return record


@router.delete("/{photo_id}")
def delete_photo(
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

    db.delete(record)
    db.commit()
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
    suffix = Path(file.filename or "").suffix.lower()
    if not content_type.startswith(ALLOWED_MEDIA_PREFIXES) and suffix not in ALLOWED_AUDIO_SUFFIXES:
        raise HTTPException(status_code=400, detail="Unsupported media type")

    upload_dir = Path(settings.DATA_DIR) / "uploads" / str(user.id) / pet_id
    upload_dir.mkdir(parents=True, exist_ok=True)

    storage_name = f"{uuid.uuid4().hex}{suffix}"
    storage_path = upload_dir / storage_name

    size = 0
    with storage_path.open("wb") as out:
        while chunk := file.file.read(1024 * 1024):
            size += len(chunk)
            if size > MAX_UPLOAD_BYTES:
                out.close()
                storage_path.unlink(missing_ok=True)
                raise HTTPException(status_code=413, detail="Media file is too large")
            out.write(chunk)

    media_type = content_type.split("/", 1)[0]
    if media_type == "application" and suffix in ALLOWED_AUDIO_SUFFIXES:
        media_type = "audio"
        content_type = "audio/mpeg" if suffix == ".mp3" else f"audio/{suffix.lstrip('.')}"

    storage_key = f"{user.id}/{pet_id}/{storage_name}"
    return {
        "name": file.filename or storage_name,
        "url": f"/uploads/{storage_key}",
        "type": media_type,
        "mime_type": content_type,
        "size_bytes": size,
        "storage_key": storage_key,
    }
