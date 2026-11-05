"""Read-only, account-scoped remote pet deletion evidence contracts."""

from contextlib import contextmanager
from datetime import datetime, timedelta
import importlib
from unittest.mock import AsyncMock
from uuid import uuid4

import pytest
from sqlalchemy import event, select

from src.database import Base
from src.models.pet import Pet
from src.models.sync import SyncChange, SyncCursor
from src.services import pet_lifecycle
from src.services.sync_changes import append_sync_change
from src.utils import auth
from src.utils.time import utc_now
from src.websocket_manager import ws_manager
from test_pet_delete_lifecycle import MODELS, _delete, _seed_tree, api
from test_record_push_projection import _account, _database, _pull


ENDPOINT = "/api/v1/sync/pet-deletions"
ENVELOPE_KEYS = {"entity_type", "entity_id", "action", "data", "change_id", "updated_at"}
pull_module = importlib.import_module("src.routers.sync.pull")


def _lookup(api, pet_ids):
    response = api[0].get(
        ENDPOINT, headers=api[1], params=[("pet_id", pet_id) for pet_id in pet_ids],
    )
    assert response.status_code == 200, response.text
    assert response.headers["Cache-Control"] == "no-store"
    body = response.json()
    assert set(body) == {"deletions"}
    assert isinstance(body["deletions"], list)
    for proof in body["deletions"]:
        assert set(proof) == ENVELOPE_KEYS
        assert proof["entity_type"] == "pet"
        assert proof["action"] == "delete"
        assert proof["data"] is None
        assert type(proof["change_id"]) is int and proof["change_id"] > 0
        assert isinstance(proof["updated_at"], str)
        datetime.fromisoformat(proof["updated_at"])
    return body["deletions"]


def _new_pet(api, name="Survivor"):
    response = api[0].post(
        "/api/v1/pets", headers=api[1], json={"name": name, "type": "cat"},
    )
    assert response.status_code == 200, response.text
    return (*api[:3], response.json()["id"])


def _database_snapshot(db):
    # Core connection reads see stored rows without flushing pending ORM work.
    connection = db.connection()
    return {
        table.name: [tuple(row) for row in connection.execute(
            select(table).order_by(*table.primary_key.columns),
        )]
        for table in Base.metadata.sorted_tables
    }


def _cursor_snapshot():
    with _database() as db:
        return [tuple(row) for row in db.execute(
            select(SyncCursor.__table__).order_by(SyncCursor.id),
        )]


@contextmanager
def _sql_statements(db):
    statements = []

    def observe(connection, cursor, statement, parameters, context, executemany):
        compiled = context.compiled
        statements.append((statement, bool(
            compiled is not None and getattr(compiled.statement, "is_select", False)
        )))

    engine = db.get_bind()
    event.listen(engine, "before_cursor_execute", observe)
    try:
        yield statements
    finally:
        event.remove(engine, "before_cursor_execute", observe)


def _assert_read_budget(statements, *, empty=False):
    assert len(statements) <= (0 if empty else 1), statements
    assert all(is_select for _, is_select in statements), statements


def _legacy_change(db, user_id, pet_id, *, action="delete", entity_type="pet", **kwargs):
    return append_sync_change(
        db, user_id=user_id, entity_type=entity_type, entity_id=pet_id,
        action=action, data=kwargs.pop("data", None),
        updated_at=kwargs.pop("updated_at", utc_now()), **kwargs,
    )


@pytest.mark.parametrize("route", ["rest", "sync"])
def test_real_deletion_returns_only_the_canonical_parent_envelope(api, route):
    _seed_tree(api)
    cursor = _pull(api)["cursor"]
    _delete(api, route)
    changes = _pull(api, cursor)["changes"]
    parent = changes[-1]
    assert parent["entity_id"] == api[3]
    assert len(changes) > 1
    with _database() as db:
        assert db.get(Pet, api[3]) is None
        assert all(db.query(model).filter_by(pet_id=api[3]).count() == 0 for model in MODELS.values())
        assert pet_lifecycle.verified_parent_deletion(db, api[3], api[2]) is True
    assert _lookup(api, [api[3]]) == [{key: parent[key] for key in ENVELOPE_KEYS}]


@pytest.mark.parametrize("route", ["rest", "sync"])
def test_parent_proof_precedes_cascade_pages_without_advancing_any_cursor(api, route):
    _seed_tree(api)
    initial_cursor = _pull(api)["cursor"]
    _delete(api, route)
    expected = _pull(api, initial_cursor)["changes"]
    assert len(expected) > 4
    cursors = _cursor_snapshot()
    assert cursors
    seen = []
    cursor = initial_cursor
    while True:
        params = {"cursor": cursor, "limit": 2}
        response = api[0].get("/api/v1/sync/pull", headers=api[1], params=params)
        assert response.status_code == 200, response.text
        page = response.json()
        assert set(page) == {"changes", "cursor", "has_more"}
        assert all(set(change) == ENVELOPE_KEYS | {"device_id", "created_at"}
                   for change in page["changes"])
        proof, = _lookup(api, [api[3]])
        assert proof == {key: expected[-1][key] for key in ENVELOPE_KEYS}
        if page["has_more"]:
            assert all(change["entity_type"] != "pet" for change in page["changes"])
            assert proof["change_id"] > page["cursor"]
        assert _cursor_snapshot() == cursors
        replay = api[0].get("/api/v1/sync/pull", headers=api[1], params=params)
        assert replay.status_code == 200, replay.text
        assert replay.json() == page
        seen.extend(page["changes"])
        cursor = page["cursor"]
        if not page["has_more"]:
            break
    assert seen == expected


