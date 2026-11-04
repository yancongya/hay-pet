from pydantic import BaseModel, ConfigDict, Field
from datetime import datetime


class UserCreate(BaseModel):
    username: str
    email: str
    password: str


class UserLogin(BaseModel):
    username: str  # accepts username or email
    password: str


class UserResponse(BaseModel):
    id: str
    username: str
    email: str
    is_active: bool
    is_admin: bool
    is_enabled: bool
    created_at: datetime

    model_config = ConfigDict(from_attributes=True)


class Token(BaseModel):
    access_token: str
    token_type: str = "bearer"


class AuthTokenResponse(BaseModel):
    access_token: str
    token_type: str = "bearer"
    user: UserResponse


class PasswordChange(BaseModel):
    old_password: str
    new_password: str = Field(min_length=6)


class MemberPasswordReset(BaseModel):
    new_password: str = Field(min_length=6)


class MemberCreate(BaseModel):
    username: str
    email: str
    password: str
    is_admin: bool = False


class MemberUpdate(BaseModel):
    is_admin: bool | None = None
    is_enabled: bool | None = None
