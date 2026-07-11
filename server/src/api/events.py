from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session
from typing import List
import json
from ..database import get_db
from ..models.user import User
from ..models.pet import Pet
from ..models.event import EventRecord
from ..schemas.event import EventCreate, EventUpdate, EventResponse
from ..utils.auth import get_current_user

router = APIRouter(prefix="/api/v1/pets/{pet_id}/events", tags=["events"])


def verify_pet_owner(pet_id: str, user: User, db: Session) -> Pet:
    pet = db.query(Pet).filter(Pet.id == pet_id, Pet.user_id == user.id).first()
    if not pet:
        raise HTTPException(status_code=404, detail="Pet not found")
    return pet


@router.get("", response_model=List[EventResponse])
def list_events(
    pet_id: str,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    verify_pet_owner(pet_id, user, db)
    records = (
        db.query(EventRecord)
        .filter(EventRecord.pet_id == pet_id)
        .order_by(EventRecord.date.desc())
        .all()
    )
    for r in records:
        if r.images:
            r.images = json.loads(r.images)
        if r.metadata_json:
            r.metadata_json = json.loads(r.metadata_json)
        r.tag_ids = json.loads(r.tag_ids) if r.tag_ids else []
    return records


@router.post("", response_model=EventResponse)
def create_event(
    pet_id: str,
    data: EventCreate,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    verify_pet_owner(pet_id, user, db)
    record = EventRecord(
        pet_id=pet_id,
        record_type=data.record_type,
        description=data.description,
        date=data.date,
        notes=data.notes,
        images=json.dumps(data.images) if data.images else None,
        metadata_json=json.dumps(data.metadata) if data.metadata else None,
        tag_ids=json.dumps(data.tag_ids) if data.tag_ids else None,
        event_category=data.event_category,
        recurrence_type=data.recurrence_type,
        recurrence_interval=data.recurrence_interval,
        reminder_time=data.reminder_time,
        next_due_date=data.next_due_date,
    )
    db.add(record)
    db.commit()
    db.refresh(record)
    if record.images:
        record.images = json.loads(record.images)
    if record.metadata_json:
        record.metadata_json = json.loads(record.metadata_json)
    record.tag_ids = json.loads(record.tag_ids) if record.tag_ids else []
    return record


@router.get("/{record_id}", response_model=EventResponse)
def get_event(
    pet_id: str,
    record_id: str,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    verify_pet_owner(pet_id, user, db)
    record = (
        db.query(EventRecord)
        .filter(EventRecord.id == record_id, EventRecord.pet_id == pet_id)
        .first()
    )
    if not record:
        raise HTTPException(status_code=404, detail="Record not found")
    if record.images:
        record.images = json.loads(record.images)
    if record.metadata_json:
        record.metadata_json = json.loads(record.metadata_json)
    record.tag_ids = json.loads(record.tag_ids) if record.tag_ids else []
    return record


@router.put("/{record_id}", response_model=EventResponse)
def update_event(
    pet_id: str,
    record_id: str,
    data: EventUpdate,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    verify_pet_owner(pet_id, user, db)
    record = (
        db.query(EventRecord)
        .filter(EventRecord.id == record_id, EventRecord.pet_id == pet_id)
        .first()
    )
    if not record:
        raise HTTPException(status_code=404, detail="Record not found")

    update_data = data.model_dump(exclude_unset=True)
    if "images" in update_data:
        update_data["images"] = (
            json.dumps(update_data["images"]) if update_data["images"] else None
        )
    if "metadata" in update_data:
        update_data["metadata_json"] = (
            json.dumps(update_data["metadata"]) if update_data["metadata"] else None
        )
        del update_data["metadata"]
    if "tag_ids" in update_data:
        update_data["tag_ids"] = (
            json.dumps(update_data["tag_ids"]) if update_data["tag_ids"] else None
        )

    for key, value in update_data.items():
        setattr(record, key, value)

    db.commit()
    db.refresh(record)
    if record.images:
        record.images = json.loads(record.images)
    if record.metadata_json:
        record.metadata_json = json.loads(record.metadata_json)
    record.tag_ids = json.loads(record.tag_ids) if record.tag_ids else []
    return record


@router.delete("/{record_id}")
def delete_event(
    pet_id: str,
    record_id: str,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    verify_pet_owner(pet_id, user, db)
    record = (
        db.query(EventRecord)
        .filter(EventRecord.id == record_id, EventRecord.pet_id == pet_id)
        .first()
    )
    if not record:
        raise HTTPException(status_code=404, detail="Record not found")

    db.delete(record)
    db.commit()
    return {"message": "Record deleted"}
