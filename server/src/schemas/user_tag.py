from datetime import datetime
from typing import Literal
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field, field_validator


UserTagScope = Literal["photo", "event", "online_lesson"]


class UserTagCreate(BaseModel):
    id: UUID | None = None
    scope: UserTagScope
    name: str = Field(min_length=1, max_length=100)
    icon: str | None = Field(default=None, max_length=100)
    color: str | None = Field(default=None, max_length=20)
    sort: int = 0
    enabled: bool = True

    @field_validator("name")
    @classmethod
    def validate_name(cls, value: str) -> str:
        value = value.strip()
        if not value:
            raise ValueError("name must not be blank")
        return value


class UserTagUpdate(BaseModel):
    scope: UserTagScope | None = None
    name: str | None = Field(default=None, min_length=1, max_length=100)
    icon: str | None = Field(default=None, max_length=100)
    color: str | None = Field(default=None, max_length=20)
    sort: int | None = None
    enabled: bool | None = None
    version: int | None = Field(default=None, ge=1)

    @field_validator("name")
    @classmethod
    def validate_name(cls, value: str | None) -> str | None:
        if value is None:
            return None
        value = value.strip()
        if not value:
            raise ValueError("name must not be blank")
        return value


class UserTagResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    user_id: str
    scope: UserTagScope
    name: str
    normalized_name: str
    icon: str | None
    color: str | None
    sort: int
    enabled: bool
    version: int
    created_at: datetime
    updated_at: datetime
    deleted_at: datetime | None
