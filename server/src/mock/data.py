"""Mock data for demo mode - matches frontend mock/data.ts"""

# Mock Pets
MOCK_PETS = [
    {
        "id": "pet-001",
        "name": "小白",
        "type": "cat",
        "species": "英国短毛猫",
        "birth_date": "2022-03-15",
        "contract_date": "2022-05-01",
        "gender": "male",
        "avatar_url": "/defaults/cat-avatar.jpg",
        "cover_url": "/defaults/cat-cover.jpg",
        "notes": "很乖的蓝猫，喜欢睡觉",
    },
    {
        "id": "pet-002",
        "name": "旺财",
        "type": "dog",
        "species": "金毛寻回犬",
        "birth_date": "2021-08-20",
        "contract_date": "2021-10-15",
        "gender": "male",
        "avatar_url": "/defaults/dog-avatar.jpg",
        "cover_url": "/defaults/dog-cover.jpg",
        "notes": "活泼好动，喜欢散步",
    },
    {
        "id": "pet-003",
        "name": "小花",
        "type": "cat",
        "species": "布偶猫",
        "birth_date": "2023-01-10",
        "contract_date": "2023-03-01",
        "gender": "female",
        "avatar_url": "/defaults/cat-avatar.jpg",
        "cover_url": "/defaults/cat-cover.jpg",
        "notes": "粘人的小公主",
    },
]

# Mock Weight Records
MOCK_WEIGHTS = {
    "pet-001": [
        {
            "id": "w1",
            "weight": 4.8,
            "unit": "kg",
            "date": "2026-06-20T09:30:00",
            "notes": "比上次重了",
        },
        {"id": "w2", "weight": 4.7, "unit": "kg", "date": "2026-06-10T10:00:00"},
        {"id": "w3", "weight": 4.5, "unit": "kg", "date": "2026-05-18T08:15:00"},
        {"id": "w4", "weight": 4.4, "unit": "kg", "date": "2026-05-05T09:00:00"},
        {"id": "w5", "weight": 4.3, "unit": "kg", "date": "2026-04-22T10:30:00"},
        {"id": "w6", "weight": 4.2, "unit": "kg", "date": "2026-04-10T08:45:00"},
        {"id": "w7", "weight": 4.1, "unit": "kg", "date": "2026-03-15T09:15:00"},
        {"id": "w8", "weight": 4.0, "unit": "kg", "date": "2026-03-01T10:00:00"},
    ],
    "pet-002": [
        {
            "id": "w1",
            "weight": 29.0,
            "unit": "kg",
            "date": "2026-06-18T08:00:00",
            "notes": "需要减肥",
        },
        {"id": "w2", "weight": 28.8, "unit": "kg", "date": "2026-06-05T08:30:00"},
        {"id": "w3", "weight": 28.5, "unit": "kg", "date": "2026-05-20T09:00:00"},
        {"id": "w4", "weight": 28.2, "unit": "kg", "date": "2026-05-08T08:15:00"},
        {"id": "w5", "weight": 27.8, "unit": "kg", "date": "2026-04-25T09:00:00"},
    ],
    "pet-003": [
        {"id": "w1", "weight": 3.9, "unit": "kg", "date": "2026-06-22T10:00:00"},
        {
            "id": "w2",
            "weight": 4.0,
            "unit": "kg",
            "date": "2026-06-08T09:30:00",
            "notes": "绝育后体重回升",
        },
        {"id": "w3", "weight": 3.8, "unit": "kg", "date": "2026-05-25T08:00:00"},
        {"id": "w4", "weight": 3.7, "unit": "kg", "date": "2026-05-10T09:00:00"},
    ],
}

