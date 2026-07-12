import uuid
from datetime import datetime

from sqlalchemy import Boolean, Column, DateTime, ForeignKey, Index, Integer, String

from ..database import Base
from ..utils.time import utc_now


class UserTag(Base):
    __tablename__ = "user_tags"

    id = Column(String, primary_key=True, default=lambda: str(uuid.uuid4()))
    user_id = Column(String, ForeignKey("users.id"), nullable=False, index=True)
    scope = Column(String(30), nullable=False)
    name = Column(String(100), nullable=False)
    normalized_name = Column(String(100), nullable=False)
    icon = Column(String(100), nullable=True)
    color = Column(String(20), nullable=True)
    sort = Column(Integer, nullable=False, default=0)
    enabled = Column(Boolean, nullable=False, default=True)
    version = Column(Integer, nullable=False, default=1)
    created_at = Column(DateTime, nullable=False, default=utc_now)
    updated_at = Column(DateTime, nullable=False, default=utc_now)
    deleted_at = Column(DateTime, nullable=True)

    __table_args__ = (
        Index("ix_user_tags_owner_scope_name", "user_id", "scope", "normalized_name"),
    )
