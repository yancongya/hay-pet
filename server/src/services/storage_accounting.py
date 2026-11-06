"""Bounded logical accounting, not SQLite allocation or filesystem disk usage.

Each current-model row is serialized once as UTF-8 JSON (default separators,
ensure_ascii=False, default=str). Credential-bearing columns are excluded.
Files are charged once per account: pet namespaces to their current pet,
account assets to the first referencing pet by ID, otherwise to unassigned.
Retained deleted-pet files remain unassigned even if referenced by another pet.
Upload-session payloads are separate; lock databases and receipts are overhead,
not uploaded content. No response contains row payloads or filesystem paths.
"""

from contextlib import contextmanager
import json
import os
from pathlib import Path
import stat

from fastapi import HTTPException
from sqlalchemy import JSON, String, cast, select
from sqlalchemy.exc import SQLAlchemyError
from sqlalchemy.orm import Session

from ..config import settings
from ..models.device import Device
from ..models.event import EventRecord
from ..models.expense import ExpenseRecord
from ..models.mcp_log import MCPCallLog
from ..models.pat import PersonalAccessToken
from ..models.pet import Pet
from ..models.pet_config import UserPetConfigOverride
from ..models.photo import Photo
from ..models.sync import BackupRemote, BackupRun, BackupSchedule, SyncChange, SyncCursor
from ..models.user import User
from ..models.user_tag import UserTag
from ..models.weight import WeightRecord
from .media_access import canonical_media_key, require_media_owner


MAX_ROWS_PER_TABLE = 100_000
MAX_SCAN_ENTRIES = 100_000
MAX_REFERENCE_NODES = 100_000
RECORD_MODELS = (("weights", WeightRecord), ("expenses", ExpenseRecord), ("events", EventRecord))
ACCOUNT_MODELS = (
    ("account", User), ("devices", Device), ("tags", UserTag),
    ("config", UserPetConfigOverride), ("sync_changes", SyncChange),
    ("sync_cursors", SyncCursor), ("access_tokens", PersonalAccessToken),
    ("mcp_logs", MCPCallLog), ("backup_remotes", BackupRemote),
    ("backup_schedules", BackupSchedule), ("backup_runs", BackupRun),
)
EXCLUDED_COLUMNS = {
    User: {"hashed_password"}, PersonalAccessToken: {"token_hash"},
    # Unstructured remote credentials/diagnostics cannot be safely redacted by key.
    BackupRemote: {"config"}, BackupRun: {"error_message"},
    MCPCallLog: {"args_summary", "error_message"},
}
ACCOUNTING_BASIS = "logical_utf8_json_rows_and_actual_file_lengths"
PET_TABLES = [Pet.__tablename__, *(model.__tablename__ for _, model in RECORD_MODELS), Photo.__tablename__]


def coverage(*, account: bool) -> dict:
    return {
        "measurement_complete_scope": "declared_coverage_only",
        "snapshot": "best_effort_non_atomic",
        "structured_serialization": "sum_of_json_rows_utf8_ensure_ascii_false_default_separators_default_str",
        "structured_tables": PET_TABLES + ([model.__tablename__ for _, model in ACCOUNT_MODELS] if account else []),
        "excluded_columns": ({model.__tablename__: sorted(names) for model, names in EXCLUDED_COLUMNS.items()}
                             if account else {}),
        "files": "owned_regular_single_link_files_logical_length_deduplicated_per_account",
        "shared_account_asset_assignment": "first_referencing_pet_id_otherwise_unassigned",
        "pending_upload_content": ["session_chunks", "processing_files"] if account else [],
        "excluded_storage": ["sqlite_pages_indexes_wal", "filesystem_blocks", "shared_global_assets_and_config",
                             "backup_archives", "upload_session_receipts_and_locks", "client_local_storage"],
        "limits": {"rows_per_table": MAX_ROWS_PER_TABLE, "filesystem_entries_per_account": MAX_SCAN_ENTRIES,
                   "reference_nodes_per_account": MAX_REFERENCE_NODES},
    }


def row_bytes(payload: dict) -> int:
    return len(json.dumps(payload, default=str, ensure_ascii=False).encode("utf-8"))


