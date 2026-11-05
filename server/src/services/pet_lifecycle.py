"""Transactional parent deletion and proof for already-accepted child receipts."""

from datetime import datetime

from sqlalchemy.orm import Session

from ..models.event import EventRecord
from ..models.expense import ExpenseRecord
from ..models.pet import Pet
from ..models.photo import Photo
from ..models.sync import SyncChange
from ..models.weight import WeightRecord
from .catalog_sync import next_catalog_timestamp
from .sync_changes import append_sync_change


def verified_parent_deletion(db: Session, pet_id: str, user_id: str) -> bool:
    """A missing row alone is not deletion or ownership evidence."""
    if db.get(Pet, pet_id) is not None:
        return False
    history = db.query(SyncChange).filter_by(entity_type="pet", entity_id=pet_id)
    if history.filter(SyncChange.user_id != user_id).first() is not None:
        return False
    latest = history.filter_by(user_id=user_id).order_by(SyncChange.change_id.desc()).first()
    return latest is not None and latest.action == "delete"


def delete_pet_lifecycle(
    db: Session, pet: Pet, *, updated_at: datetime,
    device_id: str | None = None, request_fingerprint: str | None = None,
) -> list[dict]:
    """Remove catalog rows, retain files, and queue child-before-parent tombstones."""
    user_id, pet_id = pet.user_id, pet.id
    notifications = []
    children = []
    for entity_type, model in (
        ("weight", WeightRecord), ("expense", ExpenseRecord),
        ("event", EventRecord), ("photo", Photo),
    ):
        for row in db.query(model).filter_by(pet_id=pet_id).order_by(model.id).all():
            version = next_catalog_timestamp(
                db, row, entity_type, now=updated_at, user_id=user_id,
            )
            children.append((entity_type, row, version))

    # Flush photo removal first: record hooks then find no projections to
    # deactivate or log a second time, including already-inactive attachments.
    for entity_type, row, _ in children:
        if entity_type == "photo":
            db.delete(row)
    db.flush()
    for entity_type, row, _ in children:
        if entity_type != "photo":
            db.delete(row)
    db.flush()
    for entity_type, row, version in children:
        data = {"pet_id": pet_id}
        if entity_type == "photo":
            data["source"] = row.source
        append_sync_change(
            db, user_id=user_id, entity_type=entity_type, entity_id=row.id,
            action="delete", data=data, updated_at=version, device_id=device_id,
        )
        notifications.append(dict(
            user_id=user_id, entity_type=entity_type, entity_id=row.id,
            action="delete", device_id=device_id,
        ))
    db.delete(pet)
    db.flush()
    append_sync_change(
        db, user_id=user_id, entity_type="pet", entity_id=pet_id,
        action="delete", data=None, updated_at=updated_at, device_id=device_id,
        request_fingerprint=request_fingerprint,
    )
    notifications.append(dict(
        user_id=user_id, entity_type="pet", entity_id=pet_id,
        action="delete", device_id=device_id,
    ))
    return notifications
