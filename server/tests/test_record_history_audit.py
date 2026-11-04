"""Public audit API contracts against disposable, independently built SQLite copies."""

from collections import Counter
from contextlib import closing, contextmanager
import base64
import hashlib
import json
from pathlib import Path
import re
import sqlite3
from types import SimpleNamespace

import pytest

from src.services import record_history_audit
from src.services.record_history_audit import AuditError, AuditLimits, audit_database


USER = "audit-owner"
OTHER = "foreign-owner"
PET = "audit-pet"
EARLY = "2026-11-05T00:00:00.123455Z"
STAMP = "2026-11-05T00:00:00.123456Z"
LATE = "2026-11-05T00:00:00.123457Z"
PRIVATE = "synthetic-private-payload-never-report"
KINDS = ("weight", "expense", "event")
TABLES = {kind: f"{kind}_records" for kind in KINDS}
_DEFAULT = object()


def _json(value):
    return json.dumps(value, ensure_ascii=False, separators=(",", ":"))


def _payload(kind="weight", entity_id="record", *, pet_id=PET, stamp=STAMP):
    common = {
        "id": entity_id, "pet_id": pet_id, "created_at": EARLY,
        "updated_at": stamp, "date": "2026-11-05T08:00:00.123456+08:00",
        "notes": PRIVATE, "images": None,
    }
    if kind == "weight":
        return {**common, "weight": 42.125, "unit": "g"}
    if kind == "expense":
        return {**common, "amount": 12.5, "category": "food"}
    return {
        **common, "record_type": "normal", "description": PRIVATE,
        "metadata": None, "tag_ids": [], "event_category": "normal",
        "recurrence_type": "none", "recurrence_interval": 1,
        "reminder_time": None, "next_due_date": None, "total_checkins": 0,
        "missed_count": 0, "streak": 0, "last_checkin_date": None,
        "parent_task_id": None, "checkin_date": None,
    }


class _Copy:
    def __init__(self, path, *, fingerprint=True):
        self.path = path
        self.fingerprint = fingerprint
        self.sequence = 0
        schemas = {
            "users": {"id": "TEXT PRIMARY KEY"},
            "pets": {"id": "TEXT PRIMARY KEY", "user_id": "TEXT", "name": "TEXT"},
            "sync_changes": {
                "id": "TEXT PRIMARY KEY", "change_id": "INTEGER UNIQUE",
                "user_id": "TEXT", "entity_type": "TEXT", "entity_id": "TEXT",
                "action": "TEXT", "data": "TEXT", "device_id": "TEXT",
                "created_at": "TEXT", "updated_at": "TEXT",
            },
            "photos": {
                "id": "TEXT PRIMARY KEY", "pet_id": "TEXT", "record_id": "TEXT",
                "record_type": "TEXT", "name": "TEXT", "url": "TEXT",
                "storage_key": "TEXT", "metadata": "TEXT",
            },
        }
        if fingerprint:
            schemas["sync_changes"]["request_fingerprint"] = "TEXT"
        # The schema is independent of ORM metadata and permits corrupt legacy values.
        for kind, table in TABLES.items():
            schemas[table] = {key: "TEXT" for key in _payload(kind)}
            schemas[table]["id"] = "TEXT PRIMARY KEY"
        with closing(sqlite3.connect(path)) as db:
            for table, columns in schemas.items():
                definition = ", ".join(f'"{name}" {sql_type}' for name, sql_type in columns.items())
                db.execute(f'CREATE TABLE "{table}" ({definition})')
            db.execute("PRAGMA user_version = 7")
            db.commit()
        self.insert("users", id=USER)
        self.insert("users", id=OTHER)
        self.insert("pets", id=PET, user_id=USER, name=PRIVATE)

    def execute(self, statement, args=()):
        with closing(sqlite3.connect(self.path)) as db:
            db.execute(statement, args)
            db.commit()

    def insert(self, table, **values):
        names = ", ".join(f'"{name}"' for name in values)
        placeholders = ", ".join("?" for _ in values)
        self.execute(f'INSERT INTO "{table}" ({names}) VALUES ({placeholders})', tuple(values.values()))

    def log(self, kind="weight", entity_id="record", *, user=USER, action="create",
            stamp=STAMP, payload=_DEFAULT, raw=_DEFAULT, fingerprint=None,
            change_id=None, log_id=None):
        self.sequence += 1
        change_id = self.sequence if change_id is None else change_id
        log_id = f"log-{self.sequence:04d}" if log_id is None else log_id
        if payload is _DEFAULT:
            payload = None if action == "delete" else _payload(kind, entity_id, stamp=stamp)
        data = (None if payload is None else _json(payload)) if raw is _DEFAULT else raw
        values = dict(
            id=log_id, change_id=change_id, user_id=user, entity_type=kind,
            entity_id=entity_id, action=action, updated_at=stamp, created_at=STAMP,
            data=data, device_id="synthetic-device",
        )
        if self.fingerprint:
            values["request_fingerprint"] = fingerprint
        self.insert("sync_changes", **values)
        return log_id, change_id

    def projection(self, kind="weight", entity_id="record", *, pet_id=PET):
        values = _payload(kind, entity_id, pet_id=pet_id)
        self.insert(TABLES[kind], **{
            key: _json(value) if isinstance(value, (list, dict)) else value
            for key, value in values.items()
        })


