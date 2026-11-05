import unicodedata
from datetime import datetime

from sqlalchemy.orm import Session

from ..models.sync import SyncChange
from ..models.user_tag import UserTag
from ..utils.time import utc_now
from .catalog_sync import begin_catalog_write, next_catalog_timestamp
from .sync_changes import append_sync_change


class UserTagError(ValueError):
    def __init__(self, detail: str, status_code: int = 400):
        super().__init__(detail)
        self.detail = detail
        self.status_code = status_code


def normalize_tag_name(name: str) -> str:
    return " ".join(unicodedata.normalize("NFKC", name).strip().casefold().split())


def serialize_user_tag(tag: UserTag) -> dict:
    return {
        "id": tag.id,
        "user_id": tag.user_id,
        "scope": tag.scope,
        "name": tag.name,
        "normalized_name": tag.normalized_name,
        "icon": tag.icon,
        "color": tag.color,
        "sort": tag.sort,
        "enabled": tag.enabled,
        "version": tag.version,
        "created_at": tag.created_at.isoformat(),
        "updated_at": tag.updated_at.isoformat(),
        "deleted_at": tag.deleted_at.isoformat() if tag.deleted_at else None,
    }


def _ensure_unique(db: Session, tag: UserTag) -> None:
    duplicate = (
        db.query(UserTag.id)
        .filter(
            UserTag.user_id == tag.user_id,
            UserTag.scope == tag.scope,
            UserTag.normalized_name == tag.normalized_name,
            UserTag.deleted_at.is_(None),
            UserTag.id != tag.id,
        )
        .first()
    )
    if duplicate:
        raise UserTagError("An active tag with this name already exists", 409)


def _append_change(
    db: Session,
    tag: UserTag,
    action: str,
    device_id: str | None,
    request_fingerprint: str | None,
) -> None:
    append_sync_change(
        db,
        user_id=tag.user_id,
        entity_type="user_tag",
        entity_id=tag.id,
        action=action,
        data=serialize_user_tag(tag),
        device_id=device_id,
        updated_at=tag.updated_at,
        request_fingerprint=request_fingerprint,
    )


def create_user_tag(
    db: Session,
    user_id: str,
    payload: dict,
    *,
    entity_id: str | None = None,
    updated_at: datetime | None = None,
    device_id: str | None = None,
    request_fingerprint: str | None = None,
) -> UserTag:
    begin_catalog_write(db)
    tag_id = entity_id or payload.get("id")
    if tag_id:
        existing = db.query(UserTag).filter(UserTag.id == tag_id).first()
        if existing:
            detail = (
                "Deleted tag ids cannot be reused"
                if existing.deleted_at
                else "Tag id already exists"
            )
            raise UserTagError(detail, 409)
        if db.query(SyncChange.id).filter(
            SyncChange.entity_type == "user_tag", SyncChange.entity_id == tag_id,
        ).first() is not None:
            raise UserTagError("Tag id already exists", 409)
    now = updated_at or utc_now()
    tag = UserTag(
        id=tag_id,
        user_id=user_id,
        scope=payload["scope"],
        name=payload["name"],
        normalized_name=normalize_tag_name(payload["name"]),
        icon=payload.get("icon"),
        color=payload.get("color"),
        sort=payload.get("sort", 0),
        enabled=payload.get("enabled", True),
        version=payload.get("version", 1),
        created_at=now,
        updated_at=now,
    )
    _ensure_unique(db, tag)
    db.add(tag)
    db.flush()
    _append_change(db, tag, "create", device_id, request_fingerprint)
    return tag


def update_user_tag(
    db: Session,
    user_id: str,
    tag_id: str,
    payload: dict,
    *,
    updated_at: datetime | None = None,
    device_id: str | None = None,
    request_fingerprint: str | None = None,
) -> UserTag:
    begin_catalog_write(db)
    tag = db.query(UserTag).filter(UserTag.id == tag_id, UserTag.user_id == user_id).first()
    if not tag or tag.deleted_at is not None:
        raise UserTagError("Tag not found", 404)
    incoming_version = payload.pop("version", None)
    if incoming_version is not None and incoming_version <= tag.version:
        raise UserTagError("Tag version is not newer", 409)
    for field in ("scope", "name", "icon", "color", "sort", "enabled"):
        if field in payload:
            setattr(tag, field, payload[field])
    if "name" in payload:
        tag.normalized_name = normalize_tag_name(payload["name"])
    tag.version = incoming_version or tag.version + 1
    tag.updated_at = updated_at or next_catalog_timestamp(db, tag, "user_tag", now=utc_now())
    _ensure_unique(db, tag)
    db.flush()
    _append_change(db, tag, "update", device_id, request_fingerprint)
    return tag


def delete_user_tag(
    db: Session,
    user_id: str,
    tag_id: str,
    *,
    updated_at: datetime | None = None,
    device_id: str | None = None,
    request_fingerprint: str | None = None,
) -> UserTag:
    begin_catalog_write(db)
    tag = db.query(UserTag).filter(UserTag.id == tag_id, UserTag.user_id == user_id).first()
    if not tag:
        raise UserTagError("Tag not found", 404)
    if tag.deleted_at is not None and updated_at is None:
        return tag
    tag.updated_at = updated_at or next_catalog_timestamp(db, tag, "user_tag", now=utc_now())
    tag.deleted_at = tag.updated_at
    tag.enabled = False
    tag.version += 1
    db.flush()
    _append_change(db, tag, "delete", device_id, request_fingerprint)
    return tag
