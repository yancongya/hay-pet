from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy.orm import Session

from ..database import get_db
from ..models.pet import Pet
from ..models.user import User
from ..services.storage_accounting import account_storage_stats
from ..utils.auth import get_current_user

router = APIRouter(prefix="/api/v1/storage", tags=["storage"])
admin_router = APIRouter(prefix="/api/v1/admin/storage", tags=["admin-storage"])

@router.get("/me")
def my_storage_stats(
    user: User = Depends(get_current_user), db: Session = Depends(get_db)
):
    return account_storage_stats(db, user)


@router.get("/pets/{pet_id}")
def pet_storage_stats(
    pet_id: str,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    pet = db.query(Pet).filter(Pet.id == pet_id, Pet.user_id == user.id).first()
    if not pet:
        raise HTTPException(status_code=404, detail="Pet not found")
    stats = account_storage_stats(db, user)
    result = next((item for item in stats["pets"] if item["pet_id"] == pet.id), None)
    if result is None:
        raise HTTPException(status_code=503, detail="Storage measurement limit reached")
    return result


@admin_router.get("/accounts")
def admin_account_storage_stats(
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    if not user.is_admin:
        raise HTTPException(status_code=403, detail="Admin access required")
    query = db.query(User).order_by(User.created_at.desc(), User.id)
    total = query.count()
    users = query.offset((page - 1) * page_size).limit(page_size).all()
    return {
        "page": page,
        "page_size": page_size,
        "total": total,
        "items": [account_storage_stats(db, account) for account in users],
    }
