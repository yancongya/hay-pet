"""Authenticated photo push must project into the ordinary REST catalog."""

from contextlib import contextmanager
from datetime import datetime, timedelta, timezone
import io
import json
from pathlib import Path
from unittest.mock import AsyncMock
from uuid import uuid4
import wave

from fastapi.testclient import TestClient
from PIL import Image
import pytest
from sqlalchemy.orm import Session

from src.api import photos as photos_api
from src.config import settings
from src.database import get_db
from src.main import app
from src.models.photo import Photo
from src.models.sync import SyncChange, SyncCursor
from src.routers.sync import push as push_api
from src.services import photo_sync
from src.services.record_sync import RecordSyncError, record_request_fingerprint
from src.services.sync_changes import append_sync_change
from src.utils.time import utc_now
from src.websocket_manager import ws_manager


def _account(client):
    username = f"photo_push_{uuid4().hex[:12]}"
    response = client.post("/api/v1/auth/register", json={
        "username": username, "email": f"{username}@haypet.invalid",
        "password": "isolated-test-password",
    })
    assert response.status_code in (200, 201), response.text
    body = response.json()
    headers = {"Authorization": f"Bearer {body['access_token']}"}
    pet = client.post("/api/v1/pets", headers=headers, json={"name": "Photo test", "type": "parrot"})
    assert pet.status_code == 200, pet.text
    return client, headers, body["user"]["id"], pet.json()["id"]


@pytest.fixture
def api():
    with TestClient(app) as client:
        yield _account(client)


@contextmanager
def _database():
    dependency = app.dependency_overrides[get_db]()
    try:
        yield next(dependency)
    finally:
        dependency.close()


def _snapshot():
    with _database() as db:
        return {
            model.__tablename__: [
                {column.key: getattr(row, column.key) for column in model.__mapper__.column_attrs}
                for row in db.query(model).order_by(model.id).all()
            ]
            for model in (Photo, SyncChange, SyncCursor)
        }


def _upload(api, kind="image"):
    client, headers, _, pet_id = api
    content = io.BytesIO()
    if kind == "audio":
        with wave.open(content, "wb") as audio:
            audio.setnchannels(1)
            audio.setsampwidth(2)
            audio.setframerate(8000)
            audio.writeframes(b"\x00\x00" * 800)
        filename, mime = "lesson.wav", "audio/wav"
    else:
        Image.new("RGB", (8, 6), (20, 120, 80)).save(content, format="PNG")
        filename, mime = "photo.png", "image/png"
    response = client.post(f"/api/v1/pets/{pet_id}/media/upload", headers=headers,
                           files={"file": (filename, content.getvalue(), mime)})
    assert response.status_code == 200, response.text
    media = response.json()
    downloaded = client.get(media["url"], headers=headers)
    assert downloaded.status_code == 200
    assert len(downloaded.content) == media["size_bytes"]
    return {
        **{key: media[key] for key in ("name", "url", "type", "mime_type", "size_bytes", "storage_key")},
        "source": "course" if kind == "audio" else "manual",
        "record_id": None, "record_type": None, "category": "album",
        "duration_seconds": 1 if kind == "audio" else None,
        "tags": ["first", "second"], "is_favorite": True,
        "taken_at": "2026-11-03T10:15:00+08:00",
        "metadata": {"caption": "Original", "nested": {"flag": False},
                     "thumbnail_url": media["thumbnail_url"],
                     "thumbnail_storage_key": media["thumbnail_storage_key"]},
    }


def _change(api, payload=None, *, entity_id=None, action="create", timestamp=None):
    entity_id = entity_id or str(uuid4())
    stamp = timestamp or utc_now() - timedelta(minutes=10)
    return {
        "entity_type": "photo", "entity_id": entity_id, "action": action,
        "device_id": "photo-device", "updated_at": stamp.isoformat(),
        "data": None if action == "delete" else {
            "id": entity_id, "user_id": api[2], "pet_id": api[3],
            "created_at": (stamp - timedelta(days=1)).isoformat(), **(payload or {}),
        },
    }


def _edit(change, payload, *, action="update", timestamp=None):
    stamp = timestamp or datetime.fromisoformat(change["updated_at"]) + timedelta(microseconds=1)
    return {**change, "action": action, "data": payload, "updated_at": stamp.isoformat()}


def _push(api, *changes):
    response = api[0].post("/api/v1/sync/push", headers=api[1], json={"changes": changes})
    assert response.status_code == 200, response.text
    return response.json()["results"]


def _pull(api, cursor=0):
    response = api[0].get("/api/v1/sync/pull", headers=api[1], params={"cursor": cursor, "limit": 1000})
    assert response.status_code == 200
    return response.json()["changes"]


def _initial_cursor(api):
    # Own the fixture's legitimate pet create before asserting photo deltas.
    changes = _pull(api)
    assert [(row["entity_type"], row["entity_id"], row["action"]) for row in changes] == [
        ("pet", api[3], "create"),
    ]
    assert changes[0]["data"]["user_id"] == api[2]
    return changes[0]["change_id"]


def _read(api, entity_id=None):
    url = f"/api/v1/pets/{api[3]}/photos" + (f"/{entity_id}" if entity_id else "")
    return api[0].get(url, headers=api[1])


