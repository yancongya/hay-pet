"""Immutable record-push receipts on the real HTTP/SQLite transaction path."""

from concurrent.futures import ThreadPoolExecutor
from copy import deepcopy
from datetime import datetime, timedelta
import hashlib
import importlib
import json
from threading import Barrier, Lock
from unittest.mock import AsyncMock
from uuid import uuid4

from fastapi.testclient import TestClient
import pytest
from sqlalchemy import create_engine, event, inspect, text
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from src.database import Base
from src.main import app
from src.migrations.runtime_schema import ensure_runtime_schema
from src.models.photo import Photo
from src.models.sync import SyncChange, SyncCursor
from src.services import record_sync
from src.utils.time import utc_now
from src.websocket_manager import ws_manager
from test_record_push_projection import (
    CASES, IMAGES, _account, _change, _database, _initial_cursor, _pull, _push, _read, _snapshot, api,
)


push_module = importlib.import_module("src.routers.sync.push")


def _fingerprint(user_id, change):
    canonical = json.dumps(
        {"user_id": user_id, **change}, sort_keys=True, separators=(",", ":"),
        ensure_ascii=True, allow_nan=False,
    )
    return hashlib.sha256(canonical.encode("utf-8")).hexdigest()


def _assert_receipts(api, model, changes, *, deleted=False):
    _, _, user_id, _ = api
    with _database() as db:
        rows = db.query(SyncChange).filter_by(user_id=user_id).order_by(SyncChange.change_id).all()
        receipts = [row for row in rows if row.request_fingerprint is not None]
        assert {row.request_fingerprint for row in receipts} == {
            _fingerprint(user_id, change) for change in changes
        }
        assert len(receipts) == len(changes)
        assert all(row.entity_type == changes[0]["entity_type"] for row in receipts)
        assert all(json.loads(row.data) == {"pet_id": api[3]} for row in receipts if row.action == "delete")
        assert len({row.change_id for row in rows}) == len(rows)
        entity_ids = {change["entity_id"] for change in changes}
        for entity_id in entity_ids:
            assert (db.get(model, entity_id) is None) is deleted
        assert db.query(model).count() == (0 if deleted else len(entity_ids))
        assert db.query(Photo).count() == len(IMAGES) * len(entity_ids)
        assert db.query(SyncCursor).filter_by(user_id=user_id).count() == 1


@pytest.mark.parametrize("entity_type,path,model,payload", CASES)
def test_future_clamped_request_replays_without_any_side_effect(
    api, monkeypatch, entity_type, path, model, payload,
):
    now = utc_now()
    monkeypatch.setattr(push_module, "utc_now", lambda: now)
    change = _change(api, entity_type, payload, timestamp=now + timedelta(days=1))
    assert _push(api, change)[0]["status"] == "accepted"
    with _database() as db:
        assert db.get(model, change["entity_id"]).updated_at == now + timedelta(seconds=5)
    before = _snapshot()
    broadcast = AsyncMock()
    monkeypatch.setattr(ws_manager, "broadcast_sync_change", broadcast)
    monkeypatch.setattr(push_module, "utc_now", lambda: now + timedelta(seconds=20))
    assert _push(api, change)[0] == {
        "entity_type": entity_type, "entity_id": change["entity_id"],
        "status": "skipped", "reason": "idempotent",
    }
    assert _snapshot() == before
    broadcast.assert_not_awaited()
    _assert_receipts(api, model, [change])


@pytest.mark.parametrize("entity_type,path,model,payload", CASES)
@pytest.mark.parametrize("delete", [False, True], ids=["rest-edit", "rest-delete"])
def test_every_accepted_request_can_replay_after_rest_changes(
    api, monkeypatch, entity_type, path, model, payload, delete,
):
    client, headers, _, pet_id = api
    create = _change(api, entity_type, payload)
    update = {**create, "action": "update", "data": {"notes": "Accepted partial update"},
              "updated_at": (utc_now() - timedelta(minutes=5)).isoformat()}
    assert [row["status"] for row in _push(api, create, update)] == ["accepted", "accepted"]
    url = f"/api/v1/pets/{pet_id}/{path}/{create['entity_id']}"
    assert client.put(url, headers=headers, json={"notes": "REST wins", "images": []}).status_code == 200
    if delete:
        assert client.delete(url, headers=headers).status_code == 200
    before = _snapshot()
    page = _pull(api)
    broadcast = AsyncMock()
    monkeypatch.setattr(ws_manager, "broadcast_sync_change", broadcast)
    results = _push(api, create, update, create)
    assert [(row["status"], row["reason"]) for row in results] == [("skipped", "idempotent")] * 3
    assert _snapshot() == before
    assert _pull(api) == page
    broadcast.assert_not_awaited()
    _assert_receipts(api, model, [create, update], deleted=delete)
    if not delete:
        assert _read(api, path, create["entity_id"]).json()["notes"] == "REST wins"


