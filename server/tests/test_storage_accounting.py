"""JWT/API contracts against disposable databases and owned upload directories."""

from contextlib import contextmanager
from datetime import datetime
import hashlib
import io
import json
import os
from pathlib import Path
from tempfile import TemporaryDirectory
from types import SimpleNamespace
from uuid import uuid4

from fastapi.testclient import TestClient
from PIL import Image
import pytest
from sqlalchemy import event, select, text

from src.config import settings
from src.database import get_db
from src.main import app
from src.models.device import Device
from src.models.mcp_log import MCPCallLog
from src.models.pat import PersonalAccessToken
from src.models.pet import Pet
from src.models.pet_config import UserPetConfigOverride
from src.models.photo import Photo
from src.models.sync import BackupRemote, BackupRun, BackupSchedule, SyncChange, SyncCursor
from src.models.user import User
from src.models.user_tag import UserTag
from src.services import storage_accounting as accounting


@contextmanager
def _db():
    source = app.dependency_overrides[get_db]()
    try:
        yield next(source)
    finally:
        source.close()


def _register(client):
    identity = uuid4().hex
    response = client.post("/api/v1/auth/register", json={
        "username": f"storage_{identity}", "email": f"{identity}@example.com",
        "password": "test123456",
    })
    assert response.status_code == 200, response.text
    body = response.json()
    return SimpleNamespace(headers={"Authorization": f"Bearer {body['access_token']}"}, user=body["user"])


@pytest.fixture
def api(tmp_path, monkeypatch, isolated_test_db):
    with TemporaryDirectory(prefix="storage-files-", dir=tmp_path) as directory:
        monkeypatch.setattr(settings, "DATA_DIR", Path(directory))
        client = TestClient(app)
        try:
            account = _register(client)
            yield SimpleNamespace(client=client, root=Path(directory), headers=account.headers, user=account.user)
        finally:
            client.close()


def _pet(api, **fields):
    response = api.client.post("/api/v1/pets", headers=api.headers,
                               json={"name": "Storage test", "type": "cat", **fields})
    assert response.status_code == 200, response.text
    return response.json()


def _upload(api, pet, content=b"123456789", *, filename="lesson.mp3", mime="audio/mpeg"):
    response = api.client.post(f"/api/v1/pets/{pet['id']}/media/upload", headers=api.headers,
                               files={"file": (filename, content, mime)})
    assert response.status_code == 200, response.text
    return response.json()


def _photo(api, pet, upload=None, **fields):
    data = {"name": "Media", "url": "https://example.com/external.mp3", "type": "audio"}
    if upload:
        data.update({key: upload[key] for key in ("url", "storage_key", "size_bytes")})
    response = api.client.post(f"/api/v1/pets/{pet['id']}/photos", headers=api.headers, json={**data, **fields})
    assert response.status_code == 200, response.text
    return response.json()


def _stats(api):
    response = api.client.get("/api/v1/storage/me", headers=api.headers)
    assert response.status_code == 200, response.text
    return response.json()


def _write(api, key, content):
    path = api.root / "uploads" / key
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(content)
    return path


def _serialized(payload):
    return len(json.dumps(dict(payload), default=str, ensure_ascii=False).encode("utf-8"))


def _assert_totals(stats):
    assert stats["schema_version"] == 2
    assert stats["total_bytes"] == stats["structured_bytes"] + stats["media_bytes"] + stats["pending_upload_bytes"]
    assert stats["structured_bytes"] == stats["account_structured_bytes"] + sum(p["structured_bytes"] for p in stats["pets"])
    assert stats["account_structured_bytes"] == sum(c["bytes"] for c in stats["categories"].values())
    assert stats["media_bytes"] == stats["unassigned_media_bytes"] + sum(p["media_bytes"] for p in stats["pets"])
    assert stats["media_file_count"] == stats["unassigned_media_file_count"] + sum(p["media_file_count"] for p in stats["pets"])
    assert stats["accounting_basis"] == "logical_utf8_json_rows_and_actual_file_lengths"
    assert stats["coverage"]["measurement_complete_scope"] == "declared_coverage_only"
    for pet in stats["pets"]:
        assert pet["schema_version"] == 2
        assert pet["structured_bytes"] == pet["record_bytes"] + pet["metadata_bytes"]
        assert pet["total_bytes"] == pet["structured_bytes"] + pet["media_bytes"]
        assert pet["total_bytes"] == sum(c["bytes"] for c in pet["categories"].values())
        assert pet["categories"]["media"]["file_bytes"] == pet["media_bytes"]