def _assert_rejected(api, change, reason):
    before = _snapshot()
    result = _push(api, change)[0]
    assert (result["status"], result["reason"]) == ("rejected", reason)
    assert _snapshot() == before


@pytest.mark.parametrize("action", ["create", "update"])
@pytest.mark.parametrize("kind", ["image", "audio"])
def test_stable_id_full_snapshot_and_edits_are_rest_readable(api, monkeypatch, action, kind):
    control = _account(api[0])
    control_cursor = _initial_cursor(control)
    media = _upload(api, kind)
    change = _change(api, media, action=action)
    observed = []

    async def committed(**notification):
        with _database() as db:
            row = db.query(SyncChange).filter_by(**notification).order_by(SyncChange.change_id.desc()).first()
            assert row is not None
            assert row.request_fingerprint is not None
            photo = db.get(Photo, row.entity_id)
            assert photo is not None
            assert photo.updated_at == row.updated_at
            observed.append(row.change_id)

    monkeypatch.setattr(ws_manager, "broadcast_sync_change", committed)
    assert _push(api, change)[0]["status"] == "accepted"
    created = _read(api, change["entity_id"]).json()
    assert created == {**media, "id": change["entity_id"], "pet_id": api[3],
                       "created_at": change["data"]["created_at"],
                       "updated_at": change["updated_at"]}
    assert _read(api).json() == [created]
    assert _read(control).json() == []
    assert _read((api[0], control[1], control[2], api[3])).status_code == 404
    assert _pull(control, control_cursor) == []
    assert _pull(api)[-1]["data"] == {**created, "updated_at": change["updated_at"]}
    assert _pull(api)[-1]["device_id"] == "photo-device"
    with _database() as db:
        row = db.query(SyncChange).filter_by(
            user_id=api[2], entity_type="photo", entity_id=change["entity_id"],
        ).one()
        assert row.request_fingerprint == record_request_fingerprint(api[2], change)

    edit = _edit(change, {"name": "Edited", "tags": [], "metadata": None, "is_favorite": False})
    assert _push(api, edit)[0]["status"] == "accepted"
    assert _read(api, change["entity_id"]).json() == {
        **created, "name": "Edited", "tags": None, "metadata": None, "is_favorite": False,
        "updated_at": edit["updated_at"],
    }
    before = _snapshot()
    assert [row["status"] for row in _push(api, change, edit)] == ["skipped", "skipped"]
    assert _snapshot() == before
    assert len(observed) == 2


def test_album_list_exposes_current_server_version_for_followup_update(api, monkeypatch):
    clock = [utc_now()]
    monkeypatch.setattr(photo_sync, "utc_now", lambda: clock[0])
    monkeypatch.setattr(push_api, "utc_now", lambda: clock[0])
    change = _change(api, _upload(api), timestamp=clock[0] + timedelta(days=10))
    change["data"]["created_at"] = (clock[0] - timedelta(days=2)).isoformat()
    assert _push(api, change)[0]["status"] == "accepted"
    listed = _read(api).json()[0]
    server_version = datetime.fromisoformat(listed["updated_at"])
    assert server_version == clock[0] + timedelta(seconds=5)
    assert listed["updated_at"] != listed["created_at"]
    assert listed["updated_at"] != change["updated_at"]
    assert _read(api, listed["id"]).json()["updated_at"] == listed["updated_at"]
    with _database() as db:
        assert db.get(Photo, listed["id"]).updated_at == server_version
    _assert_rejected(api, _edit(change, {"name": "Stale local clock"},
                               timestamp=clock[0]), "older_than_existing")
    clock[0] += timedelta(seconds=1)
    followup = _edit(change, {"name": "Canonical restored attachment"},
                     timestamp=server_version + timedelta(microseconds=1))
    assert _push(api, followup)[0]["status"] == "accepted"
    refreshed = _read(api).json()[0]
    assert refreshed["name"] == "Canonical restored attachment"
    assert refreshed["updated_at"] == followup["updated_at"]
    assert refreshed["created_at"] == listed["created_at"]


def test_invalid_items_do_not_poison_same_batch(api):
    initial_cursor = _initial_cursor(api)
    media = _upload(api)
    invalid = []
    for payload in ({"name": "No URL"}, {"url": media["url"]}, {**media, "name": None},
                    {**media, "is_favorite": None}, {**media, "tags": "bad"},
                    {**media, "metadata": []}, {**media, "created_at": "bad-date"}):
        invalid.append(_change(api, payload, action="update"))
    invalid.append({**_change(api, media), "data": None})
    first, last = _change(api, media), _change(api, media)
    results = _push(api, first, *invalid, last)
    assert [row["status"] for row in results] == ["accepted"] + ["rejected"] * len(invalid) + ["accepted"]
    assert {row["reason"] for row in results if row["status"] == "rejected"} == {"invalid_photo_payload"}
    assert {row["id"] for row in _read(api).json()} == {first["entity_id"], last["entity_id"]}
    changes = _pull(api, initial_cursor)
    assert len(changes) == 2
    assert [(row["entity_type"], row["entity_id"]) for row in changes] == [
        ("photo", first["entity_id"]), ("photo", last["entity_id"]),
    ]