@pytest.mark.parametrize("entity_type,path,model,payload", CASES)
@pytest.mark.parametrize("different", ["data", "device", "action", "raw-version", "extra-data"])
def test_same_version_different_request_is_not_a_receipt(
    api, entity_type, path, model, payload, different,
):
    change = _change(api, entity_type, payload)
    assert _push(api, change)[0]["status"] == "accepted"
    altered = deepcopy(change)
    if different == "data":
        altered["data"]["notes"] = "Different data"
    elif different == "device":
        altered["device_id"] = "another-device"
    elif different == "action":
        altered["action"] = "update"
    elif different == "raw-version":
        altered["updated_at"] += "+00:00"
    else:
        altered["data"]["ignored_by_schema"] = {"nested": [True, 1, None]}
    before = _snapshot()
    result = _push(api, altered)[0]
    assert (result["status"], result["reason"]) == ("rejected", "version_conflict")
    assert _snapshot() == before
    _assert_receipts(api, model, [change])


@pytest.mark.parametrize("entity_type,path,model,payload", CASES)
def test_same_clamped_version_with_different_data_conflicts(api, monkeypatch, entity_type, path, model, payload):
    now = utc_now()
    monkeypatch.setattr(push_module, "utc_now", lambda: now)
    change = _change(api, entity_type, payload, timestamp=now + timedelta(hours=1))
    assert _push(api, change)[0]["status"] == "accepted"
    different = {**change, "data": {**change["data"], "notes": "Not the accepted request"}}
    before = _snapshot()
    assert _push(api, different)[0]["reason"] == "version_conflict"
    assert _snapshot() == before


@pytest.mark.parametrize("entity_type,path,model,payload", CASES)
@pytest.mark.parametrize("action", ["create", "update"])
def test_newer_request_cannot_reuse_deleted_record_id(api, entity_type, path, model, payload, action):
    change = _change(api, entity_type, payload)
    deleted = {**change, "action": "delete", "data": None,
               "updated_at": (utc_now() - timedelta(minutes=5)).isoformat()}
    assert [row["status"] for row in _push(api, change, deleted)] == ["accepted", "accepted"]
    before = _snapshot()
    resurrection = {**change, "action": action, "updated_at": utc_now().isoformat()}
    result = _push(api, resurrection)[0]
    assert (result["status"], result["reason"]) == ("rejected", "record_deleted")
    assert _push(api, change, deleted)[0]["reason"] == "idempotent"
    assert _snapshot() == before
    _assert_receipts(api, model, [change, deleted], deleted=True)


@pytest.mark.parametrize("entity_type,path,model,payload", CASES)
def test_batch_duplicates_and_reordered_json_write_once(api, monkeypatch, entity_type, path, model, payload):
    initial_cursor = _initial_cursor(api)
    change = _change(api, entity_type, payload)
    equivalent = deepcopy(change)
    equivalent["data"] = dict(reversed(list(change["data"].items())))
    different = {**change, "data": {**change["data"], "notes": "Same batch, different request"}}
    broadcast = AsyncMock()
    monkeypatch.setattr(ws_manager, "broadcast_sync_change", broadcast)
    results = _push(api, change, equivalent, change, different)
    assert [row["status"] for row in results] == ["accepted", "skipped", "skipped", "rejected"]
    assert all(row.get("reason") == "idempotent" for row in results[1:3])
    assert results[-1]["reason"] == "version_conflict"
    _assert_receipts(api, model, [change])
    changes = _pull(api, initial_cursor)["changes"]
    assert len(changes) == 3
    assert sorted(row["entity_type"] for row in changes) == sorted([entity_type, "photo", "photo"])
    assert broadcast.await_count == 3


