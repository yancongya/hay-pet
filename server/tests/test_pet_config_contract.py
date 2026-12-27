from fastapi.testclient import TestClient
import io
from PIL import Image

from src.config import settings
from src.main import app


def _image_bytes(format: str) -> bytes:
    buffer = io.BytesIO()
    Image.new("RGB", (16, 16), "green").save(buffer, format)
    return buffer.getvalue()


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
    assert config["catalog_revision"] >= 2
    assert len(config["breeds"]) == 45
    assert len(config["colors"]) == 33
    assert len(config["avatar_presets"]) == 7
    color_ids = {item["id"] for item in config["colors"]}
    assert all(set(breed.get("colors", [])) <= color_ids for breed in config["breeds"])
    ragdoll = next(item for item in config["breeds"] if item["id"] == "ragdoll")
    assert "布偶猫" in ragdoll["aliases"]
    assert not ragdoll.get("weight_ranges")  # unknown standards stay unknown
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
        files={"file": ("bird.png", _image_bytes("PNG"), "image/png")},
    )
    assert global_upload.status_code == 200, global_upload.text
    global_config = global_upload.json()
    assert global_config["version"] > initial["version"]
    assert any(item["name"] == "全局小鸟" for item in global_config["avatar_presets"])

    account_upload = client.post(
        "/api/v1/pet-config/me/avatars",
        headers=user_headers,
        data={"name": "我的小鸟"},
        files={"file": ("mine.webp", _image_bytes("WEBP"), "image/webp")},
    )
    assert account_upload.status_code == 200, account_upload.text
    user_effective = client.get(
        "/api/v1/pet-config/effective", headers=user_headers
    ).json()
    other_effective = client.get(
        "/api/v1/pet-config/effective", headers=other_headers
    ).json()
    assert user_effective["account_override_version"] == 1
    assert other_effective["account_override_version"] == 0
    assert user_effective["version"] == other_effective["version"] == global_config["version"]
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



def test_catalog_upgrade_is_explicit_additive_and_preserves_old_snapshots():
    from src.database import get_db
    from src.defaults.pet_config import default_pet_config
    from src.models.pet_config import PetConfigVersion

    client = TestClient(app)
    admin = _register(client, "upgradeadmin", "upgradeadmin@example.com")
    ordinary = _register(client, "upgradeuser", "upgradeuser@example.com")
    legacy = default_pet_config()
    legacy["version"] = 7
    legacy.pop("catalog_revision")
    legacy["types"] = [item for item in legacy["types"] if item["id"] != "fish"]
    legacy["breeds"] = [item for item in legacy["breeds"] if item["id"] in {
        "budgerigar", "cockatiel", "sun_conure", "african_grey", "british_shorthair", "golden_retriever",
    }]
    legacy["colors"] = [item for item in legacy["colors"] if item["id"] in {
        "green", "blue", "yellow", "white", "normalGrey", "lutino", "pied", "red", "golden", "cream",
    }]
    legacy["record_categories"]["expense"] = [item for item in legacy["record_categories"]["expense"] if item["id"] not in {"supplement", "wing_clipping"}]
    legacy["record_categories"]["event"] = [item for item in legacy["record_categories"]["event"] if item["id"] not in {"wing_clipping", "nail_trimming", "beak_care", "feather_care", "illness", "medication"}]
    legacy["record_categories"]["expense"].append({"id": "supplement", "label": "自定义补充剂", "icon": "Pill", "color": "#112233", "sort": 60, "enabled": True, "aliases": []})
    legacy["breeds"][0]["label"] = "管理员自定义虎皮"
    legacy["breeds"][0]["weight_ranges"]["adult"]["average"] = 37
    legacy["breeds"].append({"id": "custom_ragdoll", "type": "cat", "label": "布偶猫", "enabled": True})
    legacy["avatar_presets"].append({"id": "custom_avatar", "name": "管理员头像", "asset": "/defaults/bird-avatar-green.svg"})
    generator = app.dependency_overrides[get_db]()
    db = next(generator)
    try:
        db.add(PetConfigVersion(version=7, config_json=legacy))
        db.commit()
    finally:
        generator.close()

    assert client.get("/api/v1/pet-config").json()["catalog_revision"] == 1
    assert client.get("/api/v1/pet-config/catalog-upgrade", headers=ordinary).status_code == 403
    preview = client.get("/api/v1/pet-config/catalog-upgrade", headers=admin)
    assert preview.status_code == 200, preview.text
    plan = preview.json()
    assert plan["available"] is True and plan["current_version"] == 7
    assert "ragdoll" not in plan["added"]["breeds"]
    assert any(item["id"] == "ragdoll" and item["reason"] == "existing_label_or_alias" for item in plan["skipped"])
    assert any(item["id"] == "goldfish" and item["reason"] == "missing_parent_type" for item in plan["skipped"])
    assert client.get("/api/v1/pet-config").json()["version"] == 7
    payload = {"expected_version": 7, "target_catalog_revision": 2}
    assert client.post("/api/v1/pet-config/catalog-upgrade", headers=ordinary, json=payload).status_code == 403
    assert client.post("/api/v1/pet-config/catalog-upgrade", headers=admin, json={**payload, "expected_version": 6}).status_code == 409
    applied = client.post("/api/v1/pet-config/catalog-upgrade", headers=admin, json=payload)
    assert applied.status_code == 200, applied.text
    updated = applied.json()["config"]
    assert updated["catalog_revision"] == 2 and updated["version"] == 8
    assert next(item for item in updated["breeds"] if item["id"] == "budgerigar")["weight_ranges"]["adult"]["average"] == 37
    assert any(item["label"] == "管理员自定义虎皮" for item in updated["breeds"])
    assert any(item["id"] == "custom_avatar" for item in updated["avatar_presets"])
    assert not any(item["id"] == "fish" for item in updated["types"])
    assert not any(item["id"] == "goldfish" for item in updated["breeds"])
    assert "wing_clipping" in plan["added"]["record_categories"]["expense"]
    assert "medication" in plan["added"]["record_categories"]["event"]
    assert next(item for item in updated["record_categories"]["expense"] if item["id"] == "supplement")["label"] == "自定义补充剂"
    assert client.get("/api/v1/pet-config/history/7", headers=admin).json() == legacy
    assert client.post("/api/v1/pet-config/catalog-upgrade", headers=admin, json=payload).status_code == 409
    stale = client.put("/api/v1/pet-config", headers=admin, json={"config": updated, "expected_version": 7})
    assert stale.status_code == 409
    assert client.get("/api/v1/pet-config/effective", headers=ordinary).json()["version"] == 8



