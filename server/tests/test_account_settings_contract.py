"""Real authenticated settings projection, leaf versions and legacy safety."""

from contextlib import contextmanager
from datetime import datetime, timedelta
import importlib
import json
from unittest.mock import AsyncMock

from fastapi.testclient import TestClient
import pytest

from src.database import get_db
from src.main import app
from src.models.sync import SyncChange, SyncCursor
from src.models.user import User
from src.services import account_settings as settings
from src.services.record_sync import RecordSyncError
from src.services.sync_changes import append_sync_change
from src.websocket_manager import ws_manager


push_module = importlib.import_module("src.routers.sync.push")
NOW = datetime(2026, 11, 5, 9, 0, 0, 123456)


@contextmanager
def database():
    dependency = app.dependency_overrides[get_db]()
    try:
        yield next(dependency)
    finally:
        dependency.close()


def register(client, name):
    response = client.post("/api/v1/auth/register", json={
        "username": name, "email": f"{name}@haypet.invalid", "password": "isolated-test-password",
    })
    assert response.status_code in (200, 201), response.text
    body = response.json()
    return {"Authorization": f"Bearer {body['access_token']}"}, body["user"]["id"]


@pytest.fixture
def api(monkeypatch):
    monkeypatch.setattr(push_module, "utc_now", lambda: NOW)
    with TestClient(app) as client:
        headers, user_id = register(client, "settings_fields_owner")
        yield client, headers, user_id


def change(field, value, *, seconds=-30, action="update", legacy=None, entity_id=None):
    return {
        "entity_type": "settings", "entity_id": entity_id or field, "action": action,
        "data": None if action == "delete" else (legacy if legacy is not None else {
            "protocol_version": 2, "settings": settings.nested_settings({field: value}),
        }),
        "device_id": "fields-device", "updated_at": (NOW + timedelta(seconds=seconds)).isoformat(),
    }


def push(api, *changes):
    client, headers, _ = api
    response = client.post("/api/v1/sync/push", headers=headers, json={"changes": changes})
    assert response.status_code == 200, response.text
    return response.json()["results"]


def snapshot(api):
    client, headers, _ = api
    response = client.get("/api/v1/settings", headers=headers)
    assert response.status_code == 200, response.text
    assert response.headers["cache-control"] == "no-store"
    return response.json()


def row_snapshot():
    with database() as db:
        return [(row.id, row.change_id, row.entity_id, row.data, row.updated_at, row.request_fingerprint)
                for row in db.query(SyncChange).order_by(SyncChange.change_id).all()]


def test_empty_snapshot_is_authenticated_read_only_and_account_scoped(api):
    client, headers, user_id = api
    assert client.get("/api/v1/settings").status_code == 401
    assert snapshot(api) == {"protocol_version": 2, "settings": settings.nested_settings(settings.DEFAULTS),
                             "field_versions": {}}
    with database() as db:
        assert db.query(SyncChange).count() == 0
        assert db.query(SyncCursor).count() == 0
    assert push(api, change("theme", "dark"))[0]["status"] == "accepted"
    other, other_id = register(client, "settings_fields_other")
    assert other_id != user_id
    assert snapshot((client, other, other_id))["field_versions"] == {}
    assert snapshot((client, other, other_id))["settings"]["theme"] == "system"
    with database() as db:
        cursor = db.query(SyncCursor).filter_by(user_id=user_id).one()
        cursor.last_change_id = 72
        db.commit()
    before = row_snapshot()
    snapshot(api)
    assert row_snapshot() == before
    with database() as db:
        assert db.query(SyncCursor).filter_by(user_id=user_id).one().last_change_id == 72


