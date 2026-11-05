"""Native outbox payloads must be readable through the ordinary record APIs."""

from contextlib import contextmanager
from datetime import timedelta
import json
from unittest.mock import AsyncMock
from uuid import uuid4

from fastapi.testclient import TestClient
import pytest
from sqlalchemy.orm import Session

from src.database import get_db
from src.main import app
from src.models.event import EventRecord
from src.models.expense import ExpenseRecord
from src.models.photo import Photo
from src.models.sync import SyncChange, SyncCursor
from src.models.weight import WeightRecord
from src.services import photo_index, record_sync
from src.utils.time import utc_now
from src.websocket_manager import ws_manager


CASES = [
    pytest.param("weight", "weights", WeightRecord, {"weight": 43.75, "unit": "g"}, id="weight"),
    pytest.param("expense", "expenses", ExpenseRecord, {"amount": 123.45, "category": "food"}, id="expense"),
    pytest.param("event", "events", EventRecord, {
        "record_type": "online_lesson", "description": "Offline lesson",
        "metadata": {"lesson": {"audio_id": "song-a", "seconds": 123}, "completed": False},
        "tag_ids": ["tag-a", "tag-b"], "event_category": "checkin_task",
        "recurrence_type": "weekly", "recurrence_interval": 2,
        "reminder_time": "09:30", "next_due_date": "2026-11-10",
        "total_checkins": 7, "missed_count": 2, "streak": 3,
        "last_checkin_date": "2026-11-02", "parent_task_id": None,
        "checkin_date": "2026-11-03",
    }, id="event"),
]
IMAGES = ["/uploads/offline.jpg", "/uploads/offline.mp4"]


def _account(client, username):
    response = client.post("/api/v1/auth/register", json={
        "username": username, "email": f"{username}@haypet.invalid",
        "password": "isolated-test-password",
    })
    assert response.status_code in (200, 201), response.text
    body = response.json()
    headers = {"Authorization": f"Bearer {body['access_token']}"}
    pet = client.post("/api/v1/pets", headers=headers, json={"name": username, "type": "parrot"})
    assert pet.status_code == 200, pet.text
    return headers, body["user"]["id"], pet.json()["id"]


@pytest.fixture
def api():
    with TestClient(app) as client:
        headers, user_id, pet_id = _account(client, "record_push_owner")
        yield client, headers, user_id, pet_id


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
            for model in (WeightRecord, ExpenseRecord, EventRecord, Photo, SyncChange, SyncCursor)
        }


def _change(api, entity_type, payload, *, entity_id=None, action="create", timestamp=None):
    _, _, user_id, pet_id = api
    entity_id = entity_id or str(uuid4())
    timestamp = timestamp or utc_now() - timedelta(minutes=10)
    return {
        "entity_type": entity_type, "entity_id": entity_id, "action": action,
        "device_id": "offline-device", "updated_at": timestamp.isoformat(),
        "data": None if action == "delete" else {
            "id": entity_id, "user_id": user_id, "pet_id": pet_id,
            "created_at": (timestamp - timedelta(days=2)).isoformat(),
            "date": "2026-11-03T10:15:00+08:00", "notes": "Original note",
            "images": IMAGES, **payload,
        },
    }


def _push(api, *changes):
    client, headers, _, _ = api
    response = client.post("/api/v1/sync/push", headers=headers, json={"changes": changes})
    assert response.status_code == 200, response.text
    return response.json()["results"]


def _pull(api, cursor=0):
    client, headers, _, _ = api
    response = client.get("/api/v1/sync/pull", headers=headers, params={"cursor": cursor})
    assert response.status_code == 200, response.text
    return response.json()


def _initial_cursor(api):
    # Preserve the fixture pet event and measure subsequent record/photo writes.
    page = _pull(api)
    assert [(row["entity_type"], row["entity_id"], row["action"]) for row in page["changes"]] == [
        ("pet", api[3], "create"),
    ]
    assert page["changes"][0]["data"]["user_id"] == api[2]
    assert page["cursor"] == page["changes"][0]["change_id"]
    assert page["has_more"] is False
    return page["cursor"]


