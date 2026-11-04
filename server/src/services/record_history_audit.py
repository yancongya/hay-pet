"""Bounded, read-only classification of historical record logs in SQLite copies.

Do not import models, database, config or application startup here. Even a full
snapshot cannot prove intent: legacy REST deletes did not always write a log.
"""

from __future__ import annotations

import base64
from collections import Counter
from dataclasses import dataclass
from datetime import datetime, timezone
import hashlib
import json
import math
from pathlib import Path
import re
import sqlite3
import stat
import time

from pydantic import ValidationError

from ..schemas.event import EventSyncPayload
from ..schemas.expense import ExpenseCreate
from ..schemas.weight import WeightCreate


_CONTRACTS = {
    "weight": ("weight_records", WeightCreate),
    "expense": ("expense_records", ExpenseCreate),
    "event": ("event_records", EventSyncPayload),
}
_TIMESTAMP = re.compile(
    r"^\d{4}-\d{2}-\d{2}[T ]\d{2}:\d{2}:\d{2}"
    r"(?:\.\d{1,6})?(?:Z|[+-]\d{2}:\d{2})?$"
)
_SIDECARS = ("-wal", "-shm", "-journal")


class AuditError(Exception):
    """Fixed diagnostic codes only; no database values or credentials."""

    def __init__(self, code: str):
        super().__init__(code)
        self.code = code


@dataclass(frozen=True)
class AuditLimits:
    max_entities: int = 200
    max_history_per_entity: int = 500
    max_payload_bytes: int = 262144
    max_total_history_rows: int = 20000
    max_total_payload_bytes: int = 16777216
    deadline_seconds: float = 15
    max_database_bytes: int = 1073741824

    def __post_init__(self):
        for name, ceiling in {
            "max_entities": 1000, "max_history_per_entity": 10000,
            "max_payload_bytes": 1048576, "max_total_history_rows": 100000,
            "max_total_payload_bytes": 67108864,
            "max_database_bytes": 4294967296,
        }.items():
            value = getattr(self, name)
            if type(value) is not int or not 1 <= value <= ceiling:
                raise AuditError("invalid_limits")
        if (type(self.deadline_seconds) not in (int, float)
                or not math.isfinite(self.deadline_seconds)
                or not 0 < self.deadline_seconds <= 120):
            raise AuditError("invalid_limits")


def _identifier(value):
    return (isinstance(value, str) and 0 < len(value) <= 200
            and value == value.strip() and not any(ord(c) < 32 for c in value))


def _timestamp(value):
    if not isinstance(value, str) or not _TIMESTAMP.fullmatch(value):
        raise ValueError("invalid_timestamp")
    parsed = datetime.fromisoformat(value.replace("Z", "+00:00"))
    return parsed.replace(tzinfo=timezone.utc) if parsed.tzinfo is None else parsed.astimezone(timezone.utc)


