from pydantic import BaseModel, ConfigDict
from datetime import datetime
from typing import Optional, List
from .media_reference import MediaReferenceInput


class WeightCreate(MediaReferenceInput):
    _media_fields = ("images",)

    weight: float
    unit: str = "kg"
    date: str
    notes: Optional[str] = None
    images: Optional[List[str]] = None


class WeightUpdate(MediaReferenceInput):
    _media_fields = ("images",)

    weight: Optional[float] = None
    unit: Optional[str] = None
    date: Optional[str] = None
    notes: Optional[str] = None
    images: Optional[List[str]] = None


class WeightResponse(BaseModel):
    id: str
    pet_id: str
    weight: float
    unit: str
    date: str
    notes: Optional[str]
    images: Optional[List[str]]
    created_at: datetime
    updated_at: datetime

    model_config = ConfigDict(from_attributes=True)
