"""Settings receipts on the authenticated HTTP/SQLite transaction path."""

from contextlib import contextmanager
from copy import deepcopy
from datetime import datetime, timedelta, timezone
import importlib
from unittest.mock import AsyncMock

from fastapi.testclient import TestClient
import pytest
from sqlalchemy.orm import Session

from src.database import get_db
from src.main import app
from src.models.sync import SyncChange, SyncCursor
from src.services.record_sync import record_request_fingerprint
from src.services.sync_changes import append_sync_change
from src.websocket_manager import ws_manager


push_module = importlib.import_module("src.routers.sync.push")
settings_module = importlib.import_module("src.services.account_settings")
NOW = datetime(2026, 11, 5, 8, 0, 0, 123456)


def _account(client, username):
    response = client.post("/api/v1/auth/register", json={
        "username": username, "email": f"{username}@haypet.invalid",
        "password": "isolated-test-password",
    })
    assert response.status_code in (200, 201), response.text
    body = response.json()
    return {"Authorization": f"Bearer {body['access_token']}"}, body["user"]["id"]


@pytest.fixture
def api(monkeypatch):
    monkeypatch.setattr(push_module, "utc_now", lambda: NOW)
    with TestClient(app) as client:
        headers, user_id = _account(client, "settings_receipt_owner")
        yield client, headers, user_id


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
            for model in (SyncChange, SyncCursor)
        }


def _change(*, timestamp=None, action="update", entity_id="appearance"):
    return {
        "entity_type": "settings", "entity_id": entity_id, "action": action,
        "data": None if action == "delete" else {
            "settings": {"theme": "dark", "showSystemLogs": True},
        },
        "device_id": "settings-device-a",
        "updated_at": (timestamp or NOW - timedelta(minutes=1)).isoformat(),
    }


def _push(api, *changes):
    client, headers, _ = api
    response = client.post("/api/v1/sync/push", headers=headers, json={"changes": changes})
    assert response.status_code == 200, response.text
    return response.json()["results"]


def _pull(api):
    client, headers, _ = api
    response = client.get("/api/v1/sync/pull", headers=headers, params={"cursor": 0})
    assert response.status_code == 200, response.text
    return response.json()


def _utc(value):
    parsed = datetime.fromisoformat(value.replace("Z", "+00:00"))
    return parsed.replace(tzinfo=timezone.utc) if parsed.tzinfo is None else parsed.astimezone(timezone.utc)


def _assert_receipt(result, stored_timestamp):
    effective = datetime.fromisoformat(result["effective_updated_at"])
    assert effective.utcoffset() == timedelta(0)
    assert effective == _utc(stored_timestamp)


@pytest.mark.parametrize("action", ["create", "update", "delete"])
def test_future_clock_receipt_matches_stored_and_pulled_version(api, action):
    change = _change(timestamp=NOW + timedelta(days=1), action=action)
    result = _push(api, change)[0]
    assert result["status"] == "accepted"
    page = _pull(api)
    assert len(page["changes"]) == 1
    pulled = page["changes"][0]
    _assert_receipt(result, pulled["updated_at"])
    assert _utc(result["effective_updated_at"]) == (NOW + timedelta(seconds=5)).replace(tzinfo=timezone.utc)
    assert pulled["action"] == action
    assert pulled["data"] == change["data"]
    with _database() as db:
        row = db.query(SyncChange).one()
        assert row.updated_at == NOW + timedelta(seconds=5)
        assert row.request_fingerprint == record_request_fingerprint(api[2], change)
        assert db.query(SyncCursor).filter_by(user_id=api[2]).count() == 1


@pytest.mark.parametrize("timestamp", ["2026-11-05T07:00:00.123456Z", "2026-11-05T15:00:00.123456+08:00"])
def test_receipt_normalizes_input_timezone_to_utc(api, timestamp):
    change = {**_change(), "updated_at": timestamp}
    result = _push(api, change)[0]
    assert result["status"] == "accepted"
    assert result["effective_updated_at"] == "2026-11-05T07:00:00.123456+00:00"
    _assert_receipt(result, _pull(api)["changes"][0]["updated_at"])


