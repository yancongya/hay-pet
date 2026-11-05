"""Versioned recovery copies on ordinary authenticated photo/pet sync APIs."""

from concurrent.futures import ThreadPoolExecutor
from copy import deepcopy
from datetime import datetime, timedelta, timezone
import json
from threading import Barrier

import pytest

from src.models.pet import Pet
from src.models.photo import Photo
from src.models.sync import SyncChange, SyncCursor
from src.routers.sync import push as push_api
from src.services import photo_index
from src.services.sync_changes import append_sync_change
from src.utils.time import utc_now
from test_photo_push_projection import (
    _account, _change, _database, _push, _read, _record, _upload, api,
)


def _snapshot():
    with _database() as db:
        return {model.__tablename__: [
            {column.key: getattr(row, column.key) for column in model.__mapper__.column_attrs}
            for row in db.query(model).order_by(model.id)
        ] for model in (Pet, Photo, SyncChange, SyncCursor)}


def _canonical(api):
    record = _record(api, "events", {"record_type": "daily", "description": "Original"}, _upload(api))
    return _read(api).json()[0], record


def _conditional(api, entity_type, row, *, pristine=False):
    data = {"expected_updated_at": row["updated_at"]}
    if entity_type == "photo":
        data.update(name="Recovered name", tags=["recovered"], metadata={"caption": "Recovered"})
        if pristine:
            data["require_unmodified_record_attachment"] = True
    else:
        data["avatar_url"] = "/uploads/recovered-avatar.png"
    return {"entity_type": entity_type, "entity_id": row["id"], "action": "update",
            "device_id": "recovery-copy", "updated_at": utc_now().isoformat(), "data": data}


def _row(api, entity_type):
    return (_canonical(api)[0] if entity_type == "photo" else
            api[0].get(f"/api/v1/pets/{api[3]}", headers=api[1]).json())


def _assert_rejected(api, change, reason="version_conflict"):
    before = _snapshot()
    result = _push(api, change)[0]
    assert (result["status"], result["reason"]) == ("rejected", reason)
    assert _snapshot() == before


@pytest.mark.parametrize("ahead", ["history", "row"])
def test_photo_http_exposes_effective_version_and_conditional_copy_advances_it(api, ahead):
    change = _change(api, _upload(api))
    assert _push(api, change)[0]["status"] == "accepted"
    future = utc_now() + timedelta(days=2)
    with _database() as db:
        photo = db.get(Photo, change["entity_id"])
        if ahead == "row":
            photo.updated_at = future
        else:
            append_sync_change(db, user_id=api[2], entity_type="photo", entity_id=photo.id,
                               action="update", data=change["data"], updated_at=future)
        db.commit()
    before = _snapshot()
    listed = _read(api).json()[0]
    assert datetime.fromisoformat(listed["updated_at"]) == future
    assert _read(api, listed["id"]).json()["updated_at"] == listed["updated_at"]
    assert _snapshot() == before  # Reading a legacy version must not rewrite it.
    guarded = _conditional(api, "photo", listed)
    assert _push(api, guarded)[0]["status"] == "accepted"
    updated = _read(api).json()[0]
    assert datetime.fromisoformat(updated["updated_at"]) == future + timedelta(microseconds=1)
    assert updated["created_at"] == listed["created_at"]
    assert "expected_updated_at" not in updated


def test_projection_activation_and_metadata_never_lower_accepted_future_version(api, monkeypatch):
    now = utc_now()
    monkeypatch.setattr(photo_index, "utc_now", lambda: now)
    monkeypatch.setattr(push_api, "utc_now", lambda: now)
    photo, record = _canonical(api)
    change = _conditional(api, "photo", photo, pristine=True)
    change["updated_at"] = (now + timedelta(days=1)).isoformat()
    assert _push(api, change)[0]["status"] == "accepted"
    expected = now + timedelta(seconds=5)
    endpoint = f"/api/v1/pets/{api[3]}/events/{record['id']}"
    for patch in ({"date": "2026-11-04"}, {"images": []}, {"images": [photo["url"]]}):
        assert api[0].put(endpoint, headers=api[1], json=patch).status_code == 200
        expected += timedelta(microseconds=1)
        with _database() as db:
            current = db.get(Photo, photo["id"])
            latest = db.query(SyncChange).filter_by(entity_type="photo", entity_id=photo["id"]).order_by(
                SyncChange.change_id.desc()).first()
            assert current.updated_at == latest.updated_at == expected
            assert json.loads(latest.data)["updated_at"] == expected.isoformat()
    assert _read(api).json()[0]["updated_at"] == expected.isoformat()


@pytest.mark.parametrize("before_read", ["rest", "sync", "projection", "reappearance"])
def test_pristine_copy_rejects_edits_before_first_canonical_read(api, before_read):
    photo, record = _canonical(api)
    endpoint = f"/api/v1/pets/{api[3]}/photos/{photo['id']}"
    if before_read == "rest":
        assert api[0].put(endpoint, headers=api[1], json={"tags": ["user-edit"]}).status_code == 200
    elif before_read == "sync":
        assert _push(api, _conditional(api, "photo", photo))[0]["status"] == "accepted"
    else:
        endpoint = f"/api/v1/pets/{api[3]}/events/{record['id']}"
        patch = {"images": []} if before_read == "reappearance" else {"date": "2026-11-04"}
        assert api[0].put(endpoint, headers=api[1], json=patch).status_code == 200
        if before_read == "reappearance":
            assert api[0].put(endpoint, headers=api[1], json={"images": [photo["url"]]}).status_code == 200
    baseline = _read(api).json()[0]
    _assert_rejected(api, _conditional(api, "photo", baseline, pristine=True))