@pytest.mark.parametrize("case", [
    "unknown", "live", "foreign_live", "foreign_deleted", "own_replacement",
    "foreign_replacement", "latest_create", "latest_update", "foreign_history_before",
    "foreign_history_after", "non_pet_history", "missing_history",
])
def test_unproven_ids_are_indistinguishably_omitted_and_share_receipt_predicate(api, case):
    other = (api[0], *_account(api[0], f"evidence_other_{uuid4().hex[:8]}"))
    pet_id = api[3]
    if case == "unknown":
        pet_id = str(uuid4())
    elif case.startswith("foreign_") and case in {"foreign_live", "foreign_deleted"}:
        pet_id = other[3]
        if case == "foreign_deleted":
            _delete(other, "rest")
    elif case == "non_pet_history":
        pet_id = str(uuid4())
        with _database() as db:
            _legacy_change(db, api[2], pet_id, entity_type="weight")
            db.commit()
    elif case != "live":
        _delete(api, "rest")
        with _database() as db:
            if case in {"own_replacement", "foreign_replacement"}:
                db.add(Pet(id=pet_id, user_id=api[2] if case == "own_replacement" else other[2],
                           name="Migrated replacement"))
            elif case.startswith("latest_"):
                # Stream order wins even when a migrated later log has an older clock.
                _legacy_change(db, api[2], pet_id, action=case.removeprefix("latest_"),
                               updated_at=utc_now() - timedelta(days=10))
            elif case.startswith("foreign_history_"):
                _legacy_change(db, other[2], pet_id, action="update")
                if case == "foreign_history_before":
                    _legacy_change(db, api[2], pet_id)
            elif case == "missing_history":
                db.query(SyncChange).filter_by(entity_type="pet", entity_id=pet_id).delete()
            db.commit()
    assert _lookup(api, [pet_id]) == []
    with _database() as db:
        assert pet_lifecycle.verified_parent_deletions(db, [pet_id], api[2]) == []
        assert pet_lifecycle.verified_parent_deletion(db, pet_id, api[2]) is False
    assert _lookup(api, [str(uuid4()), pet_id]) == []


def test_latest_stream_delete_wins_without_leaking_legacy_data_or_non_pet_history(api):
    _, other_user, _ = _account(api[0], f"evidence_collision_{uuid4().hex[:8]}")
    _delete(api, "rest")
    stamp = utc_now() - timedelta(days=10)
    with _database() as db:
        latest = _legacy_change(
            db, api[2], api[3], updated_at=stamp,
            data={"private_legacy_payload": "must not escape"},
            device_id="private-device", request_fingerprint="f" * 64,
        )
        expected_change_id = latest.change_id
        _legacy_change(db, other_user, api[3], entity_type="photo", action="update")
        _legacy_change(db, api[2], api[3], entity_type="weight", action="update")
        db.commit()
    assert _lookup(api, [api[3]]) == [{
        "entity_type": "pet", "entity_id": api[3], "action": "delete", "data": None,
        "change_id": expected_change_id, "updated_at": stamp.isoformat(),
    }]


@pytest.mark.parametrize("change_id", [None, 0, -1])
def test_legacy_nonpositive_or_missing_change_id_is_not_evidence(api, change_id):
    pet_id = str(uuid4())
    with _database() as db:
        db.add(SyncChange(user_id=api[2], entity_type="pet", entity_id=pet_id,
                          action="delete", data=None, change_id=change_id, updated_at=utc_now()))
        db.commit()
    assert _lookup(api, [pet_id]) == []
    with _database() as db:
        assert pet_lifecycle.verified_parent_deletion(db, pet_id, api[2]) is False


def test_duplicates_preserve_first_requested_order_and_filter_unproven_ids(api):
    second = _new_pet(api)
    live = _new_pet(api)
    other = (api[0], *_account(api[0], f"evidence_foreign_{uuid4().hex[:8]}"))
    for account in (api, second, other):
        _delete(account, "rest")
    requested = [second[3], str(uuid4()), api[3], other[3], second[3], live[3], api[3]]
    assert [proof["entity_id"] for proof in _lookup(api, requested)] == [second[3], api[3]]
    assert [proof["entity_id"] for proof in _lookup(other, requested)] == [other[3]]