def test_actual_bytes_utf8_serialization_and_mapped_metadata_column(api):
    pet = _pet(api, name="\u5c0f\u7eff")
    weight = api.client.post(f"/api/v1/pets/{pet['id']}/weights", headers=api.headers,
                             json={"weight": 43, "unit": "g", "date": "2026-07-12"})
    assert weight.status_code == 200
    photo = _photo(api, pet, _upload(api, pet), metadata={"label": "\u4e2d\u6587"})
    stats = _stats(api)
    assert stats["pet_count"] == stats["record_count"] == stats["media_count"] == 1
    assert stats["media_bytes"] == 9 and stats["media_file_count"] == 1
    assert stats["measurement_complete"] is True and stats["warnings"] == []
    assert stats["latest_sync_at"] is not None
    measured = stats["pets"][0]
    with _db() as db:
        raw_photo = db.execute(select(Photo.__table__).where(Photo.id == photo["id"])).mappings().one()
        raw_pet = db.execute(select(Pet.__table__).where(Pet.id == pet["id"])).mappings().one()
        assert measured["categories"]["media"]["metadata_bytes"] == _serialized(raw_photo)
        assert measured["categories"]["profile"]["bytes"] == _serialized(raw_pet)
    individual = api.client.get(f"/api/v1/storage/pets/{pet['id']}", headers=api.headers)
    assert individual.status_code == 200 and individual.json() == measured
    _assert_totals(stats)


def test_permissions_and_admin_pagination_only_measure_page_accounts(api, monkeypatch):
    pet = _pet(api)
    member = _register(api.client)
    assert api.client.get("/api/v1/storage/me").status_code == 401
    assert api.client.get("/api/v1/storage/me", headers={"Authorization": "Bearer demo-token"}).status_code == 401
    assert api.client.get(f"/api/v1/storage/pets/{pet['id']}", headers=member.headers).status_code == 404
    assert api.client.get("/api/v1/admin/storage/accounts", headers=member.headers).status_code == 403
    for query in ("page=0", "page_size=0", "page_size=101"):
        assert api.client.get(f"/api/v1/admin/storage/accounts?{query}", headers=api.headers).status_code == 422
    from src.api import storage_stats
    measured = []
    original = storage_stats.account_storage_stats

    def track(db, user):
        measured.append(user.id)
        return original(db, user)

    monkeypatch.setattr(storage_stats, "account_storage_stats", track)
    pages = []
    for page in (1, 2, 3):
        response = api.client.get(f"/api/v1/admin/storage/accounts?page={page}&page_size=1", headers=api.headers)
        assert response.status_code == 200
        body = response.json()
        assert body["total"] == 2 and body["page"] == page and body["page_size"] == 1
        pages.extend(body["items"])
    assert len(pages) == len(measured) == 2
    assert set(measured) == {api.user["id"], member.user["id"]}


def test_duplicate_pointers_and_external_media_never_use_declared_size(api):
    pet = _pet(api)
    uploaded = _upload(api, pet, b"actual")
    _photo(api, pet, uploaded, size_bytes=999999)
    _photo(api, pet, uploaded, size_bytes=1)
    _photo(api, pet, size_bytes=777777)
    stats = _stats(api)
    assert stats["media_count"] == 3
    assert stats["media_file_count"] == 1 and stats["media_bytes"] == 6
    assert stats["measurement_complete"] is True
    _assert_totals(stats)


