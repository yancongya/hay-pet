from pydantic import BaseModel, ConfigDict, Field
from datetime import datetime
from typing import List, Optional
from .media_reference import MediaReferenceInput


class PetCreate(MediaReferenceInput):
    _media_fields = ("avatar_url", "cover_url")

    name: str
    type: str = "parrot"
    species: str = ""
    color: Optional[str] = None
    gender: str = "unknown"
    birth_date: Optional[str] = None
    contract_date: Optional[str] = None
    band_number: Optional[str] = None
    birthplace: Optional[str] = None
    breeder: Optional[str] = None
    avatar_url: Optional[str] = None
    cover_url: Optional[str] = None
    notes: Optional[str] = None
    personality_tags: List[str] = Field(default_factory=list)
    habit_tags: List[str] = Field(default_factory=list)
    neutered: Optional[bool] = None
    allergies: Optional[str] = None
    medical_history: Optional[str] = None


class PetUpdate(MediaReferenceInput):
    _media_fields = ("avatar_url", "cover_url")

    name: Optional[str] = None
    type: Optional[str] = None
    species: Optional[str] = None
    color: Optional[str] = None
    gender: Optional[str] = None
    birth_date: Optional[str] = None
    contract_date: Optional[str] = None
    band_number: Optional[str] = None
    birthplace: Optional[str] = None
    breeder: Optional[str] = None
    avatar_url: Optional[str] = None
    cover_url: Optional[str] = None
    notes: Optional[str] = None
    personality_tags: Optional[List[str]] = None
    habit_tags: Optional[List[str]] = None
    neutered: Optional[bool] = None
    allergies: Optional[str] = None
    medical_history: Optional[str] = None


class PetResponse(BaseModel):
    id: str
    user_id: str
    name: str
    type: str
    species: str
    color: Optional[str]
    gender: str
    birth_date: Optional[str]
    contract_date: Optional[str]
    band_number: Optional[str]
    birthplace: Optional[str]
    breeder: Optional[str]
    avatar_url: Optional[str]
    cover_url: Optional[str]
    notes: Optional[str]
    personality_tags: List[str]
    habit_tags: List[str]
    neutered: Optional[bool]
    allergies: Optional[str]
    medical_history: Optional[str]
    created_at: datetime
    updated_at: Optional[datetime] = None

    model_config = ConfigDict(from_attributes=True)