@pytest.fixture
def source(tmp_path):
    return _Copy(tmp_path / "audit-copy.sqlite")


@contextmanager
def _unchanged(path):
    paths = [path, *(Path(str(path) + suffix) for suffix in ("-wal", "-shm", "-journal"))]

    def snapshot():
        return {
            str(item): (item.read_bytes(), item.stat().st_mtime_ns, item.stat().st_size)
            for item in paths if item.is_file()
        }

    before = snapshot()
    try:
        yield
    finally:
        assert snapshot() == before, "The auditor changed the source or a SQLite sidecar"


def _audit(source, *, users=None, **kwargs):
    users = [USER] if users is None else users
    with _unchanged(source.path):
        report = audit_database(source.path, user_ids=users, **kwargs)
    assert report["schema_version"] == 1
    assert report["read_only"] is True
    assert report.get("automatic_recovery_allowed", False) is False
    assert report["source_sha256"] == hashlib.sha256(source.path.read_bytes()).hexdigest()
    assert report["user_ids"] == sorted(set(users))
    assert report["counts"] == dict(Counter(item["status"] for item in report["items"]))
    assert PRIVATE not in _json(report)
    assert str(source.path) not in _json(report)
    for item in report["items"]:
        assert set(item) <= {
            "user_id", "entity_type", "entity_id", "status", "reasons", "history_count",
            "history_complete", "selected_change_id", "selected_log_id",
            "selected_updated_at", "history_sha256",
        }
        assert item["user_id"] in users
        assert item["status"] in {"existing", "deleted", "needs_confirmation", "quarantined"}
        assert item["reasons"] and all(re.fullmatch(r"[a-z][a-z0-9_]*", code) for code in item["reasons"])
        if item["history_sha256"] is not None:
            assert re.fullmatch(r"[0-9a-f]{64}", item["history_sha256"])
    return report


def _item(source, status, reason=None, **kwargs):
    report = _audit(source, **kwargs)
    assert len(report["items"]) == 1
    item = report["items"][0]
    assert item["status"] == status
    if reason is not None:
        assert reason in item["reasons"]
    return item


def _error(path, code, **kwargs):
    with _unchanged(path), pytest.raises(AuditError) as failure:
        audit_database(path, **kwargs)
    assert failure.value.code == code
    assert str(failure.value) == code
    return failure.value


def _observe_connections(monkeypatch):
    connections = []

    class ObservedConnection(sqlite3.Connection):
        def __init__(self, *args, **kwargs):
            super().__init__(*args, **kwargs)
            self.payload_bytes = 0
            self.cleanup = []
            self.closed = False

        def _observed_row(self, cursor, row):
            for column, value in zip(cursor.description, row):
                if column[0] == "data" and isinstance(value, (str, bytes)):
                    self.payload_bytes += len(value.encode("utf-8") if isinstance(value, str) else value)
            return sqlite3.Row(cursor, row)

        def execute(self, *args, **kwargs):
            if self.row_factory is sqlite3.Row:
                self.row_factory = self._observed_row
            return super().execute(*args, **kwargs)

        def set_progress_handler(self, callback, instructions):
            if callback is None:
                self.cleanup.append("clear_progress")
            return super().set_progress_handler(callback, instructions)

        def rollback(self):
            self.cleanup.append("rollback")
            return super().rollback()

        def close(self):
            self.cleanup.append("close")
            super().close()
            self.closed = True

    def connect(*args, **kwargs):
        connection = sqlite3.connect(*args, **kwargs, factory=ObservedConnection)
        connections.append(connection)
        return connection

    # Replace only the audit module's connector, leaving fixture/conftest SQLite untouched.
    observed_sqlite = SimpleNamespace(**vars(sqlite3))
    observed_sqlite.connect = connect
    monkeypatch.setattr(record_history_audit, "sqlite3", observed_sqlite)
    return connections


def _assert_closed(connections):
    assert connections
    for connection in connections:
        assert connection.closed
        assert connection.cleanup == ["clear_progress", "rollback", "close"]
        with pytest.raises(sqlite3.ProgrammingError):
            connection.execute("SELECT 1")


