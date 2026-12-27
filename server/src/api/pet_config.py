from datetime import datetime, timezone
from typing import Any

from pathlib import Path
import uuid
from threading import RLock

from fastapi import APIRouter, Depends, File, Form, HTTPException, UploadFile
from sqlalchemy import desc, func
from sqlalchemy.orm import Session

from ..database import get_db, reserve_sqlite_writer
from ..defaults.pet_config import default_pet_config
from ..config import settings
from ..models.pet_config import PetConfigVersion, UserPetConfigOverride
from ..models.user import User
from ..schemas.pet_config import AccountAvatarPatch, PetCatalogUpgradeRequest, PetConfigResponse, PetConfigUpdate
from ..services.pet_catalog_upgrade import preview_catalog_upgrade
from ..services.media_image_safety import MAX_AVATAR_BYTES, avatar_content_type
from ..utils.auth import get_current_user

router = APIRouter(prefix="/api/v1/pet-config", tags=["pet-config"])
# Single-process serialization plus SQLite transaction reservation and stale-version precondition.
_config_write_lock = RLock()


def _ensure_admin(user: User) -> None:
    if not user.is_admin:
        raise HTTPException(status_code=403, detail="需要管理员权限")


def _latest_config(db: Session) -> dict[str, Any]:
    row = (
        db.query(PetConfigVersion)
        .order_by(desc(PetConfigVersion.version), desc(PetConfigVersion.created_at))
        .first()
    )
    if row:
        return dict(row.config_json)
    # Only reserve a writer when seeding an empty catalog. Re-check because
    # another connection may have initialized it while we acquired the lock.
    reserve_sqlite_writer(db)
    row = db.query(PetConfigVersion).order_by(
        desc(PetConfigVersion.version), desc(PetConfigVersion.created_at)).first()
    if row:
        result = dict(row.config_json)
        db.rollback()
        return result
    config = default_pet_config()
    db.add(
        PetConfigVersion(
            version=int(config.get("version") or 1),
            config_json=config,
            created_by_user_id=None,
        )
    )
    db.commit()
    return config


def _save_global_config(
    db: Session, config: dict[str, Any], user: User, *, expected_version: int | None = None,
) -> dict[str, Any]:
    _validate_config(config)
    with _config_write_lock:
        reserve_sqlite_writer(db)
        current_max = db.query(func.max(PetConfigVersion.version)).scalar() or 0
        if expected_version is not None and int(current_max) != expected_version:
            raise HTTPException(status_code=409, detail="配置版本已变化，请刷新后重试")
        # A client cannot jump the server's monotonic version counter.
        next_version = int(current_max) + 1
        config["schema_version"] = str(config.get("schema_version") or "1.0.0")
        config.pop("account_override_version", None)
        config.pop("account_avatar_presets", None)
        config["version"] = next_version
        config["updated_at"] = datetime.now(timezone.utc).isoformat()
        db.add(
            PetConfigVersion(
                version=next_version,
                config_json=config,
                created_by_user_id=user.id,
            )
        )
        db.commit()
    return config


def _ordered_active_avatars(items: list[dict[str, Any]]) -> list[dict[str, Any]]:
    indexed = [(i, item) for i, item in enumerate(items) if item.get("enabled") is not False]
    indexed.sort(key=lambda pair: (
        pair[1]["sort"] if type(pair[1].get("sort")) is int else (pair[0] + 1) * 10,
        pair[0],
    ))
    return [item for _, item in indexed]


def _effective_config(db: Session, user: User) -> dict[str, Any]:
    config = _latest_config(db)
    override = db.query(UserPetConfigOverride).filter(
        UserPetConfigOverride.user_id == user.id
    ).first()
    account_avatars = (dict(override.config_json or {}).get("avatar_presets") or []) if override else []
    config["avatar_presets"] = [
        *_ordered_active_avatars(config.get("avatar_presets") or []),
        *_ordered_active_avatars(account_avatars),
    ]
    # Only this authenticated account receives its complete management list.
    # Retired choices are absent from the selector but their assets stay intact.
    config["account_avatar_presets"] = account_avatars
    config["account_override_version"] = override.version if override else 0
    return config


