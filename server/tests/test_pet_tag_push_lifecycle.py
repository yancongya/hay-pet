"""Real auth/SQLAlchemy contracts for coalesced native pet and tag pushes."""

from contextlib import contextmanager
from datetime import datetime, timedelta, timezone
from uuid import uuid4

from fastapi.testclient import TestClient
import pytest

from src.database import get_db
from src.main import app
from src.models.pet import Pet
from src.models.sync import SyncChange, SyncCursor
from src.models.user_tag import UserTag
from src.utils.time import utc_now


ENTITY_TYPES = ("pet", "user_tag")
DELIVERIES = ("coalesced", "ack-lost", "same-batch")


def _account(client, username):
    credentials = {"username": username, "password": "isolated-lifecycle-password"}
    registered = client.post("/api/v1/auth/register", json={
        **credentials, "email": f"{username}@haypet.invalid",
    })
    assert registered.status_code == 200, registered.text
    login = client.post("/api/v1/auth/login", json=credentials)
    assert login.status_code == 200, login.text
    headers = {"Authorization": f"Bearer {login.json()['access_token']}"}
    me = client.get("/api/v1/auth/me", headers=headers)
    assert me.status_code == 200, me.text
    assert me.json()["id"] == registered.json()["user"]["id"]
    return client, headers, me.json()["id"]


@contextmanager
def _database():
    dependency = app.dependency_overrides[get_db]()
    try:
        yield next(dependency)
    finally:
        dependency.close()


@pytest.fixture
def api(isolated_test_db, tmp_path):
    with _database() as db:
        assert db.get_bind().url.database == str(tmp_path / "haypet_test.db")
    # No lifespan context: these HTTP requests must not start the backup scheduler.
    client = TestClient(app)
    try:
        yield _account(client, "pet_tag_owner")
    finally:
        client.close()


def _snapshot():
    with _database() as db:
        return {
            model.__tablename__: [
                {column.key: getattr(row, column.key) for column in model.__mapper__.column_attrs}
                for row in db.query(model).order_by(model.id).all()
            ]
            for model in (Pet, UserTag, SyncChange, SyncCursor)
        }


def _change(api, entity_type):
    timestamp = utc_now() - timedelta(minutes=10)
    entity_id = str(uuid4())
    data = {
        "id": entity_id, "user_id": api[2], "name": "Offline original",
        "created_at": (timestamp - timedelta(days=2)).isoformat(),
        "updated_at": timestamp.isoformat(),
    }
    if entity_type == "pet":
        data.update(
            type="cat", species="test-species", gender="unknown", color="white",
            notes="Keep this note", avatar_url="/uploads/avatar.png",
            cover_url="/uploads/cover.png", birth_date="2020-01-02",
            contract_date="2020-02-03", band_number="P-001", birthplace="Home",
            breeder="Family", personality_tags=["calm"], habit_tags=["morning"],
            neutered=True, allergies="None known", medical_history="Annual check",
        )
    else:
        data.update(
            scope="photo", normalized_name="untrusted-client-normalization",
            icon="Heart", color="#ff0000", sort=10, enabled=True,
            version=1, deleted_at=None,
        )
    return {
        "entity_type": entity_type, "entity_id": entity_id, "action": "create",
        "device_id": "native-offline-a", "updated_at": timestamp.isoformat(),
        "data": data,
    }


def _later(change, seconds=1, **overrides):
    timestamp = datetime.fromisoformat(change["updated_at"]) + timedelta(seconds=seconds)
    return {**change, "updated_at": timestamp.isoformat(), **overrides}


def _push(api, *changes):
    client, headers, _ = api
    response = client.post("/api/v1/sync/push", headers=headers, json={"changes": changes})
    assert response.status_code == 200, response.text
    results = response.json()["results"]
    assert [(row["entity_type"], row["entity_id"]) for row in results] == [
        (change["entity_type"], change["entity_id"]) for change in changes
    ]
    return results