def test_later_unrelated_leaf_does_not_block_an_earlier_timestamp(api):
    first = push(api, change("theme", "dark", seconds=-10))[0]
    second = push(api, change("weight_unit", "kg", seconds=-20))[0]
    assert first["status"] == second["status"] == "accepted"
    value = snapshot(api)
    assert value["settings"]["theme"] == "dark"
    assert value["settings"]["weight_unit"] == "kg"
    assert second["settings_revision"] > first["settings_revision"]
    assert second["effective_updated_at"] < first["effective_updated_at"]
    assert second["settings_fields"] == ["weight_unit"]
    assert value["field_versions"]["theme"]["revision"] == first["settings_revision"]
    assert value["field_versions"]["weight_unit"]["revision"] == second["settings_revision"]


def test_same_leaf_conflict_is_checked_across_legacy_entity_ids(api):
    push(api, change("theme", "dark", seconds=-10))
    before = row_snapshot()
    stale = change("theme", "light", seconds=-20, entity_id="appearance", legacy={"theme": "light"})
    assert push(api, stale)[0]["reason"] == "older_than_existing"
    assert row_snapshot() == before
    assert snapshot(api)["settings"]["theme"] == "dark"


def test_legacy_single_field_snapshot_cannot_restore_stale_defaults(api):
    push(api, change("weight_unit", "kg", seconds=-20))
    legacy = {"settings": {"themeMode": "dark", "weightUnit": "g", "mediaSettings": {"maxVideoSize": 50}}}
    result = push(api, change("theme", None, seconds=-10, legacy=legacy))[0]
    assert result["status"] == "accepted"
    assert result["settings_fields"] == ["theme"]
    value = snapshot(api)
    assert value["settings"]["theme"] == "dark"
    assert value["settings"]["weight_unit"] == "kg"
    assert "media.max_video_size" not in value["field_versions"]
    with database() as db:
        assert json.loads(db.query(SyncChange).filter_by(entity_id="theme").one().data) == legacy


def test_partial_media_and_reset_preserve_other_fields(api):
    push(api, change("media.max_video_size", 80, seconds=-30),
         change("media.allow_video", False, seconds=-20))
    first = snapshot(api)
    reset = push(api, change("media.max_video_size", None, seconds=-10))[0]
    current = snapshot(api)
    assert current["settings"]["media"]["max_video_size"] == 50
    assert current["settings"]["media"]["allow_video"] is False
    assert current["field_versions"]["media.allow_video"] == first["field_versions"]["media.allow_video"]
    assert reset["settings_fields"] == ["media.max_video_size"]
    assert current["field_versions"]["media.max_video_size"]["revision"] == reset["settings_revision"]
    assert push(api, change("media.allow_video", None, seconds=-5, action="delete"))[0]["status"] == "accepted"
    assert snapshot(api)["settings"]["media"]["allow_video"] is True


def test_empty_legacy_patch_and_unknown_first_delete_do_not_clear_settings(api):
    push(api, change("theme", "dark", seconds=-30))
    before = snapshot(api)
    assert push(api, change("unused", None, seconds=-20, legacy={}))[0]["settings_fields"] == []
    assert push(api, change("never-used", None, seconds=-10, action="delete"))[0]["settings_fields"] == []
    assert snapshot(api) == before


def test_legacy_group_delete_resets_only_its_previously_recorded_fields(api):
    push(api, change("weight_unit", "kg", seconds=-40),
         change("theme", None, seconds=-30, entity_id="appearance",
                legacy={"settings": {"theme": "dark", "showSystemLogs": False}}))
    request = change("appearance", None, seconds=-20, action="delete")
    first = push(api, request)[0]
    assert first["settings_fields"] == ["show_system_logs", "theme"]
    value = snapshot(api)["settings"]
    assert value["theme"] == "system" and value["show_system_logs"] is True
    assert value["weight_unit"] == "kg"
    push(api, change("theme", "light", seconds=-10))
    before = row_snapshot()
    assert push(api, request)[0] == {**first, "status": "skipped", "reason": "idempotent"}
    assert row_snapshot() == before
    assert snapshot(api)["settings"]["theme"] == "light"


