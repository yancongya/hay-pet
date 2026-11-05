from contextlib import contextmanager
from datetime import datetime, timedelta
import json
from unittest.mock import AsyncMock
from uuid import uuid4

import pytest
from fastapi.testclient import TestClient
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
    pytest.param("weight", "weights", WeightRecord,
                 {"weight": 44.5, "unit": "g"}, id="weight"),
    pytest.param("expense", "expenses", ExpenseRecord,
                 {"amount": 18.5, "category": "food"}, id="expense"),
    pytest.param("event", "events", EventRecord, {
        "record_type": "checkup", "description": "REST sync contract",
        "metadata": {"nested": {"value": 3}, "enabled": False},
        "tag_ids": ["tag-a", "tag-b"], "event_category": "checkin_task",
        "recurrence_type": "weekly", "recurrence_interval": 2,
        "reminder_time": "09:30", "next_due_date": "2026-11-10",
    }, id="event"),
]
IMAGES = ["/uploads/first.jpg", "/uploads/second.mp4"]


def _account(client, username):
    response = client.post("/api/v1/auth/register", json={
        "username": username, "email": f"{username}@haypet.invalid",
        "password": "isolated-test-password",
    })
    assert response.status_code in (200, 201), response.text
    body = response.json()
    return {"Authorization": f"Bearer {body['access_token']}"}, body["user"]["id"]


@pytest.fixture
def api():
    with TestClient(app) as client:
        headers, user_id = _account(client, "rest_sync_owner")
        response = client.post("/api/v1/pets", headers=headers,
                               json={"name": "Sync contract", "type": "parrot"})
        assert response.status_code == 200, response.text
        yield client, headers, f"/api/v1/pets/{response.json()['id']}", user_id


@contextmanager
def _database():
    dependency = app.dependency_overrides[get_db]()
    try:
        yield next(dependency)
    finally:
        dependency.close()


def _pull(api, cursor=0, **params):
    client, headers, _, _ = api
    response = client.get("/api/v1/sync/pull", headers=headers,
                          params={"cursor": cursor, **params})
    assert response.status_code == 200, response.text
    return response.json()


def _initial_cursor(api):
    # Consume only the fixture's pet create; retain every later side effect.
    page = _pull(api)
    pet_id = api[2].rsplit("/", 1)[-1]
    assert [(row["entity_type"], row["entity_id"], row["action"]) for row in page["changes"]] == [
        ("pet", pet_id, "create"),
    ]
    assert page["changes"][0]["data"]["user_id"] == api[3]
    assert page["cursor"] == page["changes"][0]["change_id"]
    assert page["has_more"] is False
    return page["cursor"]


def _create(api, path, payload, images=IMAGES):
    client, headers, base, _ = api
    response = client.post(f"{base}/{path}", headers=headers, json={
        **payload, "date": "2026-11-03T10:15:00+08:00",
        "notes": "Keep the original fields", "images": images,
    })
    assert response.status_code == 200, response.text
    return response.json()


def _snapshot():
    with _database() as db:
        return {
            model.__tablename__: [
                {column.key: getattr(row, column.key)
                 for column in model.__mapper__.column_attrs}
                for row in db.query(model).order_by(model.id).all()
            ]
            for model in (WeightRecord, ExpenseRecord, EventRecord, Photo,
                          SyncChange, SyncCursor)
        }


@pytest.fixture
def committed_notifications(api, monkeypatch):
    seen = []

    async def observe(**notification):
        # A separate connection must see every notified event already committed.
        with _database() as db:
            change = db.query(SyncChange).filter_by(**notification).order_by(
                SyncChange.change_id.desc()
            ).first()
            assert change is not None
            payload = json.loads(change.data) if change.data else None
            if change.entity_type in photo_index.RECORD_MODELS:
                record = db.get(photo_index.RECORD_MODELS[change.entity_type], change.entity_id)
                if change.action == "delete":
                    assert record is None
                else:
                    assert payload == {
                        **record_sync.serialize_record(record).model_dump(mode="json"),
                        "updated_at": record.updated_at.isoformat(),
                    }
            elif change.entity_type == "photo":
                photo = db.get(Photo, change.entity_id)
                assert photo is not None
                active = json.loads(photo.metadata_json)["record_attachment_active"]
                assert active is (change.action != "delete")
            seen.append({**notification, "change_id": change.change_id})

    monkeypatch.setattr(ws_manager, "broadcast_sync_change", observe)
    return seen