def test_global_photo_and_history_ownership_checked_before_lww_and_receipts(api):
    control = _account(api[0])
    control_cursor = _initial_cursor(control)
    media = _upload(api)
    change = _change(api, media)
    assert _push(api, change)[0]["status"] == "accepted"
    other_pet = api[0].post("/api/v1/pets", headers=api[1],
                            json={"name": "Other owned pet", "type": "parrot"}).json()["id"]
    for payload, reason in [
        ({"user_id": control[2]}, "account_mismatch"),
        ({"id": "another-id"}, "entity_id_mismatch"),
        ({"pet_id": control[3]}, "pet_not_found"),
        ({"pet_id": None}, "pet_not_found"),
        ({"pet_id": other_pet}, "pet_id_mismatch"),
    ]:
        _assert_rejected(api, _edit(change, payload, timestamp=utc_now() - timedelta(days=5)), reason)
    for action in ("create", "update", "delete"):
        attack = _change(control, media, entity_id=change["entity_id"], action=action)
        _assert_rejected(control, attack, "pet_not_found")
    deleted = _edit(change, None, action="delete")
    assert _push(api, deleted)[0]["status"] == "accepted"
    for action in ("create", "update", "delete"):
        attack = _change(control, media, entity_id=change["entity_id"], action=action)
        _assert_rejected(control, attack, "photo_not_found")
    assert _pull(control, control_cursor) == []


def test_missing_row_receipt_rechecks_historical_pet_owner(api):
    from src.models.pet import Pet

    control = _account(api[0])
    change = _change(api, _upload(api))
    assert _push(api, change)[0]["status"] == "accepted"
    deleted = _edit(change, None, action="delete")
    assert _push(api, deleted)[0]["status"] == "accepted"
    # Deliberate ownership corruption, confined to the disposable test DB.
    with _database() as db:
        db.get(Pet, api[3]).user_id = control[2]
        db.commit()
    _assert_rejected(api, deleted, "pet_not_found")


def test_existing_identity_fields_cannot_be_changed(api):
    media = _upload(api)
    change = _change(api, media)
    assert _push(api, change)[0]["status"] == "accepted"
    replacements = {
        "url": "https://example.com/replaced.jpg", "type": "audio", "source": "record",
        "record_id": "record", "record_type": "weight", "category": "replaced",
        "mime_type": "application/octet-stream", "size_bytes": 1, "duration_seconds": 42,
        "storage_key": "another-key", "taken_at": None,
        "created_at": "2000-01-01T00:00:00",
    }
    for key, value in replacements.items():
        _assert_rejected(api, _edit(change, {key: value}), "photo_identity_mismatch")
    snapshot = _read(api, change["entity_id"]).json()
    assert _push(api, _edit(change, {**snapshot, "name": "Full edit"}))[0]["status"] == "accepted"


@pytest.mark.parametrize("url", [
    "blob:https://example.com/photo", "file:///tmp/photo.png", "local://photo.png",
    "/tmp/photo.png", "photo.png", "data:image/png;base64,AAAA", "//example.com/a.png",
    "http://localhost/a.png", "http://127.0.0.1/a.png", "https://[::1]/a.png", "",
])
def test_unsyncable_urls_never_acknowledge_an_upload(api, url):
    _assert_rejected(api, _change(api, {"name": "Local", "url": url}), "photo_url_not_syncable")


def test_upload_must_exist_and_belong_to_the_pet(api):
    media = _upload(api)
    control = _account(api[0])
    _assert_rejected(control, _change(control, media), "photo_url_not_syncable")
    _assert_rejected(api, _change(api, {**media, "storage_key": "foreign/key"}), "photo_storage_key_mismatch")
    missing = {**media, "url": f"/uploads/{api[2]}/{api[3]}/missing.png", "storage_key": None}
    _assert_rejected(api, _change(api, missing), "photo_media_not_found")
    traversal = {**missing, "url": f"/uploads/{api[2]}/{api[3]}/%2e%2e/missing.png"}
    _assert_rejected(api, _change(api, traversal), "photo_url_not_syncable")
    remote = _change(api, {"name": "Remote", "url": "https://example.com/photo.png"})
    assert _push(api, remote)[0]["status"] == "accepted"


@pytest.mark.parametrize("delete_path", ["push", "rest"])
def test_exact_original_requests_skip_after_later_rest_edit_and_delete(api, delete_path):
    media = _upload(api)
    change = _change(api, {**media, "client_extra": {"a": 1, "b": [2]}})
    assert _push(api, change)[0]["status"] == "accepted"
    edit = _edit(change, {"name": "Outbox edit"})
    assert _push(api, edit)[0]["status"] == "accepted"
    url = f"/api/v1/pets/{api[3]}/photos/{change['entity_id']}"
    assert api[0].put(url, headers=api[1], json={"name": "REST edit"}).status_code == 200
    before = _snapshot()
    assert [row["status"] for row in _push(api, change, edit)] == ["skipped", "skipped"]
    assert _snapshot() == before
    if delete_path == "rest":
        assert api[0].delete(url, headers=api[1]).status_code == 200
    else:
        deleted = _edit(edit, None, action="delete", timestamp=utc_now() + timedelta(seconds=1))
        assert _push(api, deleted)[0]["status"] == "accepted"
        assert _push(api, deleted)[0]["status"] == "skipped"
        assert (Path(settings.DATA_DIR) / "uploads" / media["storage_key"]).is_file()
    before = _snapshot()
    assert [row["status"] for row in _push(api, change, edit)] == ["skipped", "skipped"]
    assert _snapshot() == before
    assert _read(api, change["entity_id"]).status_code == 404
    _assert_rejected(api, _edit(change, change["data"], timestamp=utc_now() + timedelta(seconds=2)), "photo_deleted")


