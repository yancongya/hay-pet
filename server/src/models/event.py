from sqlalchemy import Column, String, Integer, DateTime, ForeignKey
from datetime import datetime
import uuid
from ..database import Base
from ..utils.time import utc_now


class EventRecord(Base):
    __tablename__ = "event_records"

    id = Column(String, primary_key=True, default=lambda: str(uuid.uuid4()))
    pet_id = Column(String, ForeignKey("pets.id"), nullable=False, index=True)
    record_type = Column(String(50), nullable=False)
    description = Column(String, nullable=False)
    date = Column(String, nullable=False)
    notes = Column(String, nullable=True)
    images = Column(String, nullable=True)  # JSON array of URLs
    metadata_json = Column("metadata", String, nullable=True)  # JSON object for feature-specific data
    tag_ids = Column(String, nullable=True)  # JSON array of stable user tag IDs
    event_category = Column(String(20), default="normal")
    recurrence_type = Column(String(20), default="none")
    recurrence_interval = Column(Integer, default=1)
    reminder_time = Column(String, nullable=True)
    total_checkins = Column(Integer, default=0)
    missed_count = Column(Integer, default=0)
    streak = Column(Integer, default=0)
    last_checkin_date = Column(String, nullable=True)
    parent_task_id = Column(String, nullable=True)
    checkin_date = Column(String, nullable=True)
    next_due_date = Column(String, nullable=True)
    created_at = Column(DateTime, default=utc_now)
    updated_at = Column(DateTime, default=utc_now, onupdate=utc_now)
