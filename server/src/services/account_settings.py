"""Field-scoped settings projection over the existing account change stream."""

from copy import deepcopy
from datetime import datetime, timezone
import json

from sqlalchemy.orm import Session

from ..models.sync import SyncChange
from .record_sync import RecordSyncError, record_request_fingerprint
from .sync_changes import append_sync_change


DEFAULTS = {
    "weight_unit": "g", "date_format": "YYYY-MM-DD", "theme": "system",
    "language": "zh-CN", "show_system_logs": True,
    "media.max_avatar_size": 5, "media.max_cover_size": 5,
    "media.max_record_photo_size": 5, "media.max_album_size": 10,
    "media.max_video_size": 50, "media.allow_video": True,
}
ALIASES = {
    "weightUnit": "weight_unit", "dateFormat": "date_format",
    "theme_mode": "theme", "themeMode": "theme", "showSystemLogs": "show_system_logs",
    "mediaSettings": "media", "media_settings": "media",
}
MEDIA_ALIASES = {
    "maxAvatarSize": "max_avatar_size", "maxCoverSize": "max_cover_size",
    "maxRecordPhotoSize": "max_record_photo_size", "maxAlbumSize": "max_album_size",
    "maxVideoSize": "max_video_size", "allowVideo": "allow_video",
}
ENUMS = {
    "weight_unit": {"g", "kg", "lb"},
    "date_format": {"YYYY-MM-DD", "DD/MM/YYYY", "MM/DD/YYYY"},
    "theme": {"light", "dark", "system"}, "language": {"zh-CN", "en"},
}


def canonical_field(value: str) -> str:
    if value.startswith("media."):
        suffix = value[len("media."):]
        return f"media.{MEDIA_ALIASES.get(suffix, suffix)}"
    return ALIASES.get(value, value)


def nested_settings(flat: dict) -> dict:
    result = {}
    for key, value in flat.items():
        if key.startswith("media."):
            result.setdefault("media", {})[key[6:]] = value
        else:
            result[key] = value
    return result


def _invalid() -> RecordSyncError:
    return RecordSyncError("invalid_settings_payload")


def normalize_settings(data: dict | None, *, historical: bool = False) -> dict:
    if data is None:
        return {}
    if not isinstance(data, dict):
        raise _invalid()
    result = {}

    def put(field, value):
        if field not in DEFAULTS:
            if historical:
                return
            raise _invalid()
        if value is None:
            value = DEFAULTS[field]
        if field in ENUMS:
            valid = isinstance(value, str) and value in ENUMS[field]
        elif type(DEFAULTS[field]) is bool:
            valid = type(value) is bool
        else:
            ceiling = 100 if field == "media.max_video_size" else 10
            valid = type(value) is int and 1 <= value <= ceiling
        if not valid or (field in result and result[field] != value):
            raise _invalid()
        result[field] = value

    def fields(values, *, envelope=False):
        if not isinstance(values, dict):
            raise _invalid()
        for raw, value in values.items():
            if not isinstance(raw, str):
                raise _invalid()
            if envelope and raw == "protocol_version":
                if type(value) is not int or value != 2:
                    raise _invalid()
            elif envelope and raw == "settings":
                fields(value)
            else:
                field = canonical_field(raw)
                if field == "media":
                    if value is None:
                        for key in DEFAULTS:
                            if key.startswith("media."):
                                put(key, None)
                    elif isinstance(value, dict):
                        for key, item in value.items():
                            put(canonical_field(f"media.{key}"), item)
                    else:
                        raise _invalid()
                else:
                    put(field, value)

    fields(data, envelope=True)
    return result


def scoped_settings(entity_id: str, action: str, data: dict | None, *,
                    historical=False, previous_fields=()) -> dict:
    if not isinstance(entity_id, str) or not entity_id or len(entity_id) > 200:
        raise _invalid()
    if action not in {"create", "update", "delete"}:
        raise _invalid()
    modern = isinstance(data, dict) and "protocol_version" in data
    field = canonical_field(entity_id)
    if modern and (entity_id not in DEFAULTS or set(data) != {"protocol_version", "settings"}):
        raise _invalid()
    if action == "delete":
        if not historical and data not in (None, {}):
            raise _invalid()
        if field in DEFAULTS:
            affected = [field]
        elif field == "media":
            affected = [key for key in DEFAULTS if key.startswith("media.")]
        else:
            affected = previous_fields
        return {key: DEFAULTS[key] for key in affected if key in DEFAULTS}
    values = normalize_settings(data, historical=historical)
    if modern:
        if set(values) != {entity_id}:
            raise _invalid()
        return values
    # Pre-v2 clients sent a complete snapshot even for a one-field edit.
    if field in DEFAULTS:
        return {field: values[field]} if field in values else {}
    if field == "media":
        return {key: value for key, value in values.items() if key.startswith("media.")}
    return values


def _payload(row: SyncChange) -> dict | None:
    try:
        value = json.loads(row.data) if row.data is not None else None
    except (TypeError, ValueError):
        raise RecordSyncError("invalid_settings_history") from None
    if value is not None and not isinstance(value, dict):
        raise RecordSyncError("invalid_settings_history")
    return value


def _utc(value: datetime) -> str:
    return value.replace(tzinfo=timezone.utc).isoformat()


def settings_history(db: Session, user_id: str) -> list[SyncChange]:
    return db.query(SyncChange).filter(
        SyncChange.user_id == user_id, SyncChange.entity_type == "settings",
    ).order_by(SyncChange.updated_at, SyncChange.change_id).all()


