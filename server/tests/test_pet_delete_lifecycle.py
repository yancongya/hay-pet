"""Authenticated parent deletion, atomic child tombstones and exact receipts."""

from copy import deepcopy
from datetime import timedelta
import importlib
import json
from pathlib import Path
from unittest.mock import AsyncMock
from uuid import uuid4

from fastapi.testclient import TestClient
import pytest
from sqlalchemy.orm import Session

from src.api import pets as pets_api
from src.config import settings
from src.main import app
from src.models.event import EventRecord
from src.models.expense import ExpenseRecord
from src.models.pet import Pet
from src.models.photo import Photo
from src.models.sync import SyncChange, SyncCursor
from src.models.weight import WeightRecord
from src.schemas.pet import PetCreate
from src.services import pet_lifecycle
from src.services.record_sync import record_request_fingerprint
from src.services.sync_changes import append_sync_change
from src.utils.time import utc_now
from src.websocket_manager import ws_manager
from test_photo_push_projection import _upload
from test_record_push_projection import _account, _database, _pull, _push


push_module = importlib.import_module("src.routers.sync.push")
MODELS = {"weight": WeightRecord, "expense": ExpenseRecord, "event": EventRecord, "photo": Photo}
PAYLOADS = {
    "weight": {"weight": 43.75, "unit": "g"},
    "expense": {"amount": 123.45, "category": "food"},
    "event": {
        "record_type": "online_lesson", "description": "Lifecycle lesson",
        "metadata": {"lesson": {"audio_id": "audio-a", "seconds": 123}, "completed": False},
        "tag_ids": ["tag-a", "tag-b"], "event_category": "checkin_task",
        "recurrence_type": "weekly", "recurrence_interval": 2,
        "reminder_time": "09:30", "next_due_date": "2026-11-10",
        "total_checkins": 7, "missed_count": 2, "streak": 3,
        "last_checkin_date": "2026-11-02", "parent_task_id": None,
        "checkin_date": "2026-11-03",
    },
    "photo": {
        "name": "Lifecycle photo", "url": "https://example.com/photo.png",
        "type": "image", "source": "manual", "tags": ["tag-a"],
        "metadata": {"caption": "Original"}, "is_favorite": True,
        "taken_at": "2026-11-03T10:15:00+08:00",
    },
}


@pytest.fixture
def api():
    with TestClient(app) as client:
        headers, user_id, pet_id = _account(client, f"pet_delete_{uuid4().hex[:10]}")
        yield client, headers, user_id, pet_id


def _snapshot():
    with _database() as db:
        return {
            model.__tablename__: [
                {column.key: getattr(row, column.key) for column in model.__mapper__.column_attrs}
                for row in db.query(model).order_by(model.id).all()
            ]
            for model in (Pet, *MODELS.values(), SyncChange, SyncCursor)
        }


def _child(api, entity_type, *, payload=None, entity_id=None, timestamp=None):
    stamp = timestamp or utc_now() - timedelta(minutes=10)
    entity_id = entity_id or str(uuid4())
    return {
        "entity_type": entity_type, "entity_id": entity_id, "action": "create",
        "device_id": "child-device", "updated_at": stamp.isoformat(),
        "data": {
            "id": entity_id, "user_id": api[2], "pet_id": api[3],
            "created_at": (stamp - timedelta(days=2)).isoformat(),
            "date": "2026-11-03T10:15:00+08:00", "images": [], "notes": "Original",
            **deepcopy(PAYLOADS[entity_type]), **(payload or {}),
        },
    }


def _parent_delete(api, timestamp=None):
    return {
        "entity_type": "pet", "entity_id": api[3], "action": "delete",
        "data": {"id": api[3], "user_id": api[2]}, "device_id": "parent-device",
        "updated_at": (timestamp or utc_now() + timedelta(seconds=2)).isoformat(),
    }


def _delete(api, route, change=None):
    if route == "rest":
        response = api[0].delete(f"/api/v1/pets/{api[3]}", headers=api[1])
        assert response.status_code == 200, response.text
    else:
        result = _push(api, change or _parent_delete(api))[0]
        assert result["status"] == "accepted", result


