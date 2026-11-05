"""Device media stays local; rejected writes cannot leak into rows or projections."""

from contextlib import contextmanager
from datetime import timedelta
import json
from types import SimpleNamespace
from unittest.mock import AsyncMock
from uuid import uuid4

from fastapi.testclient import TestClient
import pytest
from sqlalchemy import select, update

from src.config import settings
from src.database import Base, get_db
from src.main import app
from src.models.event import EventRecord
from src.models.expense import ExpenseRecord
from src.models.pet import Pet
from src.models.photo import Photo
from src.models.weight import WeightRecord
from src.schemas.media_reference import is_device_media_reference
from src.schemas.pet import PetCreate
from src.utils.time import utc_now
from src.websocket_manager import ws_manager


REMOTE = "https://example.com/photo.jpg"
LOCAL = "local-media://account-scope/stable-file.jpg"
CASES = [
    pytest.param("pet", "avatar_url", Pet, {"name": "Profile"}, id="pet-avatar"),
    pytest.param("pet", "cover_url", Pet, {"name": "Profile"}, id="pet-cover"),
    pytest.param("photo", "url", Photo, {"name": "Photo", "url": REMOTE}, id="photo"),
    pytest.param("weight", "images", WeightRecord, {"weight": 4, "date": "2026-11-06"}, id="weight"),
    pytest.param("expense", "images", ExpenseRecord,
                 {"amount": 4, "category": "food", "date": "2026-11-06"}, id="expense"),
    pytest.param("event", "images", EventRecord,
                 {"record_type": "checkup", "description": "Check", "date": "2026-11-06"}, id="event"),
]
PATHS = {"pet": "pets", "photo": "photos", "weight": "weights", "expense": "expenses", "event": "events"}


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
            table.name: [dict(row) for row in db.execute(
                select(table).order_by(*table.primary_key.columns)
            ).mappings()]
            for table in Base.metadata.sorted_tables
        }


def _account(client):
    username = f"media_guard_{uuid4().hex[:12]}"
    response = client.post("/api/v1/auth/register", json={
        "username": username, "email": f"{username}@haypet.invalid",
        "password": "isolated-media-test-password",
    })
    assert response.status_code == 200, response.text
    body = response.json()
    return {"Authorization": f"Bearer {body['access_token']}"}, body["user"]["id"]


@pytest.fixture
def api(tmp_path, monkeypatch):
    monkeypatch.setattr(settings, "DATA_DIR", tmp_path)
    client = TestClient(app)
    try:
        headers, user_id = _account(client)
        pet = client.post("/api/v1/pets", headers=headers, json={"name": "Parent"})
        assert pet.status_code == 200, pet.text
        broadcast = AsyncMock()
        monkeypatch.setattr(ws_manager, "broadcast_sync_change", broadcast)
        yield SimpleNamespace(client=client, headers=headers, user_id=user_id,
                              pet_id=pet.json()["id"], broadcast=broadcast)
    finally:
        client.close()


def _base(api, kind):
    return "/api/v1/pets" if kind == "pet" else f"/api/v1/pets/{api.pet_id}/{PATHS[kind]}"


def _media(field, value):
    return {field: [value] if field == "images" else value}


def _rest_create(api, kind, payload):
    response = api.client.post(_base(api, kind), headers=api.headers, json=payload)
    assert response.status_code == 200, response.text
    return response.json()


def _change(api, kind, payload, *, entity_id=None, action="create"):
    return {
        "entity_type": kind, "entity_id": entity_id or str(uuid4()), "action": action,
        "updated_at": (utc_now() + timedelta(seconds=1)).isoformat(),
        "device_id": "media-guard-device",
        "data": None if action == "delete" else {"pet_id": api.pet_id, **payload},
    }


def _push(api, *changes, headers=None):
    response = api.client.post("/api/v1/sync/push", headers=headers or api.headers,
                               json={"changes": changes})
    assert response.status_code == 200, response.text
    return response.json()["results"]


@pytest.mark.parametrize("kind,field,model,payload", CASES)
@pytest.mark.parametrize("reference", [LOCAL, "local://photo.jpg", "file:///tmp/photo.jpg"])
@pytest.mark.parametrize("action", ["create", "update"])
@pytest.mark.parametrize("write_path", ["rest", "sync"])
def test_device_reference_rejected_before_any_write(api, kind, field, model, payload, reference, action, write_path):
    existing = _rest_create(api, kind, {**payload, **_media(field, REMOTE)}) if action == "update" else None
    body = {**(payload if action == "create" else {}), **_media(field, reference),
            "name" if kind in {"pet", "photo"} else "notes": "Must not save"}
    api.broadcast.reset_mock()
    before = _snapshot()
    if write_path == "rest":
        url = _base(api, kind) + (f"/{existing['id']}" if existing else "")
        response = (api.client.put if existing else api.client.post)(url, headers=api.headers, json=body)
        assert response.status_code == 422, response.text
    else:
        change = _change(api, kind, body, entity_id=existing["id"] if existing else None, action=action)
        result = _push(api, change)[0]
        reason = ("invalid_pet_payload" if kind == "pet" else
                  "photo_url_not_syncable" if kind == "photo" else "invalid_record_payload")
        assert (result["status"], result["reason"]) == ("rejected", reason)
    assert _snapshot() == before
    api.broadcast.assert_not_awaited()


