from pydantic import BaseModel, field_validator, ConfigDict
from datetime import datetime
from typing import Optional, List
import json


class PATCreate(BaseModel):
    name: str
    scopes: List[str]  # ["mcp:read", "mcp:write"]
    expires_in_days: Optional[int] = 90  # 30/90/180/365/None


class PATResponse(BaseModel):
    id: str
    name: str
    prefix: str
    scopes: List[str]
    expires_at: Optional[datetime] = None
    last_used_at: Optional[datetime] = None
    created_at: datetime

    @field_validator("scopes", mode="before")
    @classmethod
    def parse_scopes(cls, v):
        if isinstance(v, str):
            return json.loads(v)
        return v

    model_config = ConfigDict(from_attributes=True)


class PATCreatedResponse(PATResponse):
    token: str  # Only returned on creation
