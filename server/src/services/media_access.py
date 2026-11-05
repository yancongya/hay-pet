"""Account-scoped media capabilities and race-safe reads of owned source files."""

from datetime import datetime, timezone
import hashlib
import hmac
import os
from pathlib import Path
import re
import stat

from fastapi import HTTPException
from jose import JWTError, jwt
from sqlalchemy.orm import Session

from ..config import settings
from ..models.pet import Pet
from ..models.pet_config import PetConfigVersion
from ..models.sync import SyncChange
from ..models.user import User
from .pet_lifecycle import verified_parent_deletion


MEDIA_TTL_SECONDS = 600
MEDIA_AUDIENCE = "haypet:private-media"
MEDIA_PURPOSE = "media-read"
_KEY_CONTEXT = b"haypet/private-media/read-grant/v1"
_COMPONENT = re.compile(r"[A-Za-z0-9][A-Za-z0-9._-]{0,254}")
_IMPORTED_NAME = re.compile(r"[0-9a-f]{32}(?:\.[A-Za-z0-9]{1,16}|\.thumb\.jpg)?")
_AVATAR_NAME = re.compile(r"[0-9a-f]{32}\.(?i:png|jpe?g|webp|gif|svg)")


def media_now() -> datetime:
    """A separate clock so capability expiry can be tested without sleeping."""
    return datetime.now(timezone.utc)


def canonical_media_key(path: str) -> str:
    if not isinstance(path, str) or not path.startswith("/uploads/") or len(path) > 1024:
        raise ValueError("Expected a canonical /uploads/ path")
    key = path[len("/uploads/"):]
    parts = key.split("/")
    if any(not _COMPONENT.fullmatch(part) or ".." in part or part.endswith(".")
           for part in parts):
        raise ValueError("Expected a canonical /uploads/ path")
    return key


def not_found() -> HTTPException:
    return HTTPException(status_code=404, detail="Not Found")


def invalid_grant() -> HTTPException:
    return HTTPException(status_code=401, detail="Invalid media access",
                         headers={"WWW-Authenticate": "Bearer"})


def require_active_user(user: User) -> None:
    if not user.is_active or not user.is_enabled:
        raise HTTPException(status_code=403, detail="Account unavailable")


def _signing_key() -> str:
    # Domain separation: neither API JWTs nor media grants work in the other role.
    return hmac.new(settings.JWT_SECRET.encode(), _KEY_CONTEXT, hashlib.sha256).hexdigest()


def issue_read_grant(user: User, key: str, now: datetime) -> dict:
    issued_at = int(now.timestamp())
    expires_at = issued_at + MEDIA_TTL_SECONDS
    token = jwt.encode({
        "sub": user.id, "session_version": user.session_version,
        "key": key, "iat": issued_at, "exp": expires_at,
        "aud": MEDIA_AUDIENCE, "purpose": MEDIA_PURPOSE,
    }, _signing_key(), algorithm="HS256")
    path = f"/uploads/{key}"
    return {
        "path": path, "url": f"{path}?access={token}",
        "expires_at": datetime.fromtimestamp(expires_at, timezone.utc).isoformat(),
    }


def authenticate_read_grant(token: str, key: str, db: Session, now: datetime) -> User:
    if not token or len(token) > 4096:
        raise invalid_grant()
    try:
        claims = jwt.decode(
            token, _signing_key(), algorithms=["HS256"], audience=MEDIA_AUDIENCE,
            options={"verify_exp": False, "verify_iat": False, "verify_nbf": False},
        )
    except JWTError:
        raise invalid_grant() from None
    issued, expires = claims.get("iat"), claims.get("exp")
    user_id, version = claims.get("sub"), claims.get("session_version")
    if (claims.get("aud") != MEDIA_AUDIENCE or claims.get("purpose") != MEDIA_PURPOSE
            or claims.get("key") != key or not isinstance(user_id, str) or not user_id
            or type(version) is not int or version < 0
            or type(issued) is not int or type(expires) is not int
            or not issued <= now.timestamp() < expires
            or not 0 < expires - issued <= MEDIA_TTL_SECONDS):
        raise invalid_grant()
    user = db.get(User, user_id)
    if user is None or user.session_version != version:
        raise invalid_grant()
    require_active_user(user)
    return user