def test_default_limits_are_bounded():
    assert vars(AuditLimits()) == {
        "max_entities": 200, "max_history_per_entity": 500,
        "max_payload_bytes": 262144, "max_total_history_rows": 20000,
        "max_total_payload_bytes": 16777216, "deadline_seconds": 15,
        "max_database_bytes": 1073741824,
    }


@pytest.mark.parametrize("kind", KINDS)
@pytest.mark.parametrize("fingerprint_column", [False, True], ids=["legacy-schema", "receipt-schema"])
def test_full_log_only_snapshot_still_needs_confirmation(tmp_path, kind, fingerprint_column):
    source = _Copy(tmp_path / "old-copy.sqlite", fingerprint=fingerprint_column)
    log_id, change_id = source.log(kind)
    item = _item(source, "needs_confirmation", "legacy_delete_intent_unknown")
    assert item["history_count"] == 1
    assert item["selected_log_id"] == log_id
    assert item["selected_change_id"] == change_id
    assert item["selected_updated_at"] == STAMP
    assert re.fullmatch(r"[0-9a-f]{64}", item["history_sha256"])
    assert _audit(source) == _audit(source)
    with closing(sqlite3.connect(source.path)) as db:
        assert db.execute(f"SELECT COUNT(*) FROM {TABLES[kind]}").fetchone()[0] == 0
        columns = {row[1] for row in db.execute("PRAGMA table_info(sync_changes)")}
        assert ("request_fingerprint" in columns) is fingerprint_column
        assert db.execute("PRAGMA user_version").fetchone()[0] == 7


@pytest.mark.parametrize("kind", KINDS)
def test_existing_owned_row_takes_priority_over_latest_delete(source, kind):
    source.projection(kind)
    source.log(kind, stamp=EARLY)
    source.log(kind, action="delete", stamp=LATE)
    _item(source, "existing")


@pytest.mark.parametrize("kind", KINDS)
@pytest.mark.parametrize("pet_exists", [False, True])
def test_global_business_row_cannot_be_claimed_by_payload_owner(source, kind, pet_exists):
    if pet_exists:
        source.insert("pets", id="other-pet", user_id=OTHER, name=PRIVATE)
    source.projection(kind, pet_id="other-pet")
    source.log(kind)
    _item(source, "quarantined", "business_owner_conflict")


@pytest.mark.parametrize("pet_exists", [False, True])
def test_foreign_history_is_checked_even_without_business_row_or_pet(source, pet_exists):
    if not pet_exists:
        source.execute("DELETE FROM pets")
    source.log()
    source.log(user=OTHER, action="delete", stamp=LATE)
    item = _item(source, "quarantined", "foreign_history")
    assert item["history_count"] == 1
    assert OTHER not in _json(_audit(source))


@pytest.mark.parametrize("kind", KINDS)
@pytest.mark.parametrize("owner", [None, OTHER], ids=["missing-pet", "foreign-pet"])
def test_missing_projection_requires_matching_existing_pet(source, kind, owner):
    source.execute("DELETE FROM pets")
    if owner is not None:
        source.insert("pets", id=PET, user_id=owner, name=PRIVATE)
    source.log(kind)
    _item(source, "quarantined", "pet_not_found" if owner is None else "pet_owner_conflict")


@pytest.mark.parametrize("kind", KINDS)
@pytest.mark.parametrize("receipt_is_latest", [False, True])
def test_any_new_receipt_without_projection_is_quarantined(source, kind, receipt_is_latest):
    receipt = hashlib.sha256(b"synthetic-exact-request").hexdigest()
    source.log(kind, stamp=EARLY, fingerprint=None if receipt_is_latest else receipt)
    source.log(kind, stamp=STAMP, action="update", fingerprint=receipt if receipt_is_latest else None)
    report = _audit(source)
    assert report["items"][0]["status"] == "quarantined"
    assert "receipt_without_projection" in report["items"][0]["reasons"]
    assert receipt not in _json(report)


@pytest.mark.parametrize("kind", KINDS)
def test_nonempty_images_require_manual_media_review(source, kind):
    payload = _payload(kind)
    payload["images"] = ["/private/" + PRIVATE + ".png"]
    source.log(kind, payload=payload)
    _item(source, "quarantined", "media_review_required")


@pytest.mark.parametrize("kind", KINDS)
@pytest.mark.parametrize("photo_pet", [PET, "foreign-pet"])
def test_linked_photo_is_global_media_guard_even_if_images_empty(source, kind, photo_pet):
    payload = _payload(kind)
    payload["images"] = []
    source.log(kind, payload=payload)
    source.insert("photos", id="photo", pet_id=photo_pet, record_id="record", record_type=kind,
                  name=PRIVATE, url="/private/" + PRIVATE)
    _item(source, "quarantined", "media_review_required")