# Mock Expense Records
MOCK_EXPENSES = {
    "pet-001": [
        {
            "id": "e1",
            "amount": 120.0,
            "category": "food",
            "date": "2026-06-20",
            "notes": "猫粮",
        },
        {
            "id": "e2",
            "amount": 280.0,
            "category": "medical",
            "date": "2026-06-15",
            "notes": "疫苗接种",
        },
        {
            "id": "e3",
            "amount": 80.0,
            "category": "grooming",
            "date": "2026-06-10",
            "notes": "洗澡美容",
        },
        {
            "id": "e4",
            "amount": 45.0,
            "category": "toys",
            "date": "2026-06-05",
            "notes": "逗猫棒",
        },
        {
            "id": "e5",
            "amount": 60.0,
            "category": "supplies",
            "date": "2026-05-28",
            "notes": "猫砂",
        },
        {
            "id": "e6",
            "amount": 150.0,
            "category": "food",
            "date": "2026-05-20",
            "notes": "罐头",
        },
        {
            "id": "e7",
            "amount": 35.0,
            "category": "supplies",
            "date": "2026-05-15",
            "notes": "猫碗",
        },
    ],
    "pet-002": [
        {
            "id": "e1",
            "amount": 200.0,
            "category": "food",
            "date": "2026-06-18",
            "notes": "狗粮",
        },
        {
            "id": "e2",
            "amount": 500.0,
            "category": "medical",
            "date": "2026-06-12",
            "notes": "洗牙",
        },
        {
            "id": "e3",
            "amount": 100.0,
            "category": "grooming",
            "date": "2026-06-08",
            "notes": "美容",
        },
        {
            "id": "e4",
            "amount": 80.0,
            "category": "toys",
            "date": "2026-06-01",
            "notes": "飞盘",
        },
        {
            "id": "e5",
            "amount": 150.0,
            "category": "food",
            "date": "2026-05-25",
            "notes": "零食",
        },
    ],
    "pet-003": [
        {
            "id": "e1",
            "amount": 100.0,
            "category": "food",
            "date": "2026-06-22",
            "notes": "猫粮",
        },
        {
            "id": "e2",
            "amount": 200.0,
            "category": "medical",
            "date": "2026-06-15",
            "notes": "绝育手术",
        },
        {
            "id": "e3",
            "amount": 60.0,
            "category": "grooming",
            "date": "2026-06-10",
            "notes": "洗澡",
        },
        {
            "id": "e4",
            "amount": 30.0,
            "category": "toys",
            "date": "2026-06-05",
            "notes": "毛线球",
        },
    ],
}

# Mock Event Records
MOCK_EVENTS = {
    "pet-001": [
        {
            "id": "e1",
            "date": "2026-06-15T14:00:00",
            "record_type": "vaccination",
            "description": "狂犬疫苗接种",
            "event_category": "normal",
        },
        {
            "id": "e2",
            "date": "2026-06-05T10:00:00",
            "record_type": "checkup",
            "description": "年度体检，一切正常",
            "event_category": "normal",
        },
        {
            "id": "e3",
            "date": "2026-05-20T15:30:00",
            "record_type": "deworming",
            "description": "体内驱虫",
            "event_category": "normal",
        },
        {
            "id": "e4",
            "date": "2026-05-10T11:00:00",
            "record_type": "grooming",
            "description": "洗澡美容",
            "event_category": "normal",
        },
        {
            "id": "e5",
            "date": "2026-04-28T09:00:00",
            "record_type": "profile_change",
            "description": "修改了昵称",
            "event_category": "system",
        },
        {
            "id": "e6",
            "date": "2026-04-15T11:00:00",
            "record_type": "deworming",
            "description": "体外驱虫",
            "event_category": "normal",
        },
        {
            "id": "e7",
            "date": "2026-04-05T14:00:00",
            "record_type": "training",
            "description": "学会了握手",
            "event_category": "normal",
        },
    ],
    "pet-002": [
        {
            "id": "e1",
            "date": "2026-06-12T09:00:00",
            "record_type": "vaccination",
            "description": "细小病毒疫苗",
            "event_category": "normal",
        },
        {
            "id": "e2",
            "date": "2026-06-08T14:30:00",
            "record_type": "checkup",
            "description": "洗牙，发现轻微牙结石",
            "event_category": "normal",
        },
        {
            "id": "e3",
            "date": "2026-05-25T10:00:00",
            "record_type": "illness",
            "description": "轻微拉肚子，开了益生菌",
            "event_category": "normal",
        },
        {
            "id": "e4",
            "date": "2026-05-15T16:00:00",
            "record_type": "training",
            "description": "学会了接飞盘",
            "event_category": "normal",
        },
        {
            "id": "e5",
            "date": "2026-05-10T11:00:00",
            "record_type": "deworming",
            "description": "体内外驱虫",
            "event_category": "normal",
        },
    ],
    "pet-003": [
        {
            "id": "e1",
            "date": "2026-06-20T10:00:00",
            "record_type": "vaccination",
            "description": "猫三联疫苗",
            "event_category": "normal",
        },
        {
            "id": "e2",
            "date": "2026-06-10T14:00:00",
            "record_type": "checkup",
            "description": "绝育手术",
            "event_category": "normal",
        },
        {
            "id": "e3",
            "date": "2026-05-28T09:00:00",
            "record_type": "deworming",
            "description": "体外驱虫",
            "event_category": "normal",
        },
        {
            "id": "e4",
            "date": "2026-05-15T11:00:00",
            "record_type": "grooming",
            "description": "洗澡美容",
            "event_category": "normal",
        },
    ],
}

