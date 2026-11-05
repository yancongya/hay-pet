"""
POST /sync/push - 同步推送
对齐 BeeCount: LWW 冲突解决
"""

from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session
from datetime import datetime, timedelta, timezone
import json
from typing import List, Optional
from pydantic import BaseModel, ValidationError
from src.database import get_db
from src.utils.auth import get_current_user
from src.utils.time import utc_now
from src.models.sync import SyncChange, SyncCursor
from src.models.device import Device
from src.models.pet import Pet
from src.models.user_tag import UserTag
from src.schemas.pet import PetCreate, PetUpdate
from src.schemas.user_tag import UserTagCreate, UserTagUpdate
from src.services.user_tag_service import (
    UserTagError,
    create_user_tag,
    delete_user_tag,
    update_user_tag,
)
from src.services.sync_changes import append_sync_change
from src.services.record_sync import (
    RECORD_INPUTS, RecordSyncError, project_record_change, record_request_fingerprint,
)
from src.services.photo_sync import project_photo_change
from src.services.catalog_sync import effective_catalog_timestamp, version_precondition_reason
from src.services.pet_lifecycle import delete_pet_lifecycle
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


def _push_transaction(db: Session = Depends(get_db)):
    # Reserve SQLite's writer before auth/receipt/LWW reads, also for mixed
    # batches. A deferred BEGIN at the first savepoint is too late to serialize
    # read-then-write decisions and max(change_id) allocation across connections.
    connection = db.connection()
    if (connection.dialect.name == "sqlite"
            and not connection.connection.driver_connection.in_transaction):
        connection.exec_driver_sql("BEGIN IMMEDIATE")
    try:
        yield db
    except Exception:
        db.rollback()
        raise


def _begin_savepoint(db: Session):
    # SQLite legacy transaction control does not BEGIN for SAVEPOINT.
    connection = db.connection()
    if (connection.dialect.name == "sqlite"
            and not connection.connection.driver_connection.in_transaction):
        connection.exec_driver_sql("BEGIN")
    return db.begin_nested()