@pytest.mark.parametrize("missing", ["table", "id", "pet_id", "record_id", "record_type"])
def test_unverifiable_photo_schema_is_not_treated_as_no_media(source, missing):
    source.log()
    if missing == "table":
        source.execute("DROP TABLE photos")
    else:
        source.execute(f'ALTER TABLE photos RENAME COLUMN "{missing}" TO unavailable')
    _item(source, "quarantined", "media_review_required")


@pytest.mark.parametrize("kind", KINDS)
def test_lww_uses_utc_microseconds_not_text_or_change_id_order(source, kind):
    selected_id, selected_change = source.log(kind, stamp="2026-11-05T00:00:00.123457Z")
    source.log(kind, stamp="2026-11-05T08:00:00.123456+08:00", action="update")
    source.log(kind, stamp="2026-11-04T19:00:00.123455-05:00", action="update")
    item = _item(source, "needs_confirmation", "legacy_delete_intent_unknown")
    assert item["history_count"] == 3
    assert (item["selected_log_id"], item["selected_change_id"]) == (selected_id, selected_change)
    assert item["selected_updated_at"] == LATE


def test_naive_sqlalchemy_timestamp_is_utc(source):
    source.log(stamp="2026-11-05 00:00:00.123456")
    item = _item(source, "needs_confirmation", "legacy_delete_intent_unknown")
    assert item["selected_updated_at"] == STAMP


@pytest.mark.parametrize("kind", KINDS)
def test_latest_tombstone_is_deleted_even_if_appended_before_older_write(source, kind):
    selected_id, selected_change = source.log(kind, action="delete", stamp=LATE)
    source.log(kind, stamp=STAMP)
    item = _item(source, "deleted")
    assert (item["selected_log_id"], item["selected_change_id"]) == (selected_id, selected_change)


@pytest.mark.parametrize("action", ["create", "update"])
def test_earlier_delete_then_latest_write_is_never_a_recovery_candidate(source, action):
    source.log(action="delete", stamp=EARLY)
    source.log(action=action, stamp=STAMP)
    _item(source, "quarantined", "delete_then_write")


@pytest.mark.parametrize("same_payload", [False, True])
@pytest.mark.parametrize("second_stamp", [STAMP, "2026-11-05T08:00:00.123456+08:00"])
def test_equal_versions_are_ambiguous_even_with_identical_payloads(source, same_payload, second_stamp):
    payload = _payload()
    source.log(payload=payload)
    if not same_payload:
        payload["weight"] = 43.5
    source.log(stamp=second_stamp, payload=payload, action="update")
    _item(source, "quarantined", "ambiguous_latest_version")


@pytest.mark.parametrize("action", [None, "", "UPSERT", "restore", "CREATE"])
def test_bad_action_anywhere_in_history_cannot_be_ignored(source, action):
    source.log(action=action, stamp=EARLY)
    source.log(stamp=STAMP, action="update")
    _item(source, "quarantined", "invalid_history")


@pytest.mark.parametrize("stamp", [None, "", "2026-11-05", "not-time", "2026-02-30T00:00:00Z", 1793836800])
def test_invalid_time_anywhere_in_history_cannot_fall_back_to_valid_row(source, stamp):
    source.log(stamp=stamp)
    source.log(stamp=LATE, action="update")
    _item(source, "quarantined", "invalid_timestamp")


@pytest.mark.parametrize("raw", ["{bad-json", "[]", "null", "42", '{"notes":"' + PRIVATE + '"}'])
def test_invalid_or_partial_latest_payload_never_falls_back(source, raw):
    source.log(stamp=EARLY)
    source.log(stamp=STAMP, raw=raw, action="update")
    item = _item(source, "quarantined")
    assert set(item["reasons"]) & {"invalid_payload", "incomplete_payload"}


@pytest.mark.parametrize("raw", ["{bad-json", '{"weight":NaN}', '{"id":"a","id":"b"}'])
def test_bad_earlier_json_also_quarantines_history(source, raw):
    source.log(stamp=EARLY, raw=raw)
    source.log(stamp=STAMP, action="update")
    _item(source, "quarantined")


@pytest.mark.parametrize("kind,field", [(kind, field) for kind in KINDS for field in _payload(kind)])
def test_every_snapshot_field_must_be_explicit_including_nullable(source, kind, field):
    payload = _payload(kind)
    del payload[field]
    source.log(kind, payload=payload)
    _item(source, "quarantined", "incomplete_payload")


