"""Write tools for MCP server."""

import json
import re
import uuid
from datetime import datetime

from ...database import SessionLocal
from ...models.event import EventRecord
from ...models.expense import ExpenseRecord
from ...models.photo import Photo
from ...models.weight import WeightRecord


def create_weight(
    user_id: str,
    pet_id: str,
    weight: float,
    unit: str = "kg",
    date: str = None,
    notes: str = None,
) -> str:
    """Create a weight record."""
    db = SessionLocal()
    try:
        record = WeightRecord(
            id=str(uuid.uuid4()),
            pet_id=pet_id,
            weight=weight,
            unit=unit,
            date=date or datetime.now().strftime("%Y-%m-%d"),
            notes=notes,
        )
        db.add(record)
        db.commit()
        return json.dumps(
            {"success": True, "id": record.id, "weight": weight, "unit": unit}
        )
    finally:
        db.close()


def create_expense(
    user_id: str,
    pet_id: str,
    amount: float,
    category: str,
    date: str = None,
    notes: str = None,
) -> str:
    """Create an expense record."""
    db = SessionLocal()
    try:
        record = ExpenseRecord(
            id=str(uuid.uuid4()),
            pet_id=pet_id,
            amount=amount,
            category=category,
            date=date or datetime.now().strftime("%Y-%m-%d"),
            notes=notes,
        )
        db.add(record)
        db.commit()
        return json.dumps(
            {"success": True, "id": record.id, "amount": amount, "category": category}
        )
    finally:
        db.close()


def create_event(
    user_id: str,
    pet_id: str,
    description: str,
    record_type: str = "normal",
    date: str = None,
) -> str:
    """Create an event record."""
    db = SessionLocal()
    try:
        record = EventRecord(
            id=str(uuid.uuid4()),
            pet_id=pet_id,
            description=description,
            record_type=record_type,
            date=date or datetime.now().strftime("%Y-%m-%d"),
        )
        db.add(record)
        db.commit()
        return json.dumps(
            {"success": True, "id": record.id, "description": description}
        )
    finally:
        db.close()


def create_photo(
    user_id: str,
    pet_id: str,
    name: str,
    url: str,
    photo_type: str = "image",
    tags: list = None,
) -> str:
    """Create a photo record."""
    db = SessionLocal()
    try:
        record = Photo(
            id=str(uuid.uuid4()),
            pet_id=pet_id,
            name=name,
            url=url,
            type=photo_type,
            tags=json.dumps(tags) if tags else None,
        )
        db.add(record)
        db.commit()
        return json.dumps({"success": True, "id": record.id, "name": name})
    finally:
        db.close()


def update_record(user_id: str, record_type: str, record_id: str, **updates) -> str:
    """Update a record (weight/expense/event/photo)."""
    db = SessionLocal()
    try:
        model_map = {
            "weight": WeightRecord,
            "expense": ExpenseRecord,
            "event": EventRecord,
            "photo": Photo,
        }
        model = model_map.get(record_type)
        if not model:
            return json.dumps({"error": f"Unknown record type: {record_type}"})

        record = db.query(model).filter(model.id == record_id).first()
        if not record:
            return json.dumps({"error": "Record not found"})

        for key, value in updates.items():
            if hasattr(record, key):
                setattr(record, key, value)

        db.commit()
        return json.dumps({"success": True, "id": record_id, "type": record_type})
    finally:
        db.close()


def delete_record(
    user_id: str, record_type: str, record_id: str, confirm: bool = False
) -> str:
    """Delete a record (requires confirm=true)."""
    if not confirm:
        return json.dumps(
            {"confirmation_required": True, "message": "Set confirm=true to delete"}
        )

    db = SessionLocal()
    try:
        model_map = {
            "weight": WeightRecord,
            "expense": ExpenseRecord,
            "event": EventRecord,
            "photo": Photo,
        }
        model = model_map.get(record_type)
        if not model:
            return json.dumps({"error": f"Unknown record type: {record_type}"})

        record = db.query(model).filter(model.id == record_id).first()
        if not record:
            return json.dumps({"error": "Record not found"})

        db.delete(record)
        db.commit()
        return json.dumps({"success": True, "deleted": record_id})
    finally:
        db.close()


def parse_and_create(user_id: str, pet_id: str, text: str) -> str:
    """Parse natural language and create a record."""
    text_lower = text.lower()

    # Weight patterns
    weight_match = re.search(r"(\d+\.?\d*)\s*(kg|公斤|斤|g|克)", text_lower)
    if weight_match:
        weight = float(weight_match.group(1))
        unit = weight_match.group(2)
        if unit in ("斤",):
            weight = weight / 2
            unit = "kg"
        elif unit in ("g", "克"):
            weight = weight / 1000
            unit = "kg"
        return create_weight(user_id=user_id, pet_id=pet_id, weight=weight, unit=unit)

    # Expense patterns
    expense_match = re.search(r"(\d+\.?\d*)\s*(元|¥|块)", text_lower)
    if expense_match:
        amount = float(expense_match.group(1))
        categories = ["猫粮", "狗粮", "医疗", "玩具", "零食", "洗澡", "美容"]
        category = "其他"
        for cat in categories:
            if cat in text:
                category = cat
                break
        return create_expense(
            user_id=user_id, pet_id=pet_id, amount=amount, category=category
        )

    # Default to event
    return create_event(user_id=user_id, pet_id=pet_id, description=text)