def _seed_tree(api, *, upload=False):
    media = _upload(api) if upload else PAYLOADS["photo"]
    image_url = media["url"]
    requests = []
    for entity_type in ("weight", "expense", "event"):
        create = _child(api, entity_type, payload={
            "images": [image_url, "https://example.com/inactive.mp4"],
        })
        update = {**create, "action": "update", "data": {"images": [image_url], "notes": "Edited"},
                  "updated_at": (utc_now() - timedelta(minutes=5)).isoformat()}
        assert [r["status"] for r in _push(api, create, update)] == ["accepted", "accepted"]
        requests.extend([create, update])
    checkin = _child(api, "event", payload={
        "parent_task_id": requests[-2]["entity_id"], "event_category": "checkin",
        "recurrence_type": "none", "total_checkins": 0,
    })
    manual = _child(api, "photo", payload=media)
    course = _child(api, "photo", payload={**media, "source": "course", "name": "Course media"})
    assert [r["status"] for r in _push(api, checkin, manual, course)] == ["accepted"] * 3
    requests.extend([checkin, manual, course])
    with _database() as db:
        attachments = db.query(Photo).filter_by(pet_id=api[3], source="record").all()
        assert len(attachments) == 6
        assert sum(json.loads(row.metadata_json)["record_attachment_active"] for row in attachments) == 3
        canonical = next(row for row in attachments if row.url == image_url)
        photo_edit = {
            "entity_type": "photo", "entity_id": canonical.id, "action": "update",
            "data": {"tags": ["retained-tag"], "is_favorite": True},
            "device_id": "child-device", "updated_at": (utc_now() + timedelta(seconds=1)).isoformat(),
        }
    assert _push(api, photo_edit)[0]["status"] == "accepted"
    requests.append(photo_edit)
    return requests


def _expected_deletions(snapshot, pet_id):
    return [
        (entity_type, row["id"])
        for entity_type, model in MODELS.items()
        for row in snapshot[model.__tablename__] if row["pet_id"] == pet_id
    ] + [("pet", pet_id)]


def _observe_commit(monkeypatch, pet_ids):
    observed = []

    async def observe(**notification):
        with _database() as db:
            for pet_id in pet_ids:
                assert db.get(Pet, pet_id) is None
                assert all(db.query(model).filter_by(pet_id=pet_id).count() == 0 for model in MODELS.values())
            assert db.query(SyncChange).filter_by(**notification).count() >= 1
        observed.append(notification)

    monkeypatch.setattr(ws_manager, "broadcast_sync_change", observe)
    return observed


