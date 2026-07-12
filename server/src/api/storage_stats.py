import json
from pathlib import Path

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy import func
from sqlalchemy.orm import Session

from ..config import settings
from ..database import get_db
from ..models.event import EventRecord
from ..models.device import Device
from ..models.expense import ExpenseRecord
from ..models.pet import Pet
from ..models.photo import Photo
from ..models.sync import SyncChange
from ..models.user import User
from ..models.weight import WeightRecord
from ..utils.auth import get_current_user

router = APIRouter(prefix="/api/v1/storage", tags=["storage"])
admin_router = APIRouter(prefix="/api/v1/admin/storage", tags=["admin-storage"])

RECORD_MODELS = (
    ("weights", WeightRecord),
    ("expenses", ExpenseRecord),
    ("events", EventRecord),
)


def _row_bytes(row) -> int:
    payload = {column.name: getattr(row, column.key) for column in row.__table__.columns}
    return len(json.dumps(payload, default=str, ensure_ascii=False).encode("utf-8"))


def _media_bytes(photo: Photo) -> int:
    candidates = []
    if photo.storage_key:
        candidates.append(Path(settings.DATA_DIR) / "uploads" / photo.storage_key)
    if photo.url and photo.url.startswith("/uploads/"):
        candidates.append(Path(settings.DATA_DIR) / photo.url.lstrip("/"))
    for path in candidates:
        if path.is_file():
            return path.stat().st_size
    return max(photo.size_bytes or 0, 0)


def _pet_stats(db: Session, pet: Pet) -> dict:
    categories = {}
    record_count = 0
    record_bytes = 0
    for name, model in RECORD_MODELS:
        rows = db.query(model).filter(model.pet_id == pet.id).all()
        size = sum(_row_bytes(row) for row in rows)
        categories[name] = {"count": len(rows), "bytes": size}
        record_count += len(rows)
        record_bytes += size

    photos = db.query(Photo).filter(Photo.pet_id == pet.id).all()
    metadata_bytes = sum(_row_bytes(photo) for photo in photos)
    media_bytes = sum(_media_bytes(photo) for photo in photos)
    profile_bytes = _row_bytes(pet)
    categories["media"] = {
        "count": len(photos),
        "bytes": media_bytes + metadata_bytes,
        "file_bytes": media_bytes,
        "metadata_bytes": metadata_bytes,
    }
    categories["profile"] = {"count": 1, "bytes": profile_bytes}
    return {
        "pet_id": pet.id,
        "pet_name": pet.name,
        "record_count": record_count,
        "media_count": len(photos),
        "record_bytes": record_bytes,
        "media_bytes": media_bytes,
        "metadata_bytes": metadata_bytes + profile_bytes,
        "total_bytes": record_bytes + media_bytes + metadata_bytes + profile_bytes,
        "categories": categories,
    }


def _account_stats(db: Session, user: User) -> dict:
    pets = db.query(Pet).filter(Pet.user_id == user.id).order_by(Pet.created_at).all()
    pet_stats = [_pet_stats(db, pet) for pet in pets]
    latest_change = db.query(func.max(SyncChange.updated_at)).filter(
        SyncChange.user_id == user.id
    ).scalar()
    latest_device = db.query(func.max(Device.last_seen_at)).filter(
        Device.user_id == user.id
    ).scalar()
    latest_sync = max(
        (value for value in (latest_change, latest_device) if value is not None),
        default=None,
    )
    return {
        "user_id": user.id,
        "username": user.username,
        "email": user.email,
        "pet_count": len(pets),
        "record_count": sum(item["record_count"] for item in pet_stats),
        "media_count": sum(item["media_count"] for item in pet_stats),
        "media_bytes": sum(item["media_bytes"] for item in pet_stats),
        "total_bytes": sum(item["total_bytes"] for item in pet_stats),
        "latest_sync_at": latest_sync,
        "pets": pet_stats,
    }


@router.get("/me")
def my_storage_stats(
    user: User = Depends(get_current_user), db: Session = Depends(get_db)
):
    return _account_stats(db, user)


@router.get("/pets/{pet_id}")
def pet_storage_stats(
    pet_id: str,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    pet = db.query(Pet).filter(Pet.id == pet_id, Pet.user_id == user.id).first()
    if not pet:
        raise HTTPException(status_code=404, detail="Pet not found")
    return _pet_stats(db, pet)


@admin_router.get("/accounts")
def admin_account_storage_stats(
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    if not user.is_admin:
        raise HTTPException(status_code=403, detail="Admin access required")
    query = db.query(User).order_by(User.created_at.desc())
    total = query.count()
    users = query.offset((page - 1) * page_size).limit(page_size).all()
    return {
        "page": page,
        "page_size": page_size,
        "total": total,
        "items": [_account_stats(db, account) for account in users],
    }