def test_batch_duplicates_and_later_replay_keep_one_log_and_original_receipt(api, monkeypatch):
    change = _change(timestamp=NOW + timedelta(days=1))
    reordered = deepcopy(change)
    reordered["data"]["settings"] = dict(reversed(list(change["data"]["settings"].items())))
    broadcast = AsyncMock()
    monkeypatch.setattr(ws_manager, "broadcast_sync_change", broadcast)
    first, duplicate, reordered_result = _push(api, change, change, reordered)
    assert first["status"] == "accepted"
    for result in (duplicate, reordered_result):
        assert result == {**first, "status": "skipped", "reason": "idempotent"}
    assert broadcast.await_count == 1
    before = _snapshot()
    page = _pull(api)
    broadcast.reset_mock()
    monkeypatch.setattr(push_module, "utc_now", lambda: NOW + timedelta(seconds=20))
    assert _push(api, change)[0] == duplicate
    assert _snapshot() == before
    assert _pull(api) == page
    assert len(page["changes"]) == 1
    broadcast.assert_not_awaited()


@pytest.mark.parametrize("remote_action", ["update", "delete"])
def test_old_future_request_replay_after_remote_change_returns_old_receipt(api, monkeypatch, remote_action):
    old = _change(timestamp=NOW + timedelta(days=1))
    first = _push(api, old)[0]
    monkeypatch.setattr(push_module, "utc_now", lambda: NOW + timedelta(minutes=1))
    remote = _change(timestamp=NOW + timedelta(seconds=30), action=remote_action)
    remote["device_id"] = "settings-device-b"
    if remote_action == "update":
        remote["data"] = {"settings": {"theme": "light"}}
    latest = _push(api, remote)[0]
    assert latest["status"] == "accepted"
    assert _utc(latest["effective_updated_at"]) > _utc(first["effective_updated_at"])
    page = _pull(api)
    before = _snapshot()
    broadcast = AsyncMock()
    monkeypatch.setattr(ws_manager, "broadcast_sync_change", broadcast)
    monkeypatch.setattr(push_module, "utc_now", lambda: NOW + timedelta(minutes=2))
    assert _push(api, old)[0] == {**first, "status": "skipped", "reason": "idempotent"}
    assert _snapshot() == before
    assert _pull(api) == page
    assert len(page["changes"]) == 2
    assert page["changes"][-1]["data"] == remote["data"]
    assert page["changes"][-1]["action"] == remote_action
    broadcast.assert_not_awaited()


@pytest.mark.parametrize("future", [False, True], ids=["client-version", "clamped-version"])
@pytest.mark.parametrize("different", ["data", "partial-data", "action", "device", "raw-version", "json-type"])
def test_same_effective_version_different_request_conflicts(api, future, different):
    timestamp = NOW + timedelta(days=1) if future else NOW - timedelta(minutes=1)
    change = _change(timestamp=timestamp)
    assert _push(api, change)[0]["status"] == "accepted"
    altered = deepcopy(change)
    if different == "data":
        altered["data"]["settings"]["theme"] = "light"
    elif different == "partial-data":
        altered["data"]["settings"].pop("showSystemLogs")
    elif different == "action":
        altered["action"] = "create"
    elif different == "device":
        altered["device_id"] = "settings-device-b"
    elif different == "raw-version":
        altered["updated_at"] += "+00:00"
    else:
        altered["data"]["settings"]["showSystemLogs"] = 1
    before = _snapshot()
    assert _push(api, altered)[0] == {
        "entity_type": "settings", "entity_id": change["entity_id"],
        "status": "rejected", "reason": (
            "invalid_settings_payload" if different == "json-type" else "version_conflict"
        ),
    }
    assert _snapshot() == before


def test_stale_nonreceipt_is_rejected_without_an_effective_version(api):
    change = _change()
    assert _push(api, change)[0]["status"] == "accepted"
    before = _snapshot()
    stale = {**change, "updated_at": (NOW - timedelta(minutes=2)).isoformat()}
    assert _push(api, stale)[0] == {
        "entity_type": "settings", "entity_id": change["entity_id"],
        "status": "rejected", "reason": "older_than_existing",
    }
    assert _snapshot() == before