@pytest.mark.parametrize("entity_type,path,model,payload", CASES)
@pytest.mark.parametrize("deleted", [False, True])
def test_receipts_are_user_scoped_and_do_not_bypass_ownership(api, entity_type, path, model, payload, deleted):
    client, headers, _, pet_id = api
    other_headers, other_user, other_pet = _account(client, "receipt_other")
    other = (client, other_headers, other_user, other_pet)
    other_cursor = _initial_cursor(other)
    change = _change(api, entity_type, payload)
    assert _push(api, change)[0]["status"] == "accepted"
    if deleted:
        assert client.delete(f"/api/v1/pets/{pet_id}/{path}/{change['entity_id']}", headers=headers).status_code == 200
    before = _snapshot()
    assert _push(other, change)[0]["status"] == "rejected"
    assert _push(other, {**change, "action": "delete", "data": None})[0]["reason"] == "record_not_found"
    owned_payload = {**change["data"], "user_id": other_user, "pet_id": other_pet}
    attack = {**change, "data": owned_payload, "updated_at": (utc_now() + timedelta(seconds=1)).isoformat()}
    assert _push(other, attack)[0]["status"] == "rejected"
    foreign_pet = _push(api, {**change, "data": {**change["data"], "pet_id": other_pet}})[0]
    assert foreign_pet["reason"] == ("pet_not_found" if deleted else "pet_id_mismatch")
    assert _snapshot() == before
    assert _pull(other, other_cursor)["changes"] == []


@pytest.mark.parametrize("entity_type,path,model,payload", CASES)
def test_revoked_device_and_invalid_auth_cannot_replay_receipt(api, entity_type, path, model, payload):
    client, headers, _, _ = api
    device = client.post("/api/v1/devices", headers=headers, json={"name": "Native", "platform": "android"}).json()
    change = {**_change(api, entity_type, payload), "device_id": device["id"]}
    assert _push(api, change)[0]["status"] == "accepted"
    assert client.post(f"/api/v1/devices/{device['id']}/revoke", headers=headers).status_code == 200
    before = _snapshot()
    assert _push(api, change)[0]["reason"] == "device_revoked"
    assert client.post("/api/v1/sync/push", json={"changes": [change]}).status_code == 401
    assert _snapshot() == before


@pytest.mark.parametrize("entity_type,path,model,payload", CASES)
@pytest.mark.parametrize("failure", ["projection", "commit"])
def test_failure_leaves_no_receipt_and_exact_retry_applies_once(api, monkeypatch, entity_type, path, model, payload, failure):
    change = _change(api, entity_type, payload)
    second = _change(api, entity_type, payload)
    before = _snapshot()
    broadcast = AsyncMock()
    monkeypatch.setattr(ws_manager, "broadcast_sync_change", broadcast)
    with monkeypatch.context() as patch:
        if failure == "commit":
            def fail_commit(db):
                db.flush()
                raise RuntimeError("receipt commit failure")
            patch.setattr(Session, "commit", fail_commit)
        else:
            original = record_sync.append_sync_change

            def fail_projection(*args, **kwargs):
                result = original(*args, **kwargs)
                if kwargs["entity_id"] == second["entity_id"]:
                    raise RuntimeError("receipt projection failure")
                return result

            patch.setattr(record_sync, "append_sync_change", fail_projection)
        with pytest.raises(RuntimeError, match="receipt .* failure"):
            _push(api, change, change, second)
    assert _snapshot() == before
    broadcast.assert_not_awaited()
    assert [row["status"] for row in _push(api, change, change, second)] == ["accepted", "skipped", "accepted"]
    _assert_receipts(api, model, [change, second])
    assert broadcast.await_count == 6