def _read(api, path, entity_id):
    client, headers, _, pet_id = api
    return client.get(f"/api/v1/pets/{pet_id}/{path}/{entity_id}", headers=headers)


@pytest.mark.parametrize("entity_type,path,model,payload", CASES)
@pytest.mark.parametrize("initial_action", ["create", "update"])
@pytest.mark.parametrize("clear_value", [[], None], ids=["empty-array", "null"])
def test_full_outbox_lifecycle_projects_records_photos_and_canonical_stream(
    api, monkeypatch, entity_type, path, model, payload, initial_action, clear_value,
):
    initial_cursor = _initial_cursor(api)
    # A local create followed by an offline edit is coalesced into one update.
    change = _change(api, entity_type, payload, action=initial_action)
    observed = []

    async def observe(**notification):
        with _database() as db:
            row = db.query(SyncChange).filter_by(**notification).order_by(SyncChange.change_id.desc()).first()
            assert row is not None
            if row.entity_type == entity_type:
                record = db.get(model, row.entity_id)
                assert (record is None) is (row.action == "delete")
                if record is not None:
                    assert json.loads(row.data) == {
                        **record_sync.serialize_record(record).model_dump(mode="json"),
                        "updated_at": record.updated_at.isoformat(),
                    }
            observed.append(row.change_id)

    monkeypatch.setattr(ws_manager, "broadcast_sync_change", observe)
    assert _push(api, change)[0]["status"] == "accepted"
    created = _read(api, path, change["entity_id"])
    assert created.status_code == 200, created.text
    created = created.json()
    for key in (*payload, "images", "notes", "date", "created_at", "pet_id"):
        assert created[key] == change["data"][key]
    stream = _pull(api, initial_cursor)
    assert len(stream["changes"]) == 3
    photo_ids = {row["entity_id"] for row in stream["changes"] if row["entity_type"] == "photo"}
    assert len(photo_ids) == 2
    record_change = next(row for row in stream["changes"] if row["entity_type"] == entity_type)
    assert record_change["data"] == {**created, "updated_at": record_change["updated_at"]}
    assert record_change["device_id"] == "offline-device"
    assert sorted(observed) == [row["change_id"] for row in stream["changes"]]

    before = _snapshot()
    assert _push(api, change)[0]["status"] == "skipped"
    assert _snapshot() == before
    edited = {**change, "action": "update", "updated_at": (utc_now() - timedelta(minutes=9)).isoformat(),
              "data": {"notes": "Partial update"}}
    assert _push(api, edited)[0]["status"] == "accepted"
    assert _read(api, path, change["entity_id"]).json() == {
        **created, "notes": "Partial update", "updated_at": edited["updated_at"],
    }
    delta = _pull(api, stream["cursor"])
    assert len(delta["changes"]) == 1
    assert delta["changes"][0]["data"]["images"] == IMAGES

    clear = {"images": clear_value, "notes": None}
    if entity_type == "event":
        clear.update(metadata=None, tag_ids=clear_value, reminder_time=None, next_due_date=None,
                     last_checkin_date=None, checkin_date=None, total_checkins=0, missed_count=0, streak=0)
    cleared = {**edited, "data": clear, "updated_at": (utc_now() - timedelta(minutes=8)).isoformat()}
    assert _push(api, cleared)[0]["status"] == "accepted"
    body = _read(api, path, change["entity_id"]).json()
    assert body["images"] is None
    assert body["notes"] is None
    if entity_type == "event":
        assert body["tag_ids"] == []
        for field, value in clear.items():
            if field not in {"images", "tag_ids"}:
                assert body[field] == value
        assert body["recurrence_interval"] == 2
    changes = _pull(api, delta["cursor"])["changes"]
    assert {(row["entity_id"], row["action"]) for row in changes if row["entity_type"] == "photo"} == {
        (photo_id, "delete") for photo_id in photo_ids
    }

    restored = {**edited, "data": {"images": IMAGES}, "updated_at": (utc_now() - timedelta(minutes=7)).isoformat()}
    assert _push(api, restored)[0]["status"] == "accepted"
    cursor = _pull(api)["cursor"]
    deleted = {**edited, "action": "delete", "data": None, "updated_at": (utc_now() - timedelta(minutes=6)).isoformat()}
    assert _push(api, deleted)[0]["status"] == "accepted"
    assert _read(api, path, change["entity_id"]).status_code == 404
    tombstones = _pull(api, cursor)["changes"]
    assert len(tombstones) == 3
    assert all(row["action"] == "delete" for row in tombstones)
    assert next(row for row in tombstones if row["entity_type"] == entity_type)["data"] == {"pet_id": api[3]}
    before = _snapshot()
    # This exact request was accepted before the delete; acknowledge its
    # immutable receipt without restoring the record or its attachments.
    replay = _push(api, restored)[0]
    assert (replay["status"], replay["reason"]) == ("skipped", "idempotent")
    assert _push(api, deleted)[0]["status"] == "skipped"
    assert _snapshot() == before