def require_media_owner(db: Session, user: User, key: str) -> None:
    require_active_user(user)
    parts = key.split("/")
    if parts[0] == "accounts":
        if len(parts) != 3 or parts[1] != user.id or not _IMPORTED_NAME.fullmatch(parts[2]):
            raise not_found()
        return
    if parts[:2] == ["defaults", "accounts"]:
        if len(parts) != 4 or parts[2] != user.id or not _AVATAR_NAME.fullmatch(parts[3]):
            raise not_found()
        return
    if parts[:2] == ["defaults", "global"]:
        if len(parts) != 3 or not _AVATAR_NAME.fullmatch(parts[2]):
            raise not_found()
        # Read the same published version as pet-config without its seed/write path.
        rows = db.query(PetConfigVersion).order_by(
            PetConfigVersion.version.desc(), PetConfigVersion.created_at.desc(),
        ).limit(2).all()
        if not rows or (len(rows) == 2 and (rows[0].version, rows[0].created_at) ==
                       (rows[1].version, rows[1].created_at)):
            raise not_found()
        config = rows[0].config_json
        presets = config.get("avatar_presets") if isinstance(config, dict) else None
        if not isinstance(presets, list) or not any(
            isinstance(preset, dict) and preset.get("asset") == f"/uploads/{key}"
            and preset.get("enabled") is not False for preset in presets
        ):
            raise not_found()
        return
    # Pet namespaces require current ownership or the shared deletion proof.
    if len(parts) != 3 or parts[0] != user.id:
        raise not_found()
    pet_id = parts[1]
    pet = db.get(Pet, pet_id)
    if pet is None:
        if not verified_parent_deletion(db, pet_id, user.id):
            raise not_found()
    elif pet.user_id != user.id or db.query(SyncChange.id).filter(
        SyncChange.entity_type == "pet", SyncChange.entity_id == pet_id,
        SyncChange.user_id != user.id,
    ).first() is not None:
        raise not_found()


def open_media_source(key: str) -> int:
    """Pin an inode via no-follow directory FDs, not a check-then-open pathname."""
    try:
        canonical_media_key(f"/uploads/{key}")
    except ValueError:
        raise not_found() from None
    if os.name == "nt":
        from .media_file_windows import open_windows_media

        try:
            return open_windows_media(Path(settings.DATA_DIR) / "uploads", key)
        except OSError:
            raise not_found() from None
    descriptors = []
    try:
        directory_flags = os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW | os.O_CLOEXEC
        directory = os.open(Path(settings.DATA_DIR) / "uploads", directory_flags)
        descriptors.append(directory)
        parts = key.split("/")
        for part in parts[:-1]:
            if part not in os.listdir(directory):
                raise not_found()
            directory = os.open(part, directory_flags, dir_fd=directory)
            descriptors.append(directory)
        if parts[-1] not in os.listdir(directory):
            raise not_found()
        descriptor = os.open(
            parts[-1], os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK | os.O_CLOEXEC,
            dir_fd=directory,
        )
        info = os.fstat(descriptor)
        if not stat.S_ISREG(info.st_mode) or info.st_nlink != 1:
            os.close(descriptor)
            raise not_found()
        return descriptor
    except OSError:
        raise not_found() from None
    finally:
        for descriptor in reversed(descriptors):
            os.close(descriptor)


def prepare_media_source(key: str) -> tuple[int, str | None]:
    from .media_image_safety import inspect_image_source

    descriptor = open_media_source(key)
    try:
        return inspect_image_source(descriptor, key)
    except Exception:
        os.close(descriptor)
        raise