def _unique_object(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError("duplicate_json_key")
        result[key] = value
    return result


def _invalid_constant(_):
    raise ValueError("non_finite_json")


def _json(value):
    return json.loads(value, object_pairs_hook=_unique_object,
                      parse_constant=_invalid_constant)


def _finite_json(value):
    pending = [value]
    while pending:
        item = pending.pop()
        if isinstance(item, float) and not math.isfinite(item):
            return False
        if isinstance(item, dict):
            pending.extend(item.values())
        elif isinstance(item, list):
            pending.extend(item)
    return True


def _validate_snapshot(entity_type, payload, key, version):
    if not isinstance(payload, dict) or not _finite_json(payload):
        return "invalid_payload"
    _, schema = _CONTRACTS[entity_type]
    required = {"id", "pet_id", "created_at", "updated_at", *schema.model_fields}
    if not required.issubset(payload):
        return "incomplete_payload"
    if payload.keys() - (required | {"user_id"}):
        return "invalid_payload"
    if (payload["id"] != key[2] or not _identifier(payload["pet_id"])
            or ("user_id" in payload and payload["user_id"] != key[0])):
        return "identity_mismatch"
    try:
        created = _timestamp(payload["created_at"])
        updated = _timestamp(payload["updated_at"])
    except (ValueError, OverflowError):
        return "invalid_timestamp"
    if created > updated or updated != version:
        return "invalid_timestamp"
    try:
        schema.model_validate(payload, strict=True)
    except (ValueError, OverflowError, ValidationError):
        return "invalid_payload"
    return None


def _stat_signature(path):
    info = path.stat()
    if not stat.S_ISREG(info.st_mode):
        raise AuditError("not_regular_file")
    return info.st_dev, info.st_ino, info.st_size, info.st_mtime_ns, info.st_ctime_ns


def _check_sidecars(path):
    if any(Path(str(path) + suffix).exists() for suffix in _SIDECARS):
        raise AuditError("database_copy_has_sidecars")


def _check_header(path):
    with path.open("rb") as source:
        header = source.read(20)
    if not header.startswith(b"SQLite format 3\x00") or len(header) != 20:
        raise AuditError("unsupported_database")
    # Read-only SQLite can create WAL shared-memory sidecars in writable folders.
    # Require a closed rollback-journal backup, not a copied WAL main file.
    if header[18:20] != b"\x01\x01":
        raise AuditError("database_copy_not_standalone")


def _hash_file(path, limit, deadline):
    digest = hashlib.sha256()
    size = 0
    with path.open("rb") as source:
        while chunk := source.read(1048576):
            size += len(chunk)
            if size > limit:
                raise AuditError("database_size_limit")
            if time.monotonic() >= deadline:
                raise AuditError("audit_timeout")
            digest.update(chunk)
    return digest.hexdigest()


def _cursor(key, source_hash, users):
    encoded = json.dumps({"version": 1, "source": source_hash, "users": users,
                          "after": key}, separators=(",", ":")).encode()
    return base64.urlsafe_b64encode(encoded).decode()


def _read_cursor(value, source_hash, users):
    try:
        if not isinstance(value, str) or len(value) > 32768:
            raise ValueError()
        parsed = _json(base64.b64decode(value, altchars=b"-_", validate=True))
        if (not isinstance(parsed, dict) or set(parsed) != {"version", "source", "users", "after"}
                or type(parsed["version"]) is not int or parsed["version"] != 1
                or parsed["source"] != source_hash
                or parsed["users"] != users or not isinstance(parsed["after"], list)
                or len(parsed["after"]) != 3):
            raise ValueError()
        key = parsed["after"]
        if (key[0] not in users or key[1] not in _CONTRACTS
                or not _identifier(key[2])):
            raise ValueError()
        return key
    except (ValueError, TypeError, RecursionError, UnicodeError):
        raise AuditError("invalid_cursor") from None


def _authorize(action, arg1, arg2, database, source):
    if action in (sqlite3.SQLITE_SELECT, sqlite3.SQLITE_READ):
        return sqlite3.SQLITE_OK
    if action == sqlite3.SQLITE_FUNCTION and arg2 in ("length", "typeof"):
        return sqlite3.SQLITE_OK
    if action == sqlite3.SQLITE_TRANSACTION and arg1 in ("BEGIN", "ROLLBACK"):
        return sqlite3.SQLITE_OK
    if action == sqlite3.SQLITE_PRAGMA and arg1 == "table_info":
        return sqlite3.SQLITE_OK
    return sqlite3.SQLITE_DENY


def _schema(db):
    definitions = {
        row["name"]: row["sql"] for row in db.execute(
            "SELECT name, sql FROM sqlite_master WHERE type = 'table'")
    }
    expected = {
        "sync_changes": {"id", "change_id", "user_id", "entity_type", "entity_id", "action", "data", "updated_at"},
        "pets": {"id", "user_id"},
        **{table: {"id", "pet_id"} for table, _ in _CONTRACTS.values()},
    }
    columns = {}
    for table, required in expected.items():
        if table not in definitions or "VIRTUAL TABLE" in (definitions[table] or "").upper():
            raise AuditError("unsupported_schema")
        columns[table] = {row["name"] for row in db.execute(f'PRAGMA table_info("{table}")')}
        if not required.issubset(columns[table]):
            raise AuditError("unsupported_schema")
    if "photos" in definitions:
        if "VIRTUAL TABLE" in (definitions["photos"] or "").upper():
            raise AuditError("unsupported_schema")
        columns["photos"] = {row["name"] for row in db.execute('PRAGMA table_info("photos")')}
    return columns


class _Reader:
    def __init__(self, db, columns, limits):
        self.db, self.columns, self.limits = db, columns, limits
        self.history_rows = 0
        self.payload_bytes = 0
        self.page_complete = True
        self.budget_exhausted = False

    def owner(self, pet_id):
        owners = self.db.execute("SELECT user_id FROM pets WHERE id = ? LIMIT 2", (pet_id,)).fetchall()
        return owners[0]["user_id"] if len(owners) == 1 else None

    def item(self, key):
        user_id, kind, entity_id = key
        result = dict(user_id=user_id, entity_type=kind, entity_id=entity_id,
                      status="quarantined", reasons=[], history_count=0,
                      history_complete=False, selected_change_id=None, selected_log_id=None,
                      selected_updated_at=None, history_sha256=None)

        def finish(status, reason):
            result.update(status=status, reasons=[reason])
            return result

        remaining = self.limits.max_total_history_rows - self.history_rows
        if (self.budget_exhausted or remaining <= 0
                or self.payload_bytes >= self.limits.max_total_payload_bytes):
            self.page_complete = False
            return finish("quarantined", "total_history_limit")
        maximum = min(self.limits.max_history_per_entity, remaining)
        fingerprint = "request_fingerprint IS NOT NULL" if "request_fingerprint" in self.columns["sync_changes"] else "0"
        query = (
            "FROM sync_changes WHERE user_id = ? AND entity_type = ? AND entity_id = ? "
            "ORDER BY change_id, id LIMIT ?"
        )
        # Read sizes first: even an allowed per-row payload can exceed the page
        # budget when multiplied by the history limit. Bound metadata too.
        rows = self.db.execute(
            "SELECT CASE WHEN length(CAST(id AS BLOB)) <= 800 THEN id END AS id, "
            "CASE WHEN typeof(change_id) = 'integer' THEN change_id END AS change_id, "
            "CASE WHEN length(CAST(action AS BLOB)) <= 6 THEN action END AS action, "
            "CASE WHEN length(CAST(updated_at AS BLOB)) <= 40 THEN updated_at END AS updated_at, "
            f"{fingerprint} AS has_fingerprint, length(CAST(data AS BLOB)) AS payload_bytes "
            + query, (*key, maximum + 1),
        ).fetchall()
        result["history_count"] = len(rows)
        self.history_rows += len(rows)
        if len(rows) > maximum:
            self.page_complete = False
            return finish("quarantined", "history_limit" if maximum == self.limits.max_history_per_entity else "total_history_limit")
        if any((row["payload_bytes"] or 0) > self.limits.max_payload_bytes for row in rows):
            self.page_complete = False
            return finish("quarantined", "payload_limit")
        payload_bytes = sum(row["payload_bytes"] or 0 for row in rows)
        if self.payload_bytes + payload_bytes > self.limits.max_total_payload_bytes:
            self.page_complete = False
            self.budget_exhausted = True
            return finish("quarantined", "total_history_limit")
        self.payload_bytes += payload_bytes
        result["history_complete"] = True
        if not rows or not all(_identifier(part) for part in key):
            return finish("quarantined", "invalid_history")
        if (any(not _identifier(row["id"]) or type(row["change_id"]) is not int
                or row["change_id"] < 1 or row["action"] not in ("create", "update", "delete") for row in rows)
                or len({row["change_id"] for row in rows}) != len(rows)
                or len({row["id"] for row in rows}) != len(rows)):
            return finish("quarantined", "invalid_history")
        try:
            versions = [_timestamp(row["updated_at"]) for row in rows]
        except (ValueError, OverflowError):
            return finish("quarantined", "invalid_timestamp")
        rows = [dict(row) for row in rows]
        for row, data in zip(rows, self.db.execute("SELECT data " + query, (*key, maximum))):
            row["data"] = data["data"]
        try:
            digest = hashlib.sha256()
            for row in rows:
                digest.update(json.dumps(row, sort_keys=True, ensure_ascii=True,
                                         separators=(",", ":"), allow_nan=False).encode())
                digest.update(b"\n")
            result["history_sha256"] = digest.hexdigest()
        except (ValueError, TypeError):
            return finish("quarantined", "invalid_payload")
        latest_version = max(versions)
        latest = [row for row, version in zip(rows, versions) if version == latest_version]
        if len(latest) != 1:
            return finish("quarantined", "ambiguous_latest_version")
        selected = latest[0]
        result.update(selected_change_id=selected["change_id"], selected_log_id=selected["id"],
                      selected_updated_at=latest_version.isoformat(timespec="microseconds").replace("+00:00", "Z"))
        if self.db.execute(
            "SELECT 1 FROM sync_changes WHERE entity_type = ? AND entity_id = ? "
            "AND (user_id IS NULL OR user_id != ?) LIMIT 1", (kind, entity_id, user_id)
        ).fetchone():
            return finish("quarantined", "foreign_history")
        table, _ = _CONTRACTS[kind]
        existing = self.db.execute(f"SELECT pet_id FROM {table} WHERE id = ? LIMIT 2", (entity_id,)).fetchall()
        if existing:
            if len(existing) != 1 or self.owner(existing[0]["pet_id"]) != user_id:
                return finish("quarantined", "business_owner_conflict")
            return finish("existing", "business_row_present")
        if selected["action"] == "delete":
            return finish("deleted", "latest_tombstone")
        if any(row["action"] == "delete" for row in rows):
            return finish("quarantined", "delete_then_write")
        if any(row["has_fingerprint"] for row in rows):
            return finish("quarantined", "receipt_without_projection")
        try:
            payloads = []
            for row in rows:
                if not isinstance(row["data"], str):
                    raise ValueError()
                parsed = _json(row["data"])
                if not isinstance(parsed, dict) or not _finite_json(parsed):
                    raise ValueError()
                payloads.append(parsed)
            payload = payloads[rows.index(selected)]
        except (ValueError, TypeError, RecursionError):
            return finish("quarantined", "invalid_payload")
        reason = _validate_snapshot(kind, payload, key, latest_version)
        if reason:
            return finish("quarantined", reason)
        for previous in payloads:
            if (("id" in previous and previous["id"] != entity_id)
                    or ("user_id" in previous and previous["user_id"] != user_id)
                    or ("pet_id" in previous and previous["pet_id"] != payload["pet_id"])):
                return finish("quarantined", "identity_mismatch")
        owner = self.owner(payload["pet_id"])
        if owner is None:
            return finish("quarantined", "pet_not_found")
        if owner != user_id:
            return finish("quarantined", "pet_owner_conflict")
        media_columns = self.columns.get("photos", set())
        if not {"id", "pet_id", "record_id", "record_type"}.issubset(media_columns):
            return finish("quarantined", "media_review_required")
        linked = self.db.execute("SELECT 1 FROM photos WHERE record_id = ? LIMIT 1", (entity_id,)).fetchone()
        if payload["images"] or linked:
            return finish("quarantined", "media_review_required")
        return finish("needs_confirmation", "legacy_delete_intent_unknown")


def audit_database(database_path: Path, *, user_ids: list[str],
                   limits: AuditLimits = AuditLimits(), cursor: str | None = None) -> dict:
    """Audit one bounded page. No result authorizes an automatic restoration."""
    if (not isinstance(user_ids, (list, tuple)) or not 1 <= len(user_ids) <= 100
            or not all(_identifier(value) for value in user_ids)):
        raise AuditError("invalid_scope")
    users = sorted(set(user_ids))
    deadline = time.monotonic() + limits.deadline_seconds
    try:
        path = Path(database_path).resolve(strict=True)
        before = _stat_signature(path)
        if before[2] > limits.max_database_bytes:
            raise AuditError("database_size_limit")
        _check_sidecars(path)
        _check_header(path)
        source_hash = _hash_file(path, limits.max_database_bytes, deadline)
        after_key = _read_cursor(cursor, source_hash, users) if cursor is not None else None
        # An immutable connection never creates journals even if another process
        # violates the copy-only contract; the final fingerprint detects changes.
        db = sqlite3.connect(path.as_uri() + "?mode=ro&immutable=1", uri=True, timeout=1)
        try:
            db.row_factory = sqlite3.Row
            db.execute("PRAGMA query_only = ON")
            db.execute("PRAGMA trusted_schema = OFF")
            db.set_authorizer(_authorize)
            db.set_progress_handler(lambda: int(time.monotonic() >= deadline), 1000)
            db.execute("BEGIN")
            columns = _schema(db)
            scope_sql = "user_id IN (" + ",".join("?" for _ in users) + ")"
            type_sql = "entity_type IN ('weight', 'expense', 'event')"
            if db.execute(f"SELECT 1 FROM sync_changes WHERE {scope_sql} AND {type_sql} "
                          "AND (entity_id IS NULL OR typeof(entity_id) != 'text' OR length(entity_id) > 200) LIMIT 1", users).fetchone():
                raise AuditError("invalid_entity_identity")
            boundary = " AND (user_id, entity_type, entity_id) > (?, ?, ?)" if after_key else ""
            keys = db.execute(
                f"SELECT DISTINCT user_id, entity_type, entity_id FROM sync_changes WHERE {scope_sql} AND {type_sql}"
                f"{boundary} ORDER BY user_id, entity_type, entity_id LIMIT ?",
                [*users, *(after_key or []), limits.max_entities + 1],
            ).fetchall()
            has_more = len(keys) > limits.max_entities
            keys = [tuple(row) for row in keys[:limits.max_entities]]
            reader = _Reader(db, columns, limits)
            items = []
            for key in keys:
                if time.monotonic() >= deadline:
                    raise AuditError("audit_timeout")
                items.append(reader.item(key))
            report = {
                "schema_version": 1, "read_only": True, "automatic_recovery_allowed": False,
                "source_sha256": source_hash, "user_ids": users,
                "coverage": {"from_start": after_key is None, "page_complete": reader.page_complete,
                             "entire_scope": after_key is None and not has_more and reader.page_complete,
                             "has_more": has_more,
                             "next_cursor": _cursor(keys[-1], source_hash, users) if has_more else None},
                "items": items, "counts": dict(sorted(Counter(item["status"] for item in items).items())),
                "not_verified": ["legacy_rest_delete_intent", "media_files", "browser_ui", "flutter", "native_devices"],
            }
        finally:
            try:
                db.set_progress_handler(None, 0)
                if db.in_transaction:
                    db.rollback()
            finally:
                db.close()
        _check_sidecars(path)
        if (_stat_signature(path) != before
                or _hash_file(path, limits.max_database_bytes, deadline) != source_hash):
            raise AuditError("source_changed")
        return report
    except AuditError:
        raise
    except (FileNotFoundError, PermissionError, OSError):
        raise AuditError("database_unavailable") from None
    except sqlite3.Error:
        raise AuditError("audit_timeout" if time.monotonic() >= deadline else "database_read_failed") from None
