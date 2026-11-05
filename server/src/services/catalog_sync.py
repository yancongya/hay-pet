"""Shared transaction and version rules for REST pet/tag catalog writes."""

from datetime import datetime, timedelta

from sqlalchemy import func
from sqlalchemy.orm import Session

from ..models.pet import Pet
from ..models.sync import SyncChange
from ..models.user_tag import UserTag


def begin_catalog_write(db: Session) -> None:
    # Reserve the writer before reading versions or allocating stream IDs,
    # matching sync push's SQLite transaction boundary.
    connection = db.connection()
    if (connection.dialect.name == "sqlite"
            and not connection.connection.driver_connection.in_transaction):
        connection.exec_driver_sql("BEGIN IMMEDIATE")


def next_catalog_timestamp(
    db: Session, row: Pet | UserTag, entity_type: str, *, now: datetime,
) -> datetime:
    with db.no_autoflush:
        previous = db.query(func.max(SyncChange.updated_at)).filter(
            SyncChange.user_id == row.user_id,
            SyncChange.entity_type == entity_type,
            SyncChange.entity_id == row.id,
        ).scalar() if row.id else None
    return max([
        now,
        *(stamp + timedelta(microseconds=1)
          for stamp in (row.updated_at, previous) if stamp is not None),
    ])