@pytest.mark.parametrize("route", ["rest", "sync"])
def test_complete_tree_delete_has_ordered_owned_tombstones_and_no_duplicate_projection(api, monkeypatch, route):
    requests = _seed_tree(api, upload=True)
    response = api[0].post("/api/v1/pets", headers=api[1], json={"name": "Sibling", "type": "cat"})
    assert response.status_code == 200
    sibling = (*api[:3], response.json()["id"])
    _seed_tree(sibling)
    headers, user_id, pet_id = _account(api[0], "isolated_other")
    other = (api[0], headers, user_id, pet_id)
    _seed_tree(other)
    before = _snapshot()
    cursor = _pull(api)["cursor"]
    other_page = _pull(other)
    expected = _expected_deletions(before, api[3])
    assert len(expected) == 13  # Four records, eight photos, then the parent.
    media_root = Path(settings.DATA_DIR) / "uploads" / api[2] / api[3]
    binaries = {path: path.read_bytes() for path in media_root.rglob("*") if path.is_file()}
    assert binaries
    observed = _observe_commit(monkeypatch, [api[3]])
    parent_request = _parent_delete(api)
    _delete(api, route, parent_request)
    after = _snapshot()
    for model in (Pet, *MODELS.values()):
        key = "id" if model is Pet else "pet_id"
        assert after[model.__tablename__] == [row for row in before[model.__tablename__] if row[key] != api[3]]
    assert {path: path.read_bytes() for path in binaries} == binaries
    assert _pull(other) == other_page
    changes = _pull(api, cursor)["changes"]
    assert [(row["entity_type"], row["entity_id"]) for row in changes] == expected
    assert [row["action"] for row in changes] == ["delete"] * len(expected)
    assert len(after["sync_changes"]) == len(before["sync_changes"]) + len(expected)
    assert changes[-1]["data"] is None
    assert all(row["data"]["pet_id"] == api[3] for row in changes[:-1])
    prior_log_ids = {row["id"] for row in before["sync_changes"]}
    new_logs = [row for row in after["sync_changes"] if row["id"] not in prior_log_ids]
    assert all(row["user_id"] == api[2] for row in new_logs)
    assert [row["request_fingerprint"] for row in sorted(new_logs, key=lambda row: row["change_id"])] == (
        [None] * (len(expected) - 1)
        + [record_request_fingerprint(api[2], parent_request) if route == "sync" else None]
    )
    assert observed == [dict(
        user_id=api[2], entity_type=entity_type, entity_id=entity_id,
        action="delete", device_id="parent-device" if route == "sync" else None,
    ) for entity_type, entity_id in expected]
    assert api[0].get(f"/api/v1/pets/{api[3]}", headers=api[1]).status_code == 404
    assert all(row["id"] != api[3] for row in api[0].get("/api/v1/pets", headers=api[1]).json())
    final = _snapshot()
    observed.clear()
    assert [(r["status"], r["reason"]) for r in _push(api, *requests)] == [("skipped", "idempotent")] * len(requests)
    if route == "sync":
        assert _push(api, parent_request, parent_request) == [dict(
            entity_type="pet", entity_id=api[3], status="skipped", reason="idempotent",
        )] * 2
    else:
        assert api[0].delete(f"/api/v1/pets/{api[3]}", headers=api[1]).status_code == 404
    assert _snapshot() == final
    assert observed == []


@pytest.mark.parametrize("route", ["rest", "sync"])
def test_delete_clock_advances_each_child_past_row_and_highest_history(api, monkeypatch, route):
    _seed_tree(api)
    now = utc_now()
    versions = {}
    with _database() as db:
        for index, (entity_type, model) in enumerate(MODELS.items()):
            for row in db.query(model).filter_by(pet_id=api[3]).all():
                row.updated_at = now + timedelta(days=3 + index)
        db.flush()
        for index, (entity_type, model) in enumerate(MODELS.items()):
            for row in db.query(model).filter_by(pet_id=api[3]).all():
                high = row.updated_at + timedelta(days=1) if index % 2 else row.updated_at
                versions[(entity_type, row.id)] = high
                for stamp in (high, now - timedelta(days=1)):
                    append_sync_change(db, user_id=api[2], entity_type=entity_type, entity_id=row.id,
                                       action="update", data={"pet_id": api[3]}, updated_at=stamp)
        db.commit()
    cursor = _pull(api)["cursor"]
    monkeypatch.setattr(push_module, "utc_now", lambda: now)
    monkeypatch.setattr(pets_api, "utc_now", lambda: now)
    _delete(api, route, _parent_delete(api, now + timedelta(days=10)))
    with _database() as db:
        changes = db.query(SyncChange).filter(SyncChange.change_id > cursor).order_by(SyncChange.change_id).all()
        assert len(changes) == len(versions) + 1
        for log in changes[:-1]:
            assert log.updated_at == versions[(log.entity_type, log.entity_id)] + timedelta(microseconds=1)
        assert changes[-1].entity_type == "pet"
        assert changes[-1].updated_at == (now + timedelta(seconds=5) if route == "sync" else now)