@pytest.mark.parametrize("entity_type,path,model,payload", CASES)
def test_response_failure_after_commit_keeps_receipt_for_exact_retry(api, monkeypatch, entity_type, path, model, payload):
    change = _change(api, entity_type, payload)
    monkeypatch.setattr(ws_manager, "broadcast_sync_change", AsyncMock(side_effect=RuntimeError("response lost after commit")))
    with pytest.raises(RuntimeError, match="response lost after commit"):
        _push(api, change)
    _assert_receipts(api, model, [change])
    before = _snapshot()
    broadcast = AsyncMock()
    monkeypatch.setattr(ws_manager, "broadcast_sync_change", broadcast)
    assert _push(api, change)[0]["reason"] == "idempotent"
    assert _snapshot() == before
    broadcast.assert_not_awaited()


@pytest.mark.parametrize("entity_type,path,model,payload", CASES)
def test_rejected_projection_savepoint_has_no_receipt_and_does_not_poison_batch(
    api, monkeypatch, entity_type, path, model, payload,
):
    rejected = _change(api, entity_type, payload)
    accepted = _change(api, entity_type, payload)
    original = record_sync.append_sync_change

    def reject_after_projection(*args, **kwargs):
        result = original(*args, **kwargs)
        if kwargs["entity_id"] == rejected["entity_id"]:
            raise record_sync.RecordSyncError("injected_projection_rejection")
        return result

    with monkeypatch.context() as patch:
        patch.setattr(record_sync, "append_sync_change", reject_after_projection)
        assert [row["status"] for row in _push(api, rejected, accepted, accepted)] == ["rejected", "accepted", "skipped"]
    _assert_receipts(api, model, [accepted])
    with _database() as db:
        assert db.get(model, rejected["entity_id"]) is None
        assert db.query(Photo).filter_by(record_id=rejected["entity_id"]).count() == 0
    assert _push(api, rejected)[0]["status"] == "accepted"
    with _database() as db:
        assert db.query(SyncChange).filter(SyncChange.request_fingerprint.is_not(None)).count() == 2


@pytest.mark.parametrize("entity_type,path,model,payload", CASES)
def test_legacy_null_receipt_keeps_timestamp_compatibility(api, entity_type, path, model, payload):
    client, headers, _, pet_id = api
    response = client.post(f"/api/v1/pets/{pet_id}/{path}", headers=headers,
                           json={**payload, "date": "2026-11-03", "images": IMAGES})
    assert response.status_code == 200, response.text
    record = response.json()
    change = _change(api, entity_type, payload, entity_id=record["id"],
                     timestamp=datetime.fromisoformat(record["updated_at"]))
    before = _snapshot()
    assert _push(api, change)[0]["reason"] == "idempotent"
    assert _snapshot() == before
    with _database() as db:
        assert all(row.request_fingerprint is None for row in db.query(SyncChange).all())