def _pull(api, cursor=0):
    client, headers, _ = api
    response = client.get("/api/v1/sync/pull", headers=headers, params={"cursor": cursor})
    assert response.status_code == 200, response.text
    return response.json()


def _read(api, change, *, include_deleted=False):
    client, headers, _ = api
    if change["entity_type"] == "pet":
        response = client.get(f"/api/v1/pets/{change['entity_id']}", headers=headers)
        assert response.status_code in (200, 404), response.text
        return response.json() if response.status_code == 200 else None
    response = client.get("/api/v1/tags", headers=headers, params={
        "include_deleted": str(include_deleted).lower(),
    })
    assert response.status_code == 200, response.text
    return next((row for row in response.json() if row["id"] == change["entity_id"]), None)


def _deliver(api, original, final, delivery):
    if delivery == "ack-lost":
        assert _push(api, original)[0]["status"] == "accepted"
    changes = (original, final) if delivery == "same-batch" else (final,)
    assert [row["status"] for row in _push(api, *changes)] == ["accepted"] * len(changes)


@pytest.mark.parametrize("write_path", ("rest", "sync"))
@pytest.mark.parametrize("species_fields", ({}, {"species": ""}), ids=("omitted", "empty"))
def test_minimal_pet_create_preserves_empty_species_in_readback_and_sync(api, write_path, species_fields):
    client, headers, user_id = api
    payload = {"name": "Minimal pet", "type": "cat", **species_fields}
    change = _change(api, "pet")
    change["data"] = payload
    if write_path == "rest":
        response = client.post("/api/v1/pets", headers=headers, json=payload)
        assert response.status_code == 200, response.text
        stored = response.json()
        change["entity_id"] = stored["id"]
    else:
        assert _push(api, change)[0]["status"] == "accepted"
        stored = _read(api, change)

    assert stored is not None
    assert stored["name"] == payload["name"]
    assert stored["type"] == payload["type"]
    assert stored["species"] == ""
    assert stored["user_id"] == user_id
    assert _read(api, change) == stored
    changes = _pull(api)["changes"]
    assert len(changes) == 1
    snapshot = changes[0]
    assert snapshot["entity_type"] == "pet"
    assert snapshot["entity_id"] == stored["id"]
    assert snapshot["action"] == "create"
    assert snapshot["data"] == stored


@pytest.mark.parametrize("write_path", ("rest", "sync"))
def test_pet_update_clears_species_without_overwriting_omitted_fields(api, write_path):
    original = _change(api, "pet")
    assert _push(api, original)[0]["status"] == "accepted"
    before = _read(api, original)
    assert before["species"] == "test-species"
    cursor = _pull(api)["cursor"]
    patch = {"species": ""}
    if write_path == "rest":
        client, headers, _ = api
        response = client.put(f"/api/v1/pets/{original['entity_id']}", headers=headers, json=patch)
        assert response.status_code == 200, response.text
        updated = response.json()
    else:
        edited = _later(original, action="update", data=patch)
        assert _push(api, edited)[0]["status"] == "accepted"
        updated = _read(api, original)

    assert updated is not None
    assert updated == {**before, "species": "", "updated_at": updated["updated_at"]}
    assert datetime.fromisoformat(updated["updated_at"]) > datetime.fromisoformat(before["updated_at"])
    assert _read(api, original) == updated
    changes = _pull(api, cursor)["changes"]
    assert len(changes) == 1
    snapshot = changes[0]
    assert snapshot["entity_type"] == "pet"
    assert snapshot["entity_id"] == original["entity_id"]
    assert snapshot["action"] == "update"
    assert snapshot["data"] == updated