@pytest.mark.parametrize("source", ["photo", "profile", "config"])
def test_missing_canonical_references_have_zero_bytes_and_integrity_warning(api, source):
    pet = _pet(api)
    key = f"accounts/{api.user['id']}/{uuid4().hex}.png"
    if source == "photo":
        _photo(api, pet, url=f"/uploads/{key}", storage_key=key, size_bytes=555555)
    elif source == "profile":
        assert api.client.patch(f"/api/v1/pets/{pet['id']}", headers=api.headers,
                                json={"avatar_url": f"/uploads/{key}"}).status_code == 200
    else:
        with _db() as db:
            db.add(UserPetConfigOverride(user_id=api.user["id"], config_json={"avatar_presets": [{"asset": f"/uploads/{key}"}]}))
            db.commit()
    stats = _stats(api)
    assert stats["media_bytes"] == stats["media_file_count"] == 0
    assert stats["measurement_complete"] is False
    assert "missing_media_reference" in stats["warnings"]
    _assert_totals(stats)


def test_thumbnails_unlinked_uploads_profiles_and_audio_without_photo_rows(api):
    pet = _pet(api)
    image = io.BytesIO()
    Image.new("RGB", (12, 10), color="red").save(image, format="PNG")
    uploaded = _upload(api, pet, image.getvalue(), filename="cover.png", mime="image/png")
    audio = _upload(api, pet, b"audio-only")
    cover = _upload(api, pet, b"unlinked-upload")
    assert api.client.patch(f"/api/v1/pets/{pet['id']}", headers=api.headers,
                            json={"avatar_url": uploaded["url"], "cover_url": cover["url"]}).status_code == 200
    response = api.client.post(f"/api/v1/pets/{pet['id']}/events", headers=api.headers, json={
        "record_type": "training", "description": "Audio", "date": "2026-07-12", "metadata": {"audio_url": audio["url"]},
    })
    assert response.status_code == 200
    expected = sum(path.stat().st_size for path in (api.root / "uploads" / api.user["id"] / pet["id"]).iterdir())
    stats = _stats(api)
    assert stats["media_count"] == 0
    assert stats["media_file_count"] == 4 and stats["media_bytes"] == expected
    assert stats["unassigned_media_bytes"] == 0 and stats["measurement_complete"] is True
    _assert_totals(stats)


def test_account_assets_deduplicate_across_pets_and_charge_unassigned(api):
    first, second = _pet(api), _pet(api)
    shared = f"accounts/{api.user['id']}/{uuid4().hex}.mp3"
    thumb = f"accounts/{api.user['id']}/{uuid4().hex}.thumb.jpg"
    avatar = f"defaults/accounts/{api.user['id']}/{uuid4().hex}.png"
    unlinked = f"accounts/{api.user['id']}/{uuid4().hex}.mp3"
    for key, content in ((shared, b"shared"), (thumb, b"thumb"), (avatar, b"avatar"), (unlinked, b"unlinked")):
        _write(api, key, content)
    for pet in (first, second):
        _photo(api, pet, url=f"/uploads/{shared}", storage_key=shared,
               metadata={"thumbnail_storage_key": thumb, "thumbnail_url": f"/uploads/{thumb}"})
    assert api.client.patch(f"/api/v1/pets/{second['id']}", headers=api.headers,
                            json={"avatar_url": f"/uploads/{avatar}"}).status_code == 200
    global_key = f"defaults/global/{uuid4().hex}.png"
    _write(api, global_key, b"global-is-not-account-owned")
    assert api.client.patch(f"/api/v1/pets/{first['id']}", headers=api.headers,
                            json={"avatar_url": f"/uploads/{global_key}"}).status_code == 200
    stats = _stats(api)
    assert stats["media_bytes"] == 25 and stats["media_file_count"] == 4
    assert stats["unassigned_media_bytes"] == 8 and stats["measurement_complete"] is True
    _assert_totals(stats)
    for pet in stats["pets"]:
        assert api.client.get(f"/api/v1/storage/pets/{pet['pet_id']}", headers=api.headers).json() == pet