@pytest.mark.parametrize("route", ["rest", "sync"])
@pytest.mark.parametrize("failure", ["photo-flush", "record-flush", "child-log", "parent-log", "commit"])
def test_any_transaction_failure_restores_complete_tree_and_stream(api, monkeypatch, route, failure):
    _seed_tree(api)
    before = _snapshot()
    broadcast = AsyncMock()
    monkeypatch.setattr(ws_manager, "broadcast_sync_change", broadcast)
    original_flush, original_append = Session.flush, pet_lifecycle.append_sync_change

    def fail_flush(db, *args, **kwargs):
        model = Photo if failure == "photo-flush" else WeightRecord
        fail = any(isinstance(row, model) for row in db.deleted)
        original_flush(db, *args, **kwargs)
        if fail:
            raise RuntimeError("injected lifecycle failure")

    def fail_append(db, **kwargs):
        row = original_append(db, **kwargs)
        if kwargs["entity_type"] == ("pet" if failure == "parent-log" else "photo"):
            db.flush()
            raise RuntimeError("injected lifecycle failure")
        return row

    def fail_commit(db):
        db.flush()
        raise RuntimeError("injected lifecycle failure")

    with monkeypatch.context() as patch:
        if failure.endswith("flush"):
            patch.setattr(Session, "flush", fail_flush)
        elif failure == "commit":
            patch.setattr(Session, "commit", fail_commit)
        else:
            patch.setattr(pet_lifecycle, "append_sync_change", fail_append)
        with pytest.raises(RuntimeError, match="injected lifecycle failure"):
            _delete(api, route)
    assert _snapshot() == before
    broadcast.assert_not_awaited()
    _delete(api, route)
    assert broadcast.await_count == len(_expected_deletions(before, api[3]))


def test_rejected_parent_savepoint_does_not_poison_neighbor_items(api, monkeypatch):
    _seed_tree(api)
    before = _snapshot()
    failed = _parent_delete(api)
    neighbors = [_child(api, "expense"), _child(api, "weight")]
    original = pet_lifecycle.append_sync_change
    broadcast = AsyncMock()
    monkeypatch.setattr(ws_manager, "broadcast_sync_change", broadcast)

    def reject_flushed_parent(db, **kwargs):
        row = original(db, **kwargs)
        if kwargs["entity_type"] == "pet":
            db.flush()
            PetCreate.model_validate({"name": None})
        return row

    with monkeypatch.context() as patch:
        patch.setattr(pet_lifecycle, "append_sync_change", reject_flushed_parent)
        results = _push(api, neighbors[0], failed, neighbors[1])
    assert [r["status"] for r in results] == ["accepted", "rejected", "accepted"]
    assert results[1]["reason"] == "invalid_pet_payload"
    after = _snapshot()
    for table, rows in before.items():
        if table != "sync_cursors":
            assert all(row in after[table] for row in rows)
    assert len(after["sync_changes"]) == len(before["sync_changes"]) + 2
    assert broadcast.await_count == 2
    _delete(api, "sync", failed)
    assert _push(api, failed)[0]["reason"] == "idempotent"


@pytest.mark.parametrize("entity_type", MODELS)
@pytest.mark.parametrize("route", ["rest", "sync"])
@pytest.mark.parametrize("already_deleted", [False, True])
def test_exact_create_partial_and_delete_receipts_after_parent_deletion(
    api, monkeypatch, entity_type, route, already_deleted,
):
    create = _child(api, entity_type)
    update = {**create, "action": "update", "data": {"notes": "Accepted", "name": "Accepted"},
              "updated_at": (utc_now() - timedelta(minutes=5)).isoformat()}
    requests = [create, update]
    if already_deleted:
        requests.append({**create, "action": "delete", "data": None,
                         "updated_at": (utc_now() - timedelta(minutes=1)).isoformat()})
    assert [r["status"] for r in _push(api, *requests)] == ["accepted"] * len(requests)
    _delete(api, route)
    before = _snapshot()
    page = _pull(api)
    broadcast = AsyncMock()
    monkeypatch.setattr(ws_manager, "broadcast_sync_change", broadcast)
    assert [(r["status"], r["reason"]) for r in _push(api, *requests, *requests)] == [
        ("skipped", "idempotent")
    ] * (2 * len(requests))
    for action in ("create", "update", "delete"):
        fresh = {**create, "action": action, "updated_at": (utc_now() + timedelta(days=1)).isoformat()}
        assert _push(api, fresh)[0]["status"] == "rejected"
        fresh["data"] = None
        assert _push(api, fresh)[0]["status"] == "rejected"
    assert _snapshot() == before
    assert _pull(api) == page
    broadcast.assert_not_awaited()


