from pydantic import BaseModel, ConfigDict
from datetime import datetime
from typing import Optional, List


class ExpenseCreate(BaseModel):
    amount: float
    category: str
    date: str
    notes: Optional[str] = None
    images: Optional[List[str]] = None


class ExpenseUpdate(BaseModel):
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
