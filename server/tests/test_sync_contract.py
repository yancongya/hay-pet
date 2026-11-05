from datetime import datetime, timedelta

from fastapi.testclient import TestClient

from src.main import app


def _auth_headers(client: TestClient) -> dict[str, str]:
    client.post(
        "/api/v1/auth/register",
        json={
            "username": "syncuser",
            "email": "sync@example.com",
            "password": "test123456",
        },
    )
    response = client.post(
        "/api/v1/auth/login",
        json={"username": "syncuser", "password": "test123456"},
    )
    return {"Authorization": f"Bearer {response.json()['access_token']}"}


def test_sync_push_pull_api_v1_contract():
    client = TestClient(app)
    headers = _auth_headers(client)
    pet_response = client.post(
        "/api/v1/pets",
        headers=headers,
        json={"name": "Before", "type": "parrot"},
    )
    assert pet_response.status_code == 200
    pet = pet_response.json()
    pet_id = pet["id"]
    updated_at = datetime.fromisoformat(pet["updated_at"]) + timedelta(milliseconds=1)

    push_response = client.post(
        "/api/v1/sync/push",
        headers=headers,
        json={
            "changes": [
                {
                    "entity_type": "pet",
                    "entity_id": pet_id,
                    "action": "update",
                    "data": {"name": "Kiwi"},
                    "device_id": "web-test",
                    "updated_at": updated_at.isoformat(),
                }
            ]
        },
    )

    assert push_response.status_code == 200
    assert push_response.json()["results"] == [
        {"entity_type": "pet", "entity_id": pet_id, "status": "accepted"}
    ]

    pull_response = client.get("/api/v1/sync/pull?cursor=0", headers=headers)

    assert pull_response.status_code == 200
    body = pull_response.json()
    assert body["cursor"] >= 2
    assert body["has_more"] is False
    assert len(body["changes"]) == 2
    assert [change["action"] for change in body["changes"]] == ["create", "update"]
    assert body["changes"][0]["data"] == pet
    assert all(change["entity_type"] == "pet" and change["entity_id"] == pet_id
               for change in body["changes"])
    persisted = client.get(f"/api/v1/pets/{pet_id}", headers=headers)
    assert persisted.status_code == 200
    snapshot = persisted.json()
    assert snapshot["name"] == "Kiwi"
    assert snapshot["type"] == pet["type"]
    assert snapshot["user_id"] == pet["user_id"]
    assert body["changes"][1]["data"] == snapshot


def test_legacy_sync_prefix_still_works():
    client = TestClient(app)
    headers = _auth_headers(client)

    response = client.get("/sync/pull?cursor=0", headers=headers)

    assert response.status_code == 200
    assert response.json()["changes"] == []