@pytest.mark.parametrize("entity_type", ENTITY_TYPES)
@pytest.mark.parametrize("delivery", DELIVERIES)
def test_offline_create_then_edit_retains_create_and_merges_latest_snapshot(api, entity_type, delivery):
    original = _change(api, entity_type)
    edited_data = {**original["data"], "name": "Offline edited", "color": None}
    if entity_type == "pet":
        edited_data.update(notes=None, personality_tags=[], habit_tags=[], neutered=False)
    else:
        edited_data.update(icon=None, sort=0, enabled=False, version=2)
    edited = _later(original, data=edited_data)
    edited_data["updated_at"] = edited["updated_at"]
    _deliver(api, original, edited, delivery)

    stored = _read(api, edited)
    assert stored is not None
    for key, value in edited_data.items():
        if key not in {"created_at", "normalized_name"}:
            assert stored[key] == value, key
    if entity_type == "user_tag":
        assert stored["normalized_name"] == "offline edited"
        assert stored["deleted_at"] is None
    with _database() as db:
        model = Pet if entity_type == "pet" else UserTag
        assert db.query(model).count() == 1
        assert db.get(model, edited["entity_id"]).updated_at.isoformat() == edited["updated_at"]

    stream = _pull(api)
    assert len(stream["changes"]) == (1 if delivery == "coalesced" else 2)
    latest = stream["changes"][-1]
    assert latest["entity_id"] == edited["entity_id"]
    assert latest["device_id"] == "native-offline-a"
    for key in ("name", "color", "user_id", "updated_at"):
        assert latest["data"][key] == stored[key]

    before = _snapshot()
    assert _push(api, edited)[0] == {
        "entity_type": entity_type, "entity_id": edited["entity_id"],
        "status": "skipped", "reason": "idempotent",
    }
    assert _push(api, original)[0]["reason"] == (
        "older_than_existing" if delivery == "coalesced" else "idempotent"
    )
    assert _snapshot() == before
    assert _pull(api, stream["cursor"])["changes"] == []


def test_native_tag_empty_owner_is_bound_to_authenticated_account(api):
    change = _change(api, "user_tag")
    # DriftUserTagRepository creates offline rows with an unassigned owner.
    change["data"]["user_id"] = ""
    assert _push(api, change)[0]["status"] == "accepted"
    stored = _read(api, change)
    assert stored["user_id"] == api[2]
    assert _pull(api)["changes"][0]["data"]["user_id"] == api[2]


@pytest.mark.parametrize("entity_type", ENTITY_TYPES)
@pytest.mark.parametrize("delivery", DELIVERIES)
def test_create_then_delete_keeps_tombstone_even_when_create_never_arrived(api, entity_type, delivery):
    original = _change(api, entity_type)
    deleted = _later(original, action="delete", data=None)
    _deliver(api, original, deleted, delivery)
    assert _read(api, original) is None
    tombstone = _read(api, original, include_deleted=True)
    if entity_type == "user_tag" and delivery != "coalesced":
        assert tombstone["deleted_at"] == deleted["updated_at"]
        assert tombstone["enabled"] is False
    else:
        assert tombstone is None

    stream = _pull(api)
    assert len(stream["changes"]) == (1 if delivery == "coalesced" else 2)
    latest = stream["changes"][-1]
    assert latest["entity_id"] == original["entity_id"]
    assert latest["action"] == "delete"
    assert latest["updated_at"] == deleted["updated_at"]
    assert latest["data"] == tombstone

    before = _snapshot()
    assert _push(api, deleted)[0]["reason"] == "idempotent"
    assert _push(api, original)[0]["reason"] == (
        "older_than_existing" if delivery == "coalesced" else "idempotent"
    )
    assert _push(api, _later(original, 2))[0]["status"] == "rejected"
    assert _snapshot() == before
    assert _pull(api, stream["cursor"])["changes"] == []


@pytest.mark.parametrize("entity_type", ENTITY_TYPES)
def test_partial_update_preserves_sibling_entity_and_omitted_fields(api, entity_type):
    first = _change(api, entity_type)
    sibling = _change(api, entity_type)
    sibling["data"]["name"] = "Other own entity"
    assert [row["status"] for row in _push(api, first, sibling)] == ["accepted", "accepted"]
    before = _read(api, first)
    sibling_before = _read(api, sibling)
    patch = {"name": "Partial edit", "color": None}
    if entity_type == "pet":
        patch.update(notes=None, personality_tags=[], neutered=False)
    else:
        patch.update(icon=None, sort=0, enabled=False, version=2)
    edited = _later(first, action="update", data=patch)
    assert _push(api, edited)[0]["status"] == "accepted"
    expected = {**before, **patch, "updated_at": edited["updated_at"]}
    if entity_type == "user_tag":
        expected["normalized_name"] = "partial edit"
    assert _read(api, first) == expected
    assert _read(api, sibling) == sibling_before
    assert _pull(api)["changes"][-1]["data"] == expected