@pytest.mark.parametrize("entity_type,path,model,payload", CASES)
def test_ownership_identity_and_invalid_payload_rejection_does_not_poison_batch(api, entity_type, path, model, payload):
    client, headers, _, pet_id = api
    other_headers, other_user, other_pet = _account(client, "record_push_other")
    other = (client, other_headers, other_user, other_pet)
    other_cursor = _initial_cursor(other)
    change = _change(api, entity_type, payload)
    assert _push(api, change)[0]["status"] == "accepted"
    owned = _read(api, path, change["entity_id"]).json()
    for action in ("create", "update", "delete"):
        attack = _change(other, entity_type, payload, entity_id=change["entity_id"], action=action)
        before = _snapshot()
        assert _push(other, attack)[0]["status"] == "rejected"
        assert _snapshot() == before
        assert _read(api, path, change["entity_id"]).json() == owned
    another_pet = client.post("/api/v1/pets", headers=headers,
                              json={"name": "Other own pet", "type": "parrot"}).json()["id"]
    edits = [
        {"pet_id": other_pet}, {"pet_id": another_pet}, {"pet_id": None},
        {"id": "different-record"}, {"user_id": other_user},
        {"date": None}, {"images": "not-an-array"},
    ]
    if entity_type == "event":
        edits.extend([{"metadata": []}, {"total_checkins": -1}, {"recurrence_interval": 0}])
    else:
        edits.append({"weight" if entity_type == "weight" else "amount": "NaN"})
    for patch in edits:
        before = _snapshot()
        assert _push(api, {**change, "action": "update", "data": patch,
                           "updated_at": (utc_now() - timedelta(minutes=1)).isoformat()})[0]["status"] == "rejected"
        assert _snapshot() == before

    invalid_new = [_change(api, entity_type, payload) for _ in range(4)]
    invalid_new[0]["data"] = None
    invalid_new[1]["data"] = {"pet_id": pet_id, "notes": "missing required fields"}
    invalid_new[2]["data"]["pet_id"] = other_pet
    invalid_new[3]["data"]["created_at"] = "invalid-timestamp"
    good = _change(api, entity_type, payload)
    results = _push(api, *invalid_new, good)
    assert [row["status"] for row in results] == ["rejected"] * 4 + ["accepted"]
    assert _read(api, path, good["entity_id"]).status_code == 200
    assert _pull(other, other_cursor)["changes"] == []


