"""Transactional parent deletion and proof for already-accepted child receipts."""

from datetime import datetime

from sqlalchemy import func
from sqlalchemy.orm import Session, aliased

from ..models.event import EventRecord
from ..models.expense import ExpenseRecord
from ..models.pet import Pet
from ..models.photo import Photo
from ..models.sync import SyncChange
from ..models.weight import WeightRecord
from .catalog_sync import next_catalog_timestamp
from .sync_changes import append_sync_change


def verified_parent_deletions(
    db: Session, pet_ids: list[str], user_id: str,
) -> list[SyncChange]:
    """Return explicit owned tombstones, never infer deletion from missing rows."""
    requested = list(dict.fromkeys(pet_ids))
    if not requested:
        return []
    # Bound returned rows by requested IDs, not by the length of their history.
    # Choose the latest log before testing its action; an old delete is no proof.
    latest = db.query(func.max(SyncChange.change_id).label("change_id")).filter(
        SyncChange.entity_type == "pet",
        SyncChange.entity_id.in_(requested),
        SyncChange.user_id == user_id,
    ).group_by(SyncChange.entity_id).subquery()
    foreign = aliased(SyncChange)
    has_pet = db.query(Pet.id).filter(Pet.id == SyncChange.entity_id).exists()
    has_foreign_history = db.query(foreign.id).filter(
        foreign.entity_type == "pet",
        foreign.entity_id == SyncChange.entity_id,
        foreign.user_id != user_id,
    ).exists()
    # Evaluate all evidence in one read snapshot, without flushing caller state.
    with db.no_autoflush:
        tombstones = db.query(SyncChange).join(
            latest, SyncChange.change_id == latest.c.change_id,
        ).filter(
            SyncChange.action == "delete", SyncChange.change_id > 0,
            ~has_pet, ~has_foreign_history,
        ).all()
    by_id = {change.entity_id: change for change in tombstones}
    return [by_id[pet_id] for pet_id in requested if pet_id in by_id]


def verified_parent_deletion(db: Session, pet_id: str, user_id: str) -> bool:
    return bool(verified_parent_deletions(db, [pet_id], user_id))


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