def _avatar_extension(upload: UploadFile) -> str:
    mime = (upload.content_type or "").lower()
    suffix = Path(upload.filename or "").suffix.lower()
    allowed = {".png", ".jpg", ".jpeg", ".webp", ".gif", ".svg"}
    if (not mime.startswith("image/") and mime != "application/octet-stream") or suffix not in allowed:
        raise HTTPException(status_code=400, detail="仅支持 PNG/JPG/WebP/GIF/SVG 头像")
    return suffix


async def _save_avatar_file(upload: UploadFile, scope: str) -> str:
    suffix = _avatar_extension(upload)
    content = await upload.read(MAX_AVATAR_BYTES + 1)
    if not content or len(content) > MAX_AVATAR_BYTES:
        raise HTTPException(status_code=400, detail="头像文件需在 1B 到 5MB 之间")
    if avatar_content_type(content, suffix) is None:
        raise HTTPException(status_code=400, detail="头像内容无效、格式不符或包含不安全元素")
    storage_key = f"defaults/{scope}/{uuid.uuid4().hex}{suffix}"
    target = Path(settings.DATA_DIR) / "uploads" / storage_key
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_bytes(content)
    return f"/uploads/{storage_key}"


def _validate_config(config: dict[str, Any]) -> None:
    required_lists = ("types", "breeds", "colors", "avatar_presets")
    for key in required_lists:
        if not isinstance(config.get(key), list):
            raise HTTPException(status_code=400, detail=f"{key} 必须是数组")

    type_ids = [item.get("id") for item in config["types"]]
    if not type_ids or any(not item for item in type_ids):
        raise HTTPException(status_code=400, detail="types 需要有效 id")
    if len(type_ids) != len(set(type_ids)):
        raise HTTPException(status_code=400, detail="types id 不能重复")

    breed_ids = [item.get("id") for item in config["breeds"]]
    if any(not item for item in breed_ids):
        raise HTTPException(status_code=400, detail="breeds 需要有效 id")
    if len(breed_ids) != len(set(breed_ids)):
        raise HTTPException(status_code=400, detail="breeds id 不能重复")

    enabled_types = set(type_ids)
    invalid_breeds = [
        item.get("id") for item in config["breeds"] if item.get("type") not in enabled_types
    ]
    if invalid_breeds:
        raise HTTPException(
            status_code=400,
            detail=f"breeds 引用了不存在的 type: {', '.join(invalid_breeds)}",
        )

    record_categories = config.get("record_categories")
    if record_categories is None:
        config["record_categories"] = {}
        record_categories = config["record_categories"]
    if not isinstance(record_categories, dict):
        raise HTTPException(status_code=400, detail="record_categories 必须是对象")
    for group in ("expense", "event", "photo_tags"):
        items = record_categories.get(group)
        if items is None:
            record_categories[group] = []
            items = record_categories[group]
        if not isinstance(items, list):
            raise HTTPException(status_code=400, detail=f"record_categories.{group} 必须是数组")
        _validate_taxonomy_items(group, items)


