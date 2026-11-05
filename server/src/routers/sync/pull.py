"""
GET /sync/pull - 同步拉取
对齐 BeeCount: 增量拉取
"""

from fastapi import APIRouter, Depends, HTTPException, Query, Response
from sqlalchemy.orm import Session
from typing import Optional
from src.database import get_db
from src.utils.auth import get_current_user
from src.models.sync import SyncChange, SyncCursor
from src.services.pet_lifecycle import verified_parent_deletions

router = APIRouter()


@router.get("/pet-deletions")
async def pet_deletion_evidence(
    response: Response,
    pet_id: list[str] = Query(..., min_length=1, max_length=100),
    db: Session = Depends(get_db),
    current_user=Depends(get_current_user),
):
    """Look up explicit deletion evidence without acknowledging any pull page."""
    if any(not value or value != value.strip() or len(value) > 200 for value in pet_id):
        raise HTTPException(status_code=422, detail="Invalid pet ID")
    response.headers["Cache-Control"] = "no-store"
    return {
        "deletions": [
            {
                "entity_type": "pet",
                "entity_id": change.entity_id,
                "action": "delete",
                "data": None,
                "change_id": change.change_id,
                "updated_at": change.updated_at.isoformat(),
            }
            for change in verified_parent_deletions(db, pet_id, current_user.id)
        ],
    }


@router.get("/pull")
async def sync_pull(
    cursor: Optional[int] = Query(None, description="从哪个 change_id 开始拉取"),
    limit: int = Query(100, ge=1, le=1000),
    db: Session = Depends(get_db),
    current_user=Depends(get_current_user),
):
    """同步拉取 - 增量获取变更"""
    user_id = current_user.id
    
    # 获取当前游标
    if cursor is None:
        sync_cursor = db.query(SyncCursor).filter(SyncCursor.user_id == user_id).first()
        cursor = sync_cursor.last_change_id if sync_cursor else 0
    
    # 查询变更
    changes = db.query(SyncChange).filter(
        SyncChange.user_id == user_id,
        SyncChange.change_id > cursor,
    ).order_by(SyncChange.change_id.asc()).limit(limit).all()
    
    # 构建响应
    result = []
    for change in changes:
        import json
        data = json.loads(change.data) if change.data else None
        result.append({
            "change_id": change.change_id,
            "entity_type": change.entity_type,
            "entity_id": change.entity_id,
            "action": change.action,
            "data": data,
            "device_id": change.device_id,
            "updated_at": change.updated_at.isoformat(),
            "created_at": change.created_at.isoformat(),
        })
    
    # 获取最大 change_id
    max_change_id = changes[-1].change_id if changes else cursor
    
    return {
        "changes": result,
        "cursor": max_change_id,
        "has_more": len(changes) == limit,
    }
