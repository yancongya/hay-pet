from pydantic import BaseModel, ConfigDict
from datetime import datetime
from typing import Optional, List
from .media_reference import MediaReferenceInput


class ExpenseCreate(MediaReferenceInput):
    _media_fields = ("images",)

    amount: float
    category: str
    date: str
    notes: Optional[str] = None
    images: Optional[List[str]] = None


class ExpenseUpdate(MediaReferenceInput):
    _media_fields = ("images",)

    amount: Optional[float] = None
    category: Optional[str] = None
    date: Optional[str] = None
    notes: Optional[str] = None
    images: Optional[List[str]] = None


class ExpenseResponse(BaseModel):
    id: str
    pet_id: str
    amount: float
    category: str
    date: str
    notes: Optional[str]
    images: Optional[List[str]]
    created_at: datetime
    updated_at: datetime

    model_config = ConfigDict(from_attributes=True)