@pytest.mark.parametrize("value", [LOCAL, " LOCAL-MEDIA://id ", "file:/tmp/a", "FiLe:///tmp/a",
                                  "local:/id", "local-media://[invalid", "fi\nle:///tmp/a"])
def test_local_scheme_detection_covers_case_and_parser_whitespace(value):
    assert is_device_media_reference(value)
    with pytest.raises(ValueError):
        PetCreate.model_validate({"name": "Reject", "avatar_url": value})


@pytest.mark.parametrize("value", [REMOTE, "/uploads/defaults/global/avatar.svg", "preset://cat",
                                  "assets/pets/cat.svg", "https://example.com/?next=local-media://id",
                                  "data:image/png;base64,AAAA", "", None])
def test_nonlocal_reference_policy_is_unchanged(value):
    assert not is_device_media_reference(value)
    assert PetCreate.model_validate({"name": "Keep", "avatar_url": value}).avatar_url == value


@pytest.mark.parametrize("kind,field,model,payload", CASES)
@pytest.mark.parametrize("write_path", ["rest", "sync"])
def test_historic_local_fields_allow_read_partial_update_and_delete(api, kind, field, model, payload, write_path):
    existing = _rest_create(api, kind, payload)
    corrupt = json.dumps([LOCAL]) if field == "images" else LOCAL
    with _database() as db:
        db.execute(update(model).where(model.id == existing["id"]).values({field: corrupt}))
        db.commit()
        photo_count = db.query(Photo).count()
    url = f"{_base(api, kind)}/{existing['id']}"
    read = api.client.get(url, headers=api.headers)
    assert read.status_code == 200, read.text
    assert read.json()[field] == ([LOCAL] if field == "images" else LOCAL)
    patch = {"name": "Partial update"} if kind in {"pet", "photo"} else {"notes": "Partial update"}
    if write_path == "rest":
        response = api.client.put(url, headers=api.headers, json=patch)
        assert response.status_code == 200, response.text
    else:
        result = _push(api, _change(api, kind, patch, entity_id=existing["id"], action="update"))[0]
        assert result["status"] == "accepted", result
    after = api.client.get(url, headers=api.headers).json()
    assert after[field] == read.json()[field]
    assert all(after[key] == value for key, value in patch.items())
    with _database() as db:
        assert db.query(Photo).count() == photo_count
        if field == "images":
            assert db.query(Photo).filter_by(url=LOCAL).count() == 0
    before = _snapshot()
    explicit = {**patch, **_media(field, LOCAL)}
    if write_path == "rest":
        assert api.client.put(url, headers=api.headers, json=explicit).status_code == 422
    else:
        result = _push(api, _change(api, kind, explicit, entity_id=existing["id"], action="update"))[0]
        assert result["status"] == "rejected"
    assert _snapshot() == before
    if write_path == "rest":
        assert api.client.delete(url, headers=api.headers).status_code == 200
    else:
        result = _push(api, _change(api, kind, {}, entity_id=existing["id"], action="delete"))[0]
        assert result["status"] == "accepted", result
    assert api.client.get(url, headers=api.headers).status_code == 404


@pytest.mark.parametrize("kind,field,model,payload", [case for case in CASES if case.values[0] != "photo"])
@pytest.mark.parametrize("write_path", ["rest", "sync"])
@pytest.mark.parametrize("replacement", [REMOTE, None])
def test_historic_reference_can_be_explicitly_replaced_or_cleared(api, kind, field, model, payload, write_path, replacement):
    existing = _rest_create(api, kind, payload)
    with _database() as db:
        db.execute(update(model).where(model.id == existing["id"]).values(
            {field: json.dumps([LOCAL]) if field == "images" else LOCAL},
        ))
        db.commit()
    value = ([replacement] if replacement else []) if field == "images" else replacement
    body = {field: value}
    url = f"{_base(api, kind)}/{existing['id']}"
    if write_path == "rest":
        response = api.client.put(url, headers=api.headers, json=body)
        assert response.status_code == 200, response.text
    else:
        result = _push(api, _change(api, kind, body, entity_id=existing["id"], action="update"))[0]
        assert result["status"] == "accepted", result
    expected = None if value == [] else value
    assert api.client.get(url, headers=api.headers).json()[field] == expected