@pytest.mark.parametrize("entity_type,path,model,payload", CASES)
def test_rest_responses_expose_canonical_updated_at(api, entity_type, path, model, payload):
    client, headers, base, _ = api
    created = _create(api, path, payload)
    url = f"{base}/{path}/{created['id']}"
    changed = client.put(url, headers=headers, json={"notes": "New version"})
    assert changed.status_code == 200
    updated = changed.json()
    assert datetime.fromisoformat(updated['updated_at']) > datetime.fromisoformat(created['updated_at'])
    assert client.get(url, headers=headers).json()['updated_at'] == updated['updated_at']
    listed = client.get(f"{base}/{path}", headers=headers).json()
    assert listed[0]['updated_at'] == updated['updated_at']
    latest = [row for row in _pull(api)['changes'] if row['entity_type'] == entity_type][-1]
    assert latest['updated_at'] == updated['updated_at']


@pytest.mark.parametrize("entity_type,path,model,payload", CASES)
def test_legacy_null_updated_at_reads_as_creation_time(api, entity_type, path, model, payload):
    client, headers, base, _ = api
    created = _create(api, path, payload, images=[])
    with _database() as db:
        db.query(model).filter_by(id=created["id"]).update({"updated_at": None})
        db.commit()
    for url in (f"{base}/{path}/{created['id']}", f"{base}/{path}"):
        response = client.get(url, headers=headers)
        assert response.status_code == 200, response.text
        body = response.json()
        record = body[0] if isinstance(body, list) else body
        assert record["updated_at"] == created["created_at"]
    with _database() as db:
        assert db.get(model, created["id"]).updated_at is None


