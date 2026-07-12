from datetime import datetime
import uuid

from sqlalchemy import Column, DateTime, Integer, JSON, String

from ..database import Base
from ..utils.time import utc_now


class PetConfigVersion(Base):
    __tablename__ = "pet_config_versions"

    id = Column(String, primary_key=True, default=lambda: str(uuid.uuid4()))
    version = Column(Integer, nullable=False, index=True)
    config_json = Column(JSON, nullable=False)
    created_by_user_id = Column(String, nullable=True)
    created_at = Column(DateTime, default=utc_now, nullable=False)
