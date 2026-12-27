from typing import Any

from pydantic import BaseModel, ConfigDict, Field


class PetConfigResponse(BaseModel):
    schema_version: str = "1.0.0"
    version: int = 1
    updated_at: str
    catalog_revision: int = 1
    account_override_version: int = 0
    units: dict[str, Any] = Field(default_factory=dict)
    types: list[dict[str, Any]] = Field(default_factory=list)
    age_stages: list[dict[str, Any]] = Field(default_factory=list)
    breeds: list[dict[str, Any]] = Field(default_factory=list)
    colors: list[dict[str, Any]] = Field(default_factory=list)
    record_categories: dict[str, list[dict[str, Any]]] = Field(default_factory=dict)
    avatar_presets: list[dict[str, Any]] = Field(default_factory=list)
    account_avatar_presets: list[dict[str, Any]] = Field(default_factory=list)


class PetConfigUpdate(BaseModel):
    config: dict[str, Any]
    expected_version: int | None = Field(default=None, ge=1)


class PetCatalogUpgradeRequest(BaseModel):
    expected_version: int = Field(ge=1)
    target_catalog_revision: int = Field(ge=2)


class AccountAvatarPatch(BaseModel):
    model_config = ConfigDict(extra="forbid")
    expected_version: int = Field(ge=1)
    name: str | None = Field(default=None, min_length=1, max_length=80)
    enabled: bool | None = Field(default=None, strict=True)
    sort: int | None = Field(default=None, ge=0, le=100000, strict=True)