def test_deleted_pet_files_remain_owned_and_unassigned(api):
    pet = _pet(api)
    upload = _upload(api, pet, b"retained-media")
    _photo(api, pet, upload)
    assert api.client.delete(f"/api/v1/pets/{pet['id']}", headers=api.headers).status_code == 200
    stats = _stats(api)
    assert stats["pets"] == [] and stats["media_count"] == 0
    assert stats["media_bytes"] == stats["unassigned_media_bytes"] == 14
    assert stats["media_file_count"] == 1 and stats["measurement_complete"] is True
    assert (api.root / "uploads" / upload["storage_key"]).read_bytes() == b"retained-media"
    other = _register(api.client)
    assert api.client.get("/api/v1/storage/me", headers=other.headers).json()["media_bytes"] == 0
    assert api.client.get(f"/api/v1/storage/pets/{pet['id']}", headers=other.headers).status_code == 404
    _assert_totals(stats)


@pytest.mark.parametrize("attack", ["traversal", "absolute", "foreign", "encoded", "backslash"])
def test_unsafe_metadata_never_opens_foreign_or_external_files(api, monkeypatch, attack):
    pet = _pet(api)
    foreign = _register(api.client)
    foreign_key = f"accounts/{foreign.user['id']}/{uuid4().hex}.mp3"
    _write(api, foreign_key, b"private-foreign-content")
    outside = api.root / "private.txt"
    outside.write_bytes(b"not-an-upload")
    paths = {"traversal": "../private.txt", "absolute": str(outside), "foreign": foreign_key,
             "encoded": "%2e%2e/private.txt", "backslash": "..\\private.txt"}
    _photo(api, pet, storage_key=paths[attack], url=f"/uploads/{paths[attack]}", size_bytes=100000)
    opened = []
    original = os.open

    def guarded(path, *args, **kwargs):
        opened.append(os.fspath(path))
        return original(path, *args, **kwargs)

    monkeypatch.setattr(os, "open", guarded)
    monkeypatch.setattr(os, "supports_dir_fd", os.supports_dir_fd | {guarded})
    stats = _stats(api)
    assert stats["media_bytes"] == stats["media_file_count"] == 0
    assert stats["measurement_complete"] is False and stats["warnings"]
    assert foreign.user["id"] not in opened and "private.txt" not in opened and str(outside) not in opened
    assert "private-foreign-content" not in json.dumps(stats)


@pytest.mark.parametrize("attack", ["file_symlink", "directory_symlink", "root_symlink", "hardlink", "fifo"])
def test_links_and_special_files_are_not_followed(api, attack):
    pet = _pet(api)
    target_dir = api.root / "private"
    target_dir.mkdir()
    outside = target_dir / "private.mp3"
    outside.write_bytes(b"outside-content")
    key = f"{api.user['id']}/{pet['id']}/private.mp3"
    path = api.root / "uploads" / key
    if attack == "root_symlink":
        (api.root / "uploads").symlink_to(target_dir, target_is_directory=True)
    elif attack == "directory_symlink":
        path.parent.parent.mkdir(parents=True)
        path.parent.symlink_to(target_dir, target_is_directory=True)
    else:
        path.parent.mkdir(parents=True)
        if attack == "file_symlink":
            path.symlink_to(outside)
        elif attack == "hardlink":
            os.link(outside, path)
        else:
            os.mkfifo(path)
    _photo(api, pet, storage_key=key, url=f"/uploads/{key}", size_bytes=100000)
    stats = _stats(api)
    assert stats["media_bytes"] == stats["media_file_count"] == 0
    assert stats["measurement_complete"] is False and stats["warnings"]


