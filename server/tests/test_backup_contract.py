import sqlite3
from datetime import timedelta
from pathlib import Path

import httpx
import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker

from src.database import Base
from src.models.sync import BackupRemote, BackupRun, BackupSchedule
from src.models.user import User
from src.services.backup.remotes import RemoteClient, open_config, seal_config
from src.services.backup.runner import BackupRunner
from src.services.backup.scheduler import BackupScheduler
from src.utils.time import utc_now
from src.main import app


def test_non_admin_cannot_access_instance_backups():
    client = TestClient(app)
    client.post(
        "/api/v1/auth/register",
        json={
            "username": "initial-backup-admin",
            "email": "initial-backup-admin@example.test",
            "password": "password123",
        },
    )
    registration = client.post(
        "/api/v1/auth/register",
        json={
            "username": "ordinary-backup-user",
            "email": "ordinary-backup-user@example.test",
            "password": "password123",
        },
    )
    token = registration.json()["access_token"]
    response = client.get(
        "/api/v1/admin/backup/runs",
        headers={"Authorization": f"Bearer {token}"},
    )
    assert response.status_code == 403
    assert "administrator" in response.json()["detail"]


@pytest.mark.parametrize(
    "provider,config,method,path",
    [
        (
            "webdav",
            {
                "url": "https://dav.test/root",
                "username": "u",
                "password": "p",
                "path": "snapshots",
            },
            "PUT",
            "/root/snapshots/a.zip",
        ),
        (
            "s3",
            {
                "endpoint": "https://s3.test",
                "region": "local",
                "bucket": "bucket",
                "access_key": "key",
                "secret_key": "secret",
            },
            "PUT",
            "/bucket/haypet-backups/a.zip",
        ),
        (
            "supabase",
            {
                "url": "https://project.test",
                "bucket": "bucket",
                "service_key": "service",
            },
            "POST",
            "/storage/v1/object/bucket/haypet-backups/a.zip",
        ),
    ],
)
def test_remote_upload_contract(tmp_path, provider, config, method, path):
    seen = []

    def handler(request: httpx.Request):
        seen.append(request)
        return httpx.Response(200, request=request)

    source = tmp_path / "a.zip"
    source.write_bytes(b"snapshot")
    client = httpx.Client(transport=httpx.MockTransport(handler))
    RemoteClient(provider, config, client).upload(source, "a.zip")
    assert seen[0].method == method
    assert seen[0].url.path == path
    assert seen[0].read() == b"snapshot"
    if provider == "s3":
        assert seen[0].headers["Authorization"].startswith("AWS4-HMAC-SHA256")
    if provider == "supabase":
        assert seen[0].headers["apikey"] == "service"


def test_remote_config_is_encrypted_and_redactable():
    value = seal_config({"password": "not-plaintext", "url": "https://dav.test"})
    assert value.startswith("enc:v1:") and "not-plaintext" not in value
    assert open_config(value)["password"] == "not-plaintext"


def test_encrypted_snapshot_restore_and_identity_check(tmp_path, monkeypatch):
    monkeypatch.setattr("src.services.backup.runner.settings.JWT_SECRET", "test-secret")
    data = tmp_path / "data"
    data.mkdir()
    with sqlite3.connect(data / "haypet.db") as db:
        db.execute("create table marker(value text)")
        db.execute("insert into marker values ('before')")
    engine = create_engine(f"sqlite:///{tmp_path / 'runs.db'}")
    Base.metadata.create_all(engine)
    session = sessionmaker(bind=engine)()
    user = User(
        username="backup-user", email="backup@example.test", hashed_password="x"
    )
    session.add(user)
    session.commit()
    session.refresh(user)
    runner = BackupRunner(str(data))
    run = runner.run_backup(session, user.id, encrypt=True, password="strong-password")
    with sqlite3.connect(data / "haypet.db") as db:
        db.execute("update marker set value='after'")
        db.commit()
    assert (
        runner.restore(Path(run.file_path), user.id, "strong-password")["status"]
        == "completed"
    )
    with sqlite3.connect(data / "haypet.db") as db:
        assert db.execute("select value from marker").fetchone()[0] == "before"
    with pytest.raises(ValueError, match="authentication"):
        runner.restore(Path(run.file_path), "different-user", "strong-password")


def test_remote_upload_retries(tmp_path):
    attempts = 0

    class FakeRemote:
        def __init__(self, *_):
            pass

        def upload(self, *_args):
            nonlocal attempts
            attempts += 1
            if attempts < 3:
                raise OSError("temporary")

    data = tmp_path / "data"
    (data / "backups").mkdir(parents=True)
    archive = data / "backups" / "run.zip"
    archive.write_bytes(b"x")
    engine = create_engine(f"sqlite:///{tmp_path / 'runs.db'}")
    Base.metadata.create_all(engine)
    session = sessionmaker(bind=engine)()
    user = User(username="retry-user", email="retry@example.test", hashed_password="x")
    session.add(user)
    session.commit()
    session.refresh(user)
    remote = BackupRemote(
        user_id=user.id,
        name="fake",
        provider="webdav",
        config=seal_config({"url": "https://x", "username": "u", "password": "p"}),
    )
    session.add(remote)
    session.commit()
    from src.models.sync import BackupRun

    run = BackupRun(user_id=user.id, status="completed", file_path=str(archive))
    session.add(run)
    session.commit()
    result = BackupRunner(str(data), remote_factory=FakeRemote).push_run(session, run)
    assert attempts == 3 and result[0]["attempts"] == 3


def test_schedule_retention_removes_expired_archive_and_run(tmp_path):
    engine = create_engine(f"sqlite:///{tmp_path / 'runs.db'}")
    Base.metadata.create_all(engine)
    session = sessionmaker(bind=engine)()
    user = User(
        username="retention-user", email="retention@example.test", hashed_password="x"
    )
    session.add(user)
    session.commit()
    session.refresh(user)
    schedule = BackupSchedule(
        user_id=user.id,
        name="retention",
        cron_expression="0 4 * * *",
        retention_days=7,
    )
    session.add(schedule)
    session.commit()
    session.refresh(schedule)
    expired_archive = tmp_path / "expired.zip"
    expired_archive.write_bytes(b"old")
    session.add(
        BackupRun(
            user_id=user.id,
            schedule_id=schedule.id,
            status="completed",
            file_path=str(expired_archive),
            started_at=utc_now() - timedelta(days=8),
        )
    )
    session.commit()

    assert BackupScheduler._cleanup_schedule_runs(session, schedule) == 1
    assert not expired_archive.exists()
    assert session.query(BackupRun).count() == 0
