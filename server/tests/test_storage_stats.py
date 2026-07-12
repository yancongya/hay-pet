from fastapi.testclient import TestClient

from src.main import app


def _register(client: TestClient, username: str) -> tuple[dict, dict]:
    response = client.post(
        "/api/v1/auth/register",
        json={
            "username": username,
            "email": f"{username}@example.com",
            "password": "test123456",
        },
    )
    body = response.json()
    return {"Authorization": f"Bearer {body['access_token']}"}, body["user"]


def test_storage_stats_are_pet_and_account_scoped():
    client = TestClient(app)
    headers, _ = _register(client, "storage_admin")
    pet = client.post(
        "/api/v1/pets", headers=headers, json={"name": "小绿", "type": "parrot"}
    ).json()
    client.post(
        f"/api/v1/pets/{pet['id']}/weights",
        headers=headers,
        json={"weight": 43, "unit": "g", "date": "2026-07-12"},
    )
    uploaded = client.post(
        f"/api/v1/pets/{pet['id']}/media/upload",
        headers=headers,
        files={"file": ("lesson.mp3", b"123456789", "audio/mpeg")},
    ).json()
    client.post(
        f"/api/v1/pets/{pet['id']}/photos",
        headers=headers,
        json={
            "name": uploaded["name"],
            "url": uploaded["url"],
            "type": "audio",
            "size_bytes": uploaded["size_bytes"],
            "storage_key": uploaded["storage_key"],
        },
    )

    response = client.get("/api/v1/storage/me", headers=headers)
    assert response.status_code == 200
    stats = response.json()
    assert stats["pet_count"] == 1
    assert stats["record_count"] == 1
    assert stats["media_bytes"] == 9
    assert stats["total_bytes"] > stats["media_bytes"]
    assert "latest_sync_at" in stats
    assert stats["pets"][0]["categories"]["weights"]["count"] == 1


def test_admin_storage_stats_require_admin_and_paginate():
    client = TestClient(app)
    admin_headers, _ = _register(client, "stats_admin")
    member_headers, _ = _register(client, "stats_member")

    denied = client.get("/api/v1/admin/storage/accounts", headers=member_headers)
    assert denied.status_code == 403

    response = client.get(
        "/api/v1/admin/storage/accounts?page=1&page_size=1", headers=admin_headers
    )
    assert response.status_code == 200
    body = response.json()
    assert body["page"] == 1
    assert body["page_size"] == 1
    assert body["total"] == 2
    assert len(body["items"]) == 1
    assert "latest_sync_at" in body["items"][0]
