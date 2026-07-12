from fastapi import APIRouter, Depends, Query
from sqlalchemy.orm import Session

from ..database import get_db
from ..models.event import EventRecord
from ..models.mcp_log import MCPCallLog
from ..models.pet import Pet
from ..models.sync import SyncChange
from ..models.user import User
from ..utils.auth import get_current_user

router = APIRouter(prefix="/api/v1/logs", tags=["logs"])


@router.get("")
def list_unified_logs(
    category: str = Query("all", pattern="^(all|system|sync|ai_mcp)$"),
    offset: int = Query(0, ge=0),
    limit: int = Query(100, ge=1, le=500),
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    entries: list[dict] = []
    if category in {"all", "system"}:
        pet_ids = [row.id for row in db.query(Pet.id).filter(Pet.user_id == user.id)]
        if pet_ids:
            records = db.query(EventRecord).filter(
                EventRecord.pet_id.in_(pet_ids),
                EventRecord.record_type.in_(
                    ["system", "profile_change", "settings_change", "data_import"]
                ),
            ).all()
            entries.extend(
                {
                    "id": f"system-{row.id}",
                    "category": "system",
                    "title": row.description or row.record_type,
                    "detail": row.notes or row.record_type,
                    "status": "ok",
                    "timestamp": row.created_at.isoformat(),
                    "source_id": row.id,
                }
                for row in records
            )
    if category in {"all", "sync"}:
        rows = db.query(SyncChange).filter(SyncChange.user_id == user.id).all()
        entries.extend(
            {
                "id": f"sync-{row.id}",
                "category": "sync",
                "title": f"{row.entity_type} {row.action}",
                "detail": f"设备 {row.device_id or 'unknown'} · change {row.change_id}",
                "status": "ok",
                "timestamp": row.created_at.isoformat(),
                "source_id": row.id,
            }
            for row in rows
        )
    if category in {"all", "ai_mcp"}:
        rows = db.query(MCPCallLog).filter(MCPCallLog.user_id == user.id).all()
        entries.extend(
            {
                "id": f"mcp-{row.id}",
                "category": "ai_mcp",
                "title": row.tool_name,
                "detail": row.error_message or row.args_summary or row.pat_name or "MCP",
                "status": row.status,
                "timestamp": row.called_at.isoformat(),
                "duration_ms": row.duration_ms,
                "source_id": row.id,
            }
            for row in rows
        )
    entries.sort(key=lambda item: item["timestamp"], reverse=True)
    counts = {
        key: sum(1 for item in entries if item["category"] == key)
        for key in ("system", "sync", "ai_mcp")
    }
    return {
        "items": entries[offset : offset + limit],
        "total": len(entries),
        "counts": counts,
        "offset": offset,
        "limit": limit,
    }

