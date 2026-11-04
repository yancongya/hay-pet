from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session
from typing import List
import json
from ..database import get_db
from ..models.user import User
from ..models.pet import Pet
from ..models.expense import ExpenseRecord
from ..schemas.expense import ExpenseCreate, ExpenseUpdate, ExpenseResponse
from ..services.record_sync import commit_record_change, serialize_record
from ..utils.auth import get_current_user

router = APIRouter(prefix="/api/v1/pets/{pet_id}/expenses", tags=["expenses"])


def verify_pet_owner(pet_id: str, user: User, db: Session) -> Pet:
    pet = db.query(Pet).filter(Pet.id == pet_id, Pet.user_id == user.id).first()
    if not pet:
        raise HTTPException(status_code=404, detail="Pet not found")
    return pet


@router.get("", response_model=List[ExpenseResponse])
def list_expenses(
    pet_id: str, user: User = Depends(get_current_user), db: Session = Depends(get_db)
):
    verify_pet_owner(pet_id, user, db)
    records = (
        db.query(ExpenseRecord)
        .filter(ExpenseRecord.pet_id == pet_id)
        .order_by(ExpenseRecord.date.desc())
        .all()
    )
    return [serialize_record(record) for record in records]


@router.post("", response_model=ExpenseResponse)
async def create_expense(
    pet_id: str,
    data: ExpenseCreate,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    verify_pet_owner(pet_id, user, db)
    record = ExpenseRecord(
        pet_id=pet_id,
        amount=data.amount,
        category=data.category,
        date=data.date,
        notes=data.notes,
        images=json.dumps(data.images) if data.images else None,
    )
    db.add(record)
    return await commit_record_change(db, record, user.id, "create")


@router.get("/{record_id}", response_model=ExpenseResponse)
def get_expense(
    pet_id: str,
    record_id: str,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    verify_pet_owner(pet_id, user, db)
    record = (
        db.query(ExpenseRecord)
        .filter(ExpenseRecord.id == record_id, ExpenseRecord.pet_id == pet_id)
        .first()
    )
    if not record:
        raise HTTPException(status_code=404, detail="Record not found")
    return serialize_record(record)


@router.put("/{record_id}", response_model=ExpenseResponse)
async def update_expense(
    pet_id: str,
    record_id: str,
    data: ExpenseUpdate,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    verify_pet_owner(pet_id, user, db)
    record = (
        db.query(ExpenseRecord)
        .filter(ExpenseRecord.id == record_id, ExpenseRecord.pet_id == pet_id)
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
async def delete_expense(
    pet_id: str,
    record_id: str,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    verify_pet_owner(pet_id, user, db)
    record = (
        db.query(ExpenseRecord)
        .filter(ExpenseRecord.id == record_id, ExpenseRecord.pet_id == pet_id)
        .first()
    )
    if not record:
        raise HTTPException(status_code=404, detail="Record not found")

    db.delete(record)
    await commit_record_change(db, record, user.id, "delete")
    return {"message": "Record deleted"}
