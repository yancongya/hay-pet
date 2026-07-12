import json
import unicodedata
from typing import Any


def _key(value: Any) -> str:
    return unicodedata.normalize("NFKC", str(value)).strip().casefold()


def build_alias_map(items: list[dict[str, Any]]) -> dict[str, str]:
    aliases: dict[str, str] = {}
    for item in items:
        stable_id = str(item.get("id") or "").strip()
        if not stable_id:
            continue
        for value in (stable_id, item.get("label"), *(item.get("aliases") or [])):
            if value:
                aliases[_key(value)] = stable_id
    return aliases


def migrate_tag_values(value: Any, alias_map: dict[str, str]) -> str | None:
    """Map legacy labels to stable IDs without dropping unknown user values."""
    if not value:
        return None
    raw = json.loads(value) if isinstance(value, str) else value
    if not isinstance(raw, list):
        return value if isinstance(value, str) else json.dumps(raw, ensure_ascii=False)
    migrated: list[str] = []
    for item in raw:
        resolved = alias_map.get(_key(item), str(item))
        if resolved not in migrated:
            migrated.append(resolved)
    return json.dumps(migrated, ensure_ascii=False)
