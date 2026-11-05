from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session
from typing import List
from ..database import get_db
from ..models.user import User
from ..models.pet import Pet
from ..schemas.pet import PetCreate, PetUpdate, PetResponse
from ..services.catalog_sync import begin_catalog_write, next_catalog_timestamp
from ..services.pet_lifecycle import delete_pet_lifecycle
from ..services.sync_changes import append_sync_change
from ..utils.auth import get_current_user
from ..utils.time import utc_now
from ..websocket_manager import ws_manager

router = APIRouter(prefix="/api/v1/pets", tags=["pets"])


def _pet_write_transaction(db: Session = Depends(get_db)):
    begin_catalog_write(db)
    try:
        yield db
    except Exception:
        db.rollback()
        raise


async def _commit_pet_change(db: Session, pet: Pet, user_id: str, action: str):
    pet.updated_at = next_catalog_timestamp(db, pet, "pet", now=utc_now())
    if pet.created_at is None:
        pet.created_at = pet.updated_at
    db.flush()
    response = None if action == "delete" else PetResponse.model_validate(pet)
    entity_id = pet.id
    append_sync_change(
        db, user_id=user_id, entity_type="pet", entity_id=entity_id,
        action=action, data=None if response is None else response.model_dump(mode="json"),
        updated_at=pet.updated_at,
    )
    db.commit()
    await ws_manager.broadcast_sync_change(
        user_id=user_id, entity_type="pet", entity_id=entity_id,
        action=action, device_id=None,
    )
    return response


@router.get("", response_model=List[PetResponse])
def list_pets(user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    return db.query(Pet).filter(Pet.user_id == user.id).all()


@router.post("", response_model=PetResponse)
async def create_pet(
    data: PetCreate,
    user: User = Depends(get_current_user),
    db: Session = Depends(_pet_write_transaction),
):
    pet = Pet(user_id=user.id, **data.model_dump())
    db.add(pet)
    return await _commit_pet_change(db, pet, user.id, "create")


@router.get("/{pet_id}", response_model=PetResponse)
def get_pet(
    pet_id: str,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    pet = db.query(Pet).filter(Pet.id == pet_id, Pet.user_id == user.id).first()
    if not pet:
        raise HTTPException(status_code=404, detail="Pet not found")
    return pet


@router.put("/{pet_id}", response_model=PetResponse)
@router.patch("/{pet_id}", response_model=PetResponse)
async def update_pet(
    pet_id: str,
    data: PetUpdate,
    user: User = Depends(get_current_user),
    db: Session = Depends(_pet_write_transaction),
):
    pet = db.query(Pet).filter(Pet.id == pet_id, Pet.user_id == user.id).first()
    if not pet:
        raise HTTPException(status_code=404, detail="Pet not found")

    for key, value in data.model_dump(exclude_unset=True).items():
        setattr(pet, key, value)

    return await _commit_pet_change(db, pet, user.id, "update")


@router.delete("/{pet_id}")
async def delete_pet(
    pet_id: str,
    user: User = Depends(get_current_user),
    db: Session = Depends(_pet_write_transaction),
):
    pet = db.query(Pet).filter(Pet.id == pet_id, Pet.user_id == user.id).first()
    if not pet:
        raise HTTPException(status_code=404, detail="Pet not found")

    notifications = delete_pet_lifecycle(
        db, pet, updated_at=next_catalog_timestamp(db, pet, "pet", now=utc_now()),
    )
    db.commit()
    for notification in notifications:
        await ws_manager.broadcast_sync_change(**notification)
    return {"message": "Pet deleted"}
