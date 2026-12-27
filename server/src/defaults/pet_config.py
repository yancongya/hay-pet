"""Authoritative built-in catalog; deployed administrator snapshots remain separate."""
from __future__ import annotations

from copy import deepcopy
from datetime import datetime, timezone
import json
from pathlib import Path
from typing import Any


DEFAULT_PET_CONFIG: dict[str, Any] = json.loads(
    Path(__file__).with_suffix(".json").read_text(encoding="utf-8")
)


def default_pet_config() -> dict[str, Any]:
    config = deepcopy(DEFAULT_PET_CONFIG)
    config["updated_at"] = datetime.now(timezone.utc).isoformat()
    return config