@pytest.mark.parametrize("pet_ids", [
    [], [""], [" "], ["\t"], ["\n"], [" leading"], ["trailing "],
    ["\tleading"], ["trailing\n"], ["\u00a0"], ["\u00a0p"], ["p\u00a0"],
    ["x" * 201], [f"pet-{index}" for index in range(101)], ["same"] * 101,
    ["valid", ""],
], ids=[
    "missing", "empty", "blank", "tab", "newline", "leading-space", "trailing-space",
    "leading-tab", "trailing-newline", "unicode-blank", "unicode-leading", "unicode-trailing",
    "id-too-long", "too-many-distinct", "too-many-duplicates", "mixed-invalid",
])
def test_invalid_query_rejected_as_a_whole(api, pet_ids):
    response = api[0].get(
        ENDPOINT, headers=api[1], params=[("pet_id", value) for value in pet_ids],
    )
    assert response.status_code == 422, response.text
    assert "deletions" not in response.json()


@pytest.mark.parametrize("pet_id", ["p", "p" * 200, "internal space"])
def test_valid_id_boundaries_are_not_trimmed_or_restricted_to_uuid(api, pet_id):
    with _database() as db:
        _legacy_change(db, api[2], pet_id)
        db.commit()
    assert [proof["entity_id"] for proof in _lookup(api, [pet_id])] == [pet_id]


@pytest.mark.parametrize("headers", [{}, {"Authorization": "Bearer invalid"},
                                       {"Authorization": "Basic invalid"}],
                         ids=["missing", "invalid-token", "wrong-scheme"])
def test_evidence_requires_bearer_authentication(api, headers):
    _delete(api, "rest")
    response = api[0].get(ENDPOINT, headers=headers, params={"pet_id": api[3]})
    assert response.status_code == 401, response.text
    assert "deletions" not in response.json()
    assert api[3] not in response.text


def test_entire_database_is_unchanged_after_authenticated_lookup(api, monkeypatch):
    _seed_tree(api)
    live = _new_pet(api)
    _delete(api, "sync")
    before_lookup = []
    authenticate = auth.authenticate_token

    def authenticate_and_snapshot(token, db):
        user = authenticate(token, db)
        # Authentication remains real; its own legitimate activity is outside this contract.
        before_lookup.append(_database_snapshot(db))
        return user

    monkeypatch.setattr(auth, "authenticate_token", authenticate_and_snapshot)
    broadcast = AsyncMock()
    monkeypatch.setattr(ws_manager, "broadcast_sync_change", broadcast)
    for requested in ([api[3], live[3], str(uuid4())], [live[3]], [api[3]]):
        _lookup(api, requested)
        assert len(before_lookup) == 1
        with _database() as db:
            assert _database_snapshot(db) == before_lookup.pop()
    broadcast.assert_not_awaited()


@pytest.mark.parametrize("size", [1, 100])
def test_batch_and_route_use_at_most_one_helper_select_for_all_requested_ids(api, monkeypatch, size):
    accounts = [api, *(_new_pet(api, f"Batch {index}") for index in range(size - 1))]
    for index, account in enumerate(accounts):
        _delete(account, "rest" if index % 2 == 0 else "sync")
    requested = [account[3] for account in reversed(accounts)]
    helper = pet_lifecycle.verified_parent_deletions
    with _database() as db:
        before = _database_snapshot(db)
        with _sql_statements(db) as statements:
            rows = helper(db, requested, api[2])
            actual = [(row.entity_id, row.change_id) for row in rows]
        assert [entity_id for entity_id, _ in actual] == requested
        _assert_read_budget(statements)
        assert _database_snapshot(db) == before

    calls = []

    def counted_helper(db, pet_ids, user_id):
        with _sql_statements(db) as statements:
            rows = helper(db, pet_ids, user_id)
        calls.append((list(pet_ids), user_id, statements))
        return rows

    monkeypatch.setattr(pull_module, "verified_parent_deletions", counted_helper)
    proofs = _lookup(api, requested)
    assert [(proof["entity_id"], proof["change_id"]) for proof in proofs] == actual
    assert len(calls) == 1
    assert calls[0][:2] == (requested, api[2])
    _assert_read_budget(calls[0][2])


@pytest.mark.parametrize("empty", [False, True], ids=["nonempty", "empty"])
def test_helper_never_autoflushes_pending_new_dirty_or_deleted_rows(api, empty):
    dirty_pet = _new_pet(api, "Stored name")
    removed_pet = _new_pet(api, "Still stored")
    _delete(api, "rest")
    with _database() as db:
        db.autoflush = True
        dirty = db.get(Pet, dirty_pet[3])
        removed = db.get(Pet, removed_pet[3])
        before = _database_snapshot(db)
        pending = Pet(id=str(uuid4()), user_id=api[2], name="Pending insert")
        db.add(pending)
        dirty.name = "Pending update"
        db.delete(removed)
        requested = [] if empty else [api[3]]
        with _sql_statements(db) as statements:
            rows = pet_lifecycle.verified_parent_deletions(db, requested, api[2])
        assert [row.entity_id for row in rows] == requested
        _assert_read_budget(statements, empty=empty)
        assert set(db.new) == {pending}
        assert set(db.dirty) == {dirty}
        assert set(db.deleted) == {removed}
        assert dirty.name == "Pending update"
        assert _database_snapshot(db) == before