@pytest.mark.parametrize("entity_type", ENTITY_TYPES)
def test_rest_row_timestamp_protects_against_stale_push_without_sync_history(api, entity_type):
    client, headers, _ = api
    original = _change(api, entity_type)
    path = "/api/v1/pets" if entity_type == "pet" else "/api/v1/tags"
    created = client.post(path, headers=headers, json=original["data"])
    assert created.status_code in (200, 201), created.text
    row = created.json()
    original["entity_id"] = row["id"]
    original["data"]["id"] = row["id"]
    with _database() as db:
        db.query(SyncChange).filter_by(entity_type=entity_type, entity_id=row["id"]).delete()
        db.commit()
    before = _snapshot()
    assert _push(api, original)[0]["reason"] == "older_than_existing"
    equal = {**original, "updated_at": row["updated_at"]}
    assert _push(api, equal)[0]["reason"] == "version_conflict"
    assert _snapshot() == before


@pytest.mark.parametrize("entity_type", ENTITY_TYPES)
def test_null_required_field_rejects_partial_update_without_poisoning_batch(api, entity_type):
    original = _change(api, entity_type)
    assert _push(api, original)[0]["status"] == "accepted"
    before = _snapshot()
    invalid = _later(original, action="update", data={"name": None})
    assert _push(api, invalid)[0]["status"] == "rejected"
    assert _snapshot() == before
    good = _later(original, 2, action="update", data={"name": "Valid after null"})
    assert [row["status"] for row in _push(api, invalid, good)] == ["rejected", "accepted"]
    assert _read(api, good)["name"] == "Valid after null"


@pytest.mark.parametrize("entity_type", ENTITY_TYPES)
@pytest.mark.parametrize("action", ("create", "update", "delete"))
def test_foreign_rest_entity_is_rejected_without_poisoning_valid_batch(api, entity_type, action):
    client, headers, _ = api
    other = _account(client, "pet_tag_other")
    original = _change(api, entity_type)
    path = "/api/v1/pets" if entity_type == "pet" else "/api/v1/tags"
    response = client.post(path, headers=headers, json=original["data"])
    assert response.status_code in (200, 201), response.text
    original["entity_id"] = response.json()["id"]
    owned = _read(api, original)
    attack = _change(other, entity_type)
    attack["entity_id"] = original["entity_id"]
    attack["data"]["id"] = original["entity_id"]
    attack["action"] = action
    if action == "delete":
        attack["data"] = None
    before = _snapshot()
    assert _push(other, attack)[0]["status"] == "rejected"
    assert _snapshot() == before
    assert _read(other, original, include_deleted=True) is None
    assert _pull(other)["changes"] == []

    good = _change(other, entity_type)
    results = _push(other, attack, good)
    assert [row["status"] for row in results] == ["rejected", "accepted"]
    assert _read(api, original) == owned
    assert _read(other, good)["user_id"] == other[2]
    assert {row["entity_id"] for row in _pull(other)["changes"]} == {good["entity_id"]}


@pytest.mark.parametrize("entity_type", ENTITY_TYPES)
@pytest.mark.parametrize("action", ("create", "update", "delete"))
@pytest.mark.parametrize("field,reason", (("user_id", "account_mismatch"), ("id", "entity_id_mismatch")))
def test_payload_identity_mismatch_cannot_retarget_an_owned_entity(api, entity_type, action, field, reason):
    original = _change(api, entity_type)
    sibling = _change(api, entity_type)
    sibling["data"]["name"] = "Second own entity"
    assert [row["status"] for row in _push(api, original, sibling)] == ["accepted", "accepted"]
    foreign_user = _account(api[0], "pet_tag_identity_other")[2]
    payload = {**original["data"], field: foreign_user if field == "user_id" else sibling["entity_id"]}
    attack = _later(original, action=action, data=payload)
    before = _snapshot()
    result = _push(api, attack)[0]
    assert result["status"] == "rejected"
    assert result["reason"] == reason
    assert _snapshot() == before