# Mock Photo Records
MOCK_PHOTOS = {
    "pet-001": [
        {
            "id": "p1",
            "name": "小白睡觉",
            "url": "https://picsum.photos/seed/p1/400/300",
            "type": "image",
            "tags": ["日常", "睡觉"],
        },
        {
            "id": "p2",
            "name": "小白玩耍",
            "url": "https://picsum.photos/seed/p2/400/300",
            "type": "image",
            "tags": ["日常", "玩耍"],
        },
        {
            "id": "p3",
            "name": "小白体检",
            "url": "https://picsum.photos/seed/p3/400/300",
            "type": "image",
            "tags": ["医疗", "体检"],
        },
    ],
    "pet-002": [
        {
            "id": "p1",
            "name": "旺财散步",
            "url": "https://picsum.photos/seed/p4/400/300",
            "type": "image",
            "tags": ["日常", "散步"],
        },
        {
            "id": "p2",
            "name": "旺财接飞盘",
            "url": "https://picsum.photos/seed/p5/400/300",
            "type": "image",
            "tags": ["玩耍", "运动"],
        },
    ],
    "pet-003": [
        {
            "id": "p1",
            "name": "小花晒太阳",
            "url": "https://picsum.photos/seed/p6/400/300",
            "type": "image",
            "tags": ["日常", "休息"],
        },
        {
            "id": "p2",
            "name": "小花美容",
            "url": "https://picsum.photos/seed/p7/400/300",
            "type": "image",
            "tags": ["美容"],
        },
    ],
}


def get_mock_pets(user_id: str) -> list:
    """Get mock pets for a user."""
    return MOCK_PETS


def get_mock_pet(pet_id: str, user_id: str) -> dict | None:
    """Get a specific mock pet."""
    for pet in MOCK_PETS:
        if pet["id"] == pet_id:
            return pet
    return None


def get_mock_weights(pet_id: str, user_id: str, limit: int = 10) -> list:
    """Get mock weight records for a pet."""
    weights = MOCK_WEIGHTS.get(pet_id, [])
    return weights[:limit]


def get_mock_expenses(pet_id: str, user_id: str, limit: int = 10) -> list:
    """Get mock expense records for a pet."""
    expenses = MOCK_EXPENSES.get(pet_id, [])
    return expenses[:limit]


def get_mock_events(pet_id: str, user_id: str, limit: int = 10) -> list:
    """Get mock event records for a pet."""
    events = MOCK_EVENTS.get(pet_id, [])
    return events[:limit]


def get_mock_photos(pet_id: str, user_id: str, limit: int = 10) -> list:
    """Get mock photo records for a pet."""
    photos = MOCK_PHOTOS.get(pet_id, [])
    return photos[:limit]


def get_mock_pet_stats(pet_id: str, user_id: str) -> dict:
    """Get mock pet statistics."""
    pet = get_mock_pet(pet_id, user_id)
    if not pet:
        return {"error": "Pet not found"}

    return {
        "pet_name": pet["name"],
        "weight_records": len(MOCK_WEIGHTS.get(pet_id, [])),
        "expense_records": len(MOCK_EXPENSES.get(pet_id, [])),
        "event_records": len(MOCK_EVENTS.get(pet_id, [])),
        "photos": len(MOCK_PHOTOS.get(pet_id, [])),
    }


def search_mock(pet_id: str, user_id: str, query: str) -> list:
    """Search across all mock records."""
    results = []

    # Search weights
    for w in MOCK_WEIGHTS.get(pet_id, []):
        if query.lower() in str(w.get("notes", "")).lower():
            results.append(
                {
                    "type": "weight",
                    "id": w["id"],
                    "date": w["date"],
                    "summary": f"{w['weight']}{w['unit']}",
                }
            )

    # Search expenses
    for e in MOCK_EXPENSES.get(pet_id, []):
        if (
            query.lower() in str(e.get("notes", "")).lower()
            or query.lower() in e.get("category", "").lower()
        ):
            results.append(
                {
                    "type": "expense",
                    "id": e["id"],
                    "date": e["date"],
                    "summary": f"{e['category']} ¥{e['amount']}",
                }
            )

    # Search events
    for e in MOCK_EVENTS.get(pet_id, []):
        if query.lower() in e.get("description", "").lower():
            results.append(
                {
                    "type": "event",
                    "id": e["id"],
                    "date": e["date"],
                    "summary": e["description"],
                }
            )

    return results[:20]
