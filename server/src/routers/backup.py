"""
备份 API 端点
对齐 BeeCount: /api/v1/admin/backup
"""

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy.orm import Session
from ..database import get_db
from ..utils.auth import get_current_user
from ..models.sync import BackupRun, BackupRemote, BackupSchedule
from ..services.backup.runner import backup_runner
from ..websocket_manager import ws_manager

router = APIRouter(prefix="/backup", tags=["backup"])


@router.post("/run")
async def run_backup(
    include_attachments: bool = Query(True, description="是否包含附件"),
    db: Session = Depends(get_db),
    current_user=Depends(get_current_user),
):
    """立即执行备份"""
    try:
        run = backup_runner.run_backup(
            db=db,
            user_id=current_user.id,
            include_attachments=include_attachments,
        )
        
        # WebSocket 通知
        await ws_manager.broadcast_backup_status(
            user_id=current_user.id,
            run_id=run.id,
            status="completed",
        )
        
        return {
            "id": run.id,
            "status": run.status,
            "file_size": run.file_size,
            "completed_at": run.completed_at.isoformat() if run.completed_at else None,
        }
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))


@router.get("/runs")
async def list_backup_runs(
    limit: int = 20,
    db: Session = Depends(get_db),
    current_user=Depends(get_current_user),
):
    """列出备份运行记录"""
    runs = db.query(BackupRun).filter(
        BackupRun.user_id == current_user.id,
    ).order_by(BackupRun.started_at.desc()).limit(limit).all()
    
    return [
        {
            "id": run.id,
            "status": run.status,
            "file_size": run.file_size,
            "error_message": run.error_message,
            "started_at": run.started_at.isoformat(),
            "completed_at": run.completed_at.isoformat() if run.completed_at else None,
        }
        for run in runs
    ]
