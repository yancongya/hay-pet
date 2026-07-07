"""
POST /sync/push - 同步推送
对齐 BeeCount: LWW 冲突解决
"""

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session
from sqlalchemy import func
from datetime import datetime, timedelta, timezone
from typing import List, Optional
from pydantic import BaseModel
from src.database import get_db
from src.utils.auth import get_current_user
from src.models.sync import SyncChange, SyncCursor
from ...websocket_manager import ws_manager

router = APIRouter()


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
    now = datetime.utcnow()
    results = []
    next_change_id = (db.query(func.max(SyncChange.change_id)).scalar() or 0) + 1
    
    for change in request.changes:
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
        
        # 接受变更
        import json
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
        next_change_id += 1
        db.add(sync_change)
        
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