@pytest.mark.parametrize("entity_type,path,model,payload", CASES)
@pytest.mark.parametrize("action", ["create", "update", "delete"])
@pytest.mark.parametrize("failure", ["record-log", "photo-log", "commit"])
def test_push_transaction_rolls_back_record_photos_stream_and_notifications(
    api, monkeypatch, entity_type, path, model, payload, action, failure,
):
    change = _change(api, entity_type, payload)
    if action != "create":
        assert _push(api, change)[0]["status"] == "accepted"
    change = {**change, "action": action, "updated_at": (utc_now() - timedelta(minutes=1)).isoformat()}
    if action == "update":
        change["data"] = {"images": [], "notes": "Must roll back"}
    elif action == "delete":
        change["data"] = None
    before = _snapshot()
    broadcast = AsyncMock()
    monkeypatch.setattr(ws_manager, "broadcast_sync_change", broadcast)

    with monkeypatch.context() as patch:
        if failure == "commit":
            def fail_commit(db):
                db.flush()
                raise RuntimeError("injected push failure")
            patch.setattr(Session, "commit", fail_commit)
        else:
            module, name = ((record_sync, "append_sync_change") if failure == "record-log"
                            else (photo_index, "append_photo_change"))
            original = getattr(module, name)

            def fail_append(*args, **kwargs):
                original(*args, **kwargs)
                raise RuntimeError("injected push failure")
            patch.setattr(module, name, fail_append)
        with pytest.raises(RuntimeError, match="injected push failure"):
            _push(api, change)
    assert _snapshot() == before
    broadcast.assert_not_awaited()
    assert _push(api, change)[0]["status"] == "accepted"
    assert broadcast.await_count == 3


@pytest.mark.parametrize("legacy_null_counts", [False, True])
def test_rest_checkin_fields_persist_and_ordinary_edits_do_not_reset_counts(api, legacy_null_counts):
    client, headers, _, pet_id = api
    payload = {**CASES[2].values[3], "date": "2026-11-03"}
    if legacy_null_counts:
        payload.update(total_checkins=None, missed_count=None, streak=None)
    response = client.post(f"/api/v1/pets/{pet_id}/events", headers=headers, json=payload)
    assert response.status_code == 200, response.text
    created = response.json()
    for field in ("total_checkins", "missed_count", "streak"):
        assert created[field] == (0 if legacy_null_counts else payload[field])
    for field in ("last_checkin_date", "parent_task_id", "checkin_date"):
        assert created[field] == payload[field]
    url = f"/api/v1/pets/{pet_id}/events/{created['id']}"
    edited = client.put(url, headers=headers, json={"description": "Ordinary edit"})
    assert edited.status_code == 200
    assert edited.json()["updated_at"] > created["updated_at"]
    expected = {**created, "description": "Ordinary edit", "updated_at": edited.json()["updated_at"]}
    assert edited.json() == expected
    edited = client.put(url, headers=headers, json={
        "total_checkins": None, "missed_count": None, "streak": None,
    })
    assert edited.status_code == 200
    assert edited.json()["updated_at"] > expected["updated_at"]
    assert edited.json() == {**expected, "updated_at": edited.json()["updated_at"]}
    for field in ("total_checkins", "missed_count", "streak"):
        assert client.put(url, headers=headers, json={field: -1}).status_code == 422
    cleared = client.put(url, headers=headers, json={
        "total_checkins": 0, "missed_count": 0, "streak": 0,
        "last_checkin_date": None, "parent_task_id": None, "checkin_date": None,
    })
    assert cleared.status_code == 200
    body = cleared.json()
    assert body["total_checkins"] == body["missed_count"] == body["streak"] == 0
    assert body["last_checkin_date"] is body["parent_task_id"] is body["checkin_date"] is None
    latest = _pull(api)["changes"][-1]
    assert latest["data"] == {**body, "updated_at": latest["updated_at"]}


@pytest.mark.parametrize("entity_type,path,model,payload", CASES)
def test_record_timestamp_protects_legacy_rows_without_change_log(api, entity_type, path, model, payload):
    change = _change(api, entity_type, payload)
    assert _push(api, change)[0]["status"] == "accepted"
    with _database() as db:
        db.query(SyncChange).filter_by(
            user_id=api[2], entity_type=entity_type, entity_id=change["entity_id"],
        ).delete()
        db.commit()
    before = _snapshot()
    stale = {**change, "action": "update", "data": {"notes": "Stale"},
             "updated_at": (utc_now() - timedelta(days=1)).isoformat()}
    assert _push(api, stale)[0]["reason"] == "older_than_existing"
    assert _snapshot() == before
    assert _push(api, change)[0]["status"] == "skipped"
    assert _snapshot() == before