@pytest.mark.parametrize("entity_type", MODELS)
@pytest.mark.parametrize("corruption", [
    "missing-parent", "missing-tombstone", "foreign-parent-row", "foreign-parent-history",
    "foreign-child-row", "foreign-child-history", "foreign-snapshot", "legacy-null-receipt",
])
def test_exact_receipt_cannot_guess_missing_parent_or_bypass_foreign_ownership(api, monkeypatch, entity_type, corruption):
    headers, user_id, pet_id = _account(api[0], "foreign_owner")
    other = (api[0], headers, user_id, pet_id)
    create = _child(api, entity_type)
    update = {**create, "action": "update", "data": {"notes": "Partial", "name": "Partial"},
              "updated_at": (utc_now() - timedelta(minutes=5)).isoformat()}
    assert [r["status"] for r in _push(api, create, update)] == ["accepted", "accepted"]
    if corruption != "missing-parent":
        _delete(api, "rest")
    # Deliberate legacy/ownership corruption is confined to the disposable DB.
    with _database() as db:
        if corruption == "missing-parent":
            db.delete(db.get(Pet, api[3]))
        elif corruption == "missing-tombstone":
            db.query(SyncChange).filter_by(entity_type="pet", entity_id=api[3], action="delete").delete()
        elif corruption == "foreign-parent-row":
            db.add(Pet(id=api[3], user_id=other[2], name="Foreign replacement"))
        elif corruption in {"foreign-parent-history", "foreign-child-history"}:
            parent = corruption == "foreign-parent-history"
            append_sync_change(db, user_id=other[2], entity_type="pet" if parent else entity_type,
                               entity_id=api[3] if parent else create["entity_id"], action="delete",
                               data=None, updated_at=utc_now())
        elif corruption == "foreign-child-row":
            model = MODELS[entity_type]
            values = {"name": "Foreign", "url": "https://example.com/f.png"} if entity_type == "photo" else {
                key: value for key, value in PAYLOADS[entity_type].items()
                if key in model.__mapper__.column_attrs.keys()
            }
            values.pop("tag_ids", None)
            if entity_type != "photo":
                values["date"] = "2026-11-03"
            db.add(model(id=create["entity_id"], pet_id=other[3], **values))
        elif corruption == "foreign-snapshot":
            append_sync_change(db, user_id=api[2], entity_type=entity_type,
                               entity_id=create["entity_id"], action="delete",
                               data={"pet_id": other[3]}, updated_at=utc_now())
        else:
            db.query(SyncChange).filter_by(entity_type=entity_type, entity_id=create["entity_id"]).update(
                {SyncChange.request_fingerprint: None},
            )
        db.commit()
    before = _snapshot()
    broadcast = AsyncMock()
    monkeypatch.setattr(ws_manager, "broadcast_sync_change", broadcast)
    assert [r["status"] for r in _push(api, create, update)] == ["rejected", "rejected"]
    assert _snapshot() == before
    broadcast.assert_not_awaited()