@pytest.mark.parametrize("field,value", [("theme", "blue"), ("show_system_logs", 1),
    ("media.allow_video", "false"), ("media.max_video_size", 101),
    ("media.max_video_size", 50.5), ("media.max_avatar_size", 0),
    ("media.max_cover_size", True), ("date_format", "now"), ("language", "xx"),
    ("weight_unit", "oz"), ("private_token", "must-not-persist")])
def test_invalid_values_never_write_or_broadcast(api, monkeypatch, field, value):
    broadcast = AsyncMock()
    monkeypatch.setattr(ws_manager, "broadcast_sync_change", broadcast)
    before = row_snapshot()
    assert push(api, change(field, value))[0]["reason"] == "invalid_settings_payload"
    assert row_snapshot() == before
    broadcast.assert_not_awaited()


@pytest.mark.parametrize("data", [
    {"protocol_version": 2, "settings": {}},
    {"protocol_version": 2, "settings": {"theme": "dark", "weight_unit": "kg"}},
    {"protocol_version": 2, "settings": {"theme": "dark"}, "access_token": "must-not-persist"},
    {"protocol_version": True, "settings": {"theme": "dark"}},
    {"settings": {"theme": "dark", "themeMode": "light"}},
    {"settings": {"theme": "dark"}, "api_key": "must-not-persist"},
])
def test_ambiguous_or_secret_payloads_are_rejected(api, data):
    before = row_snapshot()
    assert push(api, change("theme", None, legacy=data))[0]["status"] == "rejected"
    assert row_snapshot() == before


@pytest.mark.parametrize("field", list(settings.DEFAULTS))
def test_all_shared_leaves_have_stable_revision_and_clear_semantics(api, field):
    value = settings.DEFAULTS[field]
    first = push(api, change(field, value))[0]
    assert first["status"] == "accepted" and first["settings_fields"] == [field]
    result = snapshot(api)
    assert result["field_versions"][field] == {
        "revision": first["settings_revision"], "updated_at": first["effective_updated_at"],
    }
    reset = change(field, None, seconds=-20)
    second = push(api, reset)[0]
    assert second["settings_revision"] > first["settings_revision"]
    before = row_snapshot()
    assert push(api, reset)[0] == {**second, "status": "skipped", "reason": "idempotent"}
    assert row_snapshot() == before


def test_bad_legacy_known_values_are_retained_and_fail_projection(api):
    request = change("theme", "dark")
    accepted = push(api, request)[0]
    with database() as db:
        append_sync_change(db, user_id=api[2], entity_type="settings", entity_id="legacy",
                           action="update", data={"settings": {"weightUnit": "invalid"}},
                           updated_at=NOW - timedelta(seconds=10))
        db.commit()
    before = row_snapshot()
    response = api[0].get("/api/v1/settings", headers=api[1])
    assert response.status_code == 409 and response.json()["detail"] == "invalid_settings_history"
    assert push(api, change("language", "en"))[0]["reason"] == "invalid_settings_history"
    assert push(api, request)[0] == {**accepted, "status": "skipped", "reason": "idempotent"}
    assert row_snapshot() == before


def test_unknown_historical_fields_are_not_exposed_or_rewritten(api):
    with database() as db:
        append_sync_change(db, user_id=api[2], entity_type="settings", entity_id="legacy",
                           action="update", data={"theme": "dark", "unknown": "old-private-data"},
                           updated_at=NOW - timedelta(seconds=10))
        db.commit()
    before = row_snapshot()
    value = snapshot(api)
    assert value["settings"]["theme"] == "dark"
    assert "old-private-data" not in json.dumps(value)
    assert row_snapshot() == before