@pytest.mark.parametrize("kind,field,value", [
    ("weight", "weight", "42.5"), ("weight", "weight", True),
    ("weight", "unit", 42), ("expense", "amount", "12.5"),
    ("expense", "amount", True), ("expense", "category", 42),
    ("event", "recurrence_interval", "1"), ("event", "recurrence_interval", True),
    ("event", "recurrence_interval", 0), ("event", "streak", -1),
    ("event", "tag_ids", "tag"), ("event", "description", None),
    ("weight", "notes", 42), ("weight", "images", "[]"),
])
def test_snapshot_validation_is_strict_not_coercing(source, kind, field, value):
    payload = _payload(kind)
    payload[field] = value
    source.log(kind, payload=payload)
    _item(source, "quarantined", "invalid_payload")


@pytest.mark.parametrize("value", [float("nan"), float("inf"), -float("inf")])
@pytest.mark.parametrize("nested", [False, True])
def test_nonfinite_json_is_rejected_at_any_depth(source, value, nested):
    kind = "event" if nested else "weight"
    payload = _payload(kind)
    payload["metadata" if nested else "weight"] = {"nested": [value]} if nested else value
    source.log(kind, payload=payload)
    _item(source, "quarantined", "invalid_payload")


@pytest.mark.parametrize("field,value", [("id", "different-record"), ("user_id", OTHER), ("user_id", None)])
def test_payload_identity_must_match_authenticated_history(source, field, value):
    payload = _payload()
    payload[field] = value
    source.log(payload=payload)
    _item(source, "quarantined", "identity_mismatch")


@pytest.mark.parametrize("images", [None, []])
def test_matching_optional_user_and_empty_images_are_supported(source, images):
    payload = _payload()
    payload.update(user_id=USER, images=images)
    source.log(payload=payload)
    _item(source, "needs_confirmation", "legacy_delete_intent_unknown")


@pytest.mark.parametrize("field,value", [
    ("created_at", LATE), ("updated_at", LATE),
    ("created_at", "not-time"), ("updated_at", 1793836800),
])
def test_payload_times_must_be_valid_consistent_with_selected_version(source, field, value):
    payload = _payload()
    payload[field] = value
    source.log(payload=payload)
    item = _item(source, "quarantined")
    assert set(item["reasons"]) & {"invalid_timestamp", "invalid_payload"}


def test_same_business_content_does_not_deduplicate_distinct_record_ids(source):
    source.log(entity_id="record-a")
    source.log(entity_id="record-b")
    report = _audit(source)
    assert {item["entity_id"] for item in report["items"]} == {"record-a", "record-b"}
    assert report["counts"] == {"needs_confirmation": 2}


def test_unselected_history_changes_its_digest_without_changing_lww(source):
    source.log(stamp=EARLY)
    selected_id, _ = source.log(stamp=STAMP, action="update")
    before = _audit(source)
    source.execute("UPDATE sync_changes SET data = ? WHERE change_id = 1", (_json({**_payload(stamp=EARLY), "weight": 99.0}),))
    after = _audit(source)
    assert before["source_sha256"] != after["source_sha256"]
    assert before["items"][0]["history_sha256"] != after["items"][0]["history_sha256"]
    assert before["items"][0]["selected_log_id"] == after["items"][0]["selected_log_id"] == selected_id


def test_reports_only_explicit_user_scope_and_three_record_types(source):
    source.log()
    source.log(entity_id="foreign-private-id", user=OTHER)
    source.insert("sync_changes", id="ignored-pet", change_id=100, user_id=USER,
                  entity_type="pet", entity_id=PET, action="create", data=PRIVATE, updated_at=STAMP)
    report = _audit(source)
    assert [item["entity_id"] for item in report["items"]] == ["record"]
    assert "foreign-private-id" not in _json(report)


def test_cursor_pages_are_deterministic_disjoint_and_do_not_claim_entire_scope(source):
    for index in range(5):
        source.log(KINDS[index % 3], f"record-{index}")
    full = _audit(source)
    assert full["coverage"] == {
        "from_start": True, "page_complete": True, "entire_scope": True,
        "has_more": False, "next_cursor": None,
    }
    seen = []
    cursor = None
    for page_number in range(4):
        report = _audit(source, limits=AuditLimits(max_entities=2), cursor=cursor)
        assert report == _audit(source, limits=AuditLimits(max_entities=2), cursor=cursor)
        assert 1 <= len(report["items"]) <= 2
        coverage = report["coverage"]
        assert coverage["from_start"] is (page_number == 0)
        assert coverage["page_complete"] is True
        assert coverage["entire_scope"] is False
        seen.extend((item["user_id"], item["entity_type"], item["entity_id"]) for item in report["items"])
        if not coverage["has_more"]:
            assert coverage["next_cursor"] is None
            break
        cursor = coverage["next_cursor"]
        assert isinstance(cursor, str) and cursor
    else:
        pytest.fail("Pagination did not terminate")
    assert len(seen) == len(set(seen)) == 5
    assert set(seen) == {(item["user_id"], item["entity_type"], item["entity_id"]) for item in full["items"]}