@pytest.mark.parametrize("entity_type,path,model,payload", CASES)
@pytest.mark.parametrize("clear_value", [[], None], ids=["empty-array", "null"])
def test_rest_lifecycle_emits_full_snapshots_tombstone_and_exact_photo_events(
    api, committed_notifications, entity_type, path, model, payload, clear_value,
):
    client, headers, base, user_id = api
    initial_cursor = _initial_cursor(api)
    created = _create(api, path, payload, images=[*IMAGES, IMAGES[0]])
    url = f"{base}/{path}/{created['id']}"
    page = _pull(api, initial_cursor)
    stream = list(page["changes"])
    cursor = page["cursor"]
    assert len(stream) == 3
    record_change = next(change for change in stream if change["entity_type"] == entity_type)
    assert record_change["entity_id"] == created["id"]
    assert record_change["action"] == "create"
    assert record_change["device_id"] is None
    assert record_change["data"] == {**created, "updated_at": record_change["updated_at"]}
    previous_timestamp = datetime.fromisoformat(record_change["updated_at"])
    assert datetime.fromisoformat(created["created_at"]) <= previous_timestamp
    photo_ids = {change["entity_id"] for change in stream if change["entity_type"] == "photo"}
    assert len(photo_ids) == 2

    def advance(response, action, expected_photos):
        nonlocal cursor, previous_timestamp
        assert response.status_code == 200, response.text
        page = _pull(api, cursor)
        changes = page["changes"]
        assert len(changes) == 1 + len(expected_photos)
        records = [change for change in changes if change["entity_type"] == entity_type]
        assert len(records) == 1
        change = records[0]
        assert (change["entity_id"], change["action"]) == (created["id"], action)
        timestamp = datetime.fromisoformat(change["updated_at"])
        assert timestamp > previous_timestamp
        previous_timestamp = timestamp
        assert change["data"] == ({"pet_id": created["pet_id"]} if action == "delete" else {
            **response.json(), "updated_at": change["updated_at"],
        })
        photos = [change for change in changes if change["entity_type"] == "photo"]
        assert {change["entity_id"] for change in photos} == (photo_ids if photos else set())
        assert sorted(change["action"] for change in photos) == sorted(expected_photos)
        assert page["cursor"] > cursor
        assert page["cursor"] == max(change["change_id"] for change in changes)
        cursor = page["cursor"]
        stream.extend(changes)
        assert _pull(api, cursor) == {"changes": [], "cursor": cursor, "has_more": False}

    edited = client.put(url, headers=headers, json={"notes": "Partial edit"})
    advance(edited, "update", [])
    assert edited.json() == {
        **created, "notes": "Partial edit", "updated_at": previous_timestamp.isoformat(),
    }
    # Even a repeated value is one ordinary REST update, with no duplicate photos.
    advance(client.put(url, headers=headers, json={"notes": "Partial edit"}), "update", [])

    dated = client.put(url, headers=headers, json={"date": "2026-11-04T08:00:00Z"})
    advance(dated, "update", ["update", "update"])
    assert dated.json() == {
        **edited.json(), "date": "2026-11-04T08:00:00Z",
        "updated_at": previous_timestamp.isoformat(),
    }

    clear = {"images": clear_value, "notes": None}
    if entity_type == "event":
        clear.update(metadata=None, tag_ids=clear_value)
    cleared = client.put(url, headers=headers, json=clear)
    advance(cleared, "update", ["delete", "delete"])
    assert cleared.json()["images"] is None
    assert cleared.json()["notes"] is None
    if entity_type == "event":
        assert cleared.json()["metadata"] is None
        assert cleared.json()["tag_ids"] == []
        for field in ("recurrence_type", "recurrence_interval", "reminder_time", "next_due_date"):
            assert cleared.json()[field] == created[field]
    assert client.get(f"{base}/photos", headers=headers).json() == []
    restored = client.put(url, headers=headers, json={"images": IMAGES})
    advance(restored, "update", ["create", "create"])
    advance(client.delete(url, headers=headers), "delete", ["delete", "delete"])
    assert client.get(url, headers=headers).status_code == 404
    assert client.get(f"{base}/photos", headers=headers).json() == []
    with _database() as db:
        assert db.get(model, created["id"]) is None
        assert {photo.id for photo in db.query(Photo).all()} == photo_ids

    ids = [change["change_id"] for change in stream]
    assert ids == sorted(set(ids))
    assert [item["change_id"] for item in committed_notifications] == ids
    assert {item["user_id"] for item in committed_notifications} == {user_id}
    paginated, next_cursor = [], initial_cursor
    for _ in range(len(stream) + 1):
        page = _pull(api, next_cursor, limit=1)
        paginated.extend(page["changes"])
        assert page["has_more"] is bool(page["changes"])
        next_cursor = page["cursor"]
    assert paginated == stream
    assert next_cursor == cursor
    assert client.get("/sync/pull", headers=headers,
                      params={"cursor": initial_cursor}).json()["changes"] == stream


@pytest.mark.parametrize("entity_type,path,model,payload", CASES)
def test_rest_wins_over_future_push_and_rejects_stale_or_equal_replay(
    api, monkeypatch, entity_type, path, model, payload,
):
    client, headers, base, _ = api
    created = _create(api, path, payload)
    url = f"{base}/{path}/{created['id']}"
    now = utc_now()
    pushed = {
        "entity_type": entity_type, "entity_id": created["id"],
        "action": "update", "data": {**created, "notes": "Earlier offline edit"},
        "device_id": "offline-device", "updated_at": (now + timedelta(hours=1)).isoformat(),
    }
    assert client.post("/api/v1/sync/push", headers=headers,
                       json={"changes": [pushed]}).json()["results"][0]["status"] == "accepted"
    future_change = _pull(api)["changes"][-1]
    monkeypatch.setattr(record_sync, "utc_now", lambda: now - timedelta(seconds=1))
    assert client.put(url, headers=headers, json={"notes": "New REST edit"}).status_code == 200
    latest = _pull(api)
    winner = latest["changes"][-1]
    assert winner["data"]["notes"] == "New REST edit"
    assert datetime.fromisoformat(winner["updated_at"]) > datetime.fromisoformat(future_change["updated_at"])

    for delete in (False, True):
        if delete:
            assert client.delete(url, headers=headers).status_code == 200
            latest = _pull(api)
            winner = latest["changes"][-1]
            assert winner["action"] == "delete"
            assert winner["data"] == {"pet_id": created["pet_id"]}
        for action in ("create", "update", "delete"):
            for stamp, status, reason in (
                (future_change["updated_at"], "rejected", "older_than_existing"),
                (winner["updated_at"], "skipped", "idempotent"),
            ):
                # The five-second clamp is part of the existing LWW contract.
                response = client.post("/api/v1/sync/push", headers=headers, json={
                    "changes": [{**pushed, "action": action, "updated_at": stamp}],
                })
                assert response.status_code == 200
                result = response.json()["results"][0]
                assert (result["status"], result["reason"]) == (status, reason)
                assert _pull(api) == latest
        result = client.get(url, headers=headers)
        assert result.status_code == (404 if delete else 200)
        if not delete:
            assert result.json()["notes"] == "New REST edit"


