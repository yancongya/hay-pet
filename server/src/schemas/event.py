from pydantic import BaseModel, Field, ConfigDict
from datetime import datetime
from typing import Any, Optional, List


class EventCreate(BaseModel):
    record_type: str
    description: str
    date: str
    notes: Optional[str] = None
    images: Optional[List[str]] = None
    metadata: Optional[dict[str, Any]] = None
    tag_ids: List[str] = Field(default_factory=list)
    event_category: str = "normal"
    recurrence_type: str = "none"
    recurrence_interval: int = 1
    reminder_time: Optional[str] = None
    next_due_date: Optional[str] = None


class EventUpdate(BaseModel):
    record_type: Optional[str] = None
    description: Optional[str] = None
    date: Optional[str] = None
    notes: Optional[str] = None
    images: Optional[List[str]] = None
    metadata: Optional[dict[str, Any]] = None
    tag_ids: Optional[List[str]] = None
    event_category: Optional[str] = None
    recurrence_type: Optional[str] = None
    recurrence_interval: Optional[int] = None
    reminder_time: Optional[str] = None
    next_due_date: Optional[str] = None


class EventResponse(BaseModel):
    id: str
    pet_id: str
    record_type: str
    description: str
    date: str
    notes: Optional[str]
    images: Optional[List[str]]
    metadata: Optional[dict[str, Any]] = Field(default=None, validation_alias="metadata_json")
    tag_ids: List[str] = Field(default_factory=list)
    event_category: str
    recurrence_type: str
    recurrence_interval: int
    reminder_time: Optional[str]
    total_checkins: int
    missed_count: int
    streak: int
    last_checkin_date: Optional[str]
    parent_task_id: Optional[str]
    checkin_date: Optional[str]
    next_due_date: Optional[str]
    created_at: datetime

    model_config = ConfigDict(from_attributes=True)