def test_cursor_is_bound_to_source_bytes_and_user_scope(source):
    source.log(entity_id="a")
    source.log(entity_id="b")
    cursor = _audit(source, limits=AuditLimits(max_entities=1))["coverage"]["next_cursor"]
    _error(source.path, "invalid_cursor", user_ids=[OTHER], cursor=cursor)
    source.log(entity_id="c")
    _error(source.path, "invalid_cursor", user_ids=[USER], cursor=cursor)


@pytest.mark.parametrize("cursor", ["", "not-base64", "e30=", "null", 42])
def test_malformed_cursor_has_fixed_error_without_payload(source, cursor):
    _error(source.path, "invalid_cursor", user_ids=[USER], cursor=cursor)


@pytest.mark.parametrize("field,value", [
    ("version", True), ("version", 1.0), ("version", "1"),
    ("after", None), ("after", True), ("after", {}), ("after", "record"),
    ("after", []), ("after", [USER, "weight"]),
    ("after", [USER, "weight", "a", "extra"]),
    ("after", [{}, "weight", "a"]), ("after", [USER, [], "a"]),
    ("after", [USER, "weight", {}]), ("after", [USER, "weight", None]),
    ("after", [USER, "weight", True]), ("after", [USER, "weight", 1]),
    ("after", [USER, "weight", ""]), ("after", [USER, "weight", "a\n"]),
    ("after", [OTHER, "weight", "a"]), ("after", [USER, "pet", "a"]),
])
def test_well_encoded_but_malicious_cursor_is_rejected(source, field, value):
    source.log(entity_id="a")
    source.log(entity_id="b")
    valid = _audit(source, limits=AuditLimits(max_entities=1))["coverage"]["next_cursor"]
    body = json.loads(base64.urlsafe_b64decode(valid))
    body[field] = value
    cursor = base64.urlsafe_b64encode(_json(body).encode()).decode()
    _error(source.path, "invalid_cursor", user_ids=[USER], cursor=cursor)


def test_empty_scope_result_is_complete_but_not_a_recovery_authorization(source):
    report = _audit(source)
    assert report["items"] == []
    assert report["counts"] == {}
    assert report["coverage"]["entire_scope"] is True
    assert report["coverage"]["has_more"] is False


def test_per_entity_history_limit_quarantines_instead_of_selecting_prefix(source):
    source.log(stamp=EARLY)
    source.log(stamp=STAMP, action="update")
    report = _audit(source, limits=AuditLimits(max_history_per_entity=1))
    assert report["items"][0]["status"] == "quarantined"
    assert "history_limit" in report["items"][0]["reasons"]
    assert report["items"][0]["selected_log_id"] is None
    assert report["coverage"]["page_complete"] is False
    assert report["coverage"]["entire_scope"] is False


def test_payload_limit_counts_utf8_bytes_and_never_emits_payload(source):
    payload = _payload()
    payload["notes"] = PRIVATE + "\u754c" * 40
    raw = _json(payload)
    source.log(raw=raw)
    size = len(raw.encode("utf-8"))
    _item(source, "needs_confirmation", limits=AuditLimits(max_payload_bytes=size))
    report = _audit(source, limits=AuditLimits(max_payload_bytes=size - 1))
    assert report["items"][0]["status"] == "quarantined"
    assert "payload_limit" in report["items"][0]["reasons"]
    assert report["coverage"]["entire_scope"] is False


@pytest.mark.parametrize("limit", ["max_total_history_rows", "max_total_payload_bytes"])
def test_total_budget_cannot_report_all_entities_as_fully_reviewed(source, limit):
    for index in range(3):
        source.log(entity_id=f"record-{index}")
    budget = 1 if limit == "max_total_history_rows" else len(_json(_payload(entity_id="record-0")).encode())
    report = _audit(source, limits=AuditLimits(**{limit: budget}))
    assert report["coverage"]["entire_scope"] is False
    assert report["coverage"]["page_complete"] is False
    items = {item["entity_id"]: item for item in report["items"]}
    assert set(items) == {"record-0", "record-1", "record-2"}
    assert items["record-0"]["status"] == "needs_confirmation"
    for entity_id in ("record-1", "record-2"):
        assert items[entity_id]["status"] == "quarantined"
        assert "total_history_limit" in items[entity_id]["reasons"]
        assert items[entity_id]["selected_log_id"] is None