def test_private_avatar_rename_order_retire_restore_and_stale_guard(tmp_path, monkeypatch):
    monkeypatch.setattr(settings, "DATA_DIR", tmp_path)
    client = TestClient(app)
    owner = _register(client, "avatarpatchowner", "avatarpatchowner@example.com")
    other = _register(client, "avatarpatchother", "avatarpatchother@example.com")
    upload = client.post("/api/v1/pet-config/me/avatars", headers=owner,
                         data={"name": "第一张"}, files={"file": ("avatar.png", _image_bytes("PNG"), "image/png")})
    assert upload.status_code == 200
    data = upload.json()
    preset = data["account_avatar_presets"][0]
    path = "/api/v1/pet-config/me/avatars/" + preset["id"]
    assert data["account_override_version"] == 1
    assert client.patch(path, headers=other, json={"expected_version": 1, "name": "foreign"}).status_code == 404
    assert client.patch(path, headers=owner, json={"expected_version": 1, "asset": "/forbidden"}).status_code == 422
    changed = client.patch(path, headers=owner, json={"expected_version": 1, "name": " 已重命名 ", "sort": 5})
    assert changed.status_code == 200, changed.text
    assert changed.json()["account_override_version"] == 2
    assert changed.json()["account_avatar_presets"][0]["name"] == "已重命名"
    assert changed.json()["account_avatar_presets"][0]["asset"] == preset["asset"]
    assert client.patch(path, headers=owner, json={"expected_version": 1, "enabled": False}).status_code == 409
    retired = client.patch(path, headers=owner, json={"expected_version": 2, "enabled": False}).json()
    assert retired["account_override_version"] == 3
    assert retired["account_avatar_presets"][0]["enabled"] is False
    assert not any(item["id"] == preset["id"] for item in retired["avatar_presets"])
    assert (tmp_path / preset["asset"].lstrip("/")).is_file()
    restored = client.patch(path, headers=owner, json={"expected_version": 3, "enabled": True}).json()
    assert restored["account_override_version"] == 4
    assert any(item["id"] == preset["id"] and item["asset"] == preset["asset"] for item in restored["avatar_presets"])
    unchanged = client.patch(path, headers=owner, json={"expected_version": 4, "enabled": True}).json()
    assert unchanged["account_override_version"] == 4
    foreign = client.get("/api/v1/pet-config/effective", headers=other).json()
    assert foreign["account_override_version"] == 0 and foreign["account_avatar_presets"] == []
    assert not any(item["id"] == preset["id"] for item in foreign["avatar_presets"])