def test_microsecond_lww_checks_both_row_and_log_and_full_raw_request(api):
    change = _change(api, _upload(api))
    stamp = datetime.fromisoformat(change["updated_at"]).replace(microsecond=123456)
    change["updated_at"] = stamp.isoformat()
    assert _push(api, change)[0]["status"] == "accepted"
    same = [
        {**change, "data": {**change["data"], "ignored_extra": True}},
        {**change, "device_id": "other-device"},
        {**change, "action": "update"},
        {**change, "updated_at": stamp.replace(tzinfo=timezone.utc).isoformat()},
    ]
    for request in same:
        _assert_rejected(api, request, "version_conflict")
    _assert_rejected(api, _edit(change, {"name": "Stale"}, timestamp=stamp - timedelta(microseconds=1)), "older_than_existing")
    newer = _edit(change, {"name": "One microsecond newer"})
    assert _push(api, newer)[0]["status"] == "accepted"
    with _database() as db:
        db.get(Photo, change["entity_id"]).updated_at = stamp + timedelta(microseconds=3)
        db.commit()
    _assert_rejected(api, _edit(newer, {"name": "Row protects"}), "older_than_existing")
    with _database() as db:
        db.get(Photo, change["entity_id"]).updated_at = stamp - timedelta(seconds=1)
        db.commit()
    _assert_rejected(api, _edit(change, {"name": "Log protects"}, timestamp=stamp), "older_than_existing")


def test_future_clamped_request_receipt_uses_original_timestamp(api):
    change = _change(api, _upload(api), timestamp=utc_now() + timedelta(days=10))
    assert _push(api, change)[0]["status"] == "accepted"
    assert _pull(api)[-1]["updated_at"] != change["updated_at"]
    before = _snapshot()
    assert _push(api, change)[0]["status"] == "skipped"
    assert _snapshot() == before


def test_exact_retry_after_rest_delete_with_clock_behind_push_version(api):
    change = _change(api, _upload(api), timestamp=utc_now() + timedelta(days=10))
    assert _push(api, change)[0]["status"] == "accepted"
    response = api[0].delete(f"/api/v1/pets/{api[3]}/photos/{change['entity_id']}", headers=api[1])
    assert response.status_code == 200
    stream = _pull(api)
    assert datetime.fromisoformat(stream[-1]["updated_at"]) == (
        datetime.fromisoformat(stream[-2]["updated_at"]) + timedelta(microseconds=1)
    )
    before = _snapshot()
    assert _push(api, change)[0]["status"] == "skipped"
    assert _snapshot() == before


