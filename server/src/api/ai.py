from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session
from ..database import get_db
from ..models.user import User
from ..models.pet import Pet
from ..models.weight import WeightRecord
from ..models.expense import ExpenseRecord
from ..models.event import EventRecord
from ..utils.auth import get_current_user
from ..services.ai_service import AIService

router = APIRouter(prefix="/api/v1/ai", tags=["ai"])


@router.post("/analyze/{pet_id}")
async def analyze_pet(
    pet_id: str, user: User = Depends(get_current_user), db: Session = Depends(get_db)
):
    """Analyze pet health using AI"""
    # Get pet
    pet = db.query(Pet).filter(Pet.id == pet_id, Pet.user_id == user.id).first()
    if not pet:
        raise HTTPException(status_code=404, detail="Pet not found")

    # Get recent data
    weights = (
        db.query(WeightRecord)
        .filter(WeightRecord.pet_id == pet_id)
        .order_by(WeightRecord.date.desc())
        .limit(10)
        .all()
    )

    expenses = (
        db.query(ExpenseRecord)
        .filter(ExpenseRecord.pet_id == pet_id)
        .order_by(ExpenseRecord.date.desc())
        .limit(10)
        .all()
    )

    events = (
        db.query(EventRecord)
        .filter(EventRecord.pet_id == pet_id)
        .order_by(EventRecord.date.desc())
        .limit(10)
        .all()
    )

    # TODO: Get AI settings from user config
    # For now, use fallback analysis
    ai_service = AIService(
        api_key="", base_url="https://api.openai.com/v1", model="gpt-4o-mini"
    )

    result = await ai_service.analyze_pet_health(pet, weights, expenses, events)
    return result
