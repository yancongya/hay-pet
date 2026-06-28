"""
备份运行器
对齐 BeeCount: SQLite VACUUM INTO + tar/zip 打包
"""

import os
import shutil
import subprocess
import json
from datetime import datetime
from pathlib import Path
from typing import Optional
from sqlalchemy.orm import Session
from ...models.sync import BackupRun


class BackupRunner:
    """备份运行器"""
    
    def __init__(self, data_dir: str = "/data"):
        self.data_dir = Path(data_dir)
        self.backup_dir = self.data_dir / "backups"
        self.backup_dir.mkdir(parents=True, exist_ok=True)
    
    def run_backup(
        self,
        db: Session,
        user_id: str,
        schedule_id: Optional[str] = None,
        db_path: str = None,
    ) -> BackupRun:
        """执行备份"""
        # 创建备份记录
        run = BackupRun(
            user_id=user_id,
            schedule_id=schedule_id,
            status="running",
        )
        db.add(run)
        db.commit()
        
        try:
            # 1. VACUUM INTO
            staging_dir = self.backup_dir / "staging" / run.id
            staging_dir.mkdir(parents=True, exist_ok=True)
            
            db_file = staging_dir / "haypet.db"
            if db_path is None:
                db_path = str(self.data_dir / "haypet.db")
            
            # 使用 sqlite3 .backup
            subprocess.run(
                ["sqlite3", db_path, f".backup {db_file}"],
                check=True,
                capture_output=True,
            )
            
            # 2. 打包
            archive_path = self.backup_dir / f"{run.id}.tar.gz"
            shutil.make_archive(
                str(archive_path).replace('.tar.gz', ''),
                'gztar',
                str(staging_dir),
            )
            
            # 3. 更新状态
            run.status = "completed"
            run.file_path = str(archive_path)
            run.file_size = archive_path.stat().st_size
            run.completed_at = datetime.utcnow()
            db.commit()
            
            # 4. 清理 staging
            shutil.rmtree(staging_dir, ignore_errors=True)
            
            return run
            
        except Exception as e:
            run.status = "failed"
            run.error_message = str(e)
            run.completed_at = datetime.utcnow()
            db.commit()
            raise


# 全局实例
backup_runner = BackupRunner()
