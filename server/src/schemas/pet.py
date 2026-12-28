from pydantic import BaseModel, ConfigDict, Field, AfterValidator, StringConstraints
from datetime import datetime
from typing import Annotated, List, Optional
from .media_reference import MediaReferenceInput


def _unique_strings(values: list[str]) -> list[str]:
    if any(not item.strip() for item in values) or len(set(values)) != len(values):
        raise ValueError("profile field keys must be nonempty and unique")
    return values


class PetCustomField(BaseModel):
    id: Annotated[str, StringConstraints(min_length=1, max_length=128)]
    title: Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=80)]
    content: Annotated[str, StringConstraints(max_length=2000)]
    model_config = ConfigDict(extra="forbid")


def _unique_custom_fields(values: list[PetCustomField]) -> list[PetCustomField]:
    if any(not field.id.strip() for field in values) or len({field.id for field in values}) != len(values):
        raise ValueError("custom field IDs must be nonempty and unique")
    return values


ProfileKeys = Annotated[list[Annotated[str, StringConstraints(max_length=256)]], Field(max_length=256), AfterValidator(_unique_strings)]
CustomFields = Annotated[list[PetCustomField], Field(max_length=128), AfterValidator(_unique_custom_fields)]
def _price_precision(value: float) -> float:
    if abs(value * 100 - round(value * 100)) > 0.0001:
        raise ValueError("acquisition price must have at most two decimal places")
    return value


AcquisitionPrice = Annotated[float, Field(ge=0, le=999999999, allow_inf_nan=False), AfterValidator(_price_precision)]


class PetCreate(MediaReferenceInput):
    _media_fields = ("avatar_url", "cover_url")

    name: str
    type: str = "parrot"
    species: str = ""
    color: Optional[str] = None
    gender: str = "unknown"
    birth_date: Optional[str] = None
    contract_date: Optional[str] = None
    acquisition_price: Optional[AcquisitionPrice] = None
    profile_field_order: ProfileKeys = Field(default_factory=list)
    hidden_profile_fields: ProfileKeys = Field(default_factory=list)
    custom_profile_fields: CustomFields = Field(default_factory=list)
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
    acquisition_price: Optional[AcquisitionPrice] = None
    profile_field_order: ProfileKeys = Field(default_factory=list)
    hidden_profile_fields: ProfileKeys = Field(default_factory=list)
    custom_profile_fields: CustomFields = Field(default_factory=list)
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
    acquisition_price: Optional[AcquisitionPrice] = None
    profile_field_order: ProfileKeys = Field(default_factory=list)
    hidden_profile_fields: ProfileKeys = Field(default_factory=list)
    custom_profile_fields: CustomFields = Field(default_factory=list)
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
