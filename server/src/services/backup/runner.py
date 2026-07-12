"""
备份运行器
对齐 BeeCount: SQLite VACUUM INTO + 附件 + AES-256 加密 + rclone 推送
"""

import os
import shutil
import subprocess
import json
import zipfile
from datetime import datetime
from pathlib import Path
from typing import Optional, List
from sqlalchemy.orm import Session
from ...config import settings
from ...models.sync import BackupRun, BackupRemote
from ...utils.time import utc_now


class BackupRunner:
    """备份运行器"""
    
    def __init__(self, data_dir: Optional[str] = None):
        self.data_dir = Path(data_dir or settings.DATA_DIR)
        self.backup_dir = self.data_dir / "backups"
        self.backup_dir.mkdir(parents=True, exist_ok=True)
    
    def run_backup(
        self,
        db: Session,
        user_id: str,
        schedule_id: Optional[str] = None,
        include_attachments: bool = True,
        encrypt: bool = False,
        password: Optional[str] = None,
        push_remotes: bool = False,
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
            
            # 3. 备份附件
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
                "created_at": utc_now().isoformat(),
                "user_id": user_id,
                "include_attachments": include_attachments,
                "encrypted": encrypt,
                "files": [f.name for f in staging_dir.iterdir()],
            }
            (staging_dir / "meta.json").write_text(json.dumps(meta, indent=2))
            
            # 5. 打包（加密或普通）
            if encrypt and password:
                archive_path = self._create_encrypted_zip(staging_dir, run.id, password)
            else:
                archive_path = self._create_tar_gz(staging_dir, run.id)
            
            # 6. 更新状态
            run.status = "completed"
            run.file_path = str(archive_path)
            run.file_size = archive_path.stat().st_size
            run.completed_at = utc_now()
            db.commit()
            
            # 7. 清理 staging
            shutil.rmtree(staging_dir, ignore_errors=True)
            
            # 8. 推送到远端
            if push_remotes:
                self._push_to_remotes(db, user_id, archive_path)
            
            # 9. 清理过期备份
            self._cleanup_old_backups(keep=10)
            
            return run
            
        except Exception as e:
            run.status = "failed"
            run.error_message = str(e)
            run.completed_at = utc_now()
            db.commit()
            raise
    
    def _create_tar_gz(self, staging_dir: Path, run_id: str) -> Path:
        """创建 tar.gz 压缩包"""
        archive_path = self.backup_dir / f"{run_id}.tar.gz"
        shutil.make_archive(
            str(archive_path).replace('.tar.gz', ''),
            'gztar',
            str(staging_dir),
        )
        return archive_path
    
    def _create_encrypted_zip(self, staging_dir: Path, run_id: str, password: str) -> Path:
        """创建 AES-256 加密的 zip 文件"""
        try:
            import pyzipper
            archive_path = self.backup_dir / f"{run_id}.zip"
            
            with pyzipper.AESZipFile(archive_path, 'w', compression=zipfile.ZIP_DEFLATED) as zf:
                zf.setpassword(password.encode())
                zf.setencryption(pyzipper.WZ_AES, nbits=256)
                
                for file_path in staging_dir.rglob('*'):
                    if file_path.is_file():
                        arcname = file_path.relative_to(staging_dir)
                        zf.write(file_path, arcname)
            
            return archive_path
        except ImportError:
            # pyzipper 不可用，回退到普通打包
            return self._create_tar_gz(staging_dir, run_id)
    
    def _push_to_remotes(self, db: Session, user_id: str, archive_path: Path):
        """推送到远端存储"""
        remotes = db.query(BackupRemote).filter(
            BackupRemote.user_id == user_id,
            BackupRemote.is_enabled == True,
        ).all()
        
        for remote in remotes:
            try:
                self._push_to_rclone(remote, archive_path)
            except Exception as e:
                print(f"[backup] Failed to push to {remote.name}: {e}")
    
    def _push_to_rclone(self, remote: BackupRemote, archive_path: Path):
        """使用 rclone 推送到远端"""
        config = json.loads(remote.config)
        remote_path = f"{remote.name}:{config.get('bucket', 'haypet-backups')}/{archive_path.name}"
        
        subprocess.run(
            ["rclone", "copyto", str(archive_path), remote_path, "--progress"],
            check=True,
            capture_output=True,
        )
    
    def _cleanup_old_backups(self, keep: int = 10):
        """清理过期备份"""
        backups = sorted(
            self.backup_dir.glob("*.*"),
            key=lambda f: f.stat().st_mtime,
            reverse=True,
        )
        for backup in backups[keep:]:
            if backup.name != "staging":
                backup.unlink(missing_ok=True)


# 全局实例
backup_runner = BackupRunner()
