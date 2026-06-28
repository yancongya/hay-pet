"""
备份 API 端点
对齐 BeeCount: /api/v1/admin/backup
"""

import json
from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy.orm import Session
from typing import Optional
from pydantic import BaseModel
from ..database import get_db
from ..utils.auth import get_current_user
from ..models.sync import BackupRun, BackupRemote, BackupSchedule
from ..services.backup.runner import backup_runner
from ..websocket_manager import ws_manager

router = APIRouter(prefix="/backup", tags=["backup"])


class BackupRequest(BaseModel):
    include_attachments: bool = True
    encrypt: bool = False
    password: Optional[str] = None
    push_remotes: bool = False


class RemoteCreate(BaseModel):
    name: str
    provider: str  # s3, b2, gdrive, webdav
    config: dict


class ScheduleCreate(BaseModel):
    name: str
    cron_expression: str  # "0 4 * * *" = 每天 4 点
    retention_days: int = 30
    remote_ids: list[str] = []


@router.post("/run")
async def run_backup(
    request: BackupRequest,
    db: Session = Depends(get_db),
    current_user=Depends(get_current_user),
):
    """立即执行备份"""
    try:
        run = backup_runner.run_backup(
            db=db,
            user_id=current_user.id,
            include_attachments=request.include_attachments,
            encrypt=request.encrypt,
            password=request.password,
            push_remotes=request.push_remotes,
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


@router.get("/remotes")
async def list_remotes(
    db: Session = Depends(get_db),
    current_user=Depends(get_current_user),
):
    """列出备份远端"""
    remotes = db.query(BackupRemote).filter(
        BackupRemote.user_id == current_user.id,
    ).all()
    
    return [
        {
            "id": r.id,
            "name": r.name,
            "provider": r.provider,
            "is_enabled": r.is_enabled,
            "created_at": r.created_at.isoformat(),
        }
        for r in remotes
    ]


@router.post("/remotes")
async def create_remote(
    request: RemoteCreate,
    db: Session = Depends(get_db),
    current_user=Depends(get_current_user),
):
    """创建备份远端"""
    remote = BackupRemote(
        user_id=current_user.id,
        name=request.name,
        provider=request.provider,
        config=json.dumps(request.config),
    )
    db.add(remote)
    db.commit()
    
    return {
        "id": remote.id,
        "name": remote.name,
        "provider": remote.provider,
    }


@router.delete("/remotes/{remote_id}")
async def delete_remote(
    remote_id: str,
    db: Session = Depends(get_db),
    current_user=Depends(get_current_user),
):
    """删除备份远端"""
    remote = db.query(BackupRemote).filter(
        BackupRemote.id == remote_id,
        BackupRemote.user_id == current_user.id,
    ).first()
    
    if not remote:
        raise HTTPException(status_code=404, detail="Remote not found")
    
    db.delete(remote)
    db.commit()
    
    return {"message": "Remote deleted"}


@router.get("/schedules")
async def list_schedules(
    db: Session = Depends(get_db),
    current_user=Depends(get_current_user),
):
    """列出备份计划"""
    schedules = db.query(BackupSchedule).filter(
        BackupSchedule.user_id == current_user.id,
    ).all()
    
    return [
        {
            "id": s.id,
            "name": s.name,
            "cron_expression": s.cron_expression,
            "retention_days": s.retention_days,
            "is_enabled": s.is_enabled,
            "created_at": s.created_at.isoformat(),
        }
        for s in schedules
    ]


@router.post("/schedules")
async def create_schedule(
    request: ScheduleCreate,
    db: Session = Depends(get_db),
    current_user=Depends(get_current_user),
):
    """创建备份计划"""
    schedule = BackupSchedule(
        user_id=current_user.id,
        name=request.name,
        cron_expression=request.cron_expression,
        retention_days=request.retention_days,
    )
    db.add(schedule)
    db.commit()
    
    # 重新加载调度器
    from ...services.backup.scheduler import backup_scheduler
    backup_scheduler.reload()
    
    return {
        "id": schedule.id,
        "name": schedule.name,
        "cron_expression": schedule.cron_expression,
    }


@router.delete("/schedules/{schedule_id}")
async def delete_schedule(
    schedule_id: str,
    db: Session = Depends(get_db),
    current_user=Depends(get_current_user),
):
    """删除备份计划"""
    schedule = db.query(BackupSchedule).filter(
        BackupSchedule.id == schedule_id,
        BackupSchedule.user_id == current_user.id,
    ).first()
    
    if not schedule:
        raise HTTPException(status_code=404, detail="Schedule not found")
    
    db.delete(schedule)
    db.commit()
    
    # 重新加载调度器
    from ...services.backup.scheduler import backup_scheduler
    backup_scheduler.reload()
    
    return {"message": "Schedule deleted"}


import json
