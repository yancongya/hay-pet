import io
import json
import uuid
import zipfile
from datetime import datetime
from pathlib import Path, PurePosixPath
from typing import Any

from fastapi import APIRouter, Depends, File, Form, HTTPException, Query, UploadFile
from fastapi.responses import JSONResponse, StreamingResponse
from sqlalchemy.orm import Session

from ..config import settings
from ..database import get_db
from ..defaults.pet_config import DEFAULT_PET_CONFIG
from ..models.event import EventRecord
from ..models.expense import ExpenseRecord
from ..models.pet import Pet
from ..models.photo import Photo
from ..models.user import User
from ..models.user_tag import UserTag
from ..models.pet_config import UserPetConfigOverride
from ..models.weight import WeightRecord
from ..schemas.pet import PetUpdate
from ..utils.auth import get_current_user
from ..utils.time import utc_now
from ..services.data_transfer_service import decode_import_package
from ..services.taxonomy_migration_service import build_alias_map, migrate_tag_values

router = APIRouter(prefix="/api/v1/data", tags=["data-transfer"])

SCHEMA = "haypet.account.export.v2"
_MODEL_FIELDS: dict[type, tuple[str, ...]] = {
    Pet: (
        "id", "name", "type", "species", "color", "gender", "birth_date",
        "contract_date", "band_number", "birthplace", "breeder", "avatar_url",
        "cover_url", "notes", "personality_tags", "habit_tags", "neutered", "allergies", "medical_history",
        "acquisition_price", "profile_field_order", "hidden_profile_fields", "custom_profile_fields",
        "created_at", "updated_at",
    ),
    WeightRecord: (
        "id", "pet_id", "weight", "unit", "date", "notes", "images",
        "created_at", "updated_at",
    ),
    ExpenseRecord: (
        "id", "pet_id", "amount", "category", "date", "notes", "images",
        "created_at", "updated_at",
    ),
    EventRecord: (
        "id", "pet_id", "record_type", "description", "date", "notes", "images",
        "metadata_json", "tag_ids", "event_category", "recurrence_type",
        "recurrence_interval", "reminder_time", "total_checkins", "missed_count",
        "streak", "last_checkin_date", "parent_task_id", "checkin_date",
        "next_due_date", "created_at", "updated_at",
    ),
    Photo: (
        "id", "pet_id", "name", "url", "type", "source", "record_id",
        "record_type", "category", "tags", "mime_type", "size_bytes",
        "duration_seconds", "storage_key", "metadata_json", "is_favorite",
        "taken_at", "created_at", "updated_at",
    ),
    UserTag: (
        "id", "scope", "name", "normalized_name", "icon", "color", "sort",
        "enabled", "version", "created_at", "updated_at", "deleted_at",
    ),
}


