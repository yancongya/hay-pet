"""Shared transaction and version rules for REST pet/tag catalog writes."""

from datetime import datetime, timedelta, timezone

from sqlalchemy import func
from sqlalchemy.orm import Session

from ..models.pet import Pet
from ..models.photo import Photo
from ..models.sync import SyncChange
from ..models.user_tag import UserTag
from ..models.weight import WeightRecord
from ..models.expense import ExpenseRecord
from ..models.event import EventRecord


def begin_catalog_write(db: Session) -> None:
    # Reserve the writer before reading versions or allocating stream IDs,
    # matching sync push's SQLite transaction boundary.
    connection = db.connection()
    if (connection.dialect.name == "sqlite"
            and not connection.connection.driver_connection.in_transaction):
        connection.exec_driver_sql("BEGIN IMMEDIATE")


def next_catalog_timestamp(
    db: Session, row: Pet | UserTag | Photo | WeightRecord | ExpenseRecord | EventRecord,
    entity_type: str, *, now: datetime, user_id: str | None = None,
) -> datetime:
    previous = effective_catalog_timestamp(
        db, row, entity_type, user_id=user_id if user_id is not None else row.user_id,
    )
    return max(now, previous + timedelta(microseconds=1)) if previous is not None else now


def effective_catalog_timestamp(
    db: Session, row, entity_type: str, *, user_id: str,
) -> datetime | None:
    """The row and all accepted history, including this transaction's queued logs."""
    with db.no_autoflush:
        previous = db.query(func.max(SyncChange.updated_at)).filter(
            SyncChange.user_id == user_id,
            SyncChange.entity_type == entity_type,
            SyncChange.entity_id == row.id,
        ).scalar() if row.id else None
    pending = [log.updated_at for log in db.new if isinstance(log, SyncChange)
               and log.user_id == user_id and log.entity_type == entity_type
               and log.entity_id == row.id]
    stamps = [stamp for stamp in (row.updated_at or row.created_at, previous, *pending)
              if stamp is not None]
    return max(stamps) if stamps else None


def version_precondition_reason(
    payload: dict, *, action: str, current: datetime | None, entity_type: str,
) -> str | None:
    if "expected_updated_at" not in payload:
        return None
    value = payload["expected_updated_at"]
    if action != "update" or not isinstance(value, str) or not 19 <= len(value) <= 64:
        return f"invalid_{entity_type}_payload"
    try:
        expected = datetime.fromisoformat(value.replace("Z", "+00:00"))
        if expected.tzinfo is not None:
            expected = expected.astimezone(timezone.utc).replace(tzinfo=None)
    except (ValueError, OverflowError):
        return f"invalid_{entity_type}_payload"
    return None if current is not None and expected == current else "version_conflict"
