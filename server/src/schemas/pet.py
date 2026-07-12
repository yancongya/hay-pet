from pydantic import BaseModel, ConfigDict
from datetime import datetime
from typing import Optional


class PetCreate(BaseModel):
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


class PetUpdate(BaseModel):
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
    created_at: datetime
    updated_at: Optional[datetime] = None

    model_config = ConfigDict(from_attributes=True)
