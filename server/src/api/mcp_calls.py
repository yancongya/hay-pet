"""MCP call history API — view audit logs of MCP tool calls."""

from fastapi import APIRouter, Depends, Query
from sqlalchemy.orm import Session
from sqlalchemy import desc
from typing import Optional
from datetime import datetime, timedelta

from ..database import get_db
from ..models.user import User
from ..models.mcp_log import MCPCallLog
from ..utils.auth import get_current_user
from ..utils.time import utc_now

router = APIRouter(prefix="/api/v1/mcp-calls", tags=["mcp-calls"])

DEFAULT_PAGE_SIZE = 20
MAX_PAGE_SIZE = 100


@router.get("")
def list_mcp_calls(
    page: int = Query(1, ge=1, description="Page number"),
    page_size: int = Query(
        DEFAULT_PAGE_SIZE, ge=1, le=MAX_PAGE_SIZE, description="Items per page"
    ),
    tool_name: Optional[str] = Query(None, description="Filter by tool name"),
    status: Optional[str] = Query(None, description="Filter by status (ok/error)"),
    pat_id: Optional[str] = Query(None, description="Filter by PAT ID"),
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """List MCP call history with pagination and filters."""
    query = db.query(MCPCallLog).filter(MCPCallLog.user_id == user.id)

    if tool_name:
        query = query.filter(MCPCallLog.tool_name == tool_name)
    if status:
        query = query.filter(MCPCallLog.status == status)
    if pat_id:
        query = query.filter(MCPCallLog.pat_id == pat_id)

    # Get total count
    total = query.count()

    # Get paginated results
    calls = (
        query.order_by(desc(MCPCallLog.called_at))
        .offset((page - 1) * page_size)
        .limit(page_size)
        .all()
    )

    return {
        "items": [
            {
                "id": call.id,
                "pat_id": call.pat_id,
                "pat_prefix": call.pat_prefix,
                "pat_name": call.pat_name,
                "tool_name": call.tool_name,
                "args_summary": call.args_summary,
                "status": call.status,
                "error_message": call.error_message,
                "duration_ms": call.duration_ms,
                "client_ip": call.client_ip,
                "called_at": call.called_at.isoformat() if call.called_at else None,
            }
            for call in calls
        ],
        "total": total,
        "page": page,
        "page_size": page_size,
        "total_pages": (total + page_size - 1) // page_size,
    }


@router.get("/stats")
def get_mcp_call_stats(
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Get MCP call statistics."""
    from sqlalchemy import func

    # Total calls
    total = (
        db.query(func.count(MCPCallLog.id))
        .filter(MCPCallLog.user_id == user.id)
        .scalar()
    )

    # Calls by status
    status_counts = (
        db.query(MCPCallLog.status, func.count(MCPCallLog.id))
        .filter(MCPCallLog.user_id == user.id)
        .group_by(MCPCallLog.status)
        .all()
    )

    # Calls by tool (top 10)
    tool_counts = (
        db.query(MCPCallLog.tool_name, func.count(MCPCallLog.id))
        .filter(MCPCallLog.user_id == user.id)
        .group_by(MCPCallLog.tool_name)
        .order_by(desc(func.count(MCPCallLog.id)))
        .limit(10)
        .all()
    )

    # Recent activity (last 24 hours)
    recent_cutoff = utc_now() - timedelta(hours=24)
    recent_count = (
        db.query(func.count(MCPCallLog.id))
        .filter(MCPCallLog.user_id == user.id, MCPCallLog.called_at >= recent_cutoff)
        .scalar()
    )

    # Average duration
    avg_duration = (
        db.query(func.avg(MCPCallLog.duration_ms))
        .filter(MCPCallLog.user_id == user.id, MCPCallLog.duration_ms.isnot(None))
        .scalar()
    )

    return {
        "total": total,
        "by_status": {status: count for status, count in status_counts},
        "by_tool": {tool: count for tool, count in tool_counts},
        "recent_24h": recent_count,
        "avg_duration_ms": round(avg_duration) if avg_duration else 0,
    }


@router.delete("/cleanup")
def cleanup_old_calls(
    days: int = Query(30, ge=1, le=365, description="Delete calls older than N days"),
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Delete MCP call logs older than specified days (admin/self cleanup)."""
    cutoff = utc_now() - timedelta(days=days)

    deleted = (
        db.query(MCPCallLog)
        .filter(MCPCallLog.user_id == user.id, MCPCallLog.called_at < cutoff)
        .delete()
    )
    db.commit()

    return {"deleted": deleted, "cutoff_days": days}
