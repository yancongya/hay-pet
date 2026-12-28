import io
import json
import os
import time
import zipfile

from fastapi.testclient import TestClient
from PIL import Image

from src.config import settings
from src.main import app
from src.services import data_transfer_service


def _register(client: TestClient, username: str) -> dict[str, str]:
    response = client.post(
        "/api/v1/auth/register",
        json={
            "username": username,
            "email": f"{username}@example.com",
            "password": "test123456",
        },
    )
    assert response.status_code == 200
    return {"Authorization": f"Bearer {response.json()['access_token']}"}


def test_account_zip_round_trip_restores_multiple_pets_records_and_media(
    tmp_path, monkeypatch
):
    monkeypatch.setattr(settings, "DATA_DIR", tmp_path)
    client = TestClient(app)
    source = _register(client, "export_source")
    pets = [
        client.post(
            "/api/v1/pets", headers=source, json={"name": name, "type": "parrot"}
        ).json()
        for name in ("小绿", "小蓝")
    ]
    client.post(
        f"/api/v1/pets/{pets[0]['id']}/weights",
        headers=source,
        json={"weight": 43, "unit": "g", "date": "2026-07-13"},
    )
    client.post(
        f"/api/v1/pets/{pets[1]['id']}/expenses",
        headers=source,
        json={"amount": 88, "category": "food", "date": "2026-07-13"},
    )
    client.post(
        f"/api/v1/pets/{pets[1]['id']}/events",
        headers=source,
        json={
            "record_type": "online_lesson",
            "description": "播放网课 10 分钟",
            "date": "2026-07-13T08:00:00",
        },
    )
    client.post(
        "/api/v1/tags",
        headers=source,
        json={"scope": "event", "name": "网课", "icon": "BookOpen", "color": "#22c55e"},
    )
    avatar_buffer = io.BytesIO()
    Image.new("RGB", (8, 8), "blue").save(avatar_buffer, "PNG")
    avatar_bytes = avatar_buffer.getvalue()
    response = client.post(
        "/api/v1/pet-config/me/avatars",
        headers=source,
        data={"name": "账号头像"},
        files={"file": ("account.png", avatar_bytes, "image/png")},
    )
    assert response.status_code == 200
    upload = client.post(
        f"/api/v1/pets/{pets[0]['id']}/media/upload",
        headers=source,
        files={"file": ("lesson.mp3", b"real-media-bytes", "audio/mpeg")},
    ).json()
    client.post(
        f"/api/v1/pets/{pets[0]['id']}/photos",
        headers=source,
        json={
            "name": upload["name"],
            "url": upload["url"],
            "type": "audio",
            "storage_key": upload["storage_key"],
            "size_bytes": upload["size_bytes"],
        },
    )

    exported = client.get("/api/v1/data/export?format=zip", headers=source)
    assert exported.status_code == 200
    with zipfile.ZipFile(io.BytesIO(exported.content)) as archive:
        assert "haypet-data.json" in archive.namelist()
        assert any(name.startswith("media/") for name in archive.namelist())

    target = _register(client, "import_target")
    imported = client.post(
        "/api/v1/data/import",
        headers=target,
        data={"strategy": "skip"},
        files={"file": ("account.zip", exported.content, "application/zip")},
    )
    assert imported.status_code == 200, imported.text
    assert imported.json()["counts"] == {
        "pets": 2,
        "weights": 1,
        "expenses": 1,
        "events": 1,
        "photos": 1,
        "tags": 1,
        "account_config": 1,
        "skipped": 0,
    }

    target_pets = client.get("/api/v1/pets", headers=target).json()
    assert {pet["name"] for pet in target_pets} == {"小绿", "小蓝"}
    stats = client.get("/api/v1/storage/me", headers=target).json()
    assert stats["pet_count"] == 2
    assert stats["record_count"] == 3
    # The secure inventory intentionally fails closed without pinned directory
    # descriptors (e.g. Windows). Keep strict accounting assertions on supported
    # platforms and verify the restored bytes themselves on every platform.
    secure_inventory = (os.open in os.supports_dir_fd
                        and os.scandir in os.supports_fd
                        and hasattr(os, "O_NOFOLLOW"))
    if secure_inventory:
        assert stats["media_bytes"] == len(b"real-media-bytes") + len(avatar_bytes)
        assert stats["media_file_count"] == 2
        assert stats["unassigned_media_bytes"] == len(avatar_bytes)
        assert sum(pet["media_bytes"] for pet in stats["pets"]) == len(b"real-media-bytes")
    else:
        assert stats["measurement_complete"] is False
        assert "secure_inventory_unsupported" in stats["warnings"]
        assert stats["media_bytes"] == stats["media_file_count"] == 0
    restored = client.get("/api/v1/data/export?format=zip", headers=target)
    assert restored.status_code == 200
    with zipfile.ZipFile(io.BytesIO(restored.content)) as archive:
        restored_media = [archive.read(name) for name in archive.namelist()
                          if name.startswith("media/")]
        restored_avatars = [archive.read(name) for name in archive.namelist()
                            if name.startswith("account-assets/")]
    assert restored_media == [b"real-media-bytes"]
    assert restored_avatars == [avatar_bytes]
    assert client.get("/api/v1/tags", headers=target).json()[0]["name"] == "网课"
    effective = client.get("/api/v1/pet-config/effective", headers=target).json()
    account_avatar = next(
        item for item in effective["avatar_presets"] if item["name"] == "账号头像"
    )
    assert account_avatar["asset"].startswith("/uploads/defaults/accounts/")


