from typing import Any

from pydantic import BaseModel, Field


class PetConfigResponse(BaseModel):
    schema_version: str = "1.0.0"
    version: int = 1
    updated_at: str
    units: dict[str, Any] = Field(default_factory=dict)
    types: list[dict[str, Any]] = Field(default_factory=list)
    age_stages: list[dict[str, Any]] = Field(default_factory=list)
    breeds: list[dict[str, Any]] = Field(default_factory=list)
    colors: list[dict[str, Any]] = Field(default_factory=list)
    record_categories: dict[str, list[dict[str, Any]]] = Field(default_factory=dict)
    avatar_presets: list[dict[str, Any]] = Field(default_factory=list)


class PetConfigUpdate(BaseModel):
    config: dict[str, Any]