def test_mixed_sync_batch_rejects_only_bad_entries_without_projection_or_receipt(api):
    existing = _rest_create(api, "weight", {"weight": 4, "date": "2026-11-06", "images": [REMOTE]})
    before = _snapshot()
    api.broadcast.reset_mock()
    good_first = _change(api, "weight", {"weight": 5, "date": "2026-11-06", "images": [REMOTE]})
    bad_pet = _change(api, "pet", {"name": "Bad", "avatar_url": LOCAL})
    bad_update = _change(api, "weight", {"weight": 999, "images": [REMOTE, LOCAL]},
                         entity_id=existing["id"], action="update")
    bad_photo = _change(api, "photo", {"name": "Bad", "url": LOCAL})
    good_last = _change(api, "photo", {"name": "Good", "url": REMOTE})
    results = _push(api, good_first, bad_pet, bad_update, bad_photo, good_last)
    assert [row["status"] for row in results] == ["accepted", "rejected", "rejected", "rejected", "accepted"]
    after = _snapshot()
    assert [row for row in after["weight_records"] if row["id"] == existing["id"]] == before["weight_records"]
    assert [row for row in after["photos"] if row["record_id"] == existing["id"]] == before["photos"]
    assert [row for row in after["sync_changes"] if row["entity_id"] == existing["id"]] == [
        row for row in before["sync_changes"] if row["entity_id"] == existing["id"]
    ]
    rejected_ids = {bad_pet["entity_id"], bad_photo["entity_id"]}
    assert not any(row["entity_id"] in rejected_ids for row in after["sync_changes"])
    assert not any(row["url"] == LOCAL for row in after["photos"])
    assert api.broadcast.await_count == 3
    retry_before = _snapshot()
    retry = _push(api, good_first, bad_pet, bad_update, bad_photo, good_last)
    assert [row["status"] for row in retry] == ["skipped", "rejected", "rejected", "rejected", "skipped"]
    assert _snapshot() == retry_before


@pytest.mark.parametrize("kind,field,model,payload", CASES)
def test_cross_owner_cannot_write_or_delete_with_valid_or_local_references(api, kind, field, model, payload):
    existing = _rest_create(api, kind, {**payload, **_media(field, REMOTE)})
    other_headers, _ = _account(api.client)
    before = _snapshot()
    url = f"{_base(api, kind)}/{existing['id']}"
    api.broadcast.reset_mock()
    assert api.client.put(url, headers=other_headers, json={"notes": "Foreign"}).status_code == 404
    assert api.client.put(url, headers=other_headers, json=_media(field, LOCAL)).status_code == 422
    assert api.client.delete(url, headers=other_headers).status_code == 404
    for reference in (REMOTE, LOCAL):
        change = _change(api, kind, _media(field, reference), entity_id=existing["id"], action="update")
        assert _push(api, change, headers=other_headers)[0]["status"] == "rejected"
    assert _snapshot() == before
    api.broadcast.assert_not_awaited()


def test_record_photo_cannot_materialize_legacy_local_reference(api):
    record = _rest_create(api, "weight", {"weight": 4, "date": "2026-11-06"})
    with _database() as db:
        db.execute(update(WeightRecord).where(WeightRecord.id == record["id"]).values(images=json.dumps([LOCAL])))
        db.commit()
    body = {"name": "Must not project", "url": LOCAL, "source": "record", "record_type": "weight", "record_id": record["id"]}
    before = _snapshot()
    assert api.client.post(_base(api, "photo"), headers=api.headers, json=body).status_code == 422
    assert _push(api, _change(api, "photo", body))[0]["status"] == "rejected"
    assert _snapshot() == before


def test_existing_nonlocal_photo_validation_is_not_relaxed(api):
    photo = _rest_create(api, "photo", {"name": "Historic", "url": "http://localhost/photo.jpg"})
    before = _snapshot()
    result = _push(api, _change(api, "photo", {"name": "Do not save"}, entity_id=photo["id"], action="update"))[0]
    assert (result["status"], result["reason"]) == ("rejected", "photo_url_not_syncable")
    assert _snapshot() == before


def test_canonical_photo_identity_and_existing_local_projection_partial_edit(api):
    record = _rest_create(api, "weight", {"weight": 4, "date": "2026-11-06", "images": [REMOTE]})
    canonical = api.client.get(_base(api, "photo"), headers=api.headers).json()[0]
    response = api.client.post(_base(api, "photo"), headers=api.headers, json={
        "name": "Reuse", "url": REMOTE, "source": "record", "record_type": "weight", "record_id": record["id"],
    })
    assert response.status_code == 200 and response.json()["id"] == canonical["id"]
    duplicate = _change(api, "photo", {key: value for key, value in canonical.items() if key != "id"})
    assert _push(api, duplicate)[0]["reason"] == "photo_canonical_id_mismatch"
    with _database() as db:
        db.execute(update(WeightRecord).where(WeightRecord.id == record["id"]).values(images=json.dumps([LOCAL])))
        db.execute(update(Photo).where(Photo.id == canonical["id"]).values(url=LOCAL))
        db.commit()
    patch = _change(api, "photo", {"name": "Historic metadata"}, entity_id=canonical["id"], action="update")
    assert _push(api, patch)[0]["status"] == "accepted"
    photos = api.client.get(_base(api, "photo"), headers=api.headers).json()
    assert len(photos) == 1 and photos[0]["url"] == LOCAL and photos[0]["name"] == "Historic metadata"
    before = _snapshot()
    assert _push(api, _change(api, "photo", {}, entity_id=canonical["id"], action="delete"))[0]["reason"] == "record_attachment_delete_forbidden"
    assert _snapshot() == before