def _validate_taxonomy_items(group: str, items: list[dict[str, Any]]) -> None:
    ids: list[str] = []
    aliases: list[str] = []
    for item in items:
        if not isinstance(item, dict):
            raise HTTPException(status_code=400, detail=f"{group} 分类项必须是对象")
        item_id = str(item.get("id") or "").strip()
        if not item_id:
            raise HTTPException(status_code=400, detail=f"{group} 分类项需要有效 id")
        ids.append(item_id)
        if not str(item.get("label") or "").strip():
            raise HTTPException(status_code=400, detail=f"{group}.{item_id} 需要 label")
        if not str(item.get("icon") or "").strip():
            raise HTTPException(status_code=400, detail=f"{group}.{item_id} 需要 icon")
        color = str(item.get("color") or "").strip()
        if not color.startswith("#") or len(color) not in (4, 7):
            raise HTTPException(status_code=400, detail=f"{group}.{item_id} 需要合法 color")
        if not isinstance(item.get("sort"), int):
            raise HTTPException(status_code=400, detail=f"{group}.{item_id} 需要整数 sort")
        if item.get("enabled") is not None and not isinstance(item.get("enabled"), bool):
            raise HTTPException(status_code=400, detail=f"{group}.{item_id} enabled 必须是布尔值")
        if group == "photo_tags" and item.get("fixed") is True and item.get("enabled") is False:
            raise HTTPException(status_code=400, detail=f"固定相册标签 {item_id} 不能禁用")
        raw_aliases = item.get("aliases") or []
        if not isinstance(raw_aliases, list):
            raise HTTPException(status_code=400, detail=f"{group}.{item_id} aliases 必须是数组")
        aliases.extend(str(alias).strip() for alias in raw_aliases if str(alias).strip())
    if len(ids) != len(set(ids)):
        raise HTTPException(status_code=400, detail=f"{group} id 不能重复")
    overlap = set(ids).intersection(aliases)
    if overlap:
        raise HTTPException(status_code=400, detail=f"{group} aliases 不能和 id 重复: {', '.join(sorted(overlap))}")


@router.get("", response_model=PetConfigResponse)
def get_pet_config(
    db: Session = Depends(get_db),
):
    return _latest_config(db)