@pytest.mark.parametrize("kind", ["image", "audio"])
def test_future_push_rest_edit_delete_remain_pullable_and_preserve_receipts(api, monkeypatch, kind):
    media = _upload(api, kind)
    control = _account(api[0])
    control_cursor = _initial_cursor(control)
    clock = [utc_now()]
    monkeypatch.setattr(photo_sync, "utc_now", lambda: clock[0])
    monkeypatch.setattr(push_api, "utc_now", lambda: clock[0])
    change = _change(api, media, timestamp=clock[0] + timedelta(days=10))
    assert _push(api, change)[0]["status"] == "accepted"
    initial = _pull(api)[-1]
    initial_version = datetime.fromisoformat(initial["updated_at"])
    assert initial_version == clock[0] + timedelta(seconds=5)
    receipts = [row for row in _snapshot()["sync_changes"]
                if row["user_id"] == api[2] and row["entity_type"] == "photo"
                and row["entity_id"] == change["entity_id"]
                and row["request_fingerprint"] == record_request_fingerprint(api[2], change)]
    assert len(receipts) == 1
    receipt = receipts[0]
    url = f"/api/v1/pets/{api[3]}/photos/{change['entity_id']}"
    observed = []

    async def committed(**notification):
        with _database() as db:
            log = db.query(SyncChange).filter_by(**notification).order_by(SyncChange.change_id.desc()).first()
            assert log is not None
            row = db.get(Photo, log.entity_id)
            if log.action == "delete":
                assert row is None
            else:
                assert row.updated_at == log.updated_at
            observed.append(log.action)

    monkeypatch.setattr(ws_manager, "broadcast_sync_change", committed)
    edited = api[0].put(url, headers=api[1], json={"name": "REST after future push", "is_favorite": False})
    assert edited.status_code == 200, edited.text
    changes = _pull(api, cursor=initial["change_id"])
    assert len(changes) == 1
    rest_edit = changes[0]
    edit_version = datetime.fromisoformat(rest_edit["updated_at"])
    assert edit_version == initial_version + timedelta(microseconds=1)
    assert rest_edit["data"] == {**edited.json(), "updated_at": rest_edit["updated_at"]}
    assert _read(api, change["entity_id"]).json() == edited.json()
    before = _snapshot()
    assert _push(api, change)[0]["status"] == "skipped"
    assert _snapshot() == before
    _assert_rejected(api, _edit(change, {"name": "Stale"}, timestamp=initial_version), "older_than_existing")

    clock[0] += timedelta(seconds=1)
    pushed_edit = _edit(change, {"name": "Push after REST"}, timestamp=edit_version + timedelta(microseconds=1))
    assert _push(api, pushed_edit)[0]["status"] == "accepted"
    pushed = _pull(api, cursor=rest_edit["change_id"])
    assert len(pushed) == 1
    assert pushed[0]["updated_at"] == pushed_edit["updated_at"]
    response = api[0].delete(url, headers=api[1])
    assert response.status_code == 200, response.text
    deleted = _pull(api, cursor=pushed[0]["change_id"])
    assert len(deleted) == 1
    tombstone = deleted[0]
    delete_version = datetime.fromisoformat(tombstone["updated_at"])
    assert tombstone["action"] == "delete"
    assert delete_version == datetime.fromisoformat(pushed_edit["updated_at"]) + timedelta(microseconds=1)
    assert tombstone["data"]["updated_at"] == tombstone["updated_at"]
    assert tombstone["data"]["name"] == "Push after REST"
    assert _read(api).json() == []
    assert _read(api, change["entity_id"]).status_code == 404
    before = _snapshot()
    assert [row["status"] for row in _push(api, change, pushed_edit)] == ["skipped", "skipped"]
    assert _snapshot() == before
    _assert_rejected(api, _edit(pushed_edit, None, action="delete", timestamp=edit_version), "older_than_existing")
    _assert_rejected(api, _edit(change, change["data"], timestamp=delete_version + timedelta(microseconds=1)), "photo_deleted")
    logs = _snapshot()["sync_changes"]
    assert next(log for log in logs if log["id"] == receipt["id"]) == receipt
    assert all(log["request_fingerprint"] is None for log in logs if log["device_id"] is None)
    assert observed == ["update", "update", "delete"]
    assert _pull(control, control_cursor) == []


@pytest.mark.parametrize("action", ["update", "delete"])
@pytest.mark.parametrize("newest", ["row", "history"])
def test_rest_photo_version_advances_row_and_highest_history_not_latest_log(api, monkeypatch, action, newest):
    change = _change(api, _upload(api))
    assert _push(api, change)[0]["status"] == "accepted"
    now = utc_now()
    row_version = now + timedelta(seconds=30 if newest == "row" else 10)
    log_version = now + timedelta(seconds=20)
    # Deliberately divergent legacy versions verify both independent LWW guards.
    with _database() as db:
        db.get(Photo, change["entity_id"]).updated_at = row_version
        for stamp in (log_version, now - timedelta(seconds=10)):
            append_sync_change(db, user_id=api[2], entity_type="photo", entity_id=change["entity_id"],
                               action="update", data=change["data"], updated_at=stamp)
        db.commit()
    monkeypatch.setattr(photo_sync, "utc_now", lambda: now)
    url = f"/api/v1/pets/{api[3]}/photos/{change['entity_id']}"
    response = (api[0].put(url, headers=api[1], json={"name": "Monotonic"}) if action == "update"
                else api[0].delete(url, headers=api[1]))
    assert response.status_code == 200, response.text
    latest = _pull(api)[-1]
    expected = max(row_version, log_version) + timedelta(microseconds=1)
    assert datetime.fromisoformat(latest["updated_at"]) == expected
    assert latest["data"]["updated_at"] == expected.isoformat()
    with _database() as db:
        row = db.get(Photo, change["entity_id"])
        assert row is None if action == "delete" else row.updated_at == expected


