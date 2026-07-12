from pydantic import BaseModel, ConfigDict
from datetime import datetime
from typing import Optional, List


class DeviceCreate(BaseModel):
    name: str
    platform: str  # ios, android, web
    app_version: Optional[str] = None
    os_version: Optional[str] = None
    device_model: Optional[str] = None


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
