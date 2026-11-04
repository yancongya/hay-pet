from datetime import timedelta
from typing import Optional
from jose import JWTError, jwt
from passlib.context import CryptContext
from fastapi import Depends, HTTPException
from fastapi.security import HTTPBearer, HTTPAuthorizationCredentials
from sqlalchemy.orm import Session
from ..config import settings
from ..database import get_db
from ..models.user import User
from ..models.pat import PersonalAccessToken
from .time import utc_now

pwd_context = CryptContext(schemes=["bcrypt"], deprecated="auto")
security = HTTPBearer(auto_error=False)


def hash_password(password: str) -> str:
    return pwd_context.hash(password)


def verify_password(plain_password: str, hashed_password: str) -> bool:
    return pwd_context.verify(plain_password, hashed_password)


def create_access_token(user_id: str, session_version: int = 0) -> str:
    expire = utc_now() + timedelta(minutes=settings.JWT_EXPIRE_MINUTES)
    to_encode = {"sub": user_id, "exp": expire, "session_version": session_version}
    return jwt.encode(to_encode, settings.JWT_SECRET, algorithm=settings.JWT_ALGORITHM)


def decode_token(token: str) -> dict:
    """解码 JWT token"""
    try:
        payload = jwt.decode(
            token,
            settings.JWT_SECRET,
            algorithms=[settings.JWT_ALGORITHM],
        )
        return payload
    except JWTError:
        raise HTTPException(status_code=401, detail="登录状态已失效，请重新登录")


def authenticate_token(token: str, db: Session) -> User:
    payload = decode_token(token)
    user_id = payload.get("sub")
    version = payload.get("session_version", 0)
    if not isinstance(user_id, str) or not user_id or type(version) is not int or version < 0:
        raise HTTPException(status_code=401, detail="登录状态已失效，请重新登录")
    user = db.query(User).filter(User.id == user_id).first()
    if user is None:
        raise HTTPException(status_code=401, detail="账号不存在，请重新登录")
    if not user.is_enabled:
        raise HTTPException(status_code=403, detail="账号已被禁用")
    # Pre-upgrade tokens are version zero and stop working after the first revocation.
    if version != user.session_version:
        raise HTTPException(status_code=401, detail="登录状态已失效，请重新登录")
    return user


def revoke_user_sessions(db: Session, user_id: str) -> None:
    # Increment in SQL so concurrent resets cannot reuse the same version.
    db.query(User).filter(User.id == user_id).update(
        {User.session_version: User.session_version + 1}, synchronize_session=False,
    )
    db.query(PersonalAccessToken).filter(
        PersonalAccessToken.user_id == user_id,
        PersonalAccessToken.revoked_at.is_(None),
    ).update({PersonalAccessToken.revoked_at: utc_now()}, synchronize_session=False)


def get_current_user(
    credentials: Optional[HTTPAuthorizationCredentials] = Depends(security),
    db: Session = Depends(get_db),
) -> User:
    if credentials is None:
        raise HTTPException(
            status_code=401,
            detail="请先登录账号",
            headers={"WWW-Authenticate": "Bearer"},
        )

    return authenticate_token(credentials.credentials, db)
