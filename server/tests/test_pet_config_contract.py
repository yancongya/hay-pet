from fastapi.testclient import TestClient

from src.main import app


def _register(client: TestClient, username: str, email: str) -> dict[str, str]:
    response = client.post(
        "/api/v1/auth/register",
        json={"username": username, "email": email, "password": "test123456"},
    )
    assert response.status_code == 200, response.text
    return {"Authorization": f"Bearer {response.json()['access_token']}"}


def test_pet_config_read_and_admin_update_contract():
    client = TestClient(app)
    admin_headers = _register(client, "configadmin", "configadmin@example.com")
    user_headers = _register(client, "configuser", "configuser@example.com")

    public_response = client.get("/api/v1/pet-config")
    assert public_response.status_code == 200

    read_response = client.get("/api/v1/pet-config", headers=user_headers)
    assert read_response.status_code == 200
    config = read_response.json()
    assert config["schema_version"] == "1.0.0"
    assert config["version"] >= 1
    assert any(item["id"] == "parrot" for item in config["types"])
    assert any(item["id"] == "budgerigar" for item in config["breeds"])
    assert config["avatar_presets"]
    assert all({"id", "name", "asset"}.issubset(item) for item in config["avatar_presets"])
    assert all("type" not in item and "species" not in item for item in config["avatar_presets"])
    assert all("avatar_preset_ids" not in item for item in config["breeds"])
    assert {"expense", "event", "photo_tags"}.issubset(config["record_categories"])
    assert any(item["id"] == "food" for item in config["record_categories"]["expense"])
    assert any(item["id"] == "checkup" for item in config["record_categories"]["event"])
    assert any(
        item["id"] == "weight" and item["fixed"] is True
        for item in config["record_categories"]["photo_tags"]
    )

    forbidden = client.put(
        "/api/v1/pet-config",
        headers=user_headers,
        json={"config": config},
    )
    assert forbidden.status_code == 403

    invalid_config = dict(config)
    invalid_config["record_categories"] = {
        **config["record_categories"],
        "photo_tags": [
            {**config["record_categories"]["photo_tags"][0], "enabled": False}
        ],
    }
    invalid_response = client.put(
        "/api/v1/pet-config",
        headers=admin_headers,
        json={"config": invalid_config},
    )
    assert invalid_response.status_code == 400

    config["types"].append(
        {"id": "turtle", "label": "龟", "icon": "Shell", "enabled": True}
    )
    update_response = client.put(
        "/api/v1/pet-config",
        headers=admin_headers,
        json={"config": config},
    )
    assert update_response.status_code == 200, update_response.text
    updated = update_response.json()
    assert updated["version"] == config["version"] + 1
    assert any(item["id"] == "turtle" for item in updated["types"])

    reread_response = client.get("/api/v1/pet-config", headers=user_headers)
    assert reread_response.status_code == 200
    assert reread_response.json()["version"] == updated["version"]
