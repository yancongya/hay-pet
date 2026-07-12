import io
import zipfile

from fastapi.testclient import TestClient

from src.config import settings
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
    client.post(
        "/api/v1/pet-config/me/avatars",
        headers=source,
        data={"name": "账号头像"},
        files={"file": ("account.png", b"account-avatar", "image/png")},
    )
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
    assert stats["media_bytes"] == len(b"real-media-bytes")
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
