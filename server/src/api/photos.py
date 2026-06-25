from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session
from typing import List
import json
from ..database import get_db
from ..models.user import User
from ..models.pet import Pet
from ..models.photo import Photo
from ..schemas.photo import PhotoCreate, PhotoUpdate, PhotoResponse
from ..utils.auth import get_current_user

router = APIRouter(prefix="/api/v1/pets/{pet_id}/photos", tags=["photos"])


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
        is_favorite=data.is_favorite,
        taken_at=data.taken_at,
    )
    db.add(record)
    db.commit()
    db.refresh(record)
    if record.tags:
        record.tags = json.loads(record.tags)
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

    for key, value in update_data.items():
        setattr(record, key, value)

    db.commit()
    db.refresh(record)
    if record.tags:
        record.tags = json.loads(record.tags)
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
