"""
备份调度器
对齐 BeeCount: APScheduler 定时任务
"""

import json
from datetime import timedelta
from pathlib import Path

from apscheduler.schedulers.background import BackgroundScheduler
from apscheduler.triggers.cron import CronTrigger
from ...database import SessionLocal
from ...models.sync import BackupRun, BackupSchedule
from ...utils.time import utc_now
from .runner import backup_runner
from .remotes import retire_unsupported_remotes


class BackupScheduler:
    """备份调度器"""

    def __init__(self):
        self.scheduler = BackgroundScheduler()
        self._started = False

    def start(self):
        """启动调度器"""
        if self._started:
            return

        self.scheduler.start()
        self._started = True
        self._load_schedules()

    def stop(self):
        """停止调度器"""
        if self._started:
            self.scheduler.shutdown()
            self._started = False

    def _load_schedules(self):
        """从数据库加载备份计划"""
        db = SessionLocal()
        try:
            retire_unsupported_remotes(db)
            schedules = (
                db.query(BackupSchedule)
                .filter(BackupSchedule.is_enabled.is_(True))
                .all()
            )

            for schedule in schedules:
                self._add_schedule(schedule)
        finally:
            db.close()

    def _add_schedule(self, schedule: BackupSchedule):
        """添加备份计划"""
        job_id = f"backup-schedule-{schedule.id}"

        # 移除已存在的 job
        if self.scheduler.get_job(job_id):
            self.scheduler.remove_job(job_id)

        # 解析 cron 表达式
        try:
            trigger = CronTrigger.from_crontab(schedule.cron_expression)
            self.scheduler.add_job(
                self._run_scheduled_backup,
                trigger=trigger,
                id=job_id,
                args=[schedule.id, schedule.user_id],
            )
        except Exception as e:
            print(f"[scheduler] Failed to add schedule {schedule.id}: {e}")

    def _run_scheduled_backup(self, schedule_id: str, user_id: str):
        """执行定时备份"""
        db = SessionLocal()
        try:
            schedule = (
                db.query(BackupSchedule)
                .filter(BackupSchedule.id == schedule_id)
                .first()
            )
            if not schedule or not schedule.is_enabled:
                return

            try:
                stored = json.loads(schedule.name)
                options = stored.get("options", {})
            except (TypeError, ValueError, json.JSONDecodeError):
                options = {}
            password_token = options.get("password_token")
            password = None
            if password_token:
                from .remotes import open_config

                password = open_config(password_token).get("password")
            backup_runner.run_backup(
                db=db,
                user_id=user_id,
                schedule_id=schedule_id,
                include_attachments=options.get("include_attachments", True),
                encrypt=options.get("encrypt", True),
                password=password,
                remote_ids=options.get("remote_ids", []),
            )
            self._cleanup_schedule_runs(db, schedule)
        except Exception as e:
            print(f"[scheduler] Backup failed: {e}")
        finally:
            db.close()

    @staticmethod
    def _cleanup_schedule_runs(db, schedule: BackupSchedule) -> int:
        cutoff = utc_now() - timedelta(days=schedule.retention_days)
        expired = (
            db.query(BackupRun)
            .filter(
                BackupRun.schedule_id == schedule.id,
                BackupRun.started_at < cutoff,
            )
            .all()
        )
        for run in expired:
            if run.file_path:
                Path(run.file_path).unlink(missing_ok=True)
            db.delete(run)
        db.commit()
        return len(expired)

    def reload(self):
        """重新加载备份计划"""
        self.scheduler.remove_all_jobs()
        self._load_schedules()


# 全局实例
backup_scheduler = BackupScheduler()
