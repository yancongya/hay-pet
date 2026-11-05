"""Reject device-only media on writes without redefining remote URL policy."""

from collections.abc import Mapping
import re
from typing import ClassVar
from urllib.parse import urlsplit

from pydantic import BaseModel, ValidationInfo, model_validator


_DEVICE_SCHEMES = {"local-media", "local", "file"}
_DEVICE_PREFIX = re.compile(r"^(?:local-media|local|file):", re.IGNORECASE)


def is_device_media_reference(value) -> bool:
    if not isinstance(value, str):
        return False
    if _DEVICE_PREFIX.match(value.lstrip()):
        return True
    try:
        return urlsplit(value).scheme.lower() in _DEVICE_SCHEMES
    except ValueError:
        # Malformed remote/preset references retain their existing validation.
        return False


class MediaReferenceInput(BaseModel):
    _media_fields: ClassVar[tuple[str, ...]] = ()

    @model_validator(mode="before")
    @classmethod
    def reject_device_media(cls, data, info: ValidationInfo):
        if not isinstance(data, Mapping):
            return data
        # Sync validates merged snapshots; only explicit input fields are new writes.
        fields = (info.context or {}).get("media_update_fields", data.keys())
        for field in cls._media_fields:
            if field not in fields or field not in data:
                continue
            value = data[field]
            values = value if isinstance(value, (list, tuple)) else (value,)
            if any(is_device_media_reference(item) for item in values):
                raise ValueError("Device-only media must be uploaded before saving")
        return data
