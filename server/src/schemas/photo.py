from pydantic import BaseModel
from datetime import datetime
from typing import Optional, List


class PhotoCreate(BaseModel):
    name: str
    url: str
    type: str = "image"
    source: str = "manual"
    record_id: Optional[str] = None
    record_type: Optional[str] = None
    category: Optional[str] = None
    tags: Optional[List[str]] = None
    is_favorite: bool = False
    taken_at: Optional[str] = None


class PhotoUpdate(BaseModel):
    name: Optional[str] = None
    tags: Optional[List[str]] = None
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
    tags: Optional[str]
    is_favorite: bool
    taken_at: Optional[str]
    created_at: datetime

    class Config:
        from_attributes = True
