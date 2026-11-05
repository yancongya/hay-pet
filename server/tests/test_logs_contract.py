from datetime import datetime, timezone

from fastapi.testclient import TestClient

from src.main import app


def _register(client: TestClient, username: str) -> dict[str, str]:
    response = client.post(
        "/api/v1/auth/register",
        json={
            "username": username,
            "email": f"{username}@example.com",
            "password": "test123456",
        },
    )
    return {"Authorization": f"Bearer {response.json()['access_token']}"}


def test_unified_logs_merge_system_and_sync_with_account_isolation():
    client = TestClient(app)
    headers = _register(client, "logs_owner")
    other = _register(client, "logs_other")
    pet = client.post(
        "/api/v1/pets", headers=headers, json={"name": "小绿", "type": "parrot"}
    ).json()
    client.post(
        f"/api/v1/pets/{pet['id']}/events",
        headers=headers,
        json={
            "record_type": "settings_change",
            "description": "修改体重单位",
            "date": "2026-07-13T10:00:00",
        },
    )
    client.post(
        "/api/v1/sync/push",
        headers=headers,
        json={
            "changes": [
                {
                    "entity_type": "settings",
                    "entity_id": "appearance",
                    "action": "update",
                    "data": {"theme": "dark"},
                    "device_id": "web-a",
                    "updated_at": datetime.now(timezone.utc).isoformat(),
                }
            ]
        },
    )

    response = client.get("/api/v1/logs", headers=headers)
    assert response.status_code == 200
    body = response.json()
    assert body["counts"]["system"] == 1
    assert body["counts"]["sync"] == 3
    assert {item["title"] for item in body["items"] if item["category"] == "sync"} == {
        "pet create", "event create", "settings update",
    }
    assert {item["category"] for item in body["items"]} == {"system", "sync"}

    system_only = client.get("/api/v1/logs?category=system", headers=headers).json()
    assert len(system_only["items"]) == 1
    assert system_only["items"][0]["title"] == "修改体重单位"
    assert client.get("/api/v1/logs", headers=other).json()["total"] == 0