@pytest.mark.parametrize("entity_type,path,model,payload", CASES)
@pytest.mark.parametrize("action", ["create", "update", "delete"])
@pytest.mark.parametrize("failure", ["record-log", "photo-log", "commit"])
def test_failure_rolls_back_business_record_log_and_attachment_changes(
    api, monkeypatch, entity_type, path, model, payload, action, failure,
):
    client, headers, base, _ = api
    created = None if action == "create" else _create(api, path, payload)
    before = _snapshot()
    before_pull = _pull(api)
    broadcast = AsyncMock()
    monkeypatch.setattr(ws_manager, "broadcast_sync_change", broadcast)

    def fail_commit(db):
        db.flush()
        db.flush()
        raise RuntimeError("injected transaction failure")

    with monkeypatch.context() as patch:
        if failure == "commit":
            patch.setattr(Session, "commit", fail_commit)
        else:
            module, name = ((record_sync, "append_sync_change") if failure == "record-log"
                            else (photo_index, "append_photo_change"))
            original = getattr(module, name)

            def fail_append(*args, **kwargs):
                original(*args, **kwargs)
                raise RuntimeError("injected transaction failure")

            patch.setattr(module, name, fail_append)
        with pytest.raises(RuntimeError, match="injected transaction failure"):
            if action == "create":
                _create(api, path, payload)
            elif action == "update":
                client.put(f"{base}/{path}/{created['id']}", headers=headers,
                           json={"images": [], "notes": "Must roll back"})
            else:
                client.delete(f"{base}/{path}/{created['id']}", headers=headers)

    assert _snapshot() == before
    assert _pull(api) == before_pull
    broadcast.assert_not_awaited()
    # A retry can allocate and commit a fresh stream without leaked pending IDs.
    if action == "create":
        _create(api, path, payload)
    elif action == "update":
        assert client.put(f"{base}/{path}/{created['id']}", headers=headers,
                          json={"images": []}).status_code == 200
    else:
        assert client.delete(f"{base}/{path}/{created['id']}", headers=headers).status_code == 200
    assert len(_pull(api, before_pull["cursor"])["changes"]) == 3
    assert broadcast.await_count == 3


@pytest.mark.parametrize("entity_type,path,model,payload", CASES)
def test_record_responses_never_dirty_orm_json_columns(api, entity_type, path, model, payload):
    client, headers, base, _ = api
    original = app.dependency_overrides[get_db]
    sessions_checked = []

    def checked_dependency():
        dependency = original()
        db = next(dependency)
        try:
            yield db
            assert not db.dirty
            assert not db.new
            assert not db.deleted
            sessions_checked.append(True)
        finally:
            dependency.close()

    app.dependency_overrides[get_db] = checked_dependency
    try:
        created = _create(api, path, payload)
        url = f"{base}/{path}/{created['id']}"
        before = _snapshot()
        assert client.get(url, headers=headers).json() == created
        assert client.get(f"{base}/{path}", headers=headers).json() == [created]
        assert _snapshot() == before
        edited = client.put(url, headers=headers, json={"notes": "No ORM conversion"})
        assert edited.status_code == 200, edited.text
        assert edited.json()["images"] == IMAGES
        assert len(sessions_checked) == 4
    finally:
        app.dependency_overrides[get_db] = original


