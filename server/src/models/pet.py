from sqlalchemy import JSON, Boolean, Float, Column, String, DateTime, ForeignKey
from sqlalchemy.orm import relationship
from datetime import datetime
import uuid
from ..database import Base
from ..utils.time import utc_now


class Pet(Base):
    __tablename__ = "pets"

    id = Column(String, primary_key=True, default=lambda: str(uuid.uuid4()))
    user_id = Column(String, ForeignKey("users.id"), nullable=False, index=True)
    name = Column(String(50), nullable=False)
    type = Column(String(20), default="parrot")
    species = Column(String(50), default="")
    color = Column(String(50), nullable=True)  # 颜色/毛色
    gender = Column(String(10), default="unknown")
    birth_date = Column(String, nullable=True)
    contract_date = Column(String, nullable=True)  # 开始饲养日期
    acquisition_price = Column(Float, nullable=True)
    profile_field_order = Column(JSON, nullable=False, default=list)
    hidden_profile_fields = Column(JSON, nullable=False, default=list)
    custom_profile_fields = Column(JSON, nullable=False, default=list)
    band_number = Column(String(50), nullable=True)  # 脚环号/编号
    birthplace = Column(String(100), nullable=True)  # 出生地
    breeder = Column(String(100), nullable=True)  # 繁殖者/卖家
    avatar_url = Column(String, nullable=True)
    cover_url = Column(String, nullable=True)
    notes = Column(String, nullable=True)
    personality_tags = Column(JSON, nullable=False, default=list)
    habit_tags = Column(JSON, nullable=False, default=list)
    neutered = Column(Boolean, nullable=True)
    allergies = Column(String, nullable=True)
    medical_history = Column(String, nullable=True)
    created_at = Column(DateTime, default=utc_now)
    updated_at = Column(DateTime, default=utc_now, onupdate=utc_now)

    owner = relationship("User", back_populates="pets")
