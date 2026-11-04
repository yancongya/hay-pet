"""Append to the existing incremental stream without committing the transaction."""

import json
from datetime import datetime

from sqlalchemy import func
from sqlalchemy.orm import Session

from ..models.sync import SyncChange


def append_sync_change(
    db: Session,
    *,
    user_id: str,
    entity_type: str,
    entity_id: str,
    action: str,
    data: dict | None,
    updated_at: datetime,
    device_id: str | None = None,
    request_fingerprint: str | None = None,
) -> SyncChange:
    # Attachment reconciliation can queue several events inside a flush hook.
    with db.no_autoflush:
        last_id = db.query(func.max(SyncChange.change_id)).scalar() or 0
    pending_ids = [
        row.change_id for row in db.new
        if isinstance(row, SyncChange) and row.change_id is not None
    ]
    change = SyncChange(
        change_id=max([last_id, *pending_ids]) + 1,
        user_id=user_id,
        entity_type=entity_type,
        entity_id=entity_id,
        action=action,
        data=json.dumps(data) if data is not None else None,
        updated_at=updated_at,
        device_id=device_id,
        request_fingerprint=request_fingerprint,
    )
    db.add(change)
    return change
