from datetime import datetime
import uuid

from sqlalchemy import Column, DateTime, ForeignKey, Integer, JSON, String

from ..database import Base
from ..utils.time import utc_now


class PetConfigVersion(Base):
    __tablename__ = "pet_config_versions"

    id = Column(String, primary_key=True, default=lambda: str(uuid.uuid4()))
    version = Column(Integer, nullable=False, index=True)
    config_json = Column(JSON, nullable=False)
    created_by_user_id = Column(String, nullable=True)
    created_at = Column(DateTime, default=utc_now, nullable=False)


class UserPetConfigOverride(Base):
    __tablename__ = "user_pet_config_overrides"

    user_id = Column(String, ForeignKey("users.id"), primary_key=True)
    version = Column(Integer, nullable=False, default=1)
    config_json = Column(JSON, nullable=False, default=dict)
    updated_at = Column(DateTime, default=utc_now, onupdate=utc_now, nullable=False)