@pytest.mark.parametrize("route", ["rest", "sync"])
def test_foreign_parent_delete_and_parent_resurrection_are_rejected(api, monkeypatch, route):
    _seed_tree(api)
    headers, user_id, pet_id = _account(api[0], "delete_attacker")
    other = (api[0], headers, user_id, api[3])
    before = _snapshot()
    broadcast = AsyncMock()
    monkeypatch.setattr(ws_manager, "broadcast_sync_change", broadcast)
    if route == "rest":
        assert api[0].delete(f"/api/v1/pets/{api[3]}", headers=headers).status_code == 404
    else:
        assert _push(other, _parent_delete(other))[0]["reason"] == "pet_not_found"
    assert api[0].delete(f"/api/v1/pets/{api[3]}").status_code == 401
    assert _snapshot() == before
    broadcast.assert_not_awaited()
    _delete(api, route)
    before = _snapshot()
    broadcast.reset_mock()
    for action in ("create", "update"):
        resurrection = {**_parent_delete(api), "action": action, "data": {"name": "Resurrection"}}
        assert _push(api, resurrection)[0]["status"] == "rejected"
    assert _snapshot() == before
    broadcast.assert_not_awaited()


def test_parent_delete_response_loss_keeps_exact_receipt_without_replaying_cascade(api, monkeypatch):
    _seed_tree(api)
    request = _parent_delete(api)
    monkeypatch.setattr(ws_manager, "broadcast_sync_change", AsyncMock(side_effect=RuntimeError("response lost")))
    with pytest.raises(RuntimeError, match="response lost"):
        _push(api, request)
    before = _snapshot()
    assert not before["pets"]
    assert all(not before[model.__tablename__] for model in MODELS.values())
    broadcast = AsyncMock()
    monkeypatch.setattr(ws_manager, "broadcast_sync_change", broadcast)
    assert _push(api, request)[0]["reason"] == "idempotent"
    assert _snapshot() == before
    broadcast.assert_not_awaited()


def _legacy_record_without_history(api, entity_type):
    create = _child(api, entity_type)
    assert _push(api, create)[0]["status"] == "accepted"
    with _database() as db:
        db.query(SyncChange).filter_by(
            user_id=api[2], entity_type=entity_type, entity_id=create["entity_id"],
        ).delete()
        db.commit()
        assert db.get(MODELS[entity_type], create["entity_id"]) is not None
    return create


@pytest.mark.parametrize("entity_type", ["weight", "expense", "event"])
@pytest.mark.parametrize("record_route", ["rest", "sync"])
@pytest.mark.parametrize("parent_route", ["rest", "sync"])
def test_legacy_record_delete_preserves_parent_proof_without_create_history(
    api, monkeypatch, entity_type, record_route, parent_route,
):
    create = _legacy_record_without_history(api, entity_type)
    deleted = {**create, "action": "delete", "data": None,
               "updated_at": (utc_now() - timedelta(minutes=1)).isoformat()}
    cursor = _pull(api)["cursor"]
    if record_route == "sync":
        assert _push(api, deleted)[0]["status"] == "accepted"
    else:
        response = api[0].delete(
            f"/api/v1/pets/{api[3]}/{entity_type}s/{create['entity_id']}", headers=api[1],
        )
        assert response.status_code == 200, response.text
    changes = _pull(api, cursor)["changes"]
    assert len(changes) == 1
    assert changes[0]["action"] == "delete"
    assert changes[0]["data"] == {"pet_id": api[3]}
    with _database() as db:
        assert db.get(MODELS[entity_type], create["entity_id"]) is None
        log = db.query(SyncChange).filter_by(entity_type=entity_type, entity_id=create["entity_id"]).one()
        assert log.request_fingerprint == (
            record_request_fingerprint(api[2], deleted) if record_route == "sync" else None
        )
    _delete(api, parent_route)
    before = _snapshot()
    page = _pull(api)
    broadcast = AsyncMock()
    monkeypatch.setattr(ws_manager, "broadcast_sync_change", broadcast)
    result = _push(api, deleted)[0]
    assert (result["status"], result["reason"]) == (
        ("skipped", "idempotent") if record_route == "sync" else ("rejected", "pet_not_found")
    )
    for data in (None, {"pet_id": api[3]}):
        fresh = {**deleted, "data": data, "updated_at": (utc_now() + timedelta(seconds=3)).isoformat()}
        assert _push(api, fresh)[0]["status"] == "rejected"
    assert _snapshot() == before
    assert _pull(api) == page
    broadcast.assert_not_awaited()