def test_account_import_rejects_unknown_schema():
    client = TestClient(app)
    headers = _register(client, "invalid_import")
    response = client.post(
        "/api/v1/data/import",
        headers=headers,
        files={"file": ("bad.json", b'{"schema":"unknown"}', "application/json")},
    )
    assert response.status_code == 400


def _zip_payload(payload: dict, extra: dict[str, bytes] | None = None) -> bytes:
    buffer = io.BytesIO()
    with zipfile.ZipFile(buffer, "w", compression=zipfile.ZIP_DEFLATED) as archive:
        archive.writestr("haypet-data.json", json.dumps(payload, ensure_ascii=False))
        for name, content in (extra or {}).items():
            archive.writestr(name, content)
    return buffer.getvalue()


def _empty_payload(**overrides) -> dict:
    payload = {
        "schema": "haypet.account.export.v2",
        "pets": [], "weights": [], "expenses": [], "events": [],
        "photos": [], "tags": [],
    }
    payload.update(overrides)
    return payload


def test_import_rejects_path_traversal_zip_bomb_entry_overflow_and_bad_json(monkeypatch):
    client = TestClient(app)
    headers = _register(client, "guarded_import")

    traversal = _zip_payload(_empty_payload(), {"../escape.txt": b"bad"})
    assert client.post(
        "/api/v1/data/import", headers=headers,
        files={"file": ("bad.zip", traversal, "application/zip")},
    ).status_code == 400

    monkeypatch.setattr(data_transfer_service, "MAX_UNCOMPRESSED_BYTES", 32)
    bomb = _zip_payload(_empty_payload(), {"media/bomb.bin": b"x" * 256})
    assert client.post(
        "/api/v1/data/import", headers=headers,
        files={"file": ("bomb.zip", bomb, "application/zip")},
    ).status_code == 413

    monkeypatch.setattr(data_transfer_service, "MAX_UNCOMPRESSED_BYTES", 1024 * 1024)
    monkeypatch.setattr(data_transfer_service, "MAX_ARCHIVE_ENTRIES", 1)
    overflow = _zip_payload(_empty_payload(), {"extra.json": b"{}"})
    assert client.post(
        "/api/v1/data/import", headers=headers,
        files={"file": ("many.zip", overflow, "application/zip")},
    ).status_code == 413

    malformed = client.post(
        "/api/v1/data/import", headers=headers,
        files={"file": ("bad.json", b'{"schema":', "application/json")},
    )
    assert malformed.status_code == 400


def test_import_migrates_legacy_chinese_source_tags_idempotently():
    client = TestClient(app)
    headers = _register(client, "legacy_tag_import")
    pet_id = "legacy-pet"
    payload = _empty_payload(
        pets=[{"id": pet_id, "name": "历史宠物", "type": "parrot"}],
        photos=[{
            "id": "legacy-photo", "pet_id": pet_id, "name": "legacy.jpg",
            "url": "/legacy.jpg", "type": "image",
            "tags": json.dumps(["体重记录", "weight", "事件记录", "自定义"]),
        }],
    )
    first = client.post(
        "/api/v1/data/import", headers=headers, data={"strategy": "replace"},
        files={"file": ("legacy.json", json.dumps(payload).encode(), "application/json")},
    )
    second = client.post(
        "/api/v1/data/import", headers=headers, data={"strategy": "replace"},
        files={"file": ("legacy.json", json.dumps(payload).encode(), "application/json")},
    )
    assert first.status_code == second.status_code == 200
    photos = client.get(f"/api/v1/pets/{pet_id}/photos", headers=headers).json()
    assert photos[0]["tags"] == ["weight", "event", "自定义"]


def test_large_multi_pet_import_rolls_back_atomically_and_meets_budget(tmp_path, monkeypatch):
    monkeypatch.setattr(settings, "DATA_DIR", tmp_path)
    client = TestClient(app)
    headers = _register(client, "bulk_import")
    pets = [{"id": f"pet-{index}", "name": f"Pet {index}", "type": "parrot"} for index in range(120)]
    weights = [
        {"id": f"weight-{index}", "pet_id": f"pet-{index % 120}", "weight": 30 + index,
         "unit": "g", "date": "2026-07-13"}
        for index in range(1200)
    ]
    started = time.perf_counter()
    response = client.post(
        "/api/v1/data/import", headers=headers,
        files={"file": ("bulk.json", json.dumps(_empty_payload(pets=pets, weights=weights)).encode(), "application/json")},
    )
    elapsed = time.perf_counter() - started
    assert response.status_code == 200, response.text
    assert response.json()["counts"]["pets"] == 120
    assert response.json()["counts"]["weights"] == 1200
    assert elapsed < 12

    broken = _empty_payload(
        pets=[{"id": "rollback-pet", "name": "Rollback", "type": "parrot"}],
        weights=[{"id": "broken-weight", "pet_id": "rollback-pet", "weight": "not-a-number"}],
    )
    failure_client = TestClient(app, raise_server_exceptions=False)
    failed = failure_client.post(
        "/api/v1/data/import", headers=headers,
        files={"file": ("broken.json", json.dumps(broken).encode(), "application/json")},
    )
    assert failed.status_code >= 400
    assert all(pet["id"] != "rollback-pet" for pet in client.get("/api/v1/pets", headers=headers).json())