@pytest.mark.parametrize("action", ["update", "delete"])
@pytest.mark.parametrize("failure", ["append", "commit"])
def test_rest_photo_failure_keeps_row_receipt_and_media_until_commit(api, monkeypatch, action, failure):
    media = _upload(api)
    change = _change(api, media, timestamp=utc_now() + timedelta(days=10))
    assert _push(api, change)[0]["status"] == "accepted"
    before = _snapshot()
    keys = [media["storage_key"], media["metadata"]["thumbnail_storage_key"]]
    files = {Path(settings.DATA_DIR) / "uploads" / key for key in keys if key}
    content = {file: file.read_bytes() for file in files}
    broadcast = AsyncMock()
    monkeypatch.setattr(ws_manager, "broadcast_sync_change", broadcast)
    url = f"/api/v1/pets/{api[3]}/photos/{change['entity_id']}"

    def request():
        return (api[0].put(url, headers=api[1], json={"name": "Atomic REST edit"}) if action == "update"
                else api[0].delete(url, headers=api[1]))

    original_unlink = Path.unlink
    unlinked = []

    def unlink_after_commit(path, *args, **kwargs):
        if path in files:
            with _database() as db:
                assert db.get(Photo, change["entity_id"]) is None
                log = db.query(SyncChange).filter_by(entity_id=change["entity_id"]).order_by(SyncChange.change_id.desc()).first()
                assert log.action == "delete"
                assert log.request_fingerprint is None
            unlinked.append(path)
        return original_unlink(path, *args, **kwargs)

    monkeypatch.setattr(Path, "unlink", unlink_after_commit)
    with monkeypatch.context() as patch:
        if failure == "commit":
            def fail_commit(db):
                db.flush()
                raise RuntimeError("injected REST photo failure")
            patch.setattr(Session, "commit", fail_commit)
        else:
            original = photos_api.append_photo_change

            def fail_append(db, *args):
                original(db, *args)
                db.flush()
                raise RuntimeError("injected REST photo failure")
            patch.setattr(photos_api, "append_photo_change", fail_append)
        with pytest.raises(RuntimeError, match="injected REST photo failure"):
            request()
    assert _snapshot() == before
    assert {file: file.read_bytes() for file in files} == content
    assert unlinked == []
    broadcast.assert_not_awaited()
    assert request().status_code == 200
    assert set(unlinked) == (files if action == "delete" else set())
    broadcast.assert_awaited_once()


def test_exact_receipt_does_not_hide_unexpected_projection_loss(api):
    change = _change(api, _upload(api))
    assert _push(api, change)[0]["status"] == "accepted"
    with _database() as db:
        db.delete(db.get(Photo, change["entity_id"]))
        db.commit()
    _assert_rejected(api, change, "photo_projection_missing")


@pytest.mark.parametrize("legacy_action", ["create", "update"])
@pytest.mark.parametrize("with_data", [True, False])
def test_log_only_legacy_write_is_rejected_as_missing_projection(api, legacy_action, with_data):
    change = _change(api, _upload(api), action=legacy_action)
    with _database() as db:
        append_sync_change(db, user_id=api[2], entity_type="photo", entity_id=change["entity_id"],
                           action=legacy_action, data=change["data"] if with_data else None,
                           updated_at=datetime.fromisoformat(change["updated_at"]))
        db.commit()
    _assert_rejected(api, change, "photo_projection_missing")
    _assert_rejected(api, _edit(change, change["data"]), "photo_projection_missing")
    _assert_rejected(api, _edit(change, None, action="delete"), "photo_projection_missing")
    with _database() as db:
        assert db.query(SyncChange).filter_by(
            user_id=api[2], entity_type="photo", entity_id=change["entity_id"],
        ).one().request_fingerprint is None


@pytest.mark.parametrize("keep_log", [True, False])
def test_legacy_equal_version_is_conflict_and_does_not_guess_receipt(api, keep_log):
    media = _upload(api)
    response = api[0].post(f"/api/v1/pets/{api[3]}/photos", headers=api[1], json=media)
    assert response.status_code == 200
    with _database() as db:
        photo = db.get(Photo, response.json()["id"])
        stamp = photo.updated_at
        if not keep_log:
            db.query(SyncChange).filter_by(
                user_id=api[2], entity_type="photo", entity_id=photo.id,
            ).delete()
            db.commit()
    change = _change(api, response.json(), entity_id=response.json()["id"], timestamp=stamp)
    _assert_rejected(api, change, "version_conflict")
    _assert_rejected(api, _edit(change, {"name": "Stale"}, timestamp=stamp - timedelta(microseconds=1)), "older_than_existing")
    with _database() as db:
        assert all(row.request_fingerprint is None for row in db.query(SyncChange).all())
    assert _push(api, _edit(change, {"name": "New version"}))[0]["status"] == "accepted"


def test_absent_deletes_have_owned_tombstones_without_media_side_effects(api):
    control = _account(api[0])
    change = {**_change(api, action="delete"), "data": {"pet_id": api[3]}}
    assert _push(api, change)[0]["status"] == "accepted"
    before = _snapshot()
    assert _push(api, change)[0]["status"] == "skipped"
    assert _snapshot() == before
    _assert_rejected(control, {**change, "data": None}, "photo_not_found")
    _assert_rejected(api, _change(api, action="delete"), "pet_not_found")
    _assert_rejected(api, {**_change(api, action="delete"), "data": {"pet_id": control[3]}}, "pet_not_found")
    _assert_rejected(api, {**_change(api, action="delete"), "data": {"pet_id": None}}, "pet_not_found")


@pytest.mark.parametrize("legacy_data", [None, {}, {"name": "No parent proof"}])
@pytest.mark.parametrize("keep_receipt", [False, True])
def test_unproven_photo_tombstone_cannot_be_claimed_by_request_parent(api, legacy_data, keep_receipt):
    change = {**_change(api, action="delete"), "data": {"pet_id": api[3]}}
    assert _push(api, change)[0]["status"] == "accepted"
    with _database() as db:
        log = db.query(SyncChange).filter_by(entity_type="photo", entity_id=change["entity_id"]).one()
        log.data = json.dumps(legacy_data) if legacy_data is not None else None
        if not keep_receipt:
            log.request_fingerprint = None
        db.commit()
    _assert_rejected(api, change, "pet_not_found")
    _assert_rejected(api, _edit(change, change["data"], action="delete"), "pet_not_found")


