from fastapi.testclient import TestClient

from src.config import settings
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
    fixed_tags = {item["id"]: item for item in config["record_categories"]["photo_tags"]}
    assert "体重记录" in fixed_tags["weight"]["aliases"]
    assert "花费记录" in fixed_tags["expense"]["aliases"]
    assert "事件记录" in fixed_tags["event"]["aliases"]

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


def test_pet_config_history_rollback_and_avatar_override(tmp_path, monkeypatch):
    monkeypatch.setattr(settings, "DATA_DIR", tmp_path)
    client = TestClient(app)
    admin_headers = _register(client, "avataradmin", "avataradmin@example.com")
    user_headers = _register(client, "avataruser", "avataruser@example.com")
    other_headers = _register(client, "avatarother", "avatarother@example.com")

    initial = client.get("/api/v1/pet-config").json()
    global_upload = client.post(
        "/api/v1/pet-config/avatars",
        headers=admin_headers,
        data={"name": "全局小鸟"},
        files={"file": ("bird.png", b"png-global", "image/png")},
    )
    assert global_upload.status_code == 200, global_upload.text
    global_config = global_upload.json()
    assert global_config["version"] > initial["version"]
    assert any(item["name"] == "全局小鸟" for item in global_config["avatar_presets"])

    account_upload = client.post(
        "/api/v1/pet-config/me/avatars",
        headers=user_headers,
        data={"name": "我的小鸟"},
        files={"file": ("mine.webp", b"webp-account", "image/webp")},
    )
    assert account_upload.status_code == 200, account_upload.text
    user_effective = client.get(
        "/api/v1/pet-config/effective", headers=user_headers
    ).json()
    other_effective = client.get(
        "/api/v1/pet-config/effective", headers=other_headers
    ).json()
    assert any(item["name"] == "我的小鸟" for item in user_effective["avatar_presets"])
    assert not any(item["name"] == "我的小鸟" for item in other_effective["avatar_presets"])
    assert any(item["name"] == "全局小鸟" for item in other_effective["avatar_presets"])

    history = client.get("/api/v1/pet-config/history", headers=admin_headers)
    assert history.status_code == 200
    assert history.json()[0]["version"] == global_config["version"]
    rollback = client.post(
        f"/api/v1/pet-config/history/{initial['version']}/rollback",
        headers=admin_headers,
    )
    assert rollback.status_code == 200, rollback.text
    assert rollback.json()["version"] > global_config["version"]
    assert not any(
        item["name"] == "全局小鸟" for item in rollback.json()["avatar_presets"]
    )
