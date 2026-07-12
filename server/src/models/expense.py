from sqlalchemy import Column, String, Float, DateTime, ForeignKey
from datetime import datetime
import uuid
from ..database import Base
from ..utils.time import utc_now


class ExpenseRecord(Base):
    __tablename__ = "expense_records"

    id = Column(String, primary_key=True, default=lambda: str(uuid.uuid4()))
    pet_id = Column(String, ForeignKey("pets.id"), nullable=False, index=True)
    amount = Column(Float, nullable=False)
    category = Column(String(50), nullable=False)
    date = Column(String, nullable=False)
    notes = Column(String, nullable=True)
    images = Column(String, nullable=True)  # JSON array of URLs
    created_at = Column(DateTime, default=utc_now)
    updated_at = Column(DateTime, default=utc_now, onupdate=utc_now)
