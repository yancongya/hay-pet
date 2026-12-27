from pydantic import BaseModel, ConfigDict, Field
from datetime import datetime
from typing import Optional, List


class DeviceCreate(BaseModel):
    name: str
    platform: str  # ios, android, web
    app_version: Optional[str] = None
    os_version: Optional[str] = None
    device_model: Optional[str] = None


class DeviceHeartbeat(BaseModel):
    # Optional for older clients; unknown metadata must not erase a known version.
    app_version: Optional[str] = Field(None, min_length=1, max_length=20)


class DeviceResponse(BaseModel):
    id: str
    name: str
    platform: str
    app_version: Optional[str] = None
    os_version: Optional[str] = None
    device_model: Optional[str] = None
    last_ip: Optional[str] = None
    last_seen_at: Optional[datetime] = None
    created_at: datetime
    is_online: bool = False

    model_config = ConfigDict(from_attributes=True)


class DeviceListResponse(BaseModel):
    items: List[DeviceResponse]
    total: int
    online_count: int
