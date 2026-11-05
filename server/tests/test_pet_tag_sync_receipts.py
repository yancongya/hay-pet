"""Pet/tag receipts on isolated authenticated HTTP and SQLite paths."""

from copy import deepcopy
from datetime import datetime, timedelta
import importlib
from unittest.mock import AsyncMock

import pytest
from sqlalchemy.orm import Session

from src.api import pets as pets_api
from src.models.pet import Pet
from src.models.sync import SyncChange
from src.models.user_tag import UserTag
from src.schemas.pet import PetCreate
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


def test_pet_rest_crud_commits_canonical_stream_before_broadcast(api, monkeypatch):
    monkeypatch.setattr(pets_api, "utc_now", lambda: NOW, raising=False)
    observed = []

    async def observe_committed(**notification):
        with _database() as db:
            latest = db.query(SyncChange).order_by(SyncChange.change_id.desc()).first()
            assert latest is not None
            assert latest.entity_id == notification["entity_id"]
            assert latest.action == notification["action"]
            assert (db.get(Pet, latest.entity_id) is None) == (latest.action == "delete")
        observed.append(notification)

    monkeypatch.setattr(ws_manager, "broadcast_sync_change", observe_committed)
    client, headers, user_id = api
    response = client.post("/api/v1/pets", headers=headers, json={"name": "REST pet", "type": "cat"})
    assert response.status_code == 200, response.text
    created = response.json()
    url = f"/api/v1/pets/{created['id']}"
    response = client.patch(url, headers=headers, json={"name": "REST edit", "neutered": False})
    assert response.status_code == 200, response.text
    edited = response.json()
    assert client.delete(url, headers=headers).status_code == 200
    page = _pull(api)
    assert [row["action"] for row in page["changes"]] == ["create", "update", "delete"]
    assert [row["data"] for row in page["changes"]] == [created, edited, None]
    assert [datetime.fromisoformat(row["updated_at"]) for row in page["changes"]] == [
        NOW + timedelta(microseconds=step) for step in range(3)
    ]
    assert observed == [
        dict(user_id=user_id, entity_type="pet", entity_id=created["id"], action=action, device_id=None)
        for action in ("create", "update", "delete")
    ]
    with _database() as db:
        assert all(row.request_fingerprint is None for row in db.query(SyncChange))


@pytest.mark.parametrize("entity_type", ENTITY_TYPES)
@pytest.mark.parametrize("ahead", ("row", "history"))
def test_rest_versions_advance_past_fast_clock_rows_and_history(api, monkeypatch, entity_type, ahead):
    monkeypatch.setattr(push_module, "utc_now", lambda: NOW)
    monkeypatch.setattr(pets_api, "utc_now", lambda: NOW, raising=False)
    monkeypatch.setattr(tag_service, "utc_now", lambda: NOW)
    original = _change(api, entity_type)
    original["updated_at"] = (NOW + timedelta(days=1)).isoformat()
    assert _push(api, original)[0]["status"] == "accepted"
    latest_stamp = NOW + timedelta(seconds=5, microseconds=321)
    with _database() as db:
        if ahead == "row":
            db.get(Pet if entity_type == "pet" else UserTag, original["entity_id"]).updated_at = latest_stamp
        else:
            append_sync_change(
                db, user_id=api[2], entity_type=entity_type, entity_id=original["entity_id"],
                action="update", data=_read(api, original), updated_at=latest_stamp,
            )
        db.commit()
    path = "pets" if entity_type == "pet" else "tags"
    url = f"/api/v1/{path}/{original['entity_id']}"
    for step in (1, 2):
        response = api[0].put(url, headers=api[1], json={"name": f"REST version {step}"})
        assert response.status_code == 200, response.text
        row = response.json()
        assert datetime.fromisoformat(row["updated_at"]) == latest_stamp + timedelta(microseconds=step)
        if entity_type == "user_tag":
            assert row["version"] == step + 1
        assert _pull(api)["changes"][-1]["data"] == row
    assert api[0].delete(url, headers=api[1]).status_code in (200, 204)
    tombstone = _pull(api)["changes"][-1]
    assert tombstone["action"] == "delete"
    assert datetime.fromisoformat(tombstone["updated_at"]) == latest_stamp + timedelta(microseconds=3)
    if entity_type == "user_tag":
        assert tombstone["data"]["version"] == 4
        assert tombstone["data"]["deleted_at"] == tombstone["updated_at"]


