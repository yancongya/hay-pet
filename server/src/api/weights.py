from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session
from typing import List
import json
from ..database import get_db
from ..models.user import User
from ..models.pet import Pet
from ..models.weight import WeightRecord
from ..schemas.weight import WeightCreate, WeightUpdate, WeightResponse
from ..services.record_sync import commit_record_change, serialize_record
from ..utils.auth import get_current_user

router = APIRouter(prefix="/api/v1/pets/{pet_id}/weights", tags=["weights"])


def verify_pet_owner(pet_id: str, user: User, db: Session) -> Pet:
    pet = db.query(Pet).filter(Pet.id == pet_id, Pet.user_id == user.id).first()
    if not pet:
        raise HTTPException(status_code=404, detail="Pet not found")
    return pet


@router.get("", response_model=List[WeightResponse])
def list_weights(
    pet_id: str, user: User = Depends(get_current_user), db: Session = Depends(get_db)
):
    verify_pet_owner(pet_id, user, db)
    records = (
        db.query(WeightRecord)
        .filter(WeightRecord.pet_id == pet_id)
        .order_by(
            WeightRecord.date.desc(),
            WeightRecord.created_at.desc(),
            WeightRecord.id.desc(),
        )
        .all()
    )
    return [serialize_record(record) for record in records]


@router.post("", response_model=WeightResponse)
async def create_weight(
    pet_id: str,
    data: WeightCreate,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    verify_pet_owner(pet_id, user, db)
    record = WeightRecord(
        pet_id=pet_id,
        weight=data.weight,
        unit=data.unit,
        date=data.date,
        notes=data.notes,
        images=json.dumps(data.images) if data.images else None,
    )
    db.add(record)
    return await commit_record_change(db, record, user.id, "create")


@router.get("/{record_id}", response_model=WeightResponse)
def get_weight(
    pet_id: str,
    record_id: str,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    verify_pet_owner(pet_id, user, db)
    record = (
        db.query(WeightRecord)
        .filter(WeightRecord.id == record_id, WeightRecord.pet_id == pet_id)
        .first()
    )
    if not record:
        raise HTTPException(status_code=404, detail="Record not found")
    return serialize_record(record)


@router.put("/{record_id}", response_model=WeightResponse)
async def update_weight(
    pet_id: str,
    record_id: str,
    data: WeightUpdate,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    verify_pet_owner(pet_id, user, db)
    record = (
        db.query(WeightRecord)
        .filter(WeightRecord.id == record_id, WeightRecord.pet_id == pet_id)
        .first()
    )
    if not record:
        raise HTTPException(status_code=404, detail="Record not found")

    update_data = data.model_dump(exclude_unset=True)
    if "images" in update_data:
        update_data["images"] = (
            json.dumps(update_data["images"]) if update_data["images"] else None
        )

    for key, value in update_data.items():
        setattr(record, key, value)

    return await commit_record_change(db, record, user.id, "update")


@router.delete("/{record_id}")
async def delete_weight(
    pet_id: str,
    record_id: str,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    verify_pet_owner(pet_id, user, db)
    record = (
        db.query(WeightRecord)
        .filter(WeightRecord.id == record_id, WeightRecord.pet_id == pet_id)
        .first()
    )
    if not record:
        raise HTTPException(status_code=404, detail="Record not found")

    db.delete(record)
    await commit_record_change(db, record, user.id, "delete")
    return {"message": "Record deleted"}
