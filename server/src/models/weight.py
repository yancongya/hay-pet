from sqlalchemy import Column, String, Float, DateTime, ForeignKey
from datetime import datetime
import uuid
from ..database import Base
from ..utils.time import utc_now


class WeightRecord(Base):
    __tablename__ = "weight_records"

    id = Column(String, primary_key=True, default=lambda: str(uuid.uuid4()))
    pet_id = Column(String, ForeignKey("pets.id"), nullable=False, index=True)
    weight = Column(Float, nullable=False)
    unit = Column(String(10), default="kg")
    date = Column(String, nullable=False)
    notes = Column(String, nullable=True)
    images = Column(String, nullable=True)  # JSON array of URLs
    created_at = Column(DateTime, default=utc_now)
    updated_at = Column(DateTime, default=utc_now, onupdate=utc_now)