@pytest.mark.parametrize("entity_type", ENTITY_TYPES)
@pytest.mark.parametrize("remote_action", ("update", "delete"))
def test_old_push_receipts_survive_rest_writes_but_new_requests_cannot_resurrect(api, monkeypatch, entity_type, remote_action):
    original = _change(api, entity_type)
    edited = _later(original, action="update", data={"name": "Accepted edit", "version": 2})
    assert [row["status"] for row in _push(api, original, edited)] == ["accepted", "accepted"]
    path = "pets" if entity_type == "pet" else "tags"
    url = f"/api/v1/{path}/{original['entity_id']}"
    response = api[0].put(url, headers=api[1], json={"name": "REST wins"})
    assert response.status_code == 200, response.text
    if remote_action == "delete":
        assert api[0].delete(url, headers=api[1]).status_code in (200, 204)
    before = _snapshot()
    broadcast = AsyncMock()
    monkeypatch.setattr(ws_manager, "broadcast_sync_change", broadcast)
    assert [row["status"] for row in _push(api, original, edited)] == ["skipped", "skipped"]
    if remote_action == "delete":
        for action in ("create", "update"):
            fresh = {**original, "action": action, "updated_at": (datetime.now() + timedelta(days=2)).isoformat()}
            result = _push(api, fresh)[0]
            assert (result["status"], result["reason"]) == (
                "rejected", "pet_deleted" if entity_type == "pet" else "Deleted tag ids cannot be reused",
            )
        assert _read(api, original) is None
    else:
        assert _read(api, original)["name"] == "REST wins"
    assert _snapshot() == before
    broadcast.assert_not_awaited()


@pytest.mark.parametrize("entity_type", ENTITY_TYPES)
@pytest.mark.parametrize("action", ("create", "update", "delete"))
@pytest.mark.parametrize("failure", ("flush", "commit"))
def test_rest_failure_rolls_back_row_and_stream_without_broadcast(api, monkeypatch, entity_type, action, failure):
    path = "pets" if entity_type == "pet" else "tags"
    url = f"/api/v1/{path}"
    if action != "create":
        response = api[0].post(url, headers=api[1], json=_change(api, entity_type)["data"])
        assert response.status_code in (200, 201), response.text
        url += f"/{response.json()['id']}"
    before = _snapshot()
    broadcast = AsyncMock()
    monkeypatch.setattr(ws_manager, "broadcast_sync_change", broadcast)
    original_flush = Session.flush

    def fail_after_log_flush(db, *args, **kwargs):
        fail = any(isinstance(row, SyncChange) for row in db.new)
        original_flush(db, *args, **kwargs)
        if fail:
            raise RuntimeError("injected REST failure")

    def fail_commit(db):
        db.flush()
        raise RuntimeError("injected REST failure")

    method = {"create": "post", "update": "put", "delete": "delete"}[action]
    kwargs = {} if action == "delete" else {"json": {"name": "Failed REST write", "scope": "photo"}}
    with monkeypatch.context() as patch:
        patch.setattr(Session, failure, fail_commit if failure == "commit" else fail_after_log_flush)
        with pytest.raises(RuntimeError, match="injected REST failure"):
            getattr(api[0], method)(url, headers=api[1], **kwargs)
    assert _snapshot() == before
    broadcast.assert_not_awaited()