@pytest.mark.parametrize("entity_type", ["photo", "pet"])
def test_conditional_updates_reject_edits_after_read_and_keep_exact_receipts_first(api, entity_type):
    initial = _row(api, entity_type)
    first = _conditional(api, entity_type, initial, pristine=entity_type == "photo")
    competing = deepcopy(first)
    competing["device_id"] = "competing-device"
    competing["data"]["name"] = "Concurrent edit"
    results = _push(api, first, competing)
    assert [item["status"] for item in results] == ["accepted", "rejected"]
    assert results[1]["reason"] == "version_conflict"
    _assert_rejected(api, competing)
    endpoint = (f"/api/v1/pets/{api[3]}/photos/{initial['id']}" if entity_type == "photo"
                else f"/api/v1/pets/{api[3]}")
    assert api[0].put(endpoint, headers=api[1], json={"name": "Later user edit"}).status_code == 200
    before = _snapshot()
    assert _push(api, first)[0]["reason"] == "idempotent"
    assert _snapshot() == before
    assert api[0].get(endpoint, headers=api[1]).json()["name"] == "Later user edit"
    assert api[0].delete(f"/api/v1/pets/{api[3]}", headers=api[1]).status_code == 200
    before = _snapshot()
    assert _push(api, first)[0]["reason"] == "idempotent"
    assert _snapshot() == before


@pytest.mark.parametrize("entity_type", ["photo", "pet"])
def test_simultaneous_conditional_updates_serialize_on_sqlite_writer(api, entity_type):
    initial = _row(api, entity_type)
    first = _conditional(api, entity_type, initial, pristine=entity_type == "photo")
    second = deepcopy(first)
    second["device_id"] = "racing-device"
    barrier = Barrier(2)

    def send(change):
        barrier.wait(timeout=10)
        return _push(api, change)[0]

    with ThreadPoolExecutor(max_workers=2) as workers:
        results = list(workers.map(send, (first, second)))
    assert sorted(item["status"] for item in results) == ["accepted", "rejected"]
    assert next(item for item in results if item["status"] == "rejected")["reason"] == "version_conflict"


@pytest.mark.parametrize("entity_type", ["photo", "pet"])
@pytest.mark.parametrize("value", [None, True, 123, {}, "", "2026-11-05", "invalid-date-time-value"])
def test_invalid_expected_versions_reject_without_writes(api, entity_type, value):
    change = _conditional(api, entity_type, _row(api, entity_type))
    change["data"]["expected_updated_at"] = value
    _assert_rejected(api, change, f"invalid_{entity_type}_payload")


@pytest.mark.parametrize("entity_type", ["photo", "pet"])
def test_expected_versions_accept_equivalent_utc_offsets_without_persisting_guards(api, entity_type):
    initial = _row(api, entity_type)
    change = _conditional(api, entity_type, initial, pristine=entity_type == "photo")
    stamp = datetime.fromisoformat(initial["updated_at"]).replace(tzinfo=timezone.utc)
    change["data"]["expected_updated_at"] = stamp.astimezone(timezone(timedelta(hours=8))).isoformat()
    assert _push(api, change)[0]["status"] == "accepted"
    with _database() as db:
        log = db.query(SyncChange).filter_by(entity_type=entity_type, entity_id=initial["id"]).order_by(
            SyncChange.change_id.desc()).first()
        snapshot = json.loads(log.data)
        assert "expected_updated_at" not in snapshot
        assert "require_unmodified_record_attachment" not in snapshot


@pytest.mark.parametrize("invalid", [None, 1, "true", "missing-expected", "manual", "sync-created"])
def test_unmodified_attachment_guard_is_strict_and_requires_original_projection(api, invalid):
    if invalid in {"manual", "sync-created"}:
        if invalid == "manual":
            result = api[0].post(f"/api/v1/pets/{api[3]}/photos", headers=api[1], json=_upload(api))
            assert result.status_code == 200
            photo = result.json()
        else:
            photo, _ = _canonical(api)
            with _database() as db:
                log = db.query(SyncChange).filter_by(entity_type="photo", entity_id=photo["id"]).one()
                log.request_fingerprint = "not-a-projection"
                db.commit()
        _assert_rejected(api, _conditional(api, "photo", photo, pristine=True))
        return
    photo, _ = _canonical(api)
    change = _conditional(api, "photo", photo, pristine=True)
    if invalid == "missing-expected":
        del change["data"]["expected_updated_at"]
    else:
        change["data"]["require_unmodified_record_attachment"] = invalid
    _assert_rejected(api, change, "invalid_photo_payload")


@pytest.mark.parametrize("entity_type", ["photo", "pet"])
def test_condition_does_not_bypass_account_ownership_or_authorize_foreign_receipt(api, entity_type):
    first = _conditional(api, entity_type, _row(api, entity_type), pristine=entity_type == "photo")
    assert _push(api, first)[0]["status"] == "accepted"
    foreign = _account(api[0])
    _assert_rejected(foreign, first, "pet_not_found")