@pytest.mark.parametrize("entity_type", ENTITY_TYPES)
def test_invalid_merge_is_atomic_and_next_change_in_batch_commits(api, entity_type):
    original = _change(api, entity_type)
    assert _push(api, original)[0]["status"] == "accepted"
    before = _snapshot()
    invalid = _later(original, data={**original["data"], "name": ["invalid"]})
    assert _push(api, invalid)[0]["status"] == "rejected"
    assert _snapshot() == before
    good = _later(original, 2, action="update", data={"name": "Valid edit"})
    assert [row["status"] for row in _push(api, invalid, good)] == ["rejected", "accepted"]
    assert _read(api, good)["name"] == "Valid edit"
    assert len(_pull(api)["changes"]) == 2


def test_tag_duplicate_name_merge_rolls_back_fields_version_and_stream(api):
    first = _change(api, "user_tag")
    second = _change(api, "user_tag")
    second["data"]["name"] = "Second tag"
    assert [row["status"] for row in _push(api, first, second)] == ["accepted", "accepted"]
    duplicate = _later(second, data={**second["data"], "name": "  OFFLINE ORIGINAL  ", "version": 2})
    before = _snapshot()
    result = _push(api, duplicate)[0]
    assert result["status"] == "rejected"
    assert result["reason"] == "An active tag with this name already exists"
    assert _snapshot() == before
    good = _later(second, 2, data={**second["data"], "name": "Unique edit", "version": 2})
    assert [row["status"] for row in _push(api, duplicate, good)] == ["rejected", "accepted"]
    assert _read(api, first)["name"] == "Offline original"
    assert _read(api, good)["version"] == 2


@pytest.mark.parametrize("entity_type", ENTITY_TYPES)
def test_equal_instant_with_different_version_string_is_not_an_exact_receipt(api, entity_type):
    original = _change(api, entity_type)
    assert _push(api, original)[0]["status"] == "accepted"
    instant = datetime.fromisoformat(original["updated_at"]).replace(tzinfo=timezone.utc)
    retry = {**original, "updated_at": instant.astimezone(timezone(timedelta(hours=8))).isoformat()}
    before = _snapshot()
    assert _push(api, retry)[0]["reason"] == "version_conflict"
    assert _snapshot() == before


@pytest.mark.parametrize("entity_type", ENTITY_TYPES)
def test_push_requires_real_authentication(api, entity_type):
    before = _snapshot()
    response = api[0].post("/api/v1/sync/push", json={"changes": [_change(api, entity_type)]})
    assert response.status_code == 401, response.text
    assert _snapshot() == before


def test_pet_new_profile_fields_native_push_pull_and_legacy_update(api):
    change = _change(api, "pet")
    fields = {
        "acquisition_price": 125.55,
        "profile_field_order": ["name", "acquisitionPrice", "custom:f1"],
        "hidden_profile_fields": ["bandNumber"],
        "custom_profile_fields": [{"id": "f1", "title": "Title", "content": "Content"}],
    }
    change["data"].update(fields)
    assert _push(api, change)[0]["status"] == "accepted"
    assert all(_read(api, change)[key] == value for key, value in fields.items())
    change2 = _later(change, action="update", data={"name": "Legacy client"})
    assert _push(api, change2)[0]["status"] == "accepted"
    assert all(_read(api, change)[key] == value for key, value in fields.items())
    pulled = _pull(api)["changes"]
    pet_changes = [row for row in pulled if row["entity_id"] == change["entity_id"]]
    assert pet_changes and all(pet_changes[-1]["data"][key] == value for key, value in fields.items())