@router.post("/migrations/photo-tags")
def migrate_account_photo_tags(
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    pet_ids = [row[0] for row in db.query(Pet.id).filter(Pet.user_id == user.id).all()]
    if not pet_ids:
        return {"examined": 0, "updated": 0}
    aliases = build_alias_map(DEFAULT_PET_CONFIG["record_categories"]["photo_tags"])
    photos = db.query(Photo).filter(Photo.pet_id.in_(pet_ids)).all()
    updated = 0
    for photo in photos:
        migrated = migrate_tag_values(photo.tags, aliases)
        if migrated != photo.tags:
            photo.tags = migrated
            updated += 1
    db.commit()
    return {"examined": len(photos), "updated": updated}


def _serialize(row: Any) -> dict[str, Any]:
    result: dict[str, Any] = {}
    for field in _MODEL_FIELDS[type(row)]:
        value = getattr(row, field)
        result[field] = value.isoformat() if isinstance(value, datetime) else value
    return result


def _account_payload(db: Session, user: User) -> dict[str, Any]:
    pets = db.query(Pet).filter(Pet.user_id == user.id).all()
    pet_ids = [pet.id for pet in pets]
    query = lambda model: db.query(model).filter(model.pet_id.in_(pet_ids)).all()
    weights = query(WeightRecord) if pet_ids else []
    expenses = query(ExpenseRecord) if pet_ids else []
    events = query(EventRecord) if pet_ids else []
    photos = query(Photo) if pet_ids else []
    tags = db.query(UserTag).filter(UserTag.user_id == user.id).all()
    override = db.query(UserPetConfigOverride).filter(
        UserPetConfigOverride.user_id == user.id
    ).first()
    return {
        "schema": SCHEMA,
        "exported_at": utc_now().isoformat(),
        "account": {"id": user.id, "username": user.username, "email": user.email},
        "summary": {
            "pets": len(pets), "weights": len(weights), "expenses": len(expenses),
            "events": len(events), "photos": len(photos), "tags": len(tags),
        },
        "pets": [_serialize(row) for row in pets],
        "weights": [_serialize(row) for row in weights],
        "expenses": [_serialize(row) for row in expenses],
        "events": [_serialize(row) for row in events],
        "photos": [_serialize(row) for row in photos],
        "tags": [_serialize(row) for row in tags],
        "account_config_override": dict(override.config_json) if override else {},
    }


def _safe_media_path(storage_key: str | None) -> Path | None:
    if not storage_key:
        return None
    relative = PurePosixPath(storage_key)
    if relative.is_absolute() or ".." in relative.parts:
        return None
    path = Path(settings.DATA_DIR) / "uploads" / Path(*relative.parts)
    return path if path.is_file() else None


@router.get("/export")
def export_account_data(
    format: str = Query("json", pattern="^(json|zip)$"),
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    payload = _account_payload(db, user)
    if format == "json":
        return JSONResponse(payload)

    buffer = io.BytesIO()
    with zipfile.ZipFile(buffer, "w", compression=zipfile.ZIP_DEFLATED) as archive:
        for photo in payload["photos"]:
            media_path = _safe_media_path(photo.get("storage_key"))
            if media_path:
                archive.write(media_path, f"media/{photo['id']}/{media_path.name}")
                photo["archive_path"] = f"media/{photo['id']}/{media_path.name}"
            metadata = photo.get("metadata_json") or {}
            if isinstance(metadata, str):
                try:
                    metadata = json.loads(metadata)
                except json.JSONDecodeError:
                    metadata = {}
            thumbnail_key = metadata.get("thumbnail_storage_key") if isinstance(metadata, dict) else None
            thumbnail_path = _safe_media_path(thumbnail_key)
            if thumbnail_path:
                thumbnail_archive = f"media/{photo['id']}/{thumbnail_path.name}"
                archive.write(thumbnail_path, thumbnail_archive)
                photo["thumbnail_archive_path"] = thumbnail_archive
        for preset in payload.get("account_config_override", {}).get("avatar_presets", []):
            asset = str(preset.get("asset") or "")
            media_path = _safe_media_path(asset.removeprefix("/uploads/"))
            if media_path:
                archive_path = f"account-assets/{preset.get('id') or uuid.uuid4().hex}/{media_path.name}"
                archive.write(media_path, archive_path)
                preset["archive_path"] = archive_path
        archive.writestr(
            "haypet-data.json",
            json.dumps(payload, ensure_ascii=False, indent=2),
        )
    buffer.seek(0)
    return StreamingResponse(
        buffer,
        media_type="application/zip",
        headers={"Content-Disposition": "attachment; filename=haypet-account.zip"},
    )


def _datetime_value(value: Any) -> datetime | None:
    if not value:
        return None
    try:
        return datetime.fromisoformat(str(value).replace("Z", "+00:00")).replace(tzinfo=None)
    except ValueError:
        return None


def _model_values(model: type, row: dict[str, Any]) -> dict[str, Any]:
    values = {field: row.get(field) for field in _MODEL_FIELDS[model] if field in row}
    if model is Pet:
        new_fields = {key: values[key] for key in ("acquisition_price", "profile_field_order", "hidden_profile_fields", "custom_profile_fields") if key in values}
        if new_fields:
            try:
                values.update(PetUpdate.model_validate(new_fields).model_dump(exclude_unset=True))
            except ValueError as exc:
                raise HTTPException(status_code=422, detail="Invalid pet profile fields") from exc
    for field in ("created_at", "updated_at", "deleted_at"):
        if field in values:
            parsed = _datetime_value(values[field])
            values[field] = parsed if parsed is not None else (
                None if field == "deleted_at" else utc_now()
            )
    return values


def _restore_media(
    archive: zipfile.ZipFile | None, row: dict[str, Any], user_id: str, written: list[Path]
) -> None:
    archive_path = row.get("archive_path")
    if archive is None or not archive_path:
        return
    safe_path = PurePosixPath(str(archive_path))
    if safe_path.is_absolute() or ".." in safe_path.parts:
        raise HTTPException(status_code=400, detail="ZIP 媒体路径不安全")
    try:
        content = archive.read(str(safe_path))
    except KeyError:
        return
    suffix = Path(safe_path.name).suffix
    storage_key = f"accounts/{user_id}/{uuid.uuid4().hex}{suffix}"
    target = Path(settings.DATA_DIR) / "uploads" / storage_key
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_bytes(content)
    written.append(target)
    row["storage_key"] = storage_key
    row["url"] = f"/uploads/{storage_key}"
    row["size_bytes"] = len(content)
    thumbnail_archive = row.pop("thumbnail_archive_path", None)
    if thumbnail_archive:
        safe_thumbnail = PurePosixPath(str(thumbnail_archive))
        if safe_thumbnail.is_absolute() or ".." in safe_thumbnail.parts:
            raise HTTPException(status_code=400, detail="ZIP 缩略图路径不安全")
        try:
            thumbnail_content = archive.read(str(safe_thumbnail))
        except KeyError:
            thumbnail_content = None
        if thumbnail_content:
            thumbnail_key = f"accounts/{user_id}/{uuid.uuid4().hex}.thumb.jpg"
            thumbnail_target = Path(settings.DATA_DIR) / "uploads" / thumbnail_key
            thumbnail_target.parent.mkdir(parents=True, exist_ok=True)
            thumbnail_target.write_bytes(thumbnail_content)
            written.append(thumbnail_target)
            metadata = row.get("metadata_json") or {}
            if isinstance(metadata, str):
                try:
                    metadata = json.loads(metadata)
                except json.JSONDecodeError:
                    metadata = {}
            metadata.update({
                "thumbnail_storage_key": thumbnail_key,
                "thumbnail_url": f"/uploads/{thumbnail_key}",
            })
            row["metadata_json"] = json.dumps(metadata, ensure_ascii=False)


def _restore_avatar_asset(
    archive: zipfile.ZipFile | None, preset: dict[str, Any], user_id: str, written: list[Path]
) -> None:
    archive_path = preset.pop("archive_path", None)
    if archive is None or not archive_path:
        return
    safe_path = PurePosixPath(str(archive_path))
    if safe_path.is_absolute() or ".." in safe_path.parts:
        raise HTTPException(status_code=400, detail="ZIP 头像路径不安全")
    try:
        content = archive.read(str(safe_path))
    except KeyError:
        return
    suffix = Path(safe_path.name).suffix
    storage_key = f"defaults/accounts/{user_id}/{uuid.uuid4().hex}{suffix}"
    target = Path(settings.DATA_DIR) / "uploads" / storage_key
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_bytes(content)
    written.append(target)
    preset["asset"] = f"/uploads/{storage_key}"


@router.post("/import")
async def import_account_data(
    file: UploadFile = File(...),
    strategy: str = Form("skip"),
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    if strategy not in {"skip", "replace"}:
        raise HTTPException(status_code=400, detail="strategy 仅支持 skip 或 replace")
    content = await file.read()
    if len(content) > 200 * 1024 * 1024:
        raise HTTPException(status_code=413, detail="导入包不能超过 200MB")
    payload, archive = decode_import_package(file.filename or "data.json", content)
    if payload.get("schema") not in {SCHEMA, "haypet.flutter.export.v1"}:
        if archive:
            archive.close()
        raise HTTPException(status_code=400, detail="不支持的导入 schema")

    counts = {
        "pets": 0, "weights": 0, "expenses": 0, "events": 0,
        "photos": 0, "tags": 0, "account_config": 0, "skipped": 0,
    }
    pet_map: dict[str, str] = {}
    written_files: list[Path] = []
    photo_tag_aliases = build_alias_map(
        DEFAULT_PET_CONFIG["record_categories"]["photo_tags"]
    )
    try:
        for row in payload.get("pets", []):
            source_id = str(row.get("id") or uuid.uuid4())
            existing = db.query(Pet).filter(Pet.id == source_id).first()
            if existing and existing.user_id != user.id:
                target_id = str(uuid.uuid4())
            else:
                target_id = source_id
            pet_map[source_id] = target_id
            if existing and existing.user_id == user.id:
                if strategy == "skip":
                    counts["skipped"] += 1
                    continue
                values = _model_values(Pet, row)
                values.pop("id", None)
                values.pop("user_id", None)
                for key, value in values.items():
                    setattr(existing, key, value)
            else:
                values = _model_values(Pet, row)
                values["id"] = target_id
                values["user_id"] = user.id
                db.add(Pet(**values))
            counts["pets"] += 1
        db.flush()

        for key, model in (
            ("weights", WeightRecord), ("expenses", ExpenseRecord),
            ("events", EventRecord), ("photos", Photo),
        ):
            for raw_row in payload.get(key, []):
                row = dict(raw_row)
                source_pet_id = str(row.get("pet_id") or "")
                target_pet_id = pet_map.get(source_pet_id)
                if not target_pet_id:
                    counts["skipped"] += 1
                    continue
                source_id = str(row.get("id") or uuid.uuid4())
                existing = db.query(model).filter(model.id == source_id).first()
                target_id = source_id
                if existing:
                    own_pet = db.query(Pet).filter(
                        Pet.id == existing.pet_id, Pet.user_id == user.id
                    ).first()
                    if not own_pet:
                        existing = None
                        target_id = str(uuid.uuid4())
                    elif strategy == "skip":
                        counts["skipped"] += 1
                        continue
                if model is Photo:
                    row["tags"] = migrate_tag_values(row.get("tags"), photo_tag_aliases)
                    _restore_media(archive, row, user.id, written_files)
                values = _model_values(model, row)
                values["pet_id"] = target_pet_id
                if existing:
                    values.pop("id", None)
                    for field, value in values.items():
                        setattr(existing, field, value)
                else:
                    values["id"] = target_id
                    db.add(model(**values))
                counts[key] += 1

        for raw_row in payload.get("tags", []):
            row = dict(raw_row)
            source_id = str(row.get("id") or uuid.uuid4())
            existing = db.query(UserTag).filter(UserTag.id == source_id).first()
            target_id = source_id
            if existing and existing.user_id != user.id:
                existing = None
                target_id = str(uuid.uuid4())
            elif existing and strategy == "skip":
                counts["skipped"] += 1
                continue
            values = _model_values(UserTag, row)
            values["user_id"] = user.id
            if existing:
                values.pop("id", None)
                for field, value in values.items():
                    setattr(existing, field, value)
            else:
                values["id"] = target_id
                db.add(UserTag(**values))
            counts["tags"] += 1

        account_config = payload.get("account_config_override")
        if isinstance(account_config, dict) and account_config:
            for preset in account_config.get("avatar_presets", []):
                if isinstance(preset, dict):
                    _restore_avatar_asset(archive, preset, user.id, written_files)
            override = db.query(UserPetConfigOverride).filter(
                UserPetConfigOverride.user_id == user.id
            ).first()
            if override and strategy == "skip":
                counts["skipped"] += 1
            elif override:
                override.config_json = account_config
                override.version += 1
                counts["account_config"] = 1
            else:
                db.add(
                    UserPetConfigOverride(
                        user_id=user.id,
                        version=1,
                        config_json=account_config,
                    )
                )
                counts["account_config"] = 1
        db.commit()
    except Exception:
        db.rollback()
        for path in written_files:
            path.unlink(missing_ok=True)
        raise
    finally:
        if archive:
            archive.close()
    return {"schema": SCHEMA, "strategy": strategy, "counts": counts}