@pytest.mark.parametrize("entity_type,path,model,payload", CASES)
@pytest.mark.parametrize("requests", ["identical", "conflicting", "distinct"])
def test_independent_connections_serialize_before_first_read_and_apply_once(
    api, monkeypatch, entity_type, path, model, payload, requests,
):
    initial_cursor = _initial_cursor(api)
    # Separate TestClient portals actually overlap; one portal runs sync push
    # to completion before its first await and would hide this race.
    change = _change(api, entity_type, payload, timestamp=utc_now() + timedelta(days=1))
    other = deepcopy(change)
    if requests == "conflicting":
        other["data"]["notes"] = "Concurrent different request"
    elif requests == "distinct":
        other["entity_id"] = str(uuid4())
        other["data"]["id"] = other["entity_id"]
    # A fixed clock makes conflicting requests share the effective version.
    now = utc_now()
    monkeypatch.setattr(push_module, "utc_now", lambda: now)
    with _database() as db:
        engine = db.get_bind()
    barrier = Barrier(2)
    guard = Lock()
    first_statements = {}
    rendezvoused = set()
    projections = []
    original = record_sync.project_record_change

    def observe_sql(connection, cursor, statement, parameters, context, executemany):
        identity = id(connection.connection.driver_connection)
        with guard:
            first_statements.setdefault(identity, statement)
            first = identity not in rendezvoused
            rendezvoused.add(identity)
        if first:
            barrier.wait(timeout=10)

    def observe_projection(*args, **kwargs):
        result = original(*args, **kwargs)
        projections.append(kwargs["entity_id"])
        return result

    broadcast = AsyncMock()
    monkeypatch.setattr(ws_manager, "broadcast_sync_change", broadcast)
    monkeypatch.setattr(push_module, "project_record_change", observe_projection)
    event.listen(engine, "before_cursor_execute", observe_sql)
    try:
        def send(item):
            with TestClient(app) as client:
                response = client.post("/api/v1/sync/push", headers=api[1], json={"changes": [item]})
                assert response.status_code == 200, response.text
                return response.json()["results"][0]

        with ThreadPoolExecutor(max_workers=2) as workers:
            results = list(workers.map(send, [change, other]))
    finally:
        event.remove(engine, "before_cursor_execute", observe_sql)
    assert len(first_statements) == 2
    assert all(statement == "BEGIN IMMEDIATE" for statement in first_statements.values())
    statuses = {
        "identical": ["accepted", "skipped"],
        "conflicting": ["accepted", "rejected"],
        "distinct": ["accepted", "accepted"],
    }
    assert sorted(row["status"] for row in results) == statuses[requests]
    if requests == "conflicting":
        assert next(row for row in results if row["status"] == "rejected")["reason"] == "version_conflict"
    accepted = [item for item, row in zip([change, other], results) if row["status"] == "accepted"]
    assert sorted(projections) == sorted(item["entity_id"] for item in accepted)
    _assert_receipts(api, model, accepted)
    with _database() as db:
        for item in accepted:
            assert db.get(model, item["entity_id"]).notes == item["data"]["notes"]
    changes = _pull(api, initial_cursor)["changes"]
    assert len(changes) == 3 * len(accepted)
    assert sorted(row["entity_type"] for row in changes) == sorted([entity_type, "photo", "photo"] * len(accepted))
    assert broadcast.await_count == 3 * len(accepted)


@pytest.mark.parametrize("legacy", [False, True], ids=["empty-db", "old-db"])
def test_runtime_schema_adds_nullable_receipts_and_user_unique_index_without_rewriting_data(tmp_path, legacy):
    engine = create_engine(f"sqlite:///{tmp_path / 'receipt-upgrade.db'}")
    original = None
    try:
        if legacy:
            with engine.begin() as connection:
                connection.execute(text("CREATE TABLE sync_changes (id VARCHAR PRIMARY KEY, change_id INTEGER, user_id VARCHAR NOT NULL, entity_type VARCHAR(50), entity_id VARCHAR, action VARCHAR(20), data TEXT, device_id VARCHAR, updated_at DATETIME, created_at DATETIME)"))
                connection.execute(text("INSERT INTO sync_changes VALUES ('old', 7, 'owner', 'weight', 'record', 'create', :data, 'legacy-device', '2026-01-01', '2026-01-01')"), {"data": '{"weight":43}'})
                original = dict(connection.execute(text("SELECT * FROM sync_changes")).mappings().one())
        # Same order as main.py: create_all cannot add columns to old tables.
        Base.metadata.create_all(engine)
        ensure_runtime_schema(engine)
        ensure_runtime_schema(engine)
        columns = {column["name"]: column for column in inspect(engine).get_columns("sync_changes")}
        assert columns["request_fingerprint"]["nullable"] is True
        indexes = inspect(engine).get_indexes("sync_changes")
        assert any(index["unique"] and index["column_names"] == ["user_id", "request_fingerprint"] for index in indexes)
        if original is not None:
            with engine.connect() as connection:
                upgraded = dict(connection.execute(text("SELECT * FROM sync_changes WHERE id='old'")).mappings().one())
                assert upgraded.pop("request_fingerprint") is None
                assert upgraded == original
        with Session(engine) as db:
            def append(owner, fingerprint, change_id):
                db.add(SyncChange(id=str(uuid4()), change_id=change_id, user_id=owner,
                                  entity_type="weight", entity_id="test", action="create",
                                  updated_at=utc_now(), request_fingerprint=fingerprint))

            append("owner", None, 10)
            append("owner", None, 11)
            append("owner", "a" * 64, 12)
            append("other", "a" * 64, 13)
            db.commit()
            append("owner", "a" * 64, 14)
            with pytest.raises(IntegrityError):
                db.commit()
            db.rollback()
            assert db.query(SyncChange).count() == 4 + int(legacy)
    finally:
        engine.dispose()
