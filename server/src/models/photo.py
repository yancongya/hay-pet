from sqlalchemy import Column, String, Boolean, DateTime, ForeignKey, Integer
from datetime import datetime
import uuid
from ..database import Base
from ..utils.time import utc_now


class Photo(Base):
    __tablename__ = "photos"

    id = Column(String, primary_key=True, default=lambda: str(uuid.uuid4()))
    pet_id = Column(String, ForeignKey("pets.id"), nullable=False, index=True)
    name = Column(String, nullable=False)
    url = Column(String, nullable=False)
    type = Column(String(10), default="image")
    source = Column(String(20), default="manual")
    record_id = Column(String, nullable=True)
    record_type = Column(String(20), nullable=True)
    category = Column(String(50), nullable=True)
    tags = Column(String, nullable=True)  # JSON array of strings
    mime_type = Column(String(100), nullable=True)
    size_bytes = Column(Integer, nullable=True)
    duration_seconds = Column(Integer, nullable=True)
    storage_key = Column(String, nullable=True)
    metadata_json = Column("metadata", String, nullable=True)  # JSON object for media-specific metadata
    is_favorite = Column(Boolean, default=False)
    taken_at = Column(String, nullable=True)
    created_at = Column(DateTime, default=utc_now)
    updated_at = Column(DateTime, default=utc_now, onupdate=utc_now)
