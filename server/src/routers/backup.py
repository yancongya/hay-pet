"""Authenticated backup administration API."""

import json
from pathlib import Path
from typing import Any

from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import BaseModel, Field, model_validator
from sqlalchemy.orm import Session

from ..database import get_db
from ..models.sync import BackupRemote, BackupRun, BackupSchedule
from ..services.backup.remotes import (
    RemoteClient,
    open_config,
    redact_config,
    seal_config,
    validate_config,
    SUPPORTED_PROVIDERS,
)
from ..services.backup.runner import backup_runner
from ..utils.auth import get_current_user


def require_backup_admin(current_user=Depends(get_current_user)):
    """Instance snapshots contain every account and are administrator-only."""
    if not current_user.is_admin:
        raise HTTPException(
            status_code=403,
            detail="Full-server backup and restore requires an administrator",
        )
    return current_user


router = APIRouter(
    prefix="/backup",
    tags=["backup"],
    dependencies=[Depends(require_backup_admin)],
)


class BackupRequest(BaseModel):
    include_attachments: bool = True
    encrypt: bool = True
    password: str | None = None
    remote_ids: list[str] = Field(default_factory=list)

    @model_validator(mode="after")
    def encrypted_password(self):
        if self.encrypt and not self.password:
            raise ValueError("password is required for encrypted backups")
        return self


class RemoteInput(BaseModel):
    name: str = Field(min_length=1, max_length=100)
    provider: str
    config: dict[str, Any]
    is_enabled: bool = True


class ScheduleInput(BaseModel):
    name: str = Field(min_length=1, max_length=100)
    cron_expression: str
    retention_days: int = Field(default=30, ge=1, le=3650)
    remote_ids: list[str] = Field(default_factory=list)
    include_attachments: bool = True
    encrypt: bool = True
    password: str | None = None
    is_enabled: bool = True


class RestoreRequest(BaseModel):
    password: str | None = None
    remote_id: str | None = None
    object_name: str | None = None


def _schedule_payload(schedule: BackupSchedule) -> dict:
    try:
        options = json.loads(schedule.name).get("options", {})
    except (ValueError, TypeError, json.JSONDecodeError):
        options = {}
    try:
        display_name = json.loads(schedule.name).get("name", schedule.name)
    except (ValueError, TypeError, json.JSONDecodeError):
        display_name = schedule.name
    return {
        "id": schedule.id,
        "name": display_name,
        "cron_expression": schedule.cron_expression,
        "retention_days": schedule.retention_days,
        "is_enabled": schedule.is_enabled,
        "remote_ids": options.get("remote_ids", []),
        "include_attachments": options.get("include_attachments", True),
        "encrypt": options.get("encrypt", True),
        "created_at": schedule.created_at.isoformat(),
    }


def _stored_schedule(
    request: ScheduleInput,
    existing_password_token: str | None = None,
) -> str:
    password_token = existing_password_token
    if request.password:
        password_token = seal_config({"password": request.password})
    return json.dumps(
        {
            "name": request.name,
            "options": {
                "remote_ids": request.remote_ids,
                "include_attachments": request.include_attachments,
                "encrypt": request.encrypt,
                "password_token": password_token,
            },
        },
        separators=(",", ":"),
    )


@router.post("/run")
def run_backup(
    request: BackupRequest,
    db: Session = Depends(get_db),
    current_user=Depends(get_current_user),
):
    events = []
    try:
        run = backup_runner.run_backup(
            db,
            current_user.id,
            include_attachments=request.include_attachments,
            encrypt=request.encrypt,
            password=request.password,
            remote_ids=request.remote_ids,
            progress=lambda stage, percent: events.append(
                {"stage": stage, "percent": percent}
            ),
        )
        return {**_run_payload(run), "progress": events}
    except Exception as exc:
        raise HTTPException(500, str(exc)) from exc


def _run_payload(run: BackupRun) -> dict:
    return {
        "id": run.id,
        "status": run.status,
        "file_size": run.file_size,
        "error_message": run.error_message,
        "started_at": run.started_at.isoformat(),
        "completed_at": run.completed_at.isoformat() if run.completed_at else None,
        "download_available": bool(run.file_path and Path(run.file_path).is_file()),
    }