@pytest.mark.parametrize("entity_type", ["weight", "expense", "event"])
@pytest.mark.parametrize("corruption", [
    "missing-tombstone", "foreign-parent-row", "foreign-parent-history", "later-parent-update",
])
def test_legacy_record_delete_receipt_requires_sound_parent_deletion(api, monkeypatch, entity_type, corruption):
    _, other_user, _ = _account(api[0], "legacy_parent_other")
    create = _legacy_record_without_history(api, entity_type)
    deleted = {**create, "action": "delete", "data": None,
               "updated_at": (utc_now() - timedelta(minutes=1)).isoformat()}
    assert _push(api, deleted)[0]["status"] == "accepted"
    _delete(api, "rest")
    with _database() as db:
        if corruption == "missing-tombstone":
            db.query(SyncChange).filter_by(entity_type="pet", entity_id=api[3], action="delete").delete()
        elif corruption == "foreign-parent-row":
            db.add(Pet(id=api[3], user_id=other_user, name="Foreign replacement"))
        else:
            append_sync_change(
                db, user_id=other_user if corruption == "foreign-parent-history" else api[2],
                entity_type="pet", entity_id=api[3],
                action="delete" if corruption == "foreign-parent-history" else "update",
                data=None, updated_at=utc_now(),
            )
        db.commit()
    before = _snapshot()
    page = _pull(api)
    broadcast = AsyncMock()
    monkeypatch.setattr(ws_manager, "broadcast_sync_change", broadcast)
    requests = [deleted, {**deleted, "data": {"pet_id": api[3]}},
                {**deleted, "updated_at": (utc_now() + timedelta(seconds=3)).isoformat()}]
    assert [(row["status"], row.get("reason")) for row in _push(api, *requests)] == [
        ("rejected", "pet_not_found")
    ] * len(requests)
    assert _snapshot() == before
    assert _pull(api) == page
    broadcast.assert_not_awaited()


@pytest.mark.parametrize("entity_type", ["weight", "expense", "event"])
@pytest.mark.parametrize("legacy_data", [None, {}, {"notes": "No parent provenance"}])
@pytest.mark.parametrize("keep_receipt", [False, True])
def test_unproven_record_history_cannot_be_claimed_by_request_parent(
    api, monkeypatch, entity_type, legacy_data, keep_receipt,
):
    create = _legacy_record_without_history(api, entity_type)
    deleted = {**create, "action": "delete", "data": {"pet_id": api[3]},
               "updated_at": (utc_now() - timedelta(minutes=1)).isoformat()}
    assert _push(api, deleted)[0]["status"] == "accepted"
    with _database() as db:
        log = db.query(SyncChange).filter_by(entity_type=entity_type, entity_id=create["entity_id"]).one()
        log.data = json.dumps(legacy_data) if legacy_data is not None else None
        if not keep_receipt:
            log.request_fingerprint = None
        db.commit()
    broadcast = AsyncMock()
    monkeypatch.setattr(ws_manager, "broadcast_sync_change", broadcast)
    for parent_deleted in (False, True):
        if parent_deleted:
            _delete(api, "rest")
            broadcast.reset_mock()
        before = _snapshot()
        page = _pull(api)
        requests = [deleted, {**deleted, "data": None}]
        requests.extend({**create, "action": action, "data": data,
                         "updated_at": (utc_now() + timedelta(seconds=3)).isoformat()}
                        for action in ("create", "update", "delete")
                        for data in (None, {"pet_id": api[3]}))
        assert [(row["status"], row.get("reason")) for row in _push(api, *requests)] == [
            ("rejected", "pet_not_found")
        ] * len(requests)
        assert _snapshot() == before
        assert _pull(api) == page
        broadcast.assert_not_awaited()