@pytest.mark.parametrize("with_receipt", [False, True])
def test_existing_legacy_photo_checks_foreign_parent_history(api, with_receipt):
    other = _account(api[0])
    media = _upload(api)
    response = api[0].post(f"/api/v1/pets/{api[3]}/photos", headers=api[1], json=media)
    assert response.status_code == 200
    with _database() as db:
        db.query(SyncChange).filter_by(entity_type="photo", entity_id=response.json()["id"]).delete()
        db.commit()
    change = _change(api, entity_id=response.json()["id"], action="update", timestamp=utc_now())
    change["data"] = {"name": "Legacy edit"}
    if with_receipt:
        assert _push(api, change)[0]["status"] == "accepted"
    with _database() as db:
        db.query(SyncChange).filter_by(entity_type="photo", entity_id=change["entity_id"]).update(
            {SyncChange.data: None},
        )
        append_sync_change(db, user_id=other[2], entity_type="pet", entity_id=api[3],
                           action="delete", data=None, updated_at=utc_now())
        db.commit()
    _assert_rejected(api, change, "pet_not_found")


def test_invalid_identity_shapes_and_manual_record_links_are_rejected(api):
    media = _upload(api)
    for pet_id in ([], {}, 123):
        _assert_rejected(api, _change(api, {**media, "pet_id": pet_id}), "pet_not_found")
    for entity_id in ("", " "):
        change = _change(api, media)
        change["entity_id"] = entity_id
        change["data"]["id"] = entity_id
        _assert_rejected(api, change, "invalid_photo_payload")
    _assert_rejected(api, _change(api, {**media, "record_id": "foreign"}), "invalid_photo_payload")


RECORDS = [
    ("weight", "weights", {"weight": 44.5, "unit": "g"}),
    ("expense", "expenses", {"amount": 18.5, "category": "food"}),
    ("event", "events", {"record_type": "checkup", "description": "Media check"}),
]


def _record(api, path, payload, media):
    response = api[0].post(f"/api/v1/pets/{api[3]}/{path}", headers=api[1], json={
        **payload, "date": "2026-11-03T10:00:00", "images": [media["url"]],
    })
    assert response.status_code == 200, response.text
    return response.json()


@pytest.mark.parametrize("record_type,path,payload", RECORDS)
def test_record_canonical_edits_delete_protection_and_attachment_reappearance(api, record_type, path, payload):
    media = _upload(api)
    record = _record(api, path, payload, media)
    canonical = _read(api).json()[0]
    stamp = utc_now() + timedelta(milliseconds=10)
    duplicate = _change(api, {**canonical, "id": "duplicate"}, entity_id="duplicate", timestamp=stamp)
    _assert_rejected(api, duplicate, "photo_canonical_id_mismatch")
    change = _change(api, canonical, entity_id=canonical["id"], timestamp=stamp)
    change["data"].update(name="Edited attachment", tags=["custom"], is_favorite=True,
                          metadata={"caption": "Retained", "record_attachment_active": False})
    assert _push(api, change)[0]["status"] == "accepted"
    edited = _read(api).json()[0]
    assert edited["id"] == canonical["id"]
    assert edited["metadata"] == {"caption": "Retained", "record_attachment_active": True}
    _assert_rejected(api, _edit(change, None, action="delete"), "record_attachment_delete_forbidden")
    record_url = f"/api/v1/pets/{api[3]}/{path}/{record['id']}"
    assert api[0].put(record_url, headers=api[1], json={"images": []}).status_code == 200
    assert _read(api).json() == []
    before = _snapshot()
    assert _push(api, change)[0]["status"] == "skipped"
    assert _snapshot() == before
    removed_edit = _edit(change, {"name": "Removed"}, timestamp=utc_now() + timedelta(seconds=1))
    _assert_rejected(api, removed_edit, "photo_not_record_attachment")
    assert api[0].put(record_url, headers=api[1], json={"images": [media["url"]]}).status_code == 200
    restored = _read(api).json()[0]
    assert restored["id"] == edited["id"]
    assert restored["name"] == edited["name"]
    assert restored["tags"] == ["custom"]
    fresh = _edit(change, {"is_favorite": False}, timestamp=utc_now() + timedelta(seconds=1))
    assert _push(api, fresh)[0]["status"] == "accepted"
    assert _read(api).json()[0]["is_favorite"] is False
    with _database() as db:
        assert db.query(Photo).filter_by(record_id=record["id"]).count() == 1
    assert api[0].delete(record_url, headers=api[1]).status_code == 200
    _assert_rejected(api, _edit(fresh, {"name": "Deleted origin"}, timestamp=utc_now() + timedelta(seconds=2)), "record_not_found")


def test_record_origin_url_and_foreign_record_are_validated(api):
    media = _upload(api)
    control = _account(api[0])
    foreign = _record(control, "weights", {"weight": 40, "unit": "g"}, media)
    data = {**media, "source": "record", "record_type": "weight", "record_id": foreign["id"]}
    _assert_rejected(api, _change(api, data, timestamp=utc_now()), "record_not_found")
    _assert_rejected(api, _change(api, {**data, "record_id": "absent"}, timestamp=utc_now()), "record_not_found")
    own = _record(api, "weights", {"weight": 40, "unit": "g"}, media)
    invalid = {**data, "record_id": own["id"], "url": "https://example.com/not-an-attachment.png"}
    _assert_rejected(api, _change(api, invalid, timestamp=utc_now()), "photo_not_record_attachment")


