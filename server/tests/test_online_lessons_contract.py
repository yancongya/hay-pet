import pytest
from fastapi.testclient import TestClient

from src.main import app


@pytest.fixture
def client():
    return TestClient(app)


@pytest.fixture
def auth_headers(client):
    client.post(
        "/api/v1/auth/register",
        json={
            "username": "lessonuser",
            "email": "lesson@example.com",
            "password": "test123456",
        },
    )
    response = client.post(
        "/api/v1/auth/login",
        json={"username": "lessonuser", "password": "test123456"},
    )
    token = response.json()["access_token"]
    return {"Authorization": f"Bearer {token}"}


def test_online_lesson_audio_upload_and_event_metadata(client, auth_headers):
    pet_response = client.post(
        "/api/v1/pets",
        headers=auth_headers,
        json={"name": "小绿", "type": "parrot"},
    )
    pet_id = pet_response.json()["id"]

    upload_response = client.post(
        f"/api/v1/pets/{pet_id}/media/upload",
        headers=auth_headers,
        files={"file": ("morning.mp3", b"fake-mp3-bytes", "audio/mpeg")},
    )
    assert upload_response.status_code == 200
    uploaded = upload_response.json()
    assert uploaded["type"] == "audio"
    assert uploaded["url"].startswith("/uploads/")
    assert uploaded["size_bytes"] == len(b"fake-mp3-bytes")

    media_response = client.post(
        f"/api/v1/pets/{pet_id}/photos",
        headers=auth_headers,
        json={
            "name": uploaded["name"],
            "url": uploaded["url"],
            "type": "audio",
            "source": "course",
            "category": "course_audio",
            "tags": ["网课", "事件记录"],
            "mime_type": uploaded["mime_type"],
            "size_bytes": uploaded["size_bytes"],
            "storage_key": uploaded["storage_key"],
            "metadata": {"origin": "online_lessons"},
        },
    )
    assert media_response.status_code == 200
    media = media_response.json()
    assert media["type"] == "audio"
    assert media["metadata"]["origin"] == "online_lessons"

    event_response = client.post(
        f"/api/v1/pets/{pet_id}/events",
        headers=auth_headers,
        json={
            "record_type": "online_lesson",
            "event_category": "normal",
            "description": "播放《morning.mp3》3 分钟",
            "date": "2026-07-11T09:00:00",
            "metadata": {
                "audio_id": media["id"],
                "audio_name": "morning.mp3",
                "played_seconds": 180,
                "loop_count": 2,
                "completed": True,
                "stopped_reason": "completed",
            },
        },
    )
    assert event_response.status_code == 200
    event = event_response.json()
    assert event["record_type"] == "online_lesson"
    assert event["metadata"]["audio_id"] == media["id"]
    assert event["metadata"]["played_seconds"] == 180