@router.put("", response_model=PetConfigResponse)
def update_pet_config(
    data: PetConfigUpdate,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    _ensure_admin(user)
    config = dict(data.config)
    with _config_write_lock:
        reserve_sqlite_writer(db)
        current = _latest_config(db)
        # Changing the catalog migration marker is reserved for a verified
        # upgrade or history rollback, never arbitrary imported JSON.
        config["catalog_revision"] = int(current.get("catalog_revision") or 1)
        return _save_global_config(db, config, user, expected_version=data.expected_version)


@router.get("/catalog-upgrade")
def get_catalog_upgrade_preview(
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    _ensure_admin(user)
    _, summary = preview_catalog_upgrade(_latest_config(db))
    return summary


@router.post("/catalog-upgrade")
def apply_catalog_upgrade(
    data: PetCatalogUpgradeRequest,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    _ensure_admin(user)
    with _config_write_lock:
        reserve_sqlite_writer(db)
        current = _latest_config(db)
        if int(current.get("version") or 1) != data.expected_version:
            raise HTTPException(status_code=409, detail="配置版本已变化，请重新预览")
        proposed, summary = preview_catalog_upgrade(current)
        if not summary["available"] or summary["to_catalog_revision"] != data.target_catalog_revision:
            raise HTTPException(status_code=409, detail="无匹配的目录升级，请重新预览")
        updated = _save_global_config(db, proposed, user, expected_version=data.expected_version)
        return {"config": PetConfigResponse(**updated).model_dump(), "summary": summary}


@router.get("/history")
def list_pet_config_history(
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    _ensure_admin(user)
    rows = db.query(PetConfigVersion).order_by(desc(PetConfigVersion.version)).all()
    return [
        {
            "id": row.id,
            "version": row.version,
            "created_by_user_id": row.created_by_user_id,
            "created_at": row.created_at.isoformat(),
            "summary": {
                "types": len((row.config_json or {}).get("types", [])),
                "breeds": len((row.config_json or {}).get("breeds", [])),
                "avatar_presets": len((row.config_json or {}).get("avatar_presets", [])),
            },
        }
        for row in rows
    ]


@router.get("/history/{version}")
def get_pet_config_version(
    version: int,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    _ensure_admin(user)
    row = db.query(PetConfigVersion).filter(PetConfigVersion.version == version).first()
    if not row:
        raise HTTPException(status_code=404, detail="配置版本不存在")
    return row.config_json


@router.post("/history/{version}/rollback", response_model=PetConfigResponse)
def rollback_pet_config(
    version: int,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    _ensure_admin(user)
    row = db.query(PetConfigVersion).filter(PetConfigVersion.version == version).first()
    if not row:
        raise HTTPException(status_code=404, detail="配置版本不存在")
    config = dict(row.config_json)
    config["rollback_from_version"] = version
    return _save_global_config(db, config, user)


def _avatar_name(name: str, fallback: str = "") -> str:
    value = name.strip() or fallback
    if not value or len(value) > 80:
        raise HTTPException(status_code=400, detail="头像名称须为 1–80 个字符")
    return value


@router.post("/avatars", response_model=PetConfigResponse)
async def upload_global_avatar(
    file: UploadFile = File(...),
    name: str = Form(...),
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    _ensure_admin(user)
    normalized_name = _avatar_name(name, "默认头像")
    asset = await _save_avatar_file(file, "global")
    with _config_write_lock:
        reserve_sqlite_writer(db)
        config = _latest_config(db)
        presets = list(config.get("avatar_presets") or [])
        presets.append({"id": uuid.uuid4().hex, "name": normalized_name, "asset": asset,
                        "enabled": True, "sort": (len(presets) + 1) * 10})
        config["avatar_presets"] = presets
        return _save_global_config(db, config, user)


@router.get("/effective", response_model=PetConfigResponse)
def get_effective_pet_config(
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    return _effective_config(db, user)


@router.post("/me/avatars", response_model=PetConfigResponse)
async def upload_account_avatar(
    file: UploadFile = File(...),
    name: str = Form(...),
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    normalized_name = _avatar_name(name, "我的头像")
    asset = await _save_avatar_file(file, f"accounts/{user.id}")
    with _config_write_lock:
        reserve_sqlite_writer(db)
        row = db.query(UserPetConfigOverride).filter(
            UserPetConfigOverride.user_id == user.id
        ).first()
        if not row:
            row = UserPetConfigOverride(user_id=user.id, version=0, config_json={})
            db.add(row)
        config = dict(row.config_json or {})
        presets = list(config.get("avatar_presets") or [])
        presets.append({"id": uuid.uuid4().hex, "name": normalized_name, "asset": asset,
                        "enabled": True, "sort": (len(presets) + 1) * 10})
        config["avatar_presets"] = presets
        row.config_json = config
        row.version += 1
        db.commit()
    return _effective_config(db, user)


@router.patch("/me/avatars/{preset_id}", response_model=PetConfigResponse)
def update_account_avatar(
    preset_id: str,
    data: AccountAvatarPatch,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Rename, order, or retire a private preset; never mutate its asset URL."""
    patch = data.model_dump(exclude_unset=True, exclude={"expected_version"})
    if not patch or any(value is None for value in patch.values()):
        raise HTTPException(status_code=400, detail="没有有效头像变更")
    if "name" in patch:
        patch["name"] = _avatar_name(patch["name"])
    with _config_write_lock:
        reserve_sqlite_writer(db)
        row = db.query(UserPetConfigOverride).filter(
            UserPetConfigOverride.user_id == user.id
        ).first()
        config = dict(row.config_json or {}) if row else {}
        presets = list(config.get("avatar_presets") or [])
        index = next((i for i, item in enumerate(presets) if item.get("id") == preset_id), None)
        if row is None or index is None:
            raise HTTPException(status_code=404, detail="头像预设不存在")
        if row.version != data.expected_version:
            raise HTTPException(status_code=409, detail="账号头像版本已变化，请刷新后重试")
        changed = {**presets[index], **patch}
        if changed != presets[index]:
            presets[index] = changed
            config["avatar_presets"] = presets
            row.config_json = config
            row.version += 1
            db.commit()
        else:
            db.rollback()
    return _effective_config(db, user)