def test_record_missing_legacy_index_can_use_stable_id_only_without_prior_photo_history(api):
    media = _upload(api)
    record = _record(api, "weights", {"weight": 40, "unit": "g"}, media)
    with _database() as db:
        # Simulate an old record with no index or photo history, not log-only push.
        db.query(Photo).delete()
        db.query(SyncChange).filter_by(entity_type="photo").delete()
        db.commit()
    change = _change(api, {**media, "source": "record", "record_type": "weight", "record_id": record["id"]},
                     timestamp=utc_now())
    assert _push(api, change)[0]["status"] == "accepted"
    assert _read(api).json()[0]["id"] == change["entity_id"]
    _assert_rejected(api, _edit(change, None, action="delete"), "record_attachment_delete_forbidden")


@pytest.mark.parametrize("action", ["create", "update", "delete"])
@pytest.mark.parametrize("failure", ["append", "commit"])
def test_business_row_log_and_notifications_rollback_together(api, monkeypatch, action, failure):
    media = _upload(api)
    change = _change(api, media)
    if action != "create":
        assert _push(api, change)[0]["status"] == "accepted"
        change = _edit(change, {"name": "Must roll back"} if action == "update" else None, action=action)
    first = _change(api, media)
    before = _snapshot()
    file = Path(settings.DATA_DIR) / "uploads" / media["storage_key"]
    content = file.read_bytes()
    broadcast = AsyncMock()
    monkeypatch.setattr(ws_manager, "broadcast_sync_change", broadcast)
    with monkeypatch.context() as patch:
        if failure == "commit":
            def fail_commit(db):
                db.flush()
                raise RuntimeError("injected photo push failure")
            patch.setattr(Session, "commit", fail_commit)
        else:
            original = photo_sync.append_sync_change

            def fail_append(db, **kwargs):
                original(db, **kwargs)
                if kwargs["entity_id"] == change["entity_id"]:
                    db.flush()
                    raise RuntimeError("injected photo push failure")
            patch.setattr(photo_sync, "append_sync_change", fail_append)
        with pytest.raises(RuntimeError, match="injected photo push failure"):
            _push(api, first, change)
    assert _snapshot() == before
    assert file.read_bytes() == content
    broadcast.assert_not_awaited()
    assert [row["status"] for row in _push(api, first, change)] == ["accepted", "accepted"]
    assert file.read_bytes() == content
    assert broadcast.await_count == 2


def test_rejected_item_savepoint_rolls_back_already_flushed_row_and_log(api, monkeypatch):
    initial_cursor = _initial_cursor(api)
    media = _upload(api)
    first, rejected, last = [_change(api, media) for _ in range(3)]
    broadcast = AsyncMock()
    monkeypatch.setattr(ws_manager, "broadcast_sync_change", broadcast)
    original = photo_sync.append_sync_change

    def reject_after_flush(db, **kwargs):
        original(db, **kwargs)
        if kwargs["entity_id"] == rejected["entity_id"]:
            db.flush()
            raise RecordSyncError("invalid_photo_payload")

    monkeypatch.setattr(photo_sync, "append_sync_change", reject_after_flush)
    results = _push(api, first, rejected, last)
    assert [row["status"] for row in results] == ["accepted", "rejected", "accepted"]
    assert {row["id"] for row in _read(api).json()} == {first["entity_id"], last["entity_id"]}
    changes = _pull(api, initial_cursor)
    assert len(changes) == 2
    assert {(row["entity_type"], row["entity_id"]) for row in changes} == {
        ("photo", first["entity_id"]), ("photo", last["entity_id"]),
    }
    assert broadcast.await_count == 2


def test_mixed_record_photo_batch_failure_rolls_back_attachments_and_receipts(api, monkeypatch):
    from src.models.weight import WeightRecord

    media = _upload(api)
    photo = _change(api, media)
    record = _change(api, {"weight": 40, "unit": "g", "date": "2026-11-03", "images": [media["url"]]})
    record["entity_type"] = "weight"
    before = _snapshot()
    broadcast = AsyncMock()
    monkeypatch.setattr(ws_manager, "broadcast_sync_change", broadcast)
    original = photo_sync.append_sync_change

    def fail_append(db, **kwargs):
        original(db, **kwargs)
        db.flush()
        raise RuntimeError("mixed batch failure")

    with monkeypatch.context() as patch:
        patch.setattr(photo_sync, "append_sync_change", fail_append)
        with pytest.raises(RuntimeError, match="mixed batch failure"):
            _push(api, record, photo)
    assert _snapshot() == before
    with _database() as db:
        assert db.query(WeightRecord).count() == 0
    broadcast.assert_not_awaited()
    assert [row["status"] for row in _push(api, record, photo)] == ["accepted", "accepted"]
    assert len(_read(api).json()) == 2
    assert broadcast.await_count == 3