def test_unknown_namespace_is_not_opened_without_deletion_proof(api, monkeypatch):
    unknown = uuid4().hex
    _write(api, f"{api.user['id']}/{unknown}/orphan.mp3", b"ambiguous")
    original = os.open

    def guarded(path, *args, **kwargs):
        assert os.fspath(path) != unknown
        return original(path, *args, **kwargs)

    with monkeypatch.context() as patch:
        patch.setattr(os, "open", guarded)
        patch.setattr(os, "supports_dir_fd", os.supports_dir_fd | {guarded})
        stats = _stats(api)
    assert stats["media_bytes"] == 0 and stats["measurement_complete"] is False
    assert "unverified_media_ownership" in stats["warnings"]


def test_unreadable_and_racing_files_are_not_reported_as_exact(api, monkeypatch):
    pet = _pet(api)
    _upload(api, pet, b"readable")
    _write(api, f"{api.user['id']}/{pet['id']}/denied.mp3", b"unreadable")
    _write(api, f"{api.user['id']}/{pet['id']}/vanished.mp3", b"racing")
    original = os.open

    def guarded(path, *args, **kwargs):
        if os.fspath(path) == "denied.mp3":
            raise PermissionError("must-not-expose-private-path")
        if os.fspath(path) == "vanished.mp3":
            raise FileNotFoundError("concurrent removal")
        return original(path, *args, **kwargs)

    monkeypatch.setattr(os, "open", guarded)
    monkeypatch.setattr(os, "supports_dir_fd", os.supports_dir_fd | {guarded})
    stats = _stats(api)
    assert stats["media_bytes"] == 8 and stats["measurement_complete"] is False
    assert {"unsafe_or_unreadable_file", "inventory_changed"} <= set(stats["warnings"])
    assert "must-not-expose" not in json.dumps(stats)


def test_corrupt_metadata_and_config_preserve_readable_file_bytes(api):
    pet = _pet(api)
    photo = _photo(api, pet, _upload(api, pet, b"measurable"))
    with _db() as db:
        table = Photo.__table__
        db.execute(table.update().where(table.c.id == photo["id"]).values({table.c.metadata: "{broken"}))
        db.add(UserPetConfigOverride(user_id=api.user["id"], config_json={}))
        db.commit()
        db.execute(text("UPDATE user_pet_config_overrides SET config_json = :value WHERE user_id = :owner"),
                   {"value": "{broken", "owner": api.user["id"]})
        db.commit()
    stats = _stats(api)
    assert stats["media_bytes"] == 10 and stats["media_count"] == 1
    assert stats["measurement_complete"] is False and "invalid_structured_json" in stats["warnings"]
    _assert_totals(stats)


def test_account_only_models_count_once_and_exclude_credentials(api):
    baseline = _stats(api)
    assert baseline["pets"] == [] and baseline["structured_bytes"] > 0
    owner = api.user["id"]
    stamp = datetime(2026, 7, 12, 12)
    with _db() as db:
        db.add_all([
            Device(user_id=owner, name="test", platform="web", last_seen_at=stamp),
            UserTag(user_id=owner, name="tag", normalized_name="tag", scope="event"),
            UserPetConfigOverride(user_id=owner, config_json={"avatar_presets": []}),
            SyncCursor(user_id=owner),
            SyncChange(user_id=owner, entity_type="settings", entity_id="language", action="update",
                       data='{"language":"en"}', updated_at=stamp, change_id=1),
            PersonalAccessToken(user_id=owner, name="test", token_hash="secret-token-hash", prefix="hpmcp_", scopes="[]"),
            MCPCallLog(user_id=owner, tool_name="test", status="ok", args_summary="secret-arguments"),
            BackupRemote(user_id=owner, name="test", provider="webdav", config='{"password":"secret-password"}'),
            BackupSchedule(user_id=owner, name="test", cron_expression="0 0 * * *"),
            BackupRun(user_id=owner, status="failed", error_message="secret-error"),
        ])
        db.commit()
    stats = _stats(api)
    assert stats["structured_bytes"] > baseline["structured_bytes"]
    assert stats["latest_sync_at"] == "2026-07-12T12:00:00"
    assert all(category["count"] == 1 for category in stats["categories"].values())
    expected = 0
    with _db() as db:
        for _, model in accounting.ACCOUNT_MODELS:
            row = dict(db.execute(select(model.__table__)).mappings().one())
            for key in accounting.EXCLUDED_COLUMNS.get(model, ()):
                row.pop(key)
            expected += _serialized(row)
        db.execute(PersonalAccessToken.__table__.update().values(token_hash="x" * 10000))
        db.execute(BackupRemote.__table__.update().values(config="x" * 10000))
        db.execute(MCPCallLog.__table__.update().values(args_summary="x" * 10000))
        db.execute(BackupRun.__table__.update().values(error_message="x" * 10000))
        db.execute(User.__table__.update().values(hashed_password="x" * 10000, updated_at=User.__table__.c.updated_at))
        db.commit()
    assert stats["structured_bytes"] == expected
    assert _stats(api)["structured_bytes"] == expected
    assert "secret-" not in json.dumps(stats)
    assert stats["record_count"] == stats["media_count"] == stats["media_bytes"] == 0
    assert stats["coverage"]["excluded_columns"]["users"] == ["hashed_password"]
    _assert_totals(stats)


