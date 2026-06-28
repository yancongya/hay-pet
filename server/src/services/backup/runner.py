"""
备份运行器
对齐 BeeCount: SQLite VACUUM INTO + 附件 + tar/zip 打包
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
        include_attachments: bool = True,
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
            # 1. 创建 staging 目录
            staging_dir = self.backup_dir / "staging" / run.id
            staging_dir.mkdir(parents=True, exist_ok=True)
            
            # 2. 备份数据库
            db_path = str(self.data_dir / "haypet.db")
            db_file = staging_dir / "haypet.db"
            
            if os.path.exists(db_path):
                subprocess.run(
                    ["sqlite3", db_path, f".backup {db_file}"],
                    check=True,
                    capture_output=True,
                )
            
            # 3. 备份附件（头像、照片等）
            if include_attachments:
                attachments_dir = self.data_dir / "uploads"
                if attachments_dir.exists():
                    shutil.copytree(
                        attachments_dir,
                        staging_dir / "attachments",
                        dirs_exist_ok=True,
                    )
            
            # 4. 写 meta.json
            meta = {
                "version": "2.0",
                "created_at": datetime.utcnow().isoformat(),
                "user_id": user_id,
                "include_attachments": include_attachments,
                "files": [f.name for f in staging_dir.iterdir()],
            }
            (staging_dir / "meta.json").write_text(json.dumps(meta, indent=2))
            
            # 5. 打包成 tar.gz
            archive_path = self.backup_dir / f"{run.id}.tar.gz"
            shutil.make_archive(
                str(archive_path).replace('.tar.gz', ''),
                'gztar',
                str(staging_dir),
            )
            
            # 6. 更新状态
            run.status = "completed"
            run.file_path = str(archive_path)
            run.file_size = archive_path.stat().st_size
            run.completed_at = datetime.utcnow()
            db.commit()
            
            # 7. 清理 staging
            shutil.rmtree(staging_dir, ignore_errors=True)
            
            # 8. 清理过期备份（保留最近 10 个）
            self._cleanup_old_backups(keep=10)
            
            return run
            
        except Exception as e:
            run.status = "failed"
            run.error_message = str(e)
            run.completed_at = datetime.utcnow()
            db.commit()
            raise
    
    def _cleanup_old_backups(self, keep: int = 10):
        """清理过期备份"""
        backups = sorted(
            self.backup_dir.glob("*.tar.gz"),
            key=lambda f: f.stat().st_mtime,
            reverse=True,
        )
        for backup in backups[keep:]:
            backup.unlink(missing_ok=True)


# 全局实例
backup_runner = BackupRunner()