@pytest.mark.parametrize("first_history_is_latest", [False, True])
def test_aggregate_payload_exhaustion_never_selects_partial_entity_history(source, first_history_is_latest):
    source.log(entity_id="a-reviewed")
    first_stamp, second_stamp = (LATE, STAMP) if first_history_is_latest else (STAMP, LATE)
    first = _payload(entity_id="b-truncated", stamp=first_stamp)
    second = _payload(entity_id="b-truncated", stamp=second_stamp)
    source.log(entity_id="b-truncated", payload=first, stamp=first_stamp)
    source.log(entity_id="b-truncated", payload=second, stamp=second_stamp, action="update")
    source.log(entity_id="c-not-reviewed")
    budget = len(_json(_payload(entity_id="a-reviewed")).encode()) + len(_json(first).encode())
    report = _audit(source, limits=AuditLimits(max_total_payload_bytes=budget))
    items = {item["entity_id"]: item for item in report["items"]}
    assert set(items) == {"a-reviewed", "b-truncated", "c-not-reviewed"}
    assert items["a-reviewed"]["status"] == "needs_confirmation"
    for entity_id in ("b-truncated", "c-not-reviewed"):
        item = items[entity_id]
        assert item["status"] == "quarantined"
        assert "total_history_limit" in item["reasons"]
        assert item["selected_change_id"] is None
        assert item["selected_log_id"] is None
        assert item["selected_updated_at"] is None
        assert item["history_sha256"] is None
    assert report["counts"] == {"needs_confirmation": 1, "quarantined": 2}
    assert report["coverage"]["page_complete"] is False
    assert report["coverage"]["entire_scope"] is False


def test_first_payload_over_total_budget_does_not_drop_entities_or_report_candidates(source):
    for entity_id in ("a", "b", "c"):
        source.log(entity_id=entity_id)
    budget = len(_json(_payload(entity_id="a")).encode()) - 1
    report = _audit(source, limits=AuditLimits(max_total_payload_bytes=budget))
    assert {item["entity_id"] for item in report["items"]} == {"a", "b", "c"}
    assert report["counts"] == {"quarantined": 3}
    for item in report["items"]:
        assert "total_history_limit" in item["reasons"]
        assert item["selected_log_id"] is None
        assert item["history_sha256"] is None
    assert report["coverage"]["page_complete"] is False
    assert report["coverage"]["entire_scope"] is False


def test_total_payload_budget_accepts_exact_boundary_without_partial_coverage(source):
    source.log(stamp=EARLY)
    source.log(stamp=STAMP, action="update")
    budget = sum(len(_json(_payload(stamp=stamp)).encode()) for stamp in (EARLY, STAMP))
    report = _audit(source, limits=AuditLimits(max_total_payload_bytes=budget))
    assert report["counts"] == {"needs_confirmation": 1}
    assert report["items"][0]["history_count"] == 2
    assert report["items"][0]["selected_updated_at"] == STAMP
    assert report["coverage"]["page_complete"] is True
    assert report["coverage"]["entire_scope"] is True


def test_aggregate_payload_budget_is_enforced_before_materializing_payloads(source, monkeypatch):
    source.log(entity_id="a")
    large = _payload(entity_id="b")
    large["notes"] = PRIVATE * 1000
    source.log(entity_id="b", payload=large)
    source.log(entity_id="c")
    budget = 1024
    connections = _observe_connections(monkeypatch)
    report = _audit(source, limits=AuditLimits(max_total_payload_bytes=budget))
    items = {item["entity_id"]: item for item in report["items"]}
    assert set(items) == {"a", "b", "c"}
    assert items["b"]["status"] == "quarantined"
    assert "total_history_limit" in items["b"]["reasons"]
    assert items["b"]["selected_log_id"] is None
    assert report["coverage"]["entire_scope"] is False
    assert sum(connection.payload_bytes for connection in connections) <= budget
    _assert_closed(connections)


def test_deadline_exhaustion_has_fixed_code_and_does_not_modify_copy(source, monkeypatch):
    ticks = iter((0.0, 100.0))
    monkeypatch.setattr(record_history_audit, "time", SimpleNamespace(monotonic=lambda: next(ticks, 100.0)))
    _error(source.path, "audit_timeout", user_ids=[USER])


@pytest.mark.parametrize("outcome", ["success", "schema-error", "timeout-open", "timeout-after-close"])
def test_success_and_error_paths_release_transaction_and_connection(source, monkeypatch, outcome):
    source.log()
    if outcome == "schema-error":
        source.execute("DROP TABLE pets")
    connections = _observe_connections(monkeypatch)
    if outcome.startswith("timeout"):
        def monotonic():
            expired = bool(connections) if outcome == "timeout-open" else any(c.closed for c in connections)
            return 100.0 if expired else 0.0

        monkeypatch.setattr(record_history_audit, "time", SimpleNamespace(monotonic=monotonic))
    if outcome == "success":
        _item(source, "needs_confirmation", "legacy_delete_intent_unknown")
    else:
        _error(source.path, "unsupported_schema" if outcome == "schema-error" else "audit_timeout", user_ids=[USER])
    _assert_closed(connections)