def test_pending_payloads_are_separate_from_published_files(api):
    pet = _pet(api)
    content = b"pending-chunk"
    base = f"/api/v1/pets/{pet['id']}/media/upload-sessions"
    response = api.client.post(base, headers=api.headers, json={
        "filename": "pending.mp3", "content_type": "audio/mpeg", "size_bytes": len(content),
        "upload_key": hashlib.sha256(content).hexdigest(), "sha256": hashlib.sha256(content).hexdigest(),
    })
    assert response.status_code == 200, response.text
    session_id = response.json()["id"]
    assert api.client.put(f"{base}/{session_id}/chunks/0", headers=api.headers, content=content).status_code == 200
    stats = _stats(api)
    assert stats["media_bytes"] == 0 and stats["pending_upload_bytes"] == len(content)
    assert stats["pending_upload_file_count"] == 1 and stats["measurement_complete"] is True
    _assert_totals(stats)
    response = api.client.post(f"{base}/{session_id}/complete", headers=api.headers)
    assert response.status_code == 200, response.text
    stats = _stats(api)
    assert stats["pending_upload_bytes"] == stats["pending_upload_file_count"] == 0
    assert stats["media_bytes"] == len(content) and stats["media_count"] == 0
    _assert_totals(stats)


def test_pending_staging_deleted_pet_and_symlink(api):
    pet = _pet(api)
    session = api.root / "upload-sessions" / api.user["id"] / pet["id"] / "session1"
    staging = session / "processing"
    staging.mkdir(parents=True)
    (session / "0.part").write_bytes(b"part")
    (session / "session.json").write_text("{}")
    (session / ".lock.sqlite3").write_bytes(b"lock-overhead")
    (staging / "prepared.mp3").write_bytes(b"prepared")
    outside = api.root / "outside"
    outside.write_bytes(b"do-not-count")
    (staging / "linked.mp3").symlink_to(outside)
    assert api.client.delete(f"/api/v1/pets/{pet['id']}", headers=api.headers).status_code == 200
    stats = _stats(api)
    assert stats["pending_upload_bytes"] == 12 and stats["pending_upload_file_count"] == 2
    assert stats["measurement_complete"] is False and stats["media_bytes"] == 0
    _assert_totals(stats)


def test_scan_limits_and_unsupported_platform_are_explicit(api, monkeypatch):
    pet = _pet(api)
    _upload(api, pet)
    with monkeypatch.context() as patch:
        patch.setattr(accounting, "MAX_SCAN_ENTRIES", 0)
        stats = _stats(api)
        assert stats["measurement_complete"] is False and "file_scan_limit" in stats["warnings"]
    with monkeypatch.context() as patch:
        patch.setattr(accounting, "MAX_ROWS_PER_TABLE", 0)
        stats = _stats(api)
        assert stats["measurement_complete"] is False and "structured_row_limit" in stats["warnings"]
    with monkeypatch.context() as patch:
        patch.setattr(os, "supports_dir_fd", set())
        stats = _stats(api)
        assert stats["media_bytes"] == 0
        assert stats["measurement_complete"] is False and "secure_inventory_unsupported" in stats["warnings"]


