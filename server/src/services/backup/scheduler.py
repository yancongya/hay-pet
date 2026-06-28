"""
备份调度器
对齐 BeeCount: APScheduler 定时任务
"""

import json
from datetime import datetime
from apscheduler.schedulers.background import BackgroundScheduler
from apscheduler.triggers.cron import CronTrigger
from sqlalchemy.orm import Session
from ...database import SessionLocal
from ...models.sync import BackupSchedule, BackupRun
from .runner import backup_runner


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
            schedules = db.query(BackupSchedule).filter(
                BackupSchedule.is_enabled == True
            ).all()
            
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
            schedule = db.query(BackupSchedule).filter(BackupSchedule.id == schedule_id).first()
            if not schedule or not schedule.is_enabled:
                return
            
            backup_runner.run_backup(
                db=db,
                user_id=user_id,
                schedule_id=schedule_id,
                include_attachments=True,
            )
        except Exception as e:
            print(f"[scheduler] Backup failed: {e}")
        finally:
            db.close()
    
    def reload(self):
        """重新加载备份计划"""
        self.scheduler.remove_all_jobs()
        self._load_schedules()


# 全局实例
backup_scheduler = BackupScheduler()