@pytest.mark.parametrize("detector", ["hash", "stat"])
def test_changed_source_detection_rejects_report_and_closes_connection(source, monkeypatch, detector):
    source.log()
    connections = _observe_connections(monkeypatch)
    helper = "_hash_file" if detector == "hash" else "_stat_signature"
    original = getattr(record_history_audit, helper)
    calls = 0

    def changed_after_read(*args, **kwargs):
        nonlocal calls
        calls += 1
        result = original(*args, **kwargs)
        if calls == 1:
            return result
        if detector == "hash":
            return "0" * 64 if result != "0" * 64 else "1" * 64
        return (*result[:-1], result[-1] + 1)

    monkeypatch.setattr(record_history_audit, helper, changed_after_read)
    _error(source.path, "source_changed", user_ids=[USER])
    assert calls == 2
    _assert_closed(connections)


def test_report_and_diagnostics_do_not_emit_payload(source, capsys, caplog):
    source.log(raw='{"notes":"' + PRIVATE + '"}')
    _item(source, "quarantined", "incomplete_payload")
    captured = capsys.readouterr()
    assert PRIVATE not in captured.out + captured.err + caplog.text


@pytest.mark.parametrize("users", [None, [], "audit-owner", [""], [" "], [None], [1], [USER, ""], ["u"] * 101])
def test_scope_must_be_explicit_bounded_and_nonempty(source, users):
    _error(source.path, "invalid_scope", user_ids=users)


def test_one_hundred_explicit_users_are_accepted_and_sorted(source):
    users = [f"scope-{index:03d}" for index in reversed(range(100))]
    report = _audit(source, users=users)
    assert len(report["user_ids"]) == 100
    assert report["items"] == []


@pytest.mark.parametrize("field,value", [
    ("max_entities", 0), ("max_entities", True), ("max_history_per_entity", 0),
    ("max_payload_bytes", 0), ("max_total_history_rows", 0),
    ("max_total_payload_bytes", 0), ("max_database_bytes", 0),
    ("deadline_seconds", 0), ("deadline_seconds", float("nan")),
    ("deadline_seconds", float("inf")),
])
def test_invalid_limits_fail_with_fixed_code(field, value):
    with pytest.raises(AuditError) as failure:
        AuditLimits(**{field: value})
    assert failure.value.code == "invalid_limits"


def test_database_byte_limit_fails_before_classification(source):
    source.log()
    _error(source.path, "database_size_limit", user_ids=[USER],
           limits=AuditLimits(max_database_bytes=source.path.stat().st_size - 1))


@pytest.mark.parametrize("suffix", ["-wal", "-shm", "-journal"])
def test_any_sqlite_sidecar_disqualifies_the_copy_without_touching_it(source, suffix):
    Path(str(source.path) + suffix).write_bytes(PRIVATE.encode())
    _error(source.path, "database_copy_has_sidecars", user_ids=[USER])


@pytest.mark.parametrize("table", ["sync_changes", "pets", *TABLES.values()])
def test_missing_required_table_is_an_audit_error(source, table):
    source.execute(f'DROP TABLE "{table}"')
    _error(source.path, "unsupported_schema", user_ids=[USER])


@pytest.mark.parametrize("table,column", [
    ("sync_changes", "action"), ("sync_changes", "updated_at"),
    ("sync_changes", "data"), ("sync_changes", "change_id"),
    ("sync_changes", "user_id"), ("pets", "user_id"),
    *[(table, "pet_id") for table in TABLES.values()],
])
def test_missing_necessary_column_is_not_silently_migrated(source, table, column):
    source.execute(f'ALTER TABLE "{table}" RENAME COLUMN "{column}" TO unavailable')
    _error(source.path, "unsupported_schema", user_ids=[USER])


def test_non_sqlite_copy_returns_fixed_diagnostic_without_file_contents(tmp_path):
    path = tmp_path / "not-a-database.sqlite"
    path.write_bytes((PRIVATE * 20).encode())
    _error(path, "unsupported_database", user_ids=[USER])


def test_directory_and_missing_path_are_not_opened_as_database(tmp_path):
    _error(tmp_path, "not_regular_file", user_ids=[USER])
    missing = tmp_path / "missing.sqlite"
    _error(missing, "database_unavailable", user_ids=[USER])
    assert not missing.exists()