def test_account_scan_batches_rows_and_never_lists_other_accounts(api, monkeypatch):
    for _ in range(4):
        _upload(api, _pet(api))
    foreign = _register(api.client)
    _write(api, f"accounts/{foreign.user['id']}/{uuid4().hex}.mp3", b"foreign")
    with _db() as db:
        engine = db.get_bind()
    statements, listings = [], []
    original = os.scandir

    def before_execute(conn, cursor, statement, parameters, context, executemany):
        statements.append(statement)

    def track_scandir(descriptor):
        listings.append((os.fstat(descriptor).st_dev, os.fstat(descriptor).st_ino))
        return original(descriptor)

    monkeypatch.setattr(os, "scandir", track_scandir)
    monkeypatch.setattr(os, "supports_fd", os.supports_fd | {track_scandir})
    event.listen(engine, "before_cursor_execute", before_execute)
    try:
        stats = _stats(api)
    finally:
        event.remove(engine, "before_cursor_execute", before_execute)
    assert stats["media_bytes"] == 36 and stats["measurement_complete"] is True
    assert len(listings) == len(set(listings)) == 5
    for table in ("weight_records", "expense_records", "event_records", "photos"):
        assert sum(f"FROM {table}" in statement for statement in statements) == 1


def test_unreadable_directory_and_failed_iteration_are_incomplete(api, monkeypatch):
    pet = _pet(api)
    _upload(api, pet)
    original_open, original_scandir = os.open, os.scandir

    def denied(path, *args, **kwargs):
        if os.fspath(path) == pet["id"]:
            raise PermissionError("private directory")
        return original_open(path, *args, **kwargs)

    with monkeypatch.context() as patch:
        patch.setattr(os, "open", denied)
        patch.setattr(os, "supports_dir_fd", os.supports_dir_fd | {denied})
        stats = _stats(api)
        assert stats["measurement_complete"] is False and stats["media_bytes"] == 0
        assert "unsafe_or_unreadable_directory" in stats["warnings"]

    def failed_scan(descriptor):
        raise PermissionError("private scan")

    with monkeypatch.context() as patch:
        patch.setattr(os, "scandir", failed_scan)
        patch.setattr(os, "supports_fd", os.supports_fd | {failed_scan})
        stats = _stats(api)
        assert stats["measurement_complete"] is False and stats["media_bytes"] == 0
        assert "directory_scan_failed" in stats["warnings"]
    assert os.scandir is original_scandir


def test_foreign_pet_id_inside_owned_directory_is_not_read(api, monkeypatch):
    foreign = _register(api.client)
    response = api.client.post("/api/v1/pets", headers=foreign.headers, json={"name": "Other", "type": "cat"})
    assert response.status_code == 200
    foreign_id = response.json()["id"]
    _write(api, f"{api.user['id']}/{foreign_id}/bad.mp3", b"not-owned")
    original = os.open

    def guarded(path, *args, **kwargs):
        assert os.fspath(path) != foreign_id
        return original(path, *args, **kwargs)

    with monkeypatch.context() as patch:
        patch.setattr(os, "open", guarded)
        patch.setattr(os, "supports_dir_fd", os.supports_dir_fd | {guarded})
        stats = _stats(api)
    assert stats["media_bytes"] == 0 and stats["measurement_complete"] is False
    assert "unverified_media_ownership" in stats["warnings"]


def test_reference_limit_cannot_claim_complete(api, monkeypatch):
    pet = _pet(api)
    _photo(api, pet, _upload(api, pet))
    monkeypatch.setattr(accounting, "MAX_REFERENCE_NODES", 0)
    stats = _stats(api)
    assert stats["media_bytes"] == 9
    assert stats["measurement_complete"] is False and "reference_scan_limit" in stats["warnings"]
    _assert_totals(stats)