@pytest.mark.parametrize("different", [None, "data", "partial-data", "action", "json-type", "device"])
def test_legacy_log_without_fingerprint_requires_complete_action_and_data_match(api, different):
    change = _change()
    with _database() as db:
        append_sync_change(
            db, user_id=api[2], entity_type="settings", entity_id=change["entity_id"],
            action=change["action"], data=change["data"],
            updated_at=datetime.fromisoformat(change["updated_at"]), device_id=change["device_id"],
        )
        db.commit()
    altered = deepcopy(change)
    altered["data"]["settings"] = dict(reversed(list(change["data"]["settings"].items())))
    if different == "data":
        altered["data"]["settings"]["theme"] = "light"
    elif different == "partial-data":
        altered["data"]["settings"].pop("showSystemLogs")
    elif different == "action":
        altered["action"] = "create"
    elif different == "json-type":
        altered["data"]["settings"]["showSystemLogs"] = 1
    elif different == "device":
        altered["device_id"] = "other-device"
    before = _snapshot()
    result = _push(api, altered)[0]
    if different is None:
        assert (result["status"], result["reason"]) == ("skipped", "idempotent")
        _assert_receipt(result, _pull(api)["changes"][0]["updated_at"])
    else:
        expected = "invalid_settings_payload" if different == "json-type" else "version_conflict"
        assert (result["status"], result["reason"]) == ("rejected", expected)
        assert "effective_updated_at" not in result
    assert _snapshot() == before


@pytest.mark.parametrize("action", ["update", "delete"])
def test_legacy_null_data_matches_null_but_not_an_empty_object(api, action):
    change = {**_change(action=action), "data": None}
    with _database() as db:
        append_sync_change(
            db, user_id=api[2], entity_type="settings", entity_id=change["entity_id"],
            action=action, data=None, updated_at=datetime.fromisoformat(change["updated_at"]),
            device_id=change["device_id"],
        )
        db.commit()
    before = _snapshot()
    result = _push(api, change)[0]
    assert result["status"] == "skipped"
    _assert_receipt(result, change["updated_at"])
    assert _push(api, {**change, "data": {}})[0]["reason"] == "version_conflict"
    assert _snapshot() == before


def test_legacy_no_fingerprint_cannot_claim_an_unknown_future_clock_request(api):
    request = _change(timestamp=NOW + timedelta(days=30))
    with _database() as db:
        append_sync_change(db, user_id=api[2], entity_type="settings", entity_id=request["entity_id"],
                           action=request["action"], data=request["data"],
                           updated_at=NOW + timedelta(seconds=5), device_id=request["device_id"])
        db.commit()
    before = _snapshot()
    assert _push(api, request)[0]["reason"] == "version_conflict"
    assert _snapshot() == before


@pytest.mark.parametrize("clock_shift", [timedelta(minutes=-1), timedelta(minutes=1)], ids=["earlier", "later"])
def test_receipt_and_lww_are_account_scoped_for_shared_settings_id(api, monkeypatch, clock_shift):
    client, _, owner_id = api
    other_headers, other_id = _account(client, "settings_receipt_other")
    other = client, other_headers, other_id
    change = _change(timestamp=NOW + timedelta(days=1))
    first = _push(api, change)[0]
    assert _pull(other)["changes"] == []
    monkeypatch.setattr(push_module, "utc_now", lambda: NOW + clock_shift)
    second = _push(other, change)[0]
    assert second["status"] == "accepted"
    assert first["effective_updated_at"] != second["effective_updated_at"]
    before = _snapshot()
    assert _push(api, change)[0] == {**first, "status": "skipped", "reason": "idempotent"}
    assert _push(other, change)[0] == {**second, "status": "skipped", "reason": "idempotent"}
    assert _snapshot() == before
    with _database() as db:
        rows = db.query(SyncChange).order_by(SyncChange.change_id).all()
        assert len(rows) == 2
        assert {row.user_id: row.request_fingerprint for row in rows} == {
            owner_id: record_request_fingerprint(owner_id, change),
            other_id: record_request_fingerprint(other_id, change),
        }
    for account, receipt in ((api, first), (other, second)):
        page = _pull(account)
        assert len(page["changes"]) == 1
        _assert_receipt(receipt, page["changes"][0]["updated_at"])


