from pydantic import BaseModel
from datetime import datetime
from typing import Optional


class PetCreate(BaseModel):
    name: str
    type: str = "cat"
    species: str = ""
    gender: str = "unknown"
    birth_date: Optional[str] = None
    notes: Optional[str] = None


class PetUpdate(BaseModel):
    name: Optional[str] = None
    type: Optional[str] = None
    species: Optional[str] = None
    gender: Optional[str] = None
    birth_date: Optional[str] = None
    avatar_url: Optional[str] = None
    cover_url: Optional[str] = None
    notes: Optional[str] = None


class PetResponse(BaseModel):
    id: str
    user_id: str
    name: str
    type: str
    species: str
    gender: str
    birth_date: Optional[str]
    avatar_url: Optional[str]
    cover_url: Optional[str]
    notes: Optional[str]
    created_at: datetime

    class Config:
        from_attributes = True
