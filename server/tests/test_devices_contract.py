from fastapi.testclient import TestClient

from src.main import app


def _auth_headers(client: TestClient) -> dict[str, str]:
    client.post(
        "/api/v1/auth/register",
        json={
            "username": "deviceuser",
            "email": "device@example.com",
            "password": "test123456",
        },
    )
    response = client.post(
        "/api/v1/auth/login",
        json={"username": "deviceuser", "password": "test123456"},
    )
    return {"Authorization": f"Bearer {response.json()['access_token']}"}


def test_devices_register_heartbeat_revoke_contract():
    client = TestClient(app)
    headers = _auth_headers(client)

    register_response = client.post(
        "/api/v1/devices",
        headers=headers,
        json={
            "name": "Chrome",
            "platform": "web",
            "app_version": "1.0.0",
            "os_version": "macOS",
            "device_model": "Mac",
        },
    )

    assert register_response.status_code == 200
    device = register_response.json()
    assert device["name"] == "Chrome"
    assert device["platform"] == "web"
    assert device["is_online"] is True

    heartbeat_response = client.post(
        f"/api/v1/devices/{device['id']}/heartbeat",
        headers=headers,
    )
    assert heartbeat_response.status_code == 200
    assert heartbeat_response.json() == {"status": "ok"}
    assert client.get("/api/v1/devices", headers=headers).json()["items"][0]["app_version"] == "1.0.0"

    updated = client.post(
        f"/api/v1/devices/{device['id']}/heartbeat", headers=headers,
        json={"app_version": "2.0.0+1"},
    )
    assert updated.status_code == 200
    # Missing metadata and oversized reports cannot erase/overwrite the real version.
    assert client.post(f"/api/v1/devices/{device['id']}/heartbeat", headers=headers).status_code == 200
    assert client.post(f"/api/v1/devices/{device['id']}/heartbeat", headers=headers,
                       json={"app_version": "x" * 21}).status_code == 422
    assert client.post("/api/v1/devices", headers=headers,
                       json={"name": "Chrome", "platform": "web"}).json()["id"] == device["id"]
    assert client.get("/api/v1/devices", headers=headers).json()["items"][0]["app_version"] == "2.0.0+1"
    # Existing authorization remains scoped to the owner even with metadata.
    other = client.post("/api/v1/auth/register", json={"username": "otherdevice", "email": "otherdevice@example.com", "password": "test123456"})
    assert other.status_code == 200
    other_headers = {"Authorization": f"Bearer {other.json()['access_token']}"}
    assert client.post(f"/api/v1/devices/{device['id']}/heartbeat", headers=other_headers,
                       json={"app_version": "9.9.9"}).status_code == 404
    assert client.get("/api/v1/devices", headers=headers).json()["items"][0]["app_version"] == "2.0.0+1"

    revoke_response = client.post(
        f"/api/v1/devices/{device['id']}/revoke",
        headers=headers,
    )
    assert revoke_response.status_code == 200
    assert revoke_response.json() == {
        "status": "revoked",
        "device_id": device["id"],
    }

    list_response = client.get("/api/v1/devices", headers=headers)
    assert list_response.status_code == 200
    assert list_response.json()["items"] == []