@pytest.mark.parametrize("entity_type", ["weight", "expense", "event"])
@pytest.mark.parametrize("parent_route", ["rest", "sync"])
def test_offline_create_delete_requires_explicit_owned_parent(api, monkeypatch, entity_type, parent_route):
    _, _, other_pet = _account(api[0], "offline_delete_other")
    create = _child(api, entity_type)
    deleted = {**create, "action": "delete", "data": {"pet_id": api[3]}}
    before = _snapshot()
    broadcast = AsyncMock()
    monkeypatch.setattr(ws_manager, "broadcast_sync_change", broadcast)
    for data in (None, {}, {"pet_id": None}, {"pet_id": ""}, {"pet_id": []},
                 {"pet_id": other_pet}, {"pet_id": str(uuid4())}):
        result = _push(api, {**deleted, "data": data})[0]
        assert (result["status"], result["reason"]) == ("rejected", "pet_not_found")
        assert _snapshot() == before
    broadcast.assert_not_awaited()
    cursor = _pull(api)["cursor"]
    assert _push(api, deleted)[0]["status"] == "accepted"
    changes = _pull(api, cursor)["changes"]
    assert [(row["entity_type"], row["entity_id"], row["action"], row["data"]) for row in changes] == [
        (entity_type, create["entity_id"], "delete", {"pet_id": api[3]}),
    ]
    with _database() as db:
        assert db.get(MODELS[entity_type], create["entity_id"]) is None
        log = db.query(SyncChange).filter_by(entity_type=entity_type, entity_id=create["entity_id"]).one()
        assert log.user_id == api[2]
        assert log.request_fingerprint == record_request_fingerprint(api[2], deleted)
    before = _snapshot()
    assert _push(api, deleted)[0]["reason"] == "idempotent"
    for action in ("create", "update"):
        resurrection = {**create, "action": action, "updated_at": utc_now().isoformat()}
        assert _push(api, resurrection)[0]["reason"] == "record_deleted"
    assert _snapshot() == before
    _delete(api, parent_route)
    before = _snapshot()
    page = _pull(api)
    broadcast.reset_mock()
    assert _push(api, deleted)[0]["reason"] == "idempotent"
    fresh = {**deleted, "updated_at": (utc_now() + timedelta(seconds=3)).isoformat()}
    assert _push(api, fresh)[0]["reason"] == "pet_not_found"
    assert _push(api, {**fresh, "entity_id": str(uuid4())})[0]["reason"] == "pet_not_found"
    assert _snapshot() == before
    assert _pull(api) == page
    broadcast.assert_not_awaited()


@pytest.mark.parametrize("entity_type", ["weight", "expense", "event"])
@pytest.mark.parametrize("with_receipt", [False, True])
def test_existing_legacy_record_checks_foreign_parent_history_before_receipts(
    api, monkeypatch, entity_type, with_receipt,
):
    _, other_user, _ = _account(api[0], "existing_legacy_other")
    create = _legacy_record_without_history(api, entity_type)
    update = {**create, "action": "update", "data": {"notes": "Accepted legacy edit"},
              "updated_at": (utc_now() - timedelta(minutes=5)).isoformat()}
    if with_receipt:
        assert _push(api, update)[0]["status"] == "accepted"
    with _database() as db:
        db.query(SyncChange).filter_by(entity_type=entity_type, entity_id=create["entity_id"]).update(
            {SyncChange.data: None},
        )
        append_sync_change(db, user_id=other_user, entity_type="pet", entity_id=api[3],
                           action="delete", data=None, updated_at=utc_now())
        db.commit()
        assert db.get(Pet, api[3]).user_id == api[2]
        assert db.get(MODELS[entity_type], create["entity_id"]) is not None
    before = _snapshot()
    page = _pull(api)
    broadcast = AsyncMock()
    monkeypatch.setattr(ws_manager, "broadcast_sync_change", broadcast)
    deleted = {**update, "action": "delete", "data": None,
               "updated_at": (utc_now() - timedelta(minutes=1)).isoformat()}
    assert [(row["status"], row.get("reason")) for row in _push(api, update, deleted)] == [
        ("rejected", "pet_not_found"), ("rejected", "pet_not_found"),
    ]
    assert _snapshot() == before
    assert _pull(api) == page
    broadcast.assert_not_awaited()
