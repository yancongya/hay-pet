from sqlalchemy import Column, String, DateTime, Index
from datetime import datetime
import uuid
from ..database import Base
from ..utils.time import utc_now


class Device(Base):
    __tablename__ = "devices"

    id = Column(String, primary_key=True, default=lambda: str(uuid.uuid4()))
    user_id = Column(String, nullable=False, index=True)
    name = Column(
        String(200), nullable=False
    )  # Device name (e.g., "iPhone 13", "Chrome on Windows")
    platform = Column(String(20), nullable=False)  # ios, android, web
    app_version = Column(String(20), nullable=True)
    os_version = Column(String(50), nullable=True)
    device_model = Column(String(100), nullable=True)  # e.g., "iPhone 13", "Pixel 6"
    last_ip = Column(String(45), nullable=True)  # IPv4 or IPv6
    last_seen_at = Column(DateTime, nullable=True)
    revoked_at = Column(DateTime, nullable=True)
    created_at = Column(DateTime, default=utc_now)

    # Composite indexes for common queries
    __table_args__ = (
        Index("ix_devices_user_active", "user_id", "last_seen_at"),
        Index("ix_devices_user_platform", "user_id", "platform"),
    )
