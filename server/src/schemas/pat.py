from pydantic import BaseModel
from datetime import datetime
from typing import Optional, List


class PATCreate(BaseModel):
    name: str
    scopes: List[str]  # ["mcp:read", "mcp:write"]
    expires_in_days: Optional[int] = 90  # 30/90/180/365/None


class PATResponse(BaseModel):
    id: str
    name: str
    prefix: str
    scopes: List[str]
    expires_at: Optional[datetime]
    last_used_at: Optional[datetime]
    created_at: datetime

    class Config:
        from_attributes = True


class PATCreatedResponse(PATResponse):
    token: str  # Only returned on creation