class StorageAccounting:
    def __init__(self, db: Session, user: User):
        self.db, self.user = db, user
        self.warnings: set[str] = set()
        self.pets: dict[str, dict] = {}
        self.references: dict[str, set[str]] = {}
        self.namespaces: dict[str, bool] = {}
        self.files: dict[str, int] = {}
        self.seen_inodes: set[tuple[int, int]] = set()
        self.scan_entries = 0
        self.reference_nodes = 0
        self.pending_bytes = 0
        self.pending_count = 0

    def _rows(self, model, condition):
        table = model.__table__
        columns = [column for column in table.columns
                   if column.name not in EXCLUDED_COLUMNS.get(model, ())]
        # Bypass ORM JSON decoding so a corrupt config does not turn stats into a 500.
        ordering = [table.c.created_at, table.c.id] if model is Pet else list(table.primary_key.columns)
        statement = select(*[
            cast(column, String).label(column.name) if isinstance(column.type, JSON) else column
            for column in columns
        ]).where(condition).order_by(*ordering).limit(MAX_ROWS_PER_TABLE + 1)
        try:
            with self.db.execute(statement.execution_options(yield_per=256)) as result:
                for index, row in enumerate(result.mappings()):
                    if index == MAX_ROWS_PER_TABLE:
                        self.warnings.add("structured_row_limit")
                        break
                    payload = dict(row)
                    for column in columns:
                        if isinstance(column.type, JSON) and payload[column.name] is not None:
                            parsed = self._json(payload[column.name])
                            if parsed is not None or payload[column.name] == "null":
                                payload[column.name] = parsed
                    yield payload
        except (SQLAlchemyError, ValueError, TypeError):
            self.warnings.add("structured_read_failed")

    def _json(self, value):
        if value is None or isinstance(value, (dict, list)):
            return value
        try:
            return json.loads(value)
        except (ValueError, TypeError, RecursionError):
            self.warnings.add("invalid_structured_json")
            return None

    def _namespace_owned(self, pet_id: str) -> bool:
        if pet_id not in self.namespaces:
            key = f"{self.user.id}/{pet_id}/inventory"
            try:
                canonical_media_key(f"/uploads/{key}")
                require_media_owner(self.db, self.user, key)
                self.namespaces[pet_id] = True
            except (ValueError, HTTPException):
                self.namespaces[pet_id] = False
                self.warnings.add("unverified_media_ownership")
        return self.namespaces[pet_id]

    def _owned_key(self, value: str) -> str | None:
        try:
            key = canonical_media_key(value)
        except ValueError:
            self.warnings.add("invalid_media_reference")
            return None
        parts = key.split("/")
        if parts[:2] == ["defaults", "global"]:
            return None  # Shared system assets are not charged to any account.
        if len(parts) == 3 and parts[0] == self.user.id:
            return key if self._namespace_owned(parts[1]) else None
        try:
            require_media_owner(self.db, self.user, key)
        except HTTPException:
            self.warnings.add("unverified_media_ownership")
            return None
        return key

    def _references(self, value, pet_id: str | None, field: str = ""):
        pending = [(field, value)]
        while pending:
            self.reference_nodes += 1
            if self.reference_nodes > MAX_REFERENCE_NODES:
                self.warnings.add("reference_scan_limit")
                return
            name, item = pending.pop()
            if isinstance(item, dict):
                pending.extend(item.items())
            elif isinstance(item, list):
                pending.extend((name, child) for child in item)
            elif isinstance(item, str):
                if name in {"storage_key", "thumbnail_storage_key"}:
                    path = f"/uploads/{item}" if item else ""
                else:
                    path = item if item.startswith("/uploads/") else ""
                if path:
                    key = self._owned_key(path)
                    if key is not None:
                        owners = self.references.setdefault(key, set())
                        if pet_id is not None:
                            owners.add(pet_id)

    def _structured(self) -> tuple[dict, object]:
        owner = Pet.__table__.c.user_id == self.user.id
        for row in self._rows(Pet, owner):
            size = row_bytes(row)
            self.pets[row["id"]] = {
                "pet_id": row["id"], "pet_name": row["name"],
                "record_count": 0, "record_bytes": 0, "media_count": 0,
                "media_bytes": 0, "media_file_count": 0,
                "metadata_bytes": size, "structured_bytes": size,
                "categories": {"profile": {"count": 1, "bytes": size},
                               "media": {"count": 0, "bytes": 0, "file_bytes": 0,
                                         "metadata_bytes": 0}},
            }
            self._references(row.get("avatar_url"), row["id"])
            self._references(row.get("cover_url"), row["id"])

        owned_pet_ids = select(Pet.id).where(owner)
        for name, model in (*RECORD_MODELS, ("media", Photo)):
            for pet in self.pets.values():
                pet["categories"].setdefault(name, {"count": 0, "bytes": 0})
            for row in self._rows(model, model.__table__.c.pet_id.in_(owned_pet_ids)):
                pet = self.pets.get(row["pet_id"])
                if pet is None:
                    continue  # The pet limit already marks the measurement incomplete.
                size = row_bytes(row)
                category = pet["categories"][name]
                category["count"] += 1
                category["bytes"] += size
                pet["structured_bytes"] += size
                if model is Photo:
                    category["metadata_bytes"] += size
                    pet["media_count"] += 1
                    pet["metadata_bytes"] += size
                    self._references(row.get("storage_key"), row["pet_id"], "storage_key")
                    self._references(row.get("url"), row["pet_id"])
                else:
                    pet["record_count"] += 1
                    pet["record_bytes"] += size
                    self._references(self._json(row.get("images")), row["pet_id"])
                self._references(self._json(row.get("metadata")), row["pet_id"])

        categories = {}
        latest_sync = None
        for name, model in ACCOUNT_MODELS:
            table = model.__table__
            condition = (table.c.id if model is User else table.c.user_id) == self.user.id
            category = categories[name] = {"count": 0, "bytes": 0}
            for row in self._rows(model, condition):
                category["count"] += 1
                category["bytes"] += row_bytes(row)
                if model is UserPetConfigOverride:
                    self._references(row.get("config_json"), None)
                if model in (SyncChange, Device):
                    stamp = row.get("updated_at" if model is SyncChange else "last_seen_at")
                    if stamp is not None and (latest_sync is None or stamp > latest_sync):
                        latest_sync = stamp
        return categories, latest_sync

    @contextmanager
    def _directory(self, parent, name, *, optional=False):
        descriptor = None
        try:
            descriptor = os.open(name, os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW | os.O_CLOEXEC,
                                 dir_fd=parent)
        except FileNotFoundError:
            if not optional:
                self.warnings.add("inventory_changed")
        except OSError:
            self.warnings.add("unsafe_or_unreadable_directory")
        try:
            yield descriptor
        finally:
            if descriptor is not None:
                os.close(descriptor)

    def _entries(self, directory):
        if directory is None:
            return
        try:
            with os.scandir(directory) as entries:
                for entry in entries:
                    self.scan_entries += 1
                    if self.scan_entries > MAX_SCAN_ENTRIES:
                        self.warnings.add("file_scan_limit")
                        return
                    yield entry.name
        except OSError:
            self.warnings.add("directory_scan_failed")

    def _file_size(self, directory, name) -> int | None:
        descriptor = None
        try:
            descriptor = os.open(name, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK | os.O_CLOEXEC,
                                 dir_fd=directory)
            info = os.fstat(descriptor)
            if not stat.S_ISREG(info.st_mode) or info.st_nlink != 1:
                self.warnings.add("unsafe_or_unreadable_file")
                return None
            identity = (info.st_dev, info.st_ino)
            if identity in self.seen_inodes:
                return None
            self.seen_inodes.add(identity)
            return info.st_size
        except FileNotFoundError:
            self.warnings.add("inventory_changed")
        except OSError:
            self.warnings.add("unsafe_or_unreadable_file")
        finally:
            if descriptor is not None:
                os.close(descriptor)
        return None

    def _media_directory(self, directory, prefix):
        for name in self._entries(directory):
            key = self._owned_key(f"/uploads/{prefix}/{name}")
            if key is not None:
                size = self._file_size(directory, name)
                if size is not None:
                    self.files[key] = size

    def _pet_directories(self, directory, *, pending=False):
        for pet_id in self._entries(directory):
            if not self._namespace_owned(pet_id):
                continue  # Authorize before opening, listing or stat-ing a namespace.
            with self._directory(directory, pet_id) as pet_directory:
                if pending:
                    self._sessions(pet_directory)
                else:
                    self._media_directory(pet_directory, f"{self.user.id}/{pet_id}")

    def _pending_file(self, directory, name):
        size = self._file_size(directory, name)
        if size is not None:
            self.pending_bytes += size
            self.pending_count += 1

    def _sessions(self, directory):
        for session_id in self._entries(directory):
            if not (session_id.isascii() and session_id.isalnum() and len(session_id) <= 64):
                self.warnings.add("invalid_upload_session")
                continue
            with self._directory(directory, session_id) as session:
                for name in self._entries(session):
                    if name in {"session.json", ".lock.sqlite3", ".lock.sqlite3-journal",
                                ".lock.sqlite3-wal", ".lock.sqlite3-shm"}:
                        continue
                    if name == "processing":
                        with self._directory(session, name) as staging:
                            for artifact in self._entries(staging):
                                self._pending_file(staging, artifact)
                    elif name.endswith(".part"):
                        self._pending_file(session, name)
                    else:
                        self.warnings.add("unknown_upload_session_entry")

    def _inventory(self):
        # Never fall back to a path-based walk on platforms without pinned FDs.
        if (os.open not in os.supports_dir_fd or os.scandir not in os.supports_fd
                or not hasattr(os, "O_NOFOLLOW")):
            self.warnings.add("secure_inventory_unsupported")
            return
        try:
            canonical_media_key(f"/uploads/{self.user.id}/inventory")
        except ValueError:
            self.warnings.add("unverified_media_ownership")
            return
        with self._directory(None, Path(settings.DATA_DIR)) as data:
            if data is None:
                return
            with self._directory(data, "uploads", optional=True) as uploads:
                if uploads is not None:
                    with self._directory(uploads, self.user.id, optional=True) as owned:
                        self._pet_directories(owned)
                    with self._directory(uploads, "accounts", optional=True) as accounts:
                        if accounts is not None:
                            with self._directory(accounts, self.user.id, optional=True) as owned:
                                self._media_directory(owned, f"accounts/{self.user.id}")
                    with self._directory(uploads, "defaults", optional=True) as defaults:
                        if defaults is not None:
                            with self._directory(defaults, "accounts", optional=True) as accounts:
                                if accounts is not None:
                                    with self._directory(accounts, self.user.id, optional=True) as owned:
                                        self._media_directory(owned, f"defaults/accounts/{self.user.id}")
            with self._directory(data, "upload-sessions", optional=True) as sessions:
                if sessions is not None:
                    with self._directory(sessions, self.user.id, optional=True) as owned:
                        self._pet_directories(owned, pending=True)

    def measure(self) -> dict:
        with self.db.no_autoflush:
            categories, latest_sync = self._structured()
            self._inventory()
        if self.references.keys() - self.files.keys():
            scan_errors = {"secure_inventory_unsupported", "unsafe_or_unreadable_directory",
                           "directory_scan_failed", "file_scan_limit", "inventory_changed",
                           "unsafe_or_unreadable_file"}
            self.warnings.add("unmeasured_media_reference" if self.warnings & scan_errors
                              else "missing_media_reference")
        unassigned_bytes = unassigned_count = 0
        for key, size in self.files.items():
            parts = key.split("/")
            if parts[0] == self.user.id:
                pet_id = parts[1] if parts[1] in self.pets else None
            else:
                candidates = self.references.get(key, set()) & self.pets.keys()
                pet_id = min(candidates) if candidates else None
            if pet_id is None:
                unassigned_bytes += size
                unassigned_count += 1
                continue
            pet = self.pets[pet_id]
            pet["media_bytes"] += size
            pet["media_file_count"] += 1
            pet["categories"]["media"]["file_bytes"] += size
            pet["categories"]["media"]["bytes"] += size
        quality = {"schema_version": 2, "accounting_basis": ACCOUNTING_BASIS,
                   "measurement_complete": not self.warnings,
                   "warnings": sorted(self.warnings)}
        pets = list(self.pets.values())
        for pet in pets:
            pet.update(quality, total_bytes=pet["structured_bytes"] + pet["media_bytes"])
            pet["coverage"] = coverage(account=False)
        account_bytes = sum(category["bytes"] for category in categories.values())
        structured = account_bytes + sum(pet["structured_bytes"] for pet in pets)
        media_bytes = sum(self.files.values())
        return {
            **quality, "coverage": coverage(account=True),
            "user_id": self.user.id, "username": self.user.username, "email": self.user.email,
            "pet_count": len(pets), "record_count": sum(pet["record_count"] for pet in pets),
            "media_count": sum(pet["media_count"] for pet in pets),
            "media_file_count": len(self.files), "media_bytes": media_bytes,
            "structured_bytes": structured, "account_structured_bytes": account_bytes,
            "unassigned_media_bytes": unassigned_bytes, "unassigned_media_file_count": unassigned_count,
            "pending_upload_bytes": self.pending_bytes, "pending_upload_file_count": self.pending_count,
            "total_bytes": structured + media_bytes + self.pending_bytes,
            "categories": categories, "latest_sync_at": latest_sync, "pets": pets,
        }


def account_storage_stats(db: Session, user: User) -> dict:
    return StorageAccounting(db, user).measure()