@pytest.mark.parametrize("entity_type,path,model,payload", CASES)
def test_ordinary_record_sync_and_ownership_are_account_scoped(
    api, monkeypatch, entity_type, path, model, payload,
):
    client, headers, base, _ = api
    created = _create(api, path, payload)
    other_headers, other_user_id = _account(client, "rest_sync_other")
    other_pet = client.post("/api/v1/pets", headers=other_headers,
                            json={"name": "Other account", "type": "parrot"}).json()
    other_base = f"/api/v1/pets/{other_pet['id']}"
    other = (client, other_headers, other_base, other_user_id)
    other_cursor = _initial_cursor(other)
    before = _snapshot()
    broadcast = AsyncMock()
    monkeypatch.setattr(ws_manager, "broadcast_sync_change", broadcast)
    for forbidden_base in (base, other_base):
        url = f"{forbidden_base}/{path}/{created['id']}"
        assert client.get(url, headers=other_headers).status_code == 404
        assert client.put(url, headers=other_headers, json={"notes": "Not mine"}).status_code == 404
        assert client.delete(url, headers=other_headers).status_code == 404
    assert client.post(f"{base}/{path}", headers=other_headers,
                       json={**payload, "date": "2026-11-03"}).status_code == 404
    assert _snapshot() == before
    broadcast.assert_not_awaited()
    assert _pull(other, other_cursor) == {
        "changes": [], "cursor": other_cursor, "has_more": False,
    }
    owned_stream = _pull(api)
    # Business projection must reject an ID belonging to another account.
    response = client.post("/api/v1/sync/push", headers=other_headers, json={"changes": [{
        "entity_type": entity_type, "entity_id": created["id"], "action": "delete",
        "updated_at": (utc_now() - timedelta(days=1)).isoformat(),
    }]})
    assert response.json()["results"][0]["status"] == "rejected"
    assert _snapshot() == before
    assert _pull(api) == owned_stream
    assert client.get(f"{base}/{path}/{created['id']}", headers=headers).json() == created


@pytest.mark.parametrize("entity_type", ["weight", "expense", "event", "user_tag"])
def test_push_broadcasts_only_after_batch_commit(api, monkeypatch, entity_type):
    client, headers, base, user_id = api
    initial_cursor = _initial_cursor(api)
    observed = []
    entity_ids = [str(uuid4()), str(uuid4())]

    async def observe(**notification):
        with _database() as db:
            changes = db.query(SyncChange).filter(
                SyncChange.user_id == user_id, SyncChange.change_id > initial_cursor,
            ).all()
            assert len(changes) == len(entity_ids)
            assert {change.entity_id for change in changes} == set(entity_ids)
            assert {change.entity_type for change in changes} == {entity_type}
        observed.append(notification)

    monkeypatch.setattr(ws_manager, "broadcast_sync_change", observe)
    changes = [{
        "entity_type": entity_type, "entity_id": name, "action": "create",
        "data": _push_payload(entity_type, base, name),
        "updated_at": utc_now().isoformat(), "device_id": "push-device",
    } for name in entity_ids]
    response = client.post("/api/v1/sync/push", headers=headers, json={"changes": changes})
    assert response.status_code == 200, response.text
    assert [result["status"] for result in response.json()["results"]] == ["accepted", "accepted"]
    assert [item["entity_id"] for item in observed] == entity_ids


@pytest.mark.parametrize("entity_type", ["weight", "expense", "event", "user_tag"])
def test_failed_push_commit_does_not_broadcast_uncommitted_changes(api, monkeypatch, entity_type):
    client, headers, base, _ = api
    initial_cursor = _initial_cursor(api)
    before = _snapshot()
    broadcast = AsyncMock()
    monkeypatch.setattr(ws_manager, "broadcast_sync_change", broadcast)

    def fail_commit(db):
        db.flush()
        raise RuntimeError("injected push commit failure")

    with monkeypatch.context() as patch:
        patch.setattr(Session, "commit", fail_commit)
        with pytest.raises(RuntimeError, match="injected push commit failure"):
            client.post("/api/v1/sync/push", headers=headers, json={"changes": [{
                "entity_type": entity_type, "entity_id": str(uuid4()), "action": "create",
                "data": _push_payload(entity_type, base, "failed"), "updated_at": utc_now().isoformat(),
            }]})
    broadcast.assert_not_awaited()
    assert _snapshot() == before
    assert _pull(api, initial_cursor) == {
        "changes": [], "cursor": initial_cursor, "has_more": False,
    }


def _push_payload(entity_type, base, name):
    if entity_type == "user_tag":
        return {"name": name, "scope": "event"}
    payload = next(case.values[3] for case in CASES if case.values[0] == entity_type)
    return {**payload, "pet_id": base.rsplit("/", 1)[-1], "date": "2026-11-03"}