def test_failed_projection_rolls_back_its_log_and_next_batch_item_can_commit(api, monkeypatch):
    original = settings.append_sync_change

    def fail_first(db, **kwargs):
        result = original(db, **kwargs)
        if kwargs["entity_id"] == "theme":
            db.flush()
            raise RecordSyncError("injected_failure")
        return result

    monkeypatch.setattr(settings, "append_sync_change", fail_first)
    first, second = push(api, change("theme", "dark"), change("language", "en"))
    assert first["status"] == "rejected" and second["status"] == "accepted"
    value = snapshot(api)
    assert value["settings"]["theme"] == "system"
    assert value["settings"]["language"] == "en"
    assert set(value["field_versions"]) == {"language"}
    assert len(row_snapshot()) == 1


def test_disabled_account_cannot_read_effective_settings(api):
    with database() as db:
        db.get(User, api[2]).is_enabled = False
        db.commit()
    assert api[0].get("/api/v1/settings", headers=api[1]).status_code in (401, 403)


@pytest.mark.parametrize("timestamp", ["", "not-a-date", "2026-99-99T00:00:00", "Infinity"])
def test_invalid_timestamp_never_becomes_a_current_settings_write(api, timestamp):
    before = row_snapshot()
    result = push(api, {**change("theme", "dark"), "updated_at": timestamp})[0]
    assert result["reason"] == "invalid_settings_payload"
    assert row_snapshot() == before
    assert snapshot(api)["field_versions"] == {}


def test_same_timestamp_on_distinct_fields_and_alias_conflicts(api):
    first, second = push(api, change("theme", "dark"), change("weight_unit", "kg"))
    assert first["status"] == second["status"] == "accepted"
    before = row_snapshot()
    alias = change("theme", None, entity_id="themeMode", legacy={"themeMode": "light"})
    assert push(api, alias)[0]["reason"] == "version_conflict"
    assert row_snapshot() == before
    assert snapshot(api)["settings"]["theme"] == "dark"


def test_legacy_known_field_with_malformed_unrelated_known_value_is_not_silently_accepted(api):
    request = change("theme", None, legacy={"settings": {
        "theme": "dark", "weightUnit": "unknown-unit",
    }})
    assert push(api, request)[0]["reason"] == "invalid_settings_payload"
    assert row_snapshot() == []


def test_backdated_legacy_field_cannot_expand_an_already_accepted_delete_scope(api):
    removed = push(api, change("appearance", None, seconds=-10, action="delete"))[0]
    assert removed["settings_fields"] == []
    before = row_snapshot()
    earlier = change("theme", None, entity_id="appearance", seconds=-20,
                     legacy={"theme": "dark"})
    assert push(api, earlier)[0]["reason"] == "older_than_existing"
    assert row_snapshot() == before
    assert snapshot(api)["field_versions"] == {}
    later = {**earlier, "updated_at": (NOW - timedelta(seconds=5)).isoformat()}
    accepted = push(api, later)[0]
    assert accepted["status"] == "accepted"
    current = snapshot(api)
    assert current["settings"]["theme"] == "dark"
    assert current["field_versions"]["theme"]["revision"] == accepted["settings_revision"]


@pytest.mark.parametrize("entity_id", ["theme", "appearance", "media"])
def test_historical_delete_payload_is_ignored_without_rewriting_the_log(api, entity_id):
    push(api, change("weight_unit", "kg", seconds=-40))
    with database() as db:
        append_sync_change(db, user_id=api[2], entity_type="settings", entity_id=entity_id,
                           action="update", data={"theme": "dark", "media": {"max_video_size": 80}},
                           updated_at=NOW - timedelta(seconds=30))
        append_sync_change(db, user_id=api[2], entity_type="settings", entity_id=entity_id,
                           action="delete", data={"settings": {"theme": "invalid-but-unused"}},
                           updated_at=NOW - timedelta(seconds=20))
        db.commit()
    before = row_snapshot()
    current = snapshot(api)
    assert current["settings"]["weight_unit"] == "kg"
    assert current["settings"]["theme"] == "system"
    assert current["settings"]["media"]["max_video_size"] == 50
    assert row_snapshot() == before
    assert push(api, change("language", "en", seconds=-10))[0]["status"] == "accepted"