@router.post("/push")
async def sync_push(
    request: SyncPushRequest,
    db: Session = Depends(_push_transaction),
    current_user=Depends(get_current_user),
):
    """同步推送 - 批量处理变更"""
    user_id = current_user.id
    now = utc_now()
    results = []
    notifications = []
    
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

        if change.entity_type in RECORD_INPUTS:
            savepoint = _begin_savepoint(db)
            try:
                record_notifications = project_record_change(
                    db, user_id=user_id, entity_type=change.entity_type,
                    entity_id=change.entity_id, action=change.action, data=change.data,
                    updated_at=incoming_updated_at, device_id=change.device_id,
                    request_fingerprint=record_request_fingerprint(user_id, change.model_dump()),
                )
                savepoint.commit()
            except (ValidationError, RecordSyncError) as error:
                savepoint.rollback()
                results.append({
                    "entity_type": change.entity_type,
                    "entity_id": change.entity_id,
                    "status": error.status if isinstance(error, RecordSyncError) else "rejected",
                    "reason": error.detail if isinstance(error, RecordSyncError) else "invalid_record_payload",
                })
                continue
            except Exception:
                savepoint.rollback()
                raise
            results.append({
                "entity_type": change.entity_type,
                "entity_id": change.entity_id,
                "status": "accepted",
            })
            notifications.extend(record_notifications)
            continue

        if change.entity_type == "photo":
            savepoint = _begin_savepoint(db)
            try:
                photo_notifications = project_photo_change(
                    db, user_id=user_id, entity_id=change.entity_id,
                    action=change.action, data=change.data,
                    updated_at=incoming_updated_at, device_id=change.device_id,
                    request_fingerprint=record_request_fingerprint(user_id, change.model_dump()),
                )
                savepoint.commit()
            except (ValidationError, RecordSyncError) as error:
                savepoint.rollback()
                reason = error.detail if isinstance(error, RecordSyncError) else "invalid_photo_payload"
                results.append({
                    "entity_type": change.entity_type, "entity_id": change.entity_id,
                    "status": error.status if isinstance(error, RecordSyncError) else "rejected",
                    "reason": "invalid_photo_payload" if reason == "invalid_record_payload" else reason,
                })
                continue
            except Exception:
                savepoint.rollback()
                raise
            results.append({
                "entity_type": change.entity_type, "entity_id": change.entity_id,
                "status": "accepted",
            })
            notifications.extend(photo_notifications)
            continue

        history = db.query(SyncChange).filter(
            SyncChange.user_id == user_id,
            SyncChange.entity_type == change.entity_type,
            SyncChange.entity_id == change.entity_id,
        )
        catalog_fingerprint = None
        if change.entity_type in {"pet", "user_tag"}:
            payload = dict(change.data or {})
            allowed_owners = (None, "", user_id) if change.entity_type == "user_tag" else (None, user_id)
            reason = None
            if payload.get("user_id") not in allowed_owners:
                reason = "account_mismatch"
            elif payload.get("id") not in (None, change.entity_id):
                reason = "entity_id_mismatch"
            else:
                model = Pet if change.entity_type == "pet" else UserTag
                row = db.get(model, change.entity_id)
                foreign_history = db.query(SyncChange.id).filter(
                    SyncChange.entity_type == change.entity_type,
                    SyncChange.entity_id == change.entity_id,
                    SyncChange.user_id != user_id,
                ).first()
                # IDs remain owned after physical deletion. Do not consult any
                # receipt until both current rows and historical ownership agree.
                if (row is not None and row.user_id != user_id) or foreign_history is not None:
                    reason = "pet_not_found" if change.entity_type == "pet" else "Tag not found"
            if reason is None:
                try:
                    catalog_fingerprint = record_request_fingerprint(user_id, change.model_dump())
                except RecordSyncError:
                    reason = f"invalid_{change.entity_type}_payload"
            if reason is not None:
                results.append({
                    "entity_type": change.entity_type, "entity_id": change.entity_id,
                    "status": "rejected", "reason": reason,
                })
                continue
            receipt = history.filter(SyncChange.request_fingerprint == catalog_fingerprint).first()
            if receipt is not None:
                results.append({
                    "entity_type": change.entity_type, "entity_id": change.entity_id,
                    "status": "skipped", "reason": "idempotent",
                })
                continue

        settings_fingerprint = None
        if change.entity_type == "settings":
            try:
                settings_fingerprint = record_request_fingerprint(user_id, change.model_dump())
            except RecordSyncError:
                results.append({
                    "entity_type": change.entity_type,
                    "entity_id": change.entity_id,
                    "status": "rejected",
                    "reason": "invalid_settings_payload",
                })
                continue
            # Resolve the original receipt before LWW: a future clock can be
            # clamped differently on retry, even after another device's edit.
            receipt = history.filter(SyncChange.request_fingerprint == settings_fingerprint).first()
            if receipt is not None:
                results.append({
                    "entity_type": change.entity_type,
                    "entity_id": change.entity_id,
                    "status": "skipped",
                    "reason": "idempotent",
                    "effective_updated_at": receipt.updated_at.replace(tzinfo=timezone.utc).isoformat(),
                })
                continue
            existing = history.order_by(SyncChange.updated_at.desc(), SyncChange.change_id.desc()).first()
        else:
            existing = history.order_by(SyncChange.updated_at.desc(), SyncChange.change_id.desc()).first()

        if change.entity_type == "pet" and "expected_updated_at" in (change.data or {}):
            pet = db.get(Pet, change.entity_id)
            version = effective_catalog_timestamp(db, pet, "pet", user_id=user_id) if pet is not None else None
            reason = version_precondition_reason(
                change.data, action=change.action, current=version, entity_type="pet",
            )
            if reason is not None:
                results.append({
                    "entity_type": "pet", "entity_id": change.entity_id,
                    "status": "rejected", "reason": reason,
                })
                continue
            incoming_updated_at = max(incoming_updated_at, version + timedelta(microseconds=1))

        # LWW 冲突检查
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
                if catalog_fingerprint is not None:
                    # A snapshot or a matching effective stamp cannot prove the
                    # original request, particularly after clock clamping.
                    results.append({
                        "entity_type": change.entity_type, "entity_id": change.entity_id,
                        "status": "rejected", "reason": "version_conflict",
                    })
                    continue
                if change.entity_type == "settings":
                    # Legacy rows can prove only a full action/data match.
                    # Canonical hashing also distinguishes JSON true from 1.
                    if existing.request_fingerprint is not None or record_request_fingerprint(
                        user_id,
                        {**change.model_dump(), "action": existing.action,
                         "data": json.loads(existing.data) if existing.data is not None else None},
                    ) != settings_fingerprint:
                        results.append({
                            "entity_type": change.entity_type,
                            "entity_id": change.entity_id,
                            "status": "rejected",
                            "reason": "version_conflict",
                        })
                        continue
                # 幂等跳过
                result = {
                    "entity_type": change.entity_type,
                    "entity_id": change.entity_id,
                    "status": "skipped",
                    "reason": "idempotent",
                }
                if change.entity_type == "settings":
                    result["effective_updated_at"] = existing.updated_at.replace(tzinfo=timezone.utc).isoformat()
                results.append(result)
                continue

        if change.entity_type == "user_tag":
            from src.services.user_tag_service import serialize_user_tag

            payload = dict(change.data or {})
            payload.pop("id", None)
            payload.pop("user_id", None)
            payload.pop("normalized_name", None)
            payload.pop("created_at", None)
            payload.pop("updated_at", None)
            payload.pop("deleted_at", None)
            tag = db.get(UserTag, change.entity_id)
            if tag is not None and incoming_updated_at <= tag.updated_at:
                results.append({
                    "entity_type": change.entity_type,
                    "entity_id": change.entity_id,
                    "status": "rejected",
                    "reason": "version_conflict" if incoming_updated_at == tag.updated_at else "older_than_existing",
                })
                continue
            if change.action != "delete" and (
                (tag is not None and tag.deleted_at is not None)
                or history.filter(SyncChange.action == "delete").first() is not None
            ):
                results.append({
                    "entity_type": change.entity_type,
                    "entity_id": change.entity_id,
                    "status": "rejected",
                    "reason": "Deleted tag ids cannot be reused",
                })
                continue
            savepoint = _begin_savepoint(db)
            applied_action = change.action
            try:
                if change.action == "create" and tag is None:
                    validated = UserTagCreate.model_validate(
                        {"id": change.entity_id, **payload}
                    )
                    values = validated.model_dump(exclude={"id"})
                    version = UserTagUpdate.model_validate(payload).version
                    if version is not None:
                        values["version"] = version
                    create_user_tag(
                        db,
                        user_id,
                        values,
                        entity_id=change.entity_id,
                        updated_at=incoming_updated_at,
                        device_id=change.device_id,
                        request_fingerprint=catalog_fingerprint,
                    )
                elif change.action in {"create", "update"}:
                    # An unacknowledged offline create keeps its action after edits.
                    validated = UserTagUpdate.model_validate(payload)
                    values = validated.model_dump(exclude_unset=True)
                    if tag is not None:
                        UserTagCreate.model_validate({**serialize_user_tag(tag), **values})
                    update_user_tag(
                        db,
                        user_id,
                        change.entity_id,
                        values,
                        updated_at=incoming_updated_at,
                        device_id=change.device_id,
                        request_fingerprint=catalog_fingerprint,
                    )
                    applied_action = "update"
                elif tag is None:
                    # A coalesced create/delete still needs an anti-resurrection marker.
                    append_sync_change(
                        db,
                        user_id=user_id,
                        entity_type="user_tag",
                        entity_id=change.entity_id,
                        action="delete",
                        data=None,
                        updated_at=incoming_updated_at,
                        device_id=change.device_id,
                        request_fingerprint=catalog_fingerprint,
                    )
                else:
                    delete_user_tag(
                        db,
                        user_id,
                        change.entity_id,
                        updated_at=incoming_updated_at,
                        device_id=change.device_id,
                        request_fingerprint=catalog_fingerprint,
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
            except Exception:
                savepoint.rollback()
                raise

            results.append({
                "entity_type": change.entity_type,
                "entity_id": change.entity_id,
                "status": "accepted",
            })
            notifications.append(dict(
                user_id=user_id,
                entity_type=change.entity_type,
                entity_id=change.entity_id,
                action=applied_action,
                device_id=change.device_id,
            ))
            continue

        if change.entity_type == "pet":
            from src.schemas.pet import PetResponse

            payload = dict(change.data or {})
            payload.pop("id", None)
            payload.pop("user_id", None)
            payload.pop("created_at", None)
            payload.pop("updated_at", None)
            pet = db.get(Pet, change.entity_id)
            if pet is not None and pet.updated_at is not None and incoming_updated_at <= pet.updated_at:
                results.append({
                    "entity_type": change.entity_type,
                    "entity_id": change.entity_id,
                    "status": "rejected",
                    "reason": "version_conflict" if incoming_updated_at == pet.updated_at else "older_than_existing",
                })
                continue
            if change.action != "delete" and history.filter(SyncChange.action == "delete").first() is not None:
                results.append({
                    "entity_type": change.entity_type,
                    "entity_id": change.entity_id,
                    "status": "rejected",
                    "reason": "pet_deleted",
                })
                continue
            if change.action == "update" and pet is None:
                results.append({
                    "entity_type": change.entity_type, "entity_id": change.entity_id,
                    "status": "rejected", "reason": "pet_not_found",
                })
                continue
            savepoint = _begin_savepoint(db)
            pet_notifications = []
            try:
                if change.action == "create" and pet is None:
                    validated = PetCreate.model_validate(payload)
                    pet = Pet(
                        id=change.entity_id,
                        user_id=user_id,
                        **validated.model_dump(),
                        updated_at=incoming_updated_at,
                    )
                    db.add(pet)
                elif change.action in {"create", "update"}:
                    validated = PetUpdate.model_validate(payload)
                    values = validated.model_dump(exclude_unset=True)
                    PetCreate.model_validate({
                        **{field: getattr(pet, field) for field in PetCreate.model_fields},
                        **values,
                    })
                    for key, value in values.items():
                        setattr(pet, key, value)
                    pet.updated_at = incoming_updated_at
                elif pet is not None:
                    pet_notifications = delete_pet_lifecycle(
                        db, pet, updated_at=incoming_updated_at,
                        device_id=change.device_id, request_fingerprint=catalog_fingerprint,
                    )
                if not pet_notifications:
                    db.flush()
                    append_sync_change(
                        db,
                        user_id=user_id,
                        entity_type="pet",
                        entity_id=change.entity_id,
                        action=change.action,
                        data=None if change.action == "delete" else PetResponse.model_validate(pet).model_dump(mode="json"),
                        updated_at=incoming_updated_at,
                        device_id=change.device_id,
                        request_fingerprint=catalog_fingerprint,
                    )
                savepoint.commit()
            except ValidationError:
                savepoint.rollback()
                results.append({
                    "entity_type": change.entity_type,
                    "entity_id": change.entity_id,
                    "status": "rejected",
                    "reason": "invalid_pet_payload",
                })
                continue
            except Exception:
                savepoint.rollback()
                raise
            results.append({
                "entity_type": change.entity_type,
                "entity_id": change.entity_id,
                "status": "accepted",
            })
            notifications.extend(pet_notifications or [dict(
                user_id=user_id,
                entity_type=change.entity_type,
                entity_id=change.entity_id,
                action=change.action,
                device_id=change.device_id,
            )])
            continue

        # Legacy entities retain their append-only behavior.
        stored_change = append_sync_change(
            db,
            user_id=user_id,
            entity_type=change.entity_type,
            entity_id=change.entity_id,
            action=change.action,
            data=change.data if change.data else None,
            device_id=change.device_id,
            updated_at=incoming_updated_at,
            request_fingerprint=settings_fingerprint,
        )
        db.flush()
        
        result = {
            "entity_type": change.entity_type,
            "entity_id": change.entity_id,
            "status": "accepted",
        }
        if change.entity_type == "settings":
            result["effective_updated_at"] = stored_change.updated_at.replace(tzinfo=timezone.utc).isoformat()
        results.append(result)
        
        notifications.append(dict(
            user_id=user_id,
            entity_type=change.entity_type,
            entity_id=change.entity_id,
            action=change.action,
            device_id=change.device_id,
        ))
    
    # 更新游标
    if any(result["status"] == "accepted" for result in results):
        cursor = db.query(SyncCursor).filter(SyncCursor.user_id == user_id).first()
        if not cursor:
            cursor = SyncCursor(user_id=user_id, last_change_id=0)
            db.add(cursor)
    
    db.commit()
    for notification in notifications:
        await ws_manager.broadcast_sync_change(**notification)
    
    return {"results": results}