@router.get("/runs")
def list_runs(
    limit: int = Query(20, ge=1, le=100),
    db: Session = Depends(get_db),
    current_user=Depends(get_current_user),
):
    return [
        _run_payload(run)
        for run in db.query(BackupRun)
        .filter(BackupRun.user_id == current_user.id)
        .order_by(BackupRun.started_at.desc())
        .limit(limit)
    ]


@router.post("/runs/{run_id}/retry-upload")
def retry_upload(
    run_id: str,
    remote_ids: list[str],
    db: Session = Depends(get_db),
    current_user=Depends(get_current_user),
):
    run = db.query(BackupRun).filter_by(id=run_id, user_id=current_user.id).first()
    if not run:
        raise HTTPException(404, "Backup run not found")
    try:
        return {"uploads": backup_runner.push_run(db, run, remote_ids)}
    except Exception as exc:
        raise HTTPException(502, str(exc)) from exc


@router.post("/runs/{run_id}/restore")
def restore(
    run_id: str,
    request: RestoreRequest,
    db: Session = Depends(get_db),
    current_user=Depends(get_current_user),
):
    run = db.query(BackupRun).filter_by(id=run_id, user_id=current_user.id).first()
    if not run:
        raise HTTPException(404, "Backup run not found")
    archive = Path(run.file_path or "")
    if request.remote_id and request.object_name:
        remote = (
            db.query(BackupRemote)
            .filter_by(id=request.remote_id, user_id=current_user.id)
            .first()
        )
        if not remote:
            raise HTTPException(404, "Backup remote not found")
        if remote.provider not in SUPPORTED_PROVIDERS:
            raise HTTPException(410, "Backup provider retired")
        archive = (
            backup_runner.backup_dir / "downloads" / Path(request.object_name).name
        )
        archive.parent.mkdir(parents=True, exist_ok=True)
        archive.write_bytes(
            RemoteClient(remote.provider, open_config(remote.config)).download(
                request.object_name
            )
        )
    if not archive.is_file():
        raise HTTPException(404, "Backup archive unavailable")
    try:
        return backup_runner.restore(archive, current_user.id, request.password)
    except Exception as exc:
        raise HTTPException(400, str(exc)) from exc


@router.get("/remotes")
def list_remotes(db: Session = Depends(get_db), current_user=Depends(get_current_user)):
    return [
        {
            "id": r.id,
            "name": r.name,
            "provider": r.provider,
            "config": redact_config(open_config(r.config)),
            "is_enabled": r.is_enabled,
            "created_at": r.created_at.isoformat(),
        }
        for r in db.query(BackupRemote).filter(
            BackupRemote.user_id == current_user.id,
            BackupRemote.provider.in_(SUPPORTED_PROVIDERS),
        )
    ]


@router.post("/remotes")
def create_remote(
    request: RemoteInput,
    db: Session = Depends(get_db),
    current_user=Depends(get_current_user),
):
    try:
        validate_config(request.provider, request.config)
    except ValueError as exc:
        raise HTTPException(422, str(exc)) from exc
    remote = BackupRemote(
        user_id=current_user.id,
        name=request.name,
        provider=request.provider,
        config=seal_config(request.config),
        is_enabled=request.is_enabled,
    )
    db.add(remote)
    db.commit()
    db.refresh(remote)
    return {"id": remote.id, "name": remote.name, "provider": remote.provider}


@router.patch("/remotes/{remote_id}")
def update_remote(
    remote_id: str,
    request: RemoteInput,
    db: Session = Depends(get_db),
    current_user=Depends(get_current_user),
):
    remote = (
        db.query(BackupRemote).filter_by(id=remote_id, user_id=current_user.id).first()
    )
    if not remote:
        raise HTTPException(404, "Backup remote not found")
    if remote.provider not in SUPPORTED_PROVIDERS:
        raise HTTPException(410, "Backup provider retired")
    current = open_config(remote.config)
    config = {
        key: (current.get(key) if value == "********" else value)
        for key, value in request.config.items()
    }
    try:
        validate_config(request.provider, config)
    except ValueError as exc:
        raise HTTPException(422, str(exc)) from exc
    remote.name, remote.provider, remote.config, remote.is_enabled = (
        request.name,
        request.provider,
        seal_config(config),
        request.is_enabled,
    )
    db.commit()
    return {"id": remote.id, "name": remote.name, "provider": remote.provider}