def project_settings(rows: list[SyncChange]) -> tuple[dict, dict, dict]:
    values, versions, scopes = deepcopy(DEFAULTS), {}, {}
    for row in rows:
        try:
            delta = scoped_settings(row.entity_id, row.action, _payload(row),
                                    historical=True, previous_fields=scopes.get(row.entity_id, ()))
        except RecordSyncError:
            raise RecordSyncError("invalid_settings_history") from None
        scopes.setdefault(row.entity_id, set()).update(delta)
        for key, value in delta.items():
            values[key] = value
            versions[key] = {"revision": row.change_id, "updated_at": _utc(row.updated_at)}
    return values, versions, scopes


def settings_snapshot(db: Session, user_id: str) -> dict:
    values, versions, _ = project_settings(settings_history(db, user_id))
    return {"protocol_version": 2, "settings": nested_settings(values), "field_versions": versions}


def _receipt(row: SyncChange, *, status: str, fields, reason=None) -> dict:
    result = {
        "entity_type": "settings", "entity_id": row.entity_id, "status": status,
        "effective_updated_at": _utc(row.updated_at),
        "settings_revision": row.change_id, "settings_fields": sorted(fields),
    }
    if reason:
        result["reason"] = reason
    return result


def _legacy_replay(row: SyncChange, user_id: str, request: dict,
                   fingerprint: str, requested_at: datetime) -> bool:
    # Pre-fingerprint rows lost the raw clock string. Only the original stored
    # device, unclamped instant and complete action/data can establish a replay.
    if row.request_fingerprint is not None or row.updated_at != requested_at:
        return False
    original = {**request, "action": row.action, "data": _payload(row),
                "device_id": row.device_id}
    return record_request_fingerprint(user_id, original) == fingerprint


def project_settings_change(db: Session, *, user_id: str, request: dict,
                            updated_at: datetime) -> tuple[dict, dict | None]:
    fingerprint = record_request_fingerprint(user_id, request)
    entity_id, action, data = request["entity_id"], request["action"], request.get("data")
    receipt = db.query(SyncChange).filter(
        SyncChange.user_id == user_id, SyncChange.entity_type == "settings",
        SyncChange.entity_id == entity_id, SyncChange.request_fingerprint == fingerprint,
    ).first()
    if receipt is not None:
        # A known accepted request stays acknowledged even if later history is bad.
        try:
            previous_fields = ()
            if receipt.action == "delete" and canonical_field(entity_id) not in DEFAULTS:
                prior = [row for row in settings_history(db, user_id) if row.change_id < receipt.change_id]
                _, _, old_scopes = project_settings(prior)
                previous_fields = old_scopes.get(entity_id, ())
            fields = scoped_settings(entity_id, receipt.action, _payload(receipt),
                                     historical=True, previous_fields=previous_fields)
        except RecordSyncError:
            fields = {}
        return _receipt(receipt, status="skipped", fields=fields, reason="idempotent"), None

    try:
        requested_at = datetime.fromisoformat(request["updated_at"].replace("Z", "+00:00"))
        if requested_at.tzinfo is not None:
            requested_at = requested_at.astimezone(timezone.utc).replace(tzinfo=None)
    except (TypeError, ValueError, AttributeError, KeyError):
        raise _invalid() from None
    rows = settings_history(db, user_id)
    _, versions, scopes = project_settings(rows)
    delta = scoped_settings(entity_id, action, data, previous_fields=scopes.get(entity_id, ()))
    same_id = [row for row in rows if row.entity_id == entity_id]
    previous = same_id[-1] if same_id else None
    if delta and any(row.action == "delete" and row.updated_at > updated_at for row in same_id):
        # An older new field must not expand an existing legacy delete's scope
        # when the historical projection is sorted by event time.
        raise RecordSyncError("older_than_existing")
    for field in delta:
        version = versions.get(field)
        if version is None:
            continue
        stamp = datetime.fromisoformat(version["updated_at"]).replace(tzinfo=None)
        if updated_at < stamp:
            raise RecordSyncError("older_than_existing")
        if updated_at == stamp:
            # Only a complete pre-receipt request can prove a legacy replay.
            if previous is not None and previous.updated_at == stamp and _legacy_replay(
                    previous, user_id, request, fingerprint, requested_at):
                return _receipt(previous, status="skipped", fields=delta, reason="idempotent"), None
            raise RecordSyncError("version_conflict")
    if not delta and previous is not None:
        if updated_at < previous.updated_at:
            raise RecordSyncError("older_than_existing")
        if updated_at == previous.updated_at:
            if _legacy_replay(previous, user_id, request, fingerprint, requested_at):
                return _receipt(previous, status="skipped", fields=(), reason="idempotent"), None
            raise RecordSyncError("version_conflict")

    stored = data
    if isinstance(data, dict) and data.get("protocol_version") == 2:
        stored = {"protocol_version": 2, "settings": nested_settings(delta)}
    row = append_sync_change(
        db, user_id=user_id, entity_type="settings", entity_id=entity_id,
        action=action, data=stored, updated_at=updated_at,
        device_id=request.get("device_id"), request_fingerprint=fingerprint,
    )
    db.flush()
    return _receipt(row, status="accepted", fields=delta), {
        "user_id": user_id, "entity_type": "settings", "entity_id": entity_id,
        "action": action, "device_id": request.get("device_id"),
    }
