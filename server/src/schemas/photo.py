from pydantic import BaseModel, Field, ConfigDict
from datetime import datetime
from typing import Any, Optional, List
from .media_reference import MediaReferenceInput


class PhotoCreate(MediaReferenceInput):
    _media_fields = ("url",)

    name: str
    url: str
    type: str = "image"
    source: str = "manual"
    record_id: Optional[str] = None
    record_type: Optional[str] = None
    category: Optional[str] = None
    tags: Optional[List[str]] = None
    mime_type: Optional[str] = None
    size_bytes: Optional[int] = None
    duration_seconds: Optional[int] = None
    storage_key: Optional[str] = None
    metadata: Optional[dict[str, Any]] = None
    is_favorite: bool = False
    taken_at: Optional[str] = None


class PhotoUpdate(MediaReferenceInput):
    _media_fields = ("url",)

    name: Optional[str] = None
    tags: Optional[List[str]] = None
    metadata: Optional[dict[str, Any]] = None
    is_favorite: Optional[bool] = None


class PhotoResponse(BaseModel):
    id: str
    pet_id: str
    name: str
    url: str
    type: str
    source: str
    record_id: Optional[str]
    record_type: Optional[str]
    category: Optional[str]
    tags: Optional[List[str]]
    mime_type: Optional[str]
    size_bytes: Optional[int]
    duration_seconds: Optional[int]
    storage_key: Optional[str]
    metadata: Optional[dict[str, Any]] = Field(default=None, validation_alias="metadata_json")
    is_favorite: bool
    taken_at: Optional[str]
    created_at: datetime
    updated_at: datetime

    model_config = ConfigDict(from_attributes=True)
