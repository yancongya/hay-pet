from datetime import datetime, timedelta, timezone

from fastapi.testclient import TestClient

from src.main import app


def _auth_headers(client: TestClient, username: str) -> dict[str, str]:
    client.post(
        "/api/v1/auth/register",
        json={
            "username": username,
            "email": f"{username}@example.com",
            "password": "test123456",
        },
    )
    response = client.post(
        "/api/v1/auth/login",
        json={"username": username, "password": "test123456"},
    )
    return {"Authorization": f"Bearer {response.json()['access_token']}"}


def _iso(dt: datetime) -> str:
    return dt.astimezone(timezone.utc).isoformat().replace("+00:00", "Z")


def test_sync_two_device_incremental_pull_and_conflict_contract():
    client = TestClient(app)
    headers = _auth_headers(client, "sync_e2e_user")
    pet_id = client.post("/api/v1/pets", headers=headers,
                         json={"name": "Sync pet", "type": "parrot"}).json()["id"]
    base_time = datetime.now(timezone.utc) - timedelta(minutes=10)

    push_a = client.post(
        "/api/v1/sync/push",
        headers=headers,
        json={
            "changes": [
                {
                    "entity_type": "weight",
                    "entity_id": "weight-1",
                    "action": "update",
                    "data": {
                        "id": "weight-1",
                        "pet_id": pet_id,
                        "weight": 43.0,
                        "unit": "g",
                        "date": "2026-11-03",
                    },
                    "device_id": "device-a",
                    "updated_at": _iso(base_time),
                }
            ]
        },
    )
    assert push_a.status_code == 200
    assert push_a.json()["results"][0]["status"] == "accepted"

    pull_b = client.get("/api/v1/sync/pull?cursor=0", headers=headers)
    assert pull_b.status_code == 200
    pull_b_body = pull_b.json()
    assert pull_b_body["has_more"] is False
    assert [change["entity_type"] for change in pull_b_body["changes"]] == ["pet", "weight"]
    assert pull_b_body["changes"][0]["entity_id"] == pet_id
    assert pull_b_body["changes"][0]["action"] == "create"
    assert pull_b_body["changes"][1]["device_id"] == "device-a"
    assert pull_b_body["changes"][1]["data"]["weight"] == 43.0
    cursor_after_a = pull_b_body["cursor"]

    push_b = client.post(
        "/api/v1/sync/push",
        headers=headers,
        json={
            "changes": [
                {
                    "entity_type": "weight",
                    "entity_id": "weight-1",
                    "action": "update",
                    "data": {
                        "id": "weight-1",
                        "pet_id": pet_id,
                        "weight": 44.0,
                        "unit": "g",
                    },
                    "device_id": "device-b",
                    "updated_at": _iso(base_time + timedelta(minutes=1)),
                }
            ]
        },
    )
    assert push_b.status_code == 200
    assert push_b.json()["results"][0]["status"] == "accepted"

    pull_a = client.get(
        f"/api/v1/sync/pull?cursor={cursor_after_a}",
        headers=headers,
    )
    assert pull_a.status_code == 200
    pull_a_body = pull_a.json()
    assert len(pull_a_body["changes"]) == 1
    assert pull_a_body["changes"][0]["device_id"] == "device-b"
    assert pull_a_body["changes"][0]["data"]["weight"] == 44.0

    stale_push_a = client.post(
        "/api/v1/sync/push",
        headers=headers,
        json={
            "changes": [
                {
                    "entity_type": "weight",
                    "entity_id": "weight-1",
                    "action": "update",
                    "data": {"weight": 42.0},
                    "device_id": "device-a",
                    "updated_at": _iso(base_time - timedelta(minutes=1)),
                }
            ]
        },
    )
    assert stale_push_a.status_code == 200
    assert stale_push_a.json()["results"] == [
        {
            "entity_type": "weight",
            "entity_id": "weight-1",
            "status": "rejected",
            "reason": "older_than_existing",
        }
    ]
    record = client.get(f"/api/v1/pets/{pet_id}/weights/weight-1", headers=headers)
    assert record.status_code == 200
    assert record.json()["weight"] == 44.0
    assert record.json()["date"] == "2026-11-03"


def test_sync_photo_settings_and_system_audit_payload_contract():
    client = TestClient(app)
    headers = _auth_headers(client, "sync_payload_user")
    pet_id = client.post("/api/v1/pets", headers=headers,
                         json={"name": "Audit pet", "type": "parrot"}).json()["id"]
    now = datetime.now(timezone.utc) - timedelta(minutes=5)

    response = client.post(
        "/api/v1/sync/push",
        headers=headers,
        json={
            "changes": [
                {
                    "entity_type": "photo",
                    "entity_id": "photo-1",
                    "action": "update",
                    "data": {
                        "id": "photo-1",
                        "pet_id": pet_id,
                        "name": "远端照片",
                        "url": "https://example.com/photo.jpg",
                        "type": "image",
                        "tags": ["体重记录"],
                    },
                    "device_id": "device-a",
                    "updated_at": _iso(now),
                },
                {
                    "entity_type": "settings",
                    "entity_id": "appearance",
                    "action": "update",
                    "data": {
                        "settings": {
                            "theme": "dark",
                            "showSystemLogs": True,
                        }
                    },
                    "device_id": "device-a",
                    "updated_at": _iso(now + timedelta(seconds=1)),
                },
                {
                    "entity_type": "event",
                    "entity_id": "audit-1",
                    "action": "update",
                    "data": {
                        "id": "audit-1",
                        "pet_id": pet_id,
                        "record_type": "settings_change",
                        "description": "设置更新",
                        "event_category": "system",
                        "date": "2026-11-03",
                    },
                    "device_id": "device-a",
                    "updated_at": _iso(now + timedelta(seconds=2)),
                },
            ]
        },
    )
    assert response.status_code == 200
    assert [item["status"] for item in response.json()["results"]] == [
        "accepted",
        "accepted",
        "accepted",
    ]

    pull = client.get("/api/v1/sync/pull?cursor=0", headers=headers)
    assert pull.status_code == 200
    changes = pull.json()["changes"]

    assert [change["entity_type"] for change in changes] == [
        "pet",
        "photo",
        "settings",
        "event",
    ]
    assert changes[0]["entity_id"] == pet_id
    assert changes[0]["action"] == "create"
    assert changes[1]["data"]["tags"] == ["体重记录"]
    assert changes[2]["data"]["settings"]["theme"] == "dark"
    assert changes[3]["data"]["event_category"] == "system"