def test_invalid_auth_and_revoked_device_cannot_replay_receipt(api):
    client, headers, _ = api
    response = client.post("/api/v1/devices", headers=headers, json={"name": "Native", "platform": "android"})
    assert response.status_code == 200, response.text
    device_id = response.json()["id"]
    change = {**_change(), "device_id": device_id}
    assert _push(api, change)[0]["status"] == "accepted"
    assert client.post(f"/api/v1/devices/{device_id}/revoke", headers=headers).status_code == 200
    before = _snapshot()
    assert _push(api, change)[0]["reason"] == "device_revoked"
    assert client.post("/api/v1/sync/push", json={"changes": [change]}).status_code == 401
    assert _snapshot() == before


@pytest.mark.parametrize("failure", ["append", "commit"])
def test_failure_rolls_back_receipts_logs_and_cursor_then_retry_applies_once(api, monkeypatch, failure):
    first = _change(timestamp=NOW + timedelta(days=1))
    second = {**_change(entity_id="weight_unit"), "data": {"settings": {"weight_unit": "kg"}}}
    before = _snapshot()
    broadcast = AsyncMock()
    monkeypatch.setattr(ws_manager, "broadcast_sync_change", broadcast)
    with monkeypatch.context() as patch:
        if failure == "commit":
            def fail_commit(db):
                db.flush()
                raise RuntimeError("settings receipt commit failure")
            patch.setattr(Session, "commit", fail_commit)
        else:
            original = settings_module.append_sync_change

            def fail_append(*args, **kwargs):
                row = original(*args, **kwargs)
                if kwargs["entity_id"] == second["entity_id"]:
                    args[0].flush()
                    raise RuntimeError("settings receipt append failure")
                return row

            patch.setattr(settings_module, "append_sync_change", fail_append)
        with pytest.raises(RuntimeError, match="settings receipt .* failure"):
            _push(api, first, first, second)
    assert _snapshot() == before
    assert _pull(api)["changes"] == []
    broadcast.assert_not_awaited()
    results = _push(api, first, first, second)
    assert [row["status"] for row in results] == ["accepted", "skipped", "accepted"]
    assert results[0]["effective_updated_at"] == results[1]["effective_updated_at"]
    with _database() as db:
        assert db.query(SyncChange).count() == 2
        assert db.query(SyncChange).filter(SyncChange.request_fingerprint.is_not(None)).count() == 2
        assert db.query(SyncCursor).filter_by(user_id=api[2]).count() == 1
    assert broadcast.await_count == 2


def test_response_failure_after_commit_preserves_original_future_receipt(api, monkeypatch):
    change = _change(timestamp=NOW + timedelta(days=1))
    monkeypatch.setattr(ws_manager, "broadcast_sync_change", AsyncMock(side_effect=RuntimeError("response lost")))
    with pytest.raises(RuntimeError, match="response lost"):
        _push(api, change)
    before = _snapshot()
    page = _pull(api)
    broadcast = AsyncMock()
    monkeypatch.setattr(ws_manager, "broadcast_sync_change", broadcast)
    monkeypatch.setattr(push_module, "utc_now", lambda: NOW + timedelta(minutes=1))
    result = _push(api, change)[0]
    assert (result["status"], result["reason"]) == ("skipped", "idempotent")
    _assert_receipt(result, page["changes"][0]["updated_at"])
    assert _snapshot() == before
    assert _pull(api) == page
    broadcast.assert_not_awaited()


def test_newer_partial_payloads_remain_unmerged_append_only_logs(api):
    first = _change()
    partial = {**first, "data": {"settings": {"theme": None}}, "updated_at": (NOW - timedelta(seconds=30)).isoformat()}
    empty_patch = {**first, "data": {}, "updated_at": NOW.isoformat()}
    results = _push(api, first, partial, empty_patch)
    assert [row["status"] for row in results] == ["accepted"] * 3
    page = _pull(api)
    assert [row["data"] for row in page["changes"]] == [first["data"], partial["data"], {}]
    effective = api[0].get("/api/v1/settings", headers=api[1]).json()
    assert effective["settings"]["theme"] == "system"
    assert effective["settings"]["show_system_logs"] is True
    assert results[-1]["settings_fields"] == []
    for result, pulled in zip(results, page["changes"]):
        _assert_receipt(result, pulled["updated_at"])
    before = _snapshot()
    assert _push(api, empty_patch)[0]["status"] == "skipped"
    assert _snapshot() == before
