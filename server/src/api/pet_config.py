from datetime import datetime, timezone
from typing import Any

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import desc, func
from sqlalchemy.orm import Session

from ..database import get_db
from ..defaults.pet_config import default_pet_config
from ..models.pet_config import PetConfigVersion
from ..models.user import User
from ..schemas.pet_config import PetConfigResponse, PetConfigUpdate
from ..utils.auth import get_current_user

router = APIRouter(prefix="/api/v1/pet-config", tags=["pet-config"])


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
    return default_pet_config()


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
    _validate_config(config)

    current_max = db.query(func.max(PetConfigVersion.version)).scalar() or 0
    requested_version = int(config.get("version") or 0)
    next_version = max(int(current_max), requested_version) + 1
    config["schema_version"] = str(config.get("schema_version") or "1.0.0")
    config["version"] = next_version
    config["updated_at"] = datetime.now(timezone.utc).isoformat()

    row = PetConfigVersion(
        version=next_version,
        config_json=config,
        created_by_user_id=user.id,
    )
    db.add(row)
    db.commit()
    return config