@pytest.mark.parametrize("entity_type", ENTITY_TYPES)
@pytest.mark.parametrize("legacy", ("row-only", "snapshot", "tombstone"))
def test_legacy_state_without_fingerprint_cannot_ack_same_stamp(api, entity_type, legacy):
    original = _change(api, entity_type)
    assert _push(api, original)[0]["status"] == "accepted"
    with _database() as db:
        log = db.query(SyncChange).one()
        if legacy == "row-only":
            db.delete(log)
        else:
            log.request_fingerprint = None
            if legacy == "tombstone":
                db.delete(db.get(Pet if entity_type == "pet" else UserTag, original["entity_id"]))
                log.action, log.data = "delete", None
                original["action"], original["data"] = "delete", None
        db.commit()
    before = _snapshot()
    result = _push(api, original)[0]
    assert (result["status"], result["reason"]) == ("rejected", "version_conflict")
    assert _snapshot() == before


def test_tag_rest_cannot_reuse_a_history_only_id(api):
    original = _change(api, "user_tag")
    deleted = _later(original, action="delete", data=None)
    assert _push(api, deleted)[0]["status"] == "accepted"
    before = _snapshot()
    response = api[0].post("/api/v1/tags", headers=api[1], json=original["data"])
    assert response.status_code == 409, response.text
    assert _snapshot() == before


@pytest.mark.parametrize("entity_type", ENTITY_TYPES)
def test_lost_response_after_commit_replays_the_original_receipt(api, monkeypatch, entity_type):
    monkeypatch.setattr(push_module, "utc_now", lambda: NOW)
    original = _change(api, entity_type)
    original["updated_at"] = (NOW + timedelta(days=1)).isoformat()
    monkeypatch.setattr(ws_manager, "broadcast_sync_change", AsyncMock(side_effect=RuntimeError("response lost")))
    with pytest.raises(RuntimeError, match="response lost"):
        _push(api, original)
    before = _snapshot()
    assert _read(api, original) is not None
    assert len(_pull(api)["changes"]) == 1
    broadcast = AsyncMock()
    monkeypatch.setattr(ws_manager, "broadcast_sync_change", broadcast)
    monkeypatch.setattr(push_module, "utc_now", lambda: NOW + timedelta(minutes=1))
    result = _push(api, original)[0]
    assert (result["status"], result["reason"]) == ("skipped", "idempotent")
    assert _snapshot() == before
    broadcast.assert_not_awaited()


@pytest.mark.parametrize("entity_type", ENTITY_TYPES)
def test_rejected_flushed_item_rolls_back_only_its_savepoint(api, monkeypatch, entity_type):
    failed = _change(api, entity_type)
    first, last = _change(api, entity_type), _change(api, entity_type)
    first["data"]["name"], last["data"]["name"] = "First item", "Last item"
    module = push_module if entity_type == "pet" else tag_service
    original_append = module.append_sync_change
    broadcast = AsyncMock()
    monkeypatch.setattr(ws_manager, "broadcast_sync_change", broadcast)

    def reject_after_flush(db, **kwargs):
        log = original_append(db, **kwargs)
        if kwargs["entity_id"] == failed["entity_id"]:
            db.flush()
            if entity_type == "pet":
                PetCreate.model_validate({"name": None})
            raise tag_service.UserTagError("injected item rejection")
        return log

    with monkeypatch.context() as patch:
        patch.setattr(module, "append_sync_change", reject_after_flush)
        results = _push(api, first, failed, last)
    assert [row["status"] for row in results] == ["accepted", "rejected", "accepted"]
    assert _read(api, failed, include_deleted=True) is None
    assert [row["entity_id"] for row in _pull(api)["changes"]] == [first["entity_id"], last["entity_id"]]
    assert broadcast.await_count == 2
    assert _push(api, failed)[0]["status"] == "accepted"
    assert _push(api, failed)[0]["status"] == "skipped"


def test_new_timestamp_does_not_ack_a_different_tag_payload_with_old_integer_version(api):
    original = _change(api, "user_tag")
    assert _push(api, original)[0]["status"] == "accepted"
    altered = _later(original, action="update", data={"name": "Not accepted", "version": 1})
    before = _snapshot()
    result = _push(api, altered)[0]
    assert (result["status"], result["reason"]) == ("rejected", "Tag version is not newer")
    assert _snapshot() == before
