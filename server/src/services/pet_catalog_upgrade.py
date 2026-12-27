"""Explicit additive built-in catalog upgrade; never mutates deployed snapshots in place."""
from __future__ import annotations

from copy import deepcopy
from typing import Any

from ..defaults.pet_config import DEFAULT_PET_CONFIG

# IDs in historical built-in revision 1 are migration evidence, not a second catalog.
# If an administrator removed one, revision 2 must not silently reintroduce it.
_REV1_IDS = {
    "breeds": {"budgerigar", "cockatiel", "sun_conure", "african_grey",
               "british_shorthair", "golden_retriever"},
    "colors": {"green", "blue", "yellow", "white", "normalGrey", "lutino",
               "pied", "red", "golden", "cream"},
}


def preview_catalog_upgrade(current: dict[str, Any]) -> tuple[dict[str, Any], dict[str, Any]]:
    """Return proposed config plus audit summary; preserve all admin-edited rows.

    New breeds with a missing parent type are skipped instead of resurrecting a
    deliberately removed type. New breed IDs are skipped if a legacy alias or
    label already identifies an administrator-managed item. Skip conflicts are
    visible and require manual resolution; this does not rewrite pet records.
    """
    proposed = deepcopy(current)
    source_revision = int(current.get("catalog_revision") or 1)
    target_revision = int(DEFAULT_PET_CONFIG["catalog_revision"])
    summary: dict[str, Any] = {
        "current_version": current.get("version", 1),
        "from_catalog_revision": source_revision,
        "to_catalog_revision": target_revision,
        "available": source_revision < target_revision,
        "added": {"breeds": [], "colors": [], "record_categories": {"expense": [], "event": []}},
        "skipped": [],
    }
    if not summary["available"]:
        return proposed, summary
    if source_revision != 1 or target_revision != 2:
        # Every future upgrade requires explicit migration logic.
        summary["available"] = False
        summary["skipped"].append({"reason": "unsupported_catalog_revision"})
        return proposed, summary
    parents = {item["id"] for item in current.get("types", [])}
    for group in ("colors", "breeds"):
        existing = proposed.setdefault(group, [])
        ids = {item["id"] for item in existing}
        known_names = {(item.get("type"), name) for item in existing
                       for name in (item.get("label"), *(item.get("aliases") or [])) if name}
        for item in DEFAULT_PET_CONFIG[group]:
            item_id = item["id"]
            if item_id in _REV1_IDS[group] or item_id in ids:
                continue
            if group == "breeds" and item["type"] not in parents:
                summary["skipped"].append({"group": group, "id": item_id,
                                           "reason": "missing_parent_type"})
                continue
            if group == "breeds":
                available_colors = {color["id"] for color in proposed.get("colors", [])}
                if not set(item.get("colors", [])).issubset(available_colors):
                    summary["skipped"].append({"group": group, "id": item_id,
                                               "reason": "missing_color_reference"})
                    continue
            keys = {(item.get("type"), value) for value in
                    (item.get("label"), *(item.get("aliases") or [])) if value}
            if known_names.intersection(keys):
                summary["skipped"].append({"group": group, "id": item_id,
                                           "reason": "existing_label_or_alias"})
                continue
            existing.append(deepcopy(item))
            ids.add(item_id)
            known_names.update(keys)
            summary["added"][group].append(item_id)
    # Restore only categories newly introduced in this revision. Never resurrect
    # older category IDs removed by an administrator, and never collide with an alias.
    additions = {
        "expense": {"supplement", "wing_clipping"},
        "event": {"wing_clipping", "nail_trimming", "beak_care", "feather_care", "illness", "medication"},
    }
    groups = proposed.setdefault("record_categories", {})
    for group, new_ids in additions.items():
        existing = groups.setdefault(group, [])
        known = {value for item in existing for value in (item.get("id"), *(item.get("aliases") or [])) if value}
        labels = {item.get("label") for item in existing}
        for item in DEFAULT_PET_CONFIG["record_categories"][group]:
            if item["id"] not in new_ids or item["id"] in known:
                continue
            if item["label"] in labels:
                summary["skipped"].append({"group": group, "id": item["id"], "reason": "existing_label_or_alias"})
                continue
            existing.append(deepcopy(item))
            known.add(item["id"])
            labels.add(item["label"])
            summary["added"]["record_categories"][group].append(item["id"])
    proposed["catalog_revision"] = target_revision
    return proposed, summary
