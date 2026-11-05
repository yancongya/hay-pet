"""Pet/tag receipts on isolated authenticated HTTP and SQLite paths."""

from copy import deepcopy
from datetime import datetime, timedelta
import importlib
from unittest.mock import AsyncMock

import pytest
from sqlalchemy.orm import Session

from src.models.pet import Pet
from src.models.sync import SyncChange
from src.models.user_tag import UserTag
from src.services.record_sync import record_request_fingerprint
from src.services.sync_changes import append_sync_change
from src.websocket_manager import ws_manager
from test_pet_tag_push_lifecycle import (
    ENTITY_TYPES, _account, _change, _database, _later, _pull, _push,
    _read, _snapshot, api,
)


push_module = importlib.import_module("src.routers.sync.push")
tag_service = importlib.import_module("src.services.user_tag_service")
NOW = datetime(2026, 11, 5, 8, 0, 0, 123456)


@pytest.mark.parametrize("entity_type", ENTITY_TYPES)
@pytest.mark.parametrize("remote_action", ("update", "delete"))
@pytest.mark.parametrize("future", (False, True), ids=("original-clock", "clamped-clock"))
def test_exact_history_replay_preserves_later_state(api, monkeypatch, entity_type, remote_action, future):
    monkeypatch.setattr(push_module, "utc_now", lambda: NOW)
    original = _change(api, entity_type)
    original["updated_at"] = (NOW + timedelta(days=1) if future else NOW - timedelta(minutes=1)).isoformat()
    broadcast = AsyncMock()
    monkeypatch.setattr(ws_manager, "broadcast_sync_change", broadcast)
    reordered = {**original, "data": dict(reversed(list(original["data"].items())))}
    assert [row["status"] for row in _push(api, original, original, reordered)] == [
        "accepted", "skipped", "skipped",
    ]
    assert broadcast.await_count == 1
    with _database() as db:
        receipt = db.query(SyncChange).one()
        assert receipt.request_fingerprint == record_request_fingerprint(api[2], original)
        assert receipt.updated_at == (NOW + timedelta(seconds=5) if future else NOW - timedelta(minutes=1))

    monkeypatch.setattr(push_module, "utc_now", lambda: NOW + timedelta(minutes=1))
    remote = {**original, "action": remote_action, "device_id": "other-device",
              "updated_at": (NOW + timedelta(seconds=30)).isoformat(),
              "data": None if remote_action == "delete" else {"name": "Remote edit", "version": 2}}
    assert _push(api, remote)[0]["status"] == "accepted"
    before, page = _snapshot(), _pull(api)
    broadcast.reset_mock()
    monkeypatch.setattr(push_module, "utc_now", lambda: NOW + timedelta(minutes=2))
    assert _push(api, original)[0] == {
        "entity_type": entity_type, "entity_id": original["entity_id"],
        "status": "skipped", "reason": "idempotent",
    }
    assert _snapshot() == before
    assert _pull(api) == page
    assert len(page["changes"]) == 2
    broadcast.assert_not_awaited()


@pytest.mark.parametrize("entity_type", ENTITY_TYPES)
@pytest.mark.parametrize("different", ("data", "partial-data", "action", "device", "raw-version", "json-type"))
def test_same_effective_stamp_different_request_is_not_a_receipt(api, monkeypatch, entity_type, different):
    monkeypatch.setattr(push_module, "utc_now", lambda: NOW)
    original = _change(api, entity_type)
    original["updated_at"] = (NOW + timedelta(days=1)).isoformat()
    assert _push(api, original)[0]["status"] == "accepted"
    altered = deepcopy(original)
    if different == "data":
        altered["data"]["name"] = "Not the accepted request"
    elif different == "partial-data":
        altered["data"] = {"name": original["data"]["name"]}
    elif different == "action":
        altered["action"] = "update"
    elif different == "device":
        altered["device_id"] = "another-device"
    elif different == "raw-version":
        altered["updated_at"] += "+00:00"
    else:
        altered["data"]["neutered" if entity_type == "pet" else "enabled"] = 1
    before = _snapshot()
    result = _push(api, altered)[0]
    assert (result["status"], result["reason"]) == ("rejected", "version_conflict")
    assert _snapshot() == before


