"""
POST /sync/push - 同步推送
对齐 BeeCount: LWW 冲突解决
"""

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session
from sqlalchemy import func
from datetime import datetime, timedelta, timezone
from typing import List, Optional
from pydantic import BaseModel, ValidationError
from src.database import get_db
from src.utils.auth import get_current_user
from src.utils.time import utc_now
from src.models.sync import SyncChange, SyncCursor
from src.models.device import Device
from src.models.pet import Pet
from src.schemas.pet import PetCreate, PetUpdate
from src.schemas.user_tag import UserTagCreate, UserTagUpdate
from src.services.user_tag_service import (
    UserTagError,
    create_user_tag,
    delete_user_tag,
    update_user_tag,
)
from ...websocket_manager import ws_manager

router = APIRouter()

ALLOWED_ENTITY_TYPES = {
    "event",
    "expense",
    "pet",
    "photo",
    "settings",
    "user_tag",
    "weight",
}
ALLOWED_ACTIONS = {"create", "update", "delete"}


class SyncChangeInput(BaseModel):
    entity_type: str
    entity_id: str
    action: str
    data: Optional[dict] = None
    device_id: Optional[str] = None
    updated_at: str


class SyncPushRequest(BaseModel):
    changes: List[SyncChangeInput]


@router.post("/push")
async def sync_push(
    request: SyncPushRequest,
    db: Session = Depends(get_db),
    current_user=Depends(get_current_user),
):
    """同步推送 - 批量处理变更"""
    user_id = current_user.id
    now = utc_now()
    results = []
    
    for change in request.changes:
        if change.entity_type not in ALLOWED_ENTITY_TYPES:
            results.append({
                "entity_type": change.entity_type,
                "entity_id": change.entity_id,
                "status": "rejected",
                "reason": "unsupported_entity_type",
            })
            continue
        if change.action not in ALLOWED_ACTIONS:
            results.append({
                "entity_type": change.entity_type,
                "entity_id": change.entity_id,
                "status": "rejected",
                "reason": "unsupported_action",
            })
            continue
        if change.device_id:
            device = db.query(Device).filter(
                Device.id == change.device_id,
                Device.user_id == user_id,
            ).first()
            if device is not None and device.revoked_at is not None:
                results.append({
                    "entity_type": change.entity_type,
                    "entity_id": change.entity_id,
                    "status": "rejected",
                    "reason": "device_revoked",
                })
                continue
        # 解析时间戳
        try:
            updated_at = datetime.fromisoformat(change.updated_at.replace('Z', '+00:00'))
            if updated_at.tzinfo is not None:
                updated_at = updated_at.astimezone(timezone.utc).replace(tzinfo=None)
        except ValueError:
            updated_at = now
        
        # 时钟偏移防御
        max_allowed = now + timedelta(seconds=5)
        incoming_updated_at = min(updated_at, max_allowed)
        
        # LWW 冲突检查
        existing = db.query(SyncChange).filter(
            SyncChange.user_id == user_id,
            SyncChange.entity_type == change.entity_type,
            SyncChange.entity_id == change.entity_id,
        ).order_by(SyncChange.updated_at.desc()).first()
        
        if existing:
            if incoming_updated_at < existing.updated_at:
                # 拒绝：incoming < existing
                results.append({
                    "entity_type": change.entity_type,
                    "entity_id": change.entity_id,
                    "status": "rejected",
                    "reason": "older_than_existing",
                })
                continue
            elif incoming_updated_at == existing.updated_at:
                # 幂等跳过
                results.append({
                    "entity_type": change.entity_type,
                    "entity_id": change.entity_id,
                    "status": "skipped",
                    "reason": "idempotent",
                })
                continue
        
        if change.entity_type == "user_tag":
            payload = dict(change.data or {})
            if payload.get("user_id") not in (None, user_id):
                results.append({
                    "entity_type": change.entity_type,
                    "entity_id": change.entity_id,
                    "status": "rejected",
                    "reason": "account_mismatch",
                })
                continue
            if payload.get("id") not in (None, change.entity_id):
                results.append({
                    "entity_type": change.entity_type,
                    "entity_id": change.entity_id,
                    "status": "rejected",
                    "reason": "entity_id_mismatch",
                })
                continue
            payload.pop("id", None)
            payload.pop("user_id", None)
            payload.pop("normalized_name", None)
            payload.pop("created_at", None)
            payload.pop("updated_at", None)
            payload.pop("deleted_at", None)
            savepoint = db.begin_nested()
            try:
                if change.action == "create":
                    validated = UserTagCreate.model_validate(
                        {"id": change.entity_id, **payload}
                    )
                    create_user_tag(
                        db,
                        user_id,
                        validated.model_dump(exclude={"id"}),
                        entity_id=change.entity_id,
                        updated_at=incoming_updated_at,
                        device_id=change.device_id,
                    )
                elif change.action == "update":
                    validated = UserTagUpdate.model_validate(payload)
                    update_user_tag(
                        db,
                        user_id,
                        change.entity_id,
                        validated.model_dump(exclude_unset=True),
                        updated_at=incoming_updated_at,
                        device_id=change.device_id,
                    )
                else:
                    delete_user_tag(
                        db,
                        user_id,
                        change.entity_id,
                        updated_at=incoming_updated_at,
                        device_id=change.device_id,
                    )
                savepoint.commit()
            except ValidationError:
                savepoint.rollback()
                results.append({
                    "entity_type": change.entity_type,
                    "entity_id": change.entity_id,
                    "status": "rejected",
                    "reason": "invalid_user_tag_payload",
                })
                continue
            except UserTagError as error:
                savepoint.rollback()
                results.append({
                    "entity_type": change.entity_type,
                    "entity_id": change.entity_id,
                    "status": "rejected",
                    "reason": error.detail,
                })
                continue

            results.append({
                "entity_type": change.entity_type,
                "entity_id": change.entity_id,
                "status": "accepted",
            })
            await ws_manager.broadcast_sync_change(
                user_id=user_id,
                entity_type=change.entity_type,
                entity_id=change.entity_id,
                action=change.action,
                device_id=change.device_id,
            )
            continue

        if change.entity_type == "pet":
            payload = dict(change.data or {})
            payload.pop("id", None)
            payload.pop("user_id", None)
            payload.pop("created_at", None)
            payload.pop("updated_at", None)
            pet = db.query(Pet).filter(
                Pet.id == change.entity_id,
                Pet.user_id == user_id,
            ).first()
            try:
                if change.action == "create":
                    if pet is None:
                        validated = PetCreate.model_validate(payload)
                        pet = Pet(
                            id=change.entity_id,
                            user_id=user_id,
                            **validated.model_dump(),
                            updated_at=incoming_updated_at,
                        )
                        db.add(pet)
                elif change.action == "update":
                    if pet is None:
                        results.append({
                            "entity_type": change.entity_type,
                            "entity_id": change.entity_id,
                            "status": "rejected",
                            "reason": "pet_not_found",
                        })
                        continue
                    validated = PetUpdate.model_validate(payload)
                    for key, value in validated.model_dump(exclude_unset=True).items():
                        setattr(pet, key, value)
                    pet.updated_at = incoming_updated_at
                elif pet is not None:
                    db.delete(pet)
                db.flush()
            except ValidationError:
                results.append({
                    "entity_type": change.entity_type,
                    "entity_id": change.entity_id,
                    "status": "rejected",
                    "reason": "invalid_pet_payload",
                })
                continue

        # Legacy entities retain their append-only behavior.
        import json
        next_change_id = (db.query(func.max(SyncChange.change_id)).scalar() or 0) + 1
        sync_change = SyncChange(
            change_id=next_change_id,
            user_id=user_id,
            entity_type=change.entity_type,
            entity_id=change.entity_id,
            action=change.action,
            data=json.dumps(change.data) if change.data else None,
            device_id=change.device_id,
            updated_at=incoming_updated_at,
        )
        db.add(sync_change)
        db.flush()
        
        results.append({
            "entity_type": change.entity_type,
            "entity_id": change.entity_id,
            "status": "accepted",
        })
        
        # WebSocket 广播
        await ws_manager.broadcast_sync_change(
            user_id=user_id,
            entity_type=change.entity_type,
            entity_id=change.entity_id,
            action=change.action,
            device_id=change.device_id,
        )
    
    # 更新游标
    cursor = db.query(SyncCursor).filter(SyncCursor.user_id == user_id).first()
    if not cursor:
        cursor = SyncCursor(user_id=user_id, last_change_id=0)
        db.add(cursor)
    
    db.commit()
    
    return {"results": results}
