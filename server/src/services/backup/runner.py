"""Authenticated snapshot creation, remote upload, and restore."""

from __future__ import annotations

import hashlib
import hmac
import json
import shutil
import sqlite3
import time
import zipfile
from pathlib import Path
from typing import Callable

import pyzipper
from sqlalchemy.orm import Session

from ...config import settings
from ...models.sync import BackupRemote, BackupRun
from ...utils.time import utc_now
from .remotes import RemoteClient, open_config, SUPPORTED_PROVIDERS

Progress = Callable[[str, int], None]


class BackupRunner:
    def __init__(self, data_dir: str | None = None, remote_factory=RemoteClient):
        self.data_dir = Path(data_dir or settings.DATA_DIR)
        self.backup_dir = self.data_dir / "backups"
        self.backup_dir.mkdir(parents=True, exist_ok=True)
        self.remote_factory = remote_factory

    def run_backup(
        self,
        db: Session,
        user_id: str,
        schedule_id: str | None = None,
        include_attachments: bool = True,
        encrypt: bool = True,
        password: str | None = None,
        push_remotes: bool = False,
        remote_ids: list[str] | None = None,
        progress: Progress | None = None,
    ) -> BackupRun:
        run = BackupRun(user_id=user_id, schedule_id=schedule_id, status="running")
        db.add(run)
        db.commit()
        db.refresh(run)
        staging = self.backup_dir / "staging" / run.id
        try:
            self._progress(progress, "snapshot", 10)
            staging.mkdir(parents=True, exist_ok=True)
            source_db = self.data_dir / "haypet.db"
            if source_db.exists():
                with (
                    sqlite3.connect(source_db) as source,
                    sqlite3.connect(staging / "haypet.db") as target,
                ):
                    source.backup(target)
            if include_attachments and (self.data_dir / "uploads").exists():
                shutil.copytree(
                    self.data_dir / "uploads",
                    staging / "attachments",
                    dirs_exist_ok=True,
                )
            manifest = self._manifest(staging, user_id, include_attachments, encrypt)
            (staging / "manifest.json").write_text(
                json.dumps(manifest, indent=2), encoding="utf-8"
            )
            self._progress(progress, "archive", 35)
            if encrypt:
                if not password:
                    raise ValueError("An encryption password is required")
                archive = self._encrypted_zip(staging, run.id, password)
            else:
                archive = self._zip(staging, run.id)
            run.file_path, run.file_size = str(archive), archive.stat().st_size
            if push_remotes or remote_ids:
                self.push_run(db, run, remote_ids=remote_ids, progress=progress)
            run.status, run.completed_at = "completed", utc_now()
            db.commit()
            self._progress(progress, "completed", 100)
            self._cleanup_old_backups()
            return run
        except Exception as exc:
            run.status, run.error_message, run.completed_at = (
                "failed",
                str(exc),
                utc_now(),
            )
            db.commit()
            raise
        finally:
            shutil.rmtree(staging, ignore_errors=True)

    def push_run(
        self,
        db: Session,
        run: BackupRun,
        remote_ids: list[str] | None = None,
        progress: Progress | None = None,
        attempts: int = 3,
    ) -> list[dict]:
        query = db.query(BackupRemote).filter(
            BackupRemote.user_id == run.user_id, BackupRemote.is_enabled.is_(True),
            BackupRemote.provider.in_(SUPPORTED_PROVIDERS),
        )
        if remote_ids is not None:
            query = query.filter(BackupRemote.id.in_(remote_ids))
        archive = Path(run.file_path or "")
        if not archive.is_file():
            raise FileNotFoundError("Backup archive is unavailable")
        remotes = query.all()
        if remote_ids is not None and set(remote_ids) != {remote.id for remote in remotes}:
            raise ValueError('Requested backup remote is unavailable or retired')
        results = []
        for remote in remotes:
            client = self.remote_factory(remote.provider, open_config(remote.config))
            for attempt in range(1, attempts + 1):
                try:
                    client.upload(
                        archive,
                        archive.name,
                        lambda sent, total: self._progress(
                            progress,
                            f"upload:{remote.id}",
                            40 + int(55 * sent / max(total, 1)),
                        ),
                    )
                    results.append(
                        {
                            "remote_id": remote.id,
                            "object_name": archive.name,
                            "status": "completed",
                            "attempts": attempt,
                        }
                    )
                    break
                except Exception as exc:
                    if attempt == attempts:
                        results.append(
                            {
                                "remote_id": remote.id,
                                "object_name": archive.name,
                                "status": "failed",
                                "attempts": attempt,
                                "error": str(exc),
                            }
                        )
                        raise
                    time.sleep(0.05 * (2 ** (attempt - 1)))
        return results

    def restore(self, archive: Path, user_id: str, password: str | None = None) -> dict:
        staging = self.backup_dir / "restore" / archive.stem
        shutil.rmtree(staging, ignore_errors=True)
        staging.mkdir(parents=True)
        try:
            if password:
                with pyzipper.AESZipFile(archive) as zf:
                    zf.setpassword(password.encode())
                    self._safe_extract(zf, staging)
            else:
                with zipfile.ZipFile(archive) as zf:
                    self._safe_extract(zf, staging)
            manifest = json.loads((staging / "manifest.json").read_text())
            signature = manifest.pop("signature", "")
            expected = hmac.new(
                self._auth_key(),
                json.dumps(manifest, sort_keys=True).encode(),
                hashlib.sha256,
            ).hexdigest()
            if (
                not hmac.compare_digest(signature, expected)
                or manifest.get("user_id") != user_id
            ):
                raise ValueError("Snapshot authentication failed")
            for item in manifest["files"]:
                path = staging / item["path"]
                if not path.is_file() or self._sha256(path) != item["sha256"]:
                    raise ValueError(f"Snapshot integrity failed: {item['path']}")
            if (staging / "haypet.db").exists():
                current = self.data_dir / "haypet.db"
                if current.exists():
                    shutil.copy2(
                        current,
                        self.backup_dir
                        / f"pre-restore-{utc_now().strftime('%Y%m%d%H%M%S')}.db",
                    )
                shutil.copy2(staging / "haypet.db", current)
            if (staging / "attachments").exists():
                shutil.copytree(
                    staging / "attachments",
                    self.data_dir / "uploads",
                    dirs_exist_ok=True,
                )
            return {
                "status": "completed",
                "created_at": manifest["created_at"],
                "files": len(manifest["files"]),
            }
        finally:
            shutil.rmtree(staging, ignore_errors=True)

    def _manifest(
        self, staging: Path, user_id: str, attachments: bool, encrypted: bool
    ) -> dict:
        data = {
            "version": 3,
            "scope": "instance",
            "created_at": utc_now().isoformat(),
            "user_id": user_id,
            "include_attachments": attachments,
            "encrypted": encrypted,
            "files": [
                {
                    "path": str(p.relative_to(staging)),
                    "size": p.stat().st_size,
                    "sha256": self._sha256(p),
                }
                for p in sorted(staging.rglob("*"))
                if p.is_file()
            ],
        }
        data["signature"] = hmac.new(
            self._auth_key(), json.dumps(data, sort_keys=True).encode(), hashlib.sha256
        ).hexdigest()
        return data

    def _auth_key(self) -> bytes:
        return hashlib.sha256(
            (settings.JWT_SECRET + ":backup-snapshot").encode()
        ).digest()

    @staticmethod
    def _sha256(path: Path) -> str:
        digest = hashlib.sha256()
        with path.open("rb") as stream:
            for chunk in iter(lambda: stream.read(1024 * 1024), b""):
                digest.update(chunk)
        return digest.hexdigest()

    def _zip(self, staging: Path, run_id: str) -> Path:
        target = self.backup_dir / f"{run_id}.zip"
        with zipfile.ZipFile(target, "w", zipfile.ZIP_DEFLATED) as zf:
            for path in staging.rglob("*"):
                if path.is_file():
                    zf.write(path, path.relative_to(staging))
        return target

    def _encrypted_zip(self, staging: Path, run_id: str, password: str) -> Path:
        target = self.backup_dir / f"{run_id}.aes.zip"
        with pyzipper.AESZipFile(
            target, "w", compression=zipfile.ZIP_DEFLATED, encryption=pyzipper.WZ_AES
        ) as zf:
            zf.setpassword(password.encode())
            zf.setencryption(pyzipper.WZ_AES, nbits=256)
            for path in staging.rglob("*"):
                if path.is_file():
                    zf.write(path, path.relative_to(staging))
        return target

    @staticmethod
    def _safe_extract(zf, destination: Path) -> None:
        root = destination.resolve()
        for name in zf.namelist():
            if not (root / name).resolve().is_relative_to(root):
                raise ValueError("Unsafe snapshot path")
        zf.extractall(destination)

    @staticmethod
    def _progress(callback: Progress | None, stage: str, percent: int) -> None:
        if callback:
            callback(stage, percent)

    def _cleanup_old_backups(self, keep: int = 10) -> None:
        files = sorted(
            (p for p in self.backup_dir.glob("*.zip") if p.is_file()),
            key=lambda p: p.stat().st_mtime,
            reverse=True,
        )
        for path in files[keep:]:
            path.unlink(missing_ok=True)


backup_runner = BackupRunner()
