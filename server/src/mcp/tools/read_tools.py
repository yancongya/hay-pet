"""Read tools for MCP server."""

import json

from ...database import SessionLocal
from ...models.event import EventRecord
from ...models.expense import ExpenseRecord
from ...models.pet import Pet
from ...models.photo import Photo
from ...models.weight import WeightRecord


def list_pets(user_id: str) -> str:
    """List all pets for the user."""
    db = SessionLocal()
    try:
        pets = db.query(Pet).filter(Pet.user_id == user_id).all()
        return json.dumps(
            [
                {"id": p.id, "name": p.name, "type": p.type, "species": p.species}
                for p in pets
            ],
            ensure_ascii=False,
        )
    finally:
        db.close()


def get_pet(pet_id: str, user_id: str) -> str:
    """Get pet details."""
    db = SessionLocal()
    try:
        pet = db.query(Pet).filter(Pet.id == pet_id, Pet.user_id == user_id).first()
        if not pet:
            return json.dumps({"error": "Pet not found"})
        return json.dumps(
            {
                "id": pet.id,
                "name": pet.name,
                "type": pet.type,
                "species": pet.species,
                "color": pet.color,
                "gender": pet.gender,
                "birth_date": pet.birth_date,
                "contract_date": pet.contract_date,
                "band_number": pet.band_number,
                "birthplace": pet.birthplace,
                "breeder": pet.breeder,
                "notes": pet.notes,
            },
            ensure_ascii=False,
        )
    finally:
        db.close()


def list_weights(pet_id: str, user_id: str, limit: int = 10) -> str:
    """List weight records for a pet."""
    db = SessionLocal()
    try:
        records = (
            db.query(WeightRecord)
            .filter(WeightRecord.pet_id == pet_id)
            .order_by(WeightRecord.date.desc())
            .limit(limit)
            .all()
        )
        return json.dumps(
            [
                {"id": r.id, "weight": r.weight, "unit": r.unit, "date": r.date}
                for r in records
            ],
            ensure_ascii=False,
        )
    finally:
        db.close()


def list_expenses(pet_id: str, user_id: str, limit: int = 10) -> str:
    """List expense records for a pet."""
    db = SessionLocal()
    try:
        records = (
            db.query(ExpenseRecord)
            .filter(ExpenseRecord.pet_id == pet_id)
            .order_by(ExpenseRecord.date.desc())
            .limit(limit)
            .all()
        )
        return json.dumps(
            [
                {"id": r.id, "amount": r.amount, "category": r.category, "date": r.date}
                for r in records
            ],
            ensure_ascii=False,
        )
    finally:
        db.close()


def list_events(pet_id: str, user_id: str, limit: int = 10) -> str:
    """List event records for a pet."""
    db = SessionLocal()
    try:
        records = (
            db.query(EventRecord)
            .filter(EventRecord.pet_id == pet_id)
            .order_by(EventRecord.date.desc())
            .limit(limit)
            .all()
        )
        return json.dumps(
            [
                {
                    "id": r.id,
                    "description": r.description,
                    "date": r.date,
                    "event_category": r.event_category,
                }
                for r in records
            ],
            ensure_ascii=False,
        )
    finally:
        db.close()


def list_photos(pet_id: str, user_id: str, limit: int = 10) -> str:
    """List photos for a pet."""
    db = SessionLocal()
    try:
        records = (
            db.query(Photo)
            .filter(Photo.pet_id == pet_id)
            .order_by(Photo.created_at.desc())
            .limit(limit)
            .all()
        )
        return json.dumps(
            [
                {
                    "id": r.id,
                    "name": r.name,
                    "url": r.url,
                    "type": r.type,
                    "tags": json.loads(r.tags) if r.tags else [],
                }
                for r in records
            ],
            ensure_ascii=False,
        )
    finally:
        db.close()


def get_pet_stats(pet_id: str, user_id: str) -> str:
    """Get pet statistics summary."""
    db = SessionLocal()
    try:
        pet = db.query(Pet).filter(Pet.id == pet_id, Pet.user_id == user_id).first()
        if not pet:
            return json.dumps({"error": "Pet not found"})

        weight_count = (
            db.query(WeightRecord).filter(WeightRecord.pet_id == pet_id).count()
        )
        expense_count = (
            db.query(ExpenseRecord).filter(ExpenseRecord.pet_id == pet_id).count()
        )
        event_count = db.query(EventRecord).filter(EventRecord.pet_id == pet_id).count()
        photo_count = db.query(Photo).filter(Photo.pet_id == pet_id).count()

        return json.dumps(
            {
                "pet_name": pet.name,
                "weight_records": weight_count,
                "expense_records": expense_count,
                "event_records": event_count,
                "photos": photo_count,
            },
            ensure_ascii=False,
        )
    finally:
        db.close()


def search(pet_id: str, user_id: str, query: str) -> str:
    """Search across all records."""
    db = SessionLocal()
    try:
        results = []

        # Search weights
        weights = (
            db.query(WeightRecord)
            .filter(WeightRecord.pet_id == pet_id, WeightRecord.notes.contains(query))
            .limit(5)
            .all()
        )
        for w in weights:
            results.append(
                {
                    "type": "weight",
                    "id": w.id,
                    "date": w.date,
                    "summary": f"{w.weight}{w.unit}",
                }
            )

        # Search expenses
        expenses = (
            db.query(ExpenseRecord)
            .filter(ExpenseRecord.pet_id == pet_id, ExpenseRecord.notes.contains(query))
            .limit(5)
            .all()
        )
        for e in expenses:
            results.append(
                {
                    "type": "expense",
                    "id": e.id,
                    "date": e.date,
                    "summary": f"{e.category} ¥{e.amount}",
                }
            )

        # Search events
        events = (
            db.query(EventRecord)
            .filter(
                EventRecord.pet_id == pet_id, EventRecord.description.contains(query)
            )
            .limit(5)
            .all()
        )
        for e in events:
            results.append(
                {"type": "event", "id": e.id, "date": e.date, "summary": e.description}
            )

        return json.dumps(results, ensure_ascii=False)
    finally:
        db.close()
