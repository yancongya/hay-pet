from sqlalchemy import Column, String, Boolean, DateTime
from datetime import datetime
import uuid
from ..database import Base
from ..utils.time import utc_now


class PersonalAccessToken(Base):
    __tablename__ = "personal_access_tokens"

    id = Column(String, primary_key=True, default=lambda: str(uuid.uuid4()))
    user_id = Column(String, nullable=False, index=True)
    name = Column(String(100), nullable=False)
    token_hash = Column(String, nullable=False, unique=True, index=True)
    prefix = Column(String(20), nullable=False)  # e.g., "hpmcp_"
    scopes = Column(String, nullable=False)  # JSON array: ["mcp:read", "mcp:write"]
    expires_at = Column(DateTime, nullable=True)
    last_used_at = Column(DateTime, nullable=True)
    last_used_ip = Column(String, nullable=True)
    revoked_at = Column(DateTime, nullable=True)
    created_at = Column(DateTime, default=utc_now)
