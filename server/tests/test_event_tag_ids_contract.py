from fastapi.testclient import TestClient

from src.main import app


def _headers(client: TestClient) -> dict[str, str]:
    client.post(
        "/api/v1/auth/register",
        json={"username": "event_tags", "email": "event_tags@example.com", "password": "test123456"},
    )
    response = client.post(
        "/api/v1/auth/login",
        json={"username": "event_tags", "password": "test123456"},
    )
    return {"Authorization": f"Bearer {response.json()['access_token']}"}


def test_event_tag_ids_round_trip_without_changing_record_type():
    client = TestClient(app)
    headers = _headers(client)
    pet = client.post(
        "/api/v1/pets",
        headers=headers,
        json={"name": "Kiwi", "type": "parrot", "species": "cockatiel"},
    )
    assert pet.status_code == 200
    pet_id = pet.json()["id"]

    created = client.post(
        f"/api/v1/pets/{pet_id}/events",
        headers=headers,
        json={
            "record_type": "checkup",
            "description": "Annual visit",
            "date": "2026-07-12",
            "tag_ids": ["tag-a", "tag-b"],
        },
    )
    assert created.status_code == 200
    assert created.json()["record_type"] == "checkup"
    assert created.json()["tag_ids"] == ["tag-a", "tag-b"]

    updated = client.put(
        f"/api/v1/pets/{pet_id}/events/{created.json()['id']}",
        headers=headers,
        json={"tag_ids": ["tag-c"]},
    )
    assert updated.status_code == 200
    assert updated.json()["record_type"] == "checkup"
    assert updated.json()["tag_ids"] == ["tag-c"]

    fetched = client.get(
        f"/api/v1/pets/{pet_id}/events/{created.json()['id']}", headers=headers
    )
    assert fetched.json()["tag_ids"] == ["tag-c"]