def test_account_zip_restores_media_thumbnail(tmp_path, monkeypatch):
    monkeypatch.setattr(settings, "DATA_DIR", tmp_path)
    client = TestClient(app)
    source = _register(client, "thumbnail_source")
    pet = client.post(
        "/api/v1/pets", headers=source, json={"name": "小绿", "type": "parrot"}
    ).json()
    image = Image.new("RGB", (1200, 800), "green")
    raw = io.BytesIO()
    image.save(raw, "JPEG", quality=95)
    uploaded = client.post(
        f"/api/v1/pets/{pet['id']}/media/upload",
        headers=source,
        files={"file": ("photo.jpg", raw.getvalue(), "image/jpeg")},
    ).json()
    client.post(
        f"/api/v1/pets/{pet['id']}/photos",
        headers=source,
        json={
            "name": uploaded["name"],
            "url": uploaded["url"],
            "type": "image",
            "storage_key": uploaded["storage_key"],
            "size_bytes": uploaded["size_bytes"],
            "metadata": {
                "thumbnail_url": uploaded["thumbnail_url"],
                "thumbnail_storage_key": uploaded["thumbnail_storage_key"],
            },
        },
    )
    exported = client.get("/api/v1/data/export?format=zip", headers=source)
    with zipfile.ZipFile(io.BytesIO(exported.content)) as archive:
        media_entries = [name for name in archive.namelist() if name.startswith("media/")]
        assert len(media_entries) == 2
        payload = json.loads(archive.read("haypet-data.json"))
        assert payload["photos"][0]["thumbnail_archive_path"].endswith(".thumb.jpg")

    target = _register(client, "thumbnail_target")
    imported = client.post(
        "/api/v1/data/import",
        headers=target,
        data={"strategy": "skip"},
        files={"file": ("account.zip", exported.content, "application/zip")},
    )
    assert imported.status_code == 200, imported.text
    target_pet = client.get("/api/v1/pets", headers=target).json()[0]
    restored = client.get(
        f"/api/v1/pets/{target_pet['id']}/photos", headers=target
    ).json()[0]
    assert restored["metadata"]["thumbnail_url"].startswith("/uploads/accounts/")
    thumbnail_key = restored["metadata"]["thumbnail_storage_key"]
    assert (tmp_path / "uploads" / thumbnail_key).is_file()


def test_historical_photo_tag_migration_is_idempotent():
    client = TestClient(app)
    headers = _register(client, "historical_tags")
    pet = client.post(
        "/api/v1/pets", headers=headers, json={"name": "小绿", "type": "parrot"}
    ).json()
    client.post(
        f"/api/v1/pets/{pet['id']}/photos",
        headers=headers,
        json={
            "name": "legacy.jpg",
            "url": "https://example.test/legacy.jpg",
            "type": "image",
            "tags": ["体重记录", "花费记录", "我的自定义"],
        },
    )
    first = client.post("/api/v1/data/migrations/photo-tags", headers=headers)
    second = client.post("/api/v1/data/migrations/photo-tags", headers=headers)
    assert first.json() == {"examined": 1, "updated": 1}
    assert second.json() == {"examined": 1, "updated": 0}
    photo = client.get(f"/api/v1/pets/{pet['id']}/photos", headers=headers).json()[0]
    assert photo["tags"] == ["weight", "expense", "我的自定义"]


def test_pet_profile_fields_portable_account_roundtrip(tmp_path, monkeypatch):
    monkeypatch.setattr(settings, "DATA_DIR", tmp_path)
    client = TestClient(app)
    source = _register(client, "profile_fields_source")
    target = _register(client, "profile_fields_target")
    fields = {"acquisition_price": 0, "profile_field_order": ["name", "custom:f1"], "hidden_profile_fields": ["custom:f1"], "custom_profile_fields": [{"id": "f1", "title": "Title", "content": "Text"}]}
    created = client.post("/api/v1/pets", headers=source, json={"name": "QA", **fields})
    assert created.status_code == 200
    exported = client.get("/api/v1/data/export?format=zip", headers=source)
    assert exported.status_code == 200
    imported = client.post("/api/v1/data/import", headers=target, files={"file": ("backup.zip", exported.content, "application/zip")}, data={"strategy": "skip"})
    assert imported.status_code == 200, imported.text
    restored = client.get("/api/v1/pets", headers=target).json()
    assert len(restored) == 1
    assert all(restored[0][key] == value for key, value in fields.items())