@router.post("/remotes/{remote_id}/test")
def test_remote(
    remote_id: str,
    db: Session = Depends(get_db),
    current_user=Depends(get_current_user),
):
    remote = (
        db.query(BackupRemote).filter_by(id=remote_id, user_id=current_user.id).first()
    )
    if not remote:
        raise HTTPException(404, "Backup remote not found")
    if remote.provider not in SUPPORTED_PROVIDERS:
        raise HTTPException(410, "Backup provider retired")
    try:
        RemoteClient(remote.provider, open_config(remote.config)).test()
        return {"success": True}
    except Exception as exc:
        raise HTTPException(502, f"Connection failed: {exc}") from exc


@router.delete("/remotes/{remote_id}")
def delete_remote(
    remote_id: str,
    db: Session = Depends(get_db),
    current_user=Depends(get_current_user),
):
    remote = (
        db.query(BackupRemote).filter_by(id=remote_id, user_id=current_user.id).first()
    )
    if not remote:
        raise HTTPException(404, "Backup remote not found")
    db.delete(remote)
    db.commit()
    return {"message": "Remote deleted"}


@router.get("/schedules")
def list_schedules(
    db: Session = Depends(get_db), current_user=Depends(get_current_user)
):
    return [
        _schedule_payload(s)
        for s in db.query(BackupSchedule).filter_by(user_id=current_user.id)
    ]


def _reload_scheduler():
    from ..services.backup.scheduler import backup_scheduler

    if backup_scheduler._started:
        backup_scheduler.reload()


def _validate_schedule_remotes(db: Session, user_id: str, remote_ids: list[str]) -> None:
    if not remote_ids:
        return
    found = db.query(BackupRemote).filter(
        BackupRemote.user_id == user_id,
        BackupRemote.id.in_(remote_ids),
        BackupRemote.provider.in_(SUPPORTED_PROVIDERS),
        BackupRemote.is_enabled.is_(True),
    ).all()
    if set(remote_ids) != {remote.id for remote in found}:
        raise HTTPException(422, "Backup remote unavailable or retired")


@router.post("/schedules")
def create_schedule(
    request: ScheduleInput,
    db: Session = Depends(get_db),
    current_user=Depends(get_current_user),
):
    from apscheduler.triggers.cron import CronTrigger

    try:
        CronTrigger.from_crontab(request.cron_expression)
    except ValueError as exc:
        raise HTTPException(422, "Invalid cron expression") from exc
    _validate_schedule_remotes(db, current_user.id, request.remote_ids)
    schedule = BackupSchedule(
        user_id=current_user.id,
        name=_stored_schedule(request),
        cron_expression=request.cron_expression,
        retention_days=request.retention_days,
        is_enabled=request.is_enabled,
    )
    db.add(schedule)
    db.commit()
    db.refresh(schedule)
    _reload_scheduler()
    return _schedule_payload(schedule)


@router.patch("/schedules/{schedule_id}")
def update_schedule(
    schedule_id: str,
    request: ScheduleInput,
    db: Session = Depends(get_db),
    current_user=Depends(get_current_user),
):
    schedule = (
        db.query(BackupSchedule)
        .filter_by(id=schedule_id, user_id=current_user.id)
        .first()
    )
    if not schedule:
        raise HTTPException(404, "Backup schedule not found")
    _validate_schedule_remotes(db, current_user.id, request.remote_ids)
    try:
        existing_options = json.loads(schedule.name).get("options", {})
    except (TypeError, ValueError, json.JSONDecodeError):
        existing_options = {}
    (
        schedule.name,
        schedule.cron_expression,
        schedule.retention_days,
        schedule.is_enabled,
    ) = (
        _stored_schedule(request, existing_options.get("password_token")),
        request.cron_expression,
        request.retention_days,
        request.is_enabled,
    )
    db.commit()
    _reload_scheduler()
    return _schedule_payload(schedule)


@router.delete("/schedules/{schedule_id}")
def delete_schedule(
    schedule_id: str,
    db: Session = Depends(get_db),
    current_user=Depends(get_current_user),
):
    schedule = (
        db.query(BackupSchedule)
        .filter_by(id=schedule_id, user_id=current_user.id)
        .first()
    )
    if not schedule:
        raise HTTPException(404, "Backup schedule not found")
    db.delete(schedule)
    db.commit()
    _reload_scheduler()
    return {"message": "Schedule deleted"}
