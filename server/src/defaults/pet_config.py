"""Default pet taxonomy/config used before an admin saves a server version."""

from __future__ import annotations

from copy import deepcopy
from datetime import datetime, timezone
from typing import Any


DEFAULT_PET_CONFIG: dict[str, Any] = {
    "schema_version": "1.0.0",
    "version": 1,
    "updated_at": "2026-07-09T00:00:00Z",
    "units": {"weight": "g", "length": "cm", "currency": "CNY"},
    "types": [
        {"id": "parrot", "label": "鹦鹉", "icon": "Bird", "enabled": True},
        {"id": "cat", "label": "猫", "icon": "Cat", "enabled": True},
        {"id": "dog", "label": "狗", "icon": "Dog", "enabled": True},
        {"id": "rabbit", "label": "兔子", "icon": "Rabbit", "enabled": True},
        {"id": "hamster", "label": "仓鼠", "icon": "Mouse", "enabled": True},
        {"id": "fish", "label": "鱼", "icon": "Fish", "enabled": True},
        {"id": "other", "label": "其他", "icon": "PawPrint", "enabled": True},
    ],
    "age_stages": [
        {"id": "baby", "label": "幼鸟/幼年", "max_months": 6},
        {"id": "juvenile", "label": "亚成", "max_months": 12},
        {"id": "adult", "label": "成年", "max_months": 84},
        {"id": "senior", "label": "老年", "max_months": None},
    ],
    "breeds": [
        {
            "id": "budgerigar",
            "type": "parrot",
            "label": "虎皮鹦鹉",
            "size": "small",
            "enabled": True,
            "lifespan_years": {"min": 5, "max": 10, "average": 7},
            "weight_ranges": {
                "baby": {"min": 10, "max": 20, "average": 15},
                "juvenile": {"min": 25, "max": 35, "average": 30},
                "adult": {"min": 30, "max": 40, "average": 35},
                "senior": {"min": 28, "max": 38, "average": 33},
            },
            "monthly_expense": {"min": 50, "max": 150, "average": 100},
            "common_events": ["checkup", "deworming", "bathing"],
            "colors": ["green", "blue", "yellow", "white", "lutino", "albino"],
        },
        {
            "id": "cockatiel",
            "type": "parrot",
            "label": "玄凤鹦鹉",
            "size": "small",
            "enabled": True,
            "lifespan_years": {"min": 15, "max": 25, "average": 20},
            "weight_ranges": {
                "baby": {"min": 15, "max": 25, "average": 20},
                "juvenile": {"min": 60, "max": 80, "average": 70},
                "adult": {"min": 80, "max": 120, "average": 100},
                "senior": {"min": 75, "max": 110, "average": 90},
            },
            "monthly_expense": {"min": 100, "max": 300, "average": 200},
            "common_events": ["checkup", "deworming", "bathing"],
            "colors": ["normalGrey", "lutino", "pied", "pearl", "whiteface"],
        },
        {
            "id": "sun_conure",
            "type": "parrot",
            "label": "小太阳鹦鹉",
            "size": "medium",
            "enabled": True,
            "lifespan_years": {"min": 20, "max": 30, "average": 25},
            "weight_ranges": {
                "baby": {"min": 20, "max": 40, "average": 30},
                "juvenile": {"min": 80, "max": 110, "average": 95},
                "adult": {"min": 100, "max": 130, "average": 120},
                "senior": {"min": 90, "max": 120, "average": 110},
            },
            "monthly_expense": {"min": 150, "max": 400, "average": 250},
            "common_events": ["checkup", "deworming", "bathing"],
            "colors": ["normal", "pineapple", "cinnamon", "turquoise"],
        },
        {
            "id": "african_grey",
            "type": "parrot",
            "label": "非洲灰鹦鹉",
            "size": "large",
            "enabled": True,
            "lifespan_years": {"min": 40, "max": 60, "average": 50},
            "weight_ranges": {
                "baby": {"min": 50, "max": 100, "average": 75},
                "juvenile": {"min": 300, "max": 400, "average": 350},
                "adult": {"min": 400, "max": 500, "average": 450},
                "senior": {"min": 380, "max": 480, "average": 430},
            },
            "monthly_expense": {"min": 300, "max": 800, "average": 500},
            "common_events": ["checkup", "training", "bathing"],
            "colors": ["normalGrey", "red", "pied"],
        },
        {
            "id": "british_shorthair",
            "type": "cat",
            "label": "英国短毛猫",
            "size": "medium",
            "enabled": True,
            "weight_ranges": {
                "adult": {"min": 3500, "max": 7500, "average": 5200}
            },
            "monthly_expense": {"min": 200, "max": 800, "average": 450},
            "common_events": ["checkup", "vaccine", "deworming"],
            "colors": ["blue", "silver", "golden", "white"],
        },
        {
            "id": "golden_retriever",
            "type": "dog",
            "label": "金毛寻回犬",
            "size": "large",
            "enabled": True,
            "weight_ranges": {
                "adult": {"min": 25000, "max": 34000, "average": 30000}
            },
            "monthly_expense": {"min": 500, "max": 1800, "average": 900},
            "common_events": ["checkup", "vaccine", "deworming", "grooming"],
            "colors": ["golden", "cream"],
        },
    ],
    "colors": [
        {"id": "green", "label": "绿色", "hex": "#69a86f"},
        {"id": "blue", "label": "蓝色", "hex": "#5c8edc"},
        {"id": "yellow", "label": "黄色", "hex": "#f2c94c"},
        {"id": "white", "label": "白色", "hex": "#f8f4ea"},
        {"id": "normalGrey", "label": "原始灰", "hex": "#8f8f8f"},
        {"id": "lutino", "label": "黄化", "hex": "#ffe083"},
        {"id": "pied", "label": "派特", "hex": "#d7c5a4"},
        {"id": "red", "label": "红尾", "hex": "#c85252"},
        {"id": "golden", "label": "金色", "hex": "#d49b45"},
        {"id": "cream", "label": "奶油色", "hex": "#eadfc8"},
    ],
    "avatar_presets": [
        {
            "id": "parrot-budgerigar-line",
            "name": "虎皮线稿",
            "asset": "/defaults/bird-avatar-green.svg",
        },
        {
            "id": "parrot-green-badge",
            "name": "绿色圆章",
            "asset": "/defaults/bird-avatar-green.svg",
        },
        {
            "id": "parrot-cockatiel-line",
            "name": "玄凤线稿",
            "asset": "/defaults/bird-avatar-sun.svg",
        },
        {
            "id": "parrot-sun-line",
            "name": "小太阳线稿",
            "asset": "/defaults/bird-avatar-sun.svg",
        },
        {
            "id": "parrot-grey-line",
            "name": "灰鹦线稿",
            "asset": "/defaults/bird-avatar-grey.svg",
        },
        {
            "id": "cat-round-line",
            "name": "猫咪圆章",
            "asset": "/defaults/cat-avatar.jpg",
        },
        {
            "id": "dog-round-line",
            "name": "狗狗圆章",
            "asset": "/defaults/dog-avatar.jpg",
        },
    ],
}


def default_pet_config() -> dict[str, Any]:
    config = deepcopy(DEFAULT_PET_CONFIG)
    config["updated_at"] = datetime.now(timezone.utc).isoformat()
    return config