@pytest.mark.parametrize("entity_type", ENTITY_TYPES)
@pytest.mark.parametrize("action", ("create", "update", "delete"))
@pytest.mark.parametrize("history_action", ("create", "delete"))
def test_foreign_history_without_row_is_an_ownership_guard(api, entity_type, action, history_action):
    other = _account(api[0], "foreign_history_owner")
    attack = _change(api, entity_type)
    attack["action"] = action
    if action == "delete":
        attack["data"] = None
    with _database() as db:
        append_sync_change(
            db, user_id=other[2], entity_type=entity_type, entity_id=attack["entity_id"],
            action=history_action, data=None,
            updated_at=datetime.fromisoformat(attack["updated_at"]) - timedelta(seconds=1),
        )
        db.commit()
    before = _snapshot()
    result = _push(api, attack)[0]
    assert (result["status"], result["reason"]) == (
        "rejected", "pet_not_found" if entity_type == "pet" else "Tag not found",
    )
    assert _snapshot() == before
    assert _pull(api)["changes"] == []
    valid = _change(api, entity_type)
    assert [row["status"] for row in _push(api, attack, valid)] == ["rejected", "accepted"]


@pytest.mark.parametrize("entity_type", ENTITY_TYPES)
@pytest.mark.parametrize("ownership", ("row", "history"))
def test_ownership_is_rechecked_before_an_existing_exact_receipt(api, entity_type, ownership):
    original = _change(api, entity_type)
    assert _push(api, original)[0]["status"] == "accepted"
    other = _account(api[0], "receipt_new_owner")
    with _database() as db:
        row = db.get(Pet if entity_type == "pet" else UserTag, original["entity_id"])
        if ownership == "row":
            row.user_id = other[2]
        else:
            db.delete(row)
            append_sync_change(
                db, user_id=other[2], entity_type=entity_type, entity_id=original["entity_id"],
                action="delete", data=None, updated_at=datetime.fromisoformat(original["updated_at"]),
            )
        db.commit()
    before = _snapshot()
    result = _push(api, original)[0]
    assert (result["status"], result["reason"]) == (
        "rejected", "pet_not_found" if entity_type == "pet" else "Tag not found",
    )
    assert _snapshot() == before


@pytest.mark.parametrize("entity_type", ENTITY_TYPES)
@pytest.mark.parametrize("action", ("create", "update", "delete"))
def test_sync_log_failure_rolls_back_business_item_and_entire_failed_batch(api, monkeypatch, entity_type, action):
    original = _change(api, entity_type)
    if action != "create":
        assert _push(api, original)[0]["status"] == "accepted"
    failed = _later(original, action=action, data=None if action == "delete" else {**original["data"], "version": 2})
    valid = _change(api, "pet")
    valid["data"]["name"] = "Earlier batch item"
    before = _snapshot()
    broadcast = AsyncMock()
    monkeypatch.setattr(ws_manager, "broadcast_sync_change", broadcast)
    original_flush = Session.flush

    def fail_after_log_flush(db, *args, **kwargs):
        fail = any(isinstance(row, SyncChange) and row.entity_id == failed["entity_id"] for row in db.new)
        original_flush(db, *args, **kwargs)
        if fail:
            raise RuntimeError("injected log flush failure")

    with monkeypatch.context() as patch:
        patch.setattr(Session, "flush", fail_after_log_flush)
        with pytest.raises(RuntimeError, match="injected log flush failure"):
            _push(api, valid, failed)
    assert _snapshot() == before
    broadcast.assert_not_awaited()
    assert [row["status"] for row in _push(api, valid, failed)] == ["accepted", "accepted"]
    assert _push(api, failed)[0]["status"] == "skipped"


def test_tag_repeated_delete_request_gets_one_durable_receipt_per_request(api):
    original = _change(api, "user_tag")
    assert _push(api, original)[0]["status"] == "accepted"
    first = _later(original, action="delete", data=None)
    second = _later(first)
    assert [row["status"] for row in _push(api, first, second)] == ["accepted", "accepted"]
    before = _snapshot()
    assert [row["status"] for row in _push(api, first, second)] == ["skipped", "skipped"]
    assert _snapshot() == before
    with _database() as db:
        assert [row.request_fingerprint for row in db.query(SyncChange).order_by(SyncChange.change_id)] == [
            record_request_fingerprint(api[2], change) for change in (original, first, second)
        ]
