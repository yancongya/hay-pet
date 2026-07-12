import io
import shutil
import subprocess

from fastapi.testclient import TestClient
from PIL import Image

from src.config import settings
from src.main import app


def _account(client: TestClient, suffix: str):
    response = client.post(
        "/api/v1/auth/register",
        json={
            "username": f"media_pipeline_{suffix}",
            "email": f"media-pipeline-{suffix}@example.com",
            "password": "test123456",
        },
    )
    headers = {"Authorization": f"Bearer {response.json()['access_token']}"}
    pet = client.post(
        "/api/v1/pets",
        headers=headers,
        json={"name": "小绿", "type": "parrot"},
    ).json()
    return headers, pet


def _large_jpeg() -> bytes:
    image = Image.effect_noise((3200, 1800), 80).convert("RGB")
    output = io.BytesIO()
    image.save(output, "JPEG", quality=98)
    return output.getvalue()


def test_image_upload_is_normalized_and_gets_thumbnail(tmp_path, monkeypatch):
    monkeypatch.setattr(settings, "DATA_DIR", tmp_path)
    client = TestClient(app)
    headers, pet = _account(client, "image")
    original = _large_jpeg()
    response = client.post(
        f"/api/v1/pets/{pet['id']}/media/upload",
        headers=headers,
        files={"file": ("oversized.jpg", original, "image/jpeg")},
    )
    assert response.status_code == 200, response.text
    body = response.json()
    assert body["type"] == "image"
    assert body["mime_type"] == "image/jpeg"
    assert body["original_size_bytes"] == len(original)
    assert body["size_bytes"] < len(original)
    assert body["compressed"] is True
    assert body["width"] == 2560
    assert body["height"] == 1440
    assert body["thumbnail_url"].endswith(".thumb.jpg")
    assert (tmp_path / "uploads" / body["storage_key"]).is_file()
    assert (tmp_path / "uploads" / body["thumbnail_storage_key"]).is_file()


def test_invalid_image_payload_is_rejected(tmp_path, monkeypatch):
    monkeypatch.setattr(settings, "DATA_DIR", tmp_path)
    client = TestClient(app)
    headers, pet = _account(client, "invalid")
    response = client.post(
        f"/api/v1/pets/{pet['id']}/media/upload",
        headers=headers,
        files={"file": ("broken.jpg", b"not-an-image", "image/jpeg")},
    )
    assert response.status_code == 400
    assert response.json()["detail"] == "Invalid image data"


def test_chunked_upload_can_resume_and_complete(tmp_path, monkeypatch):
    monkeypatch.setattr(settings, "DATA_DIR", tmp_path)
    client = TestClient(app)
    headers, pet = _account(client, "chunks")
    content = b"first-audio-chunk" + b"second-audio-chunk"
    created = client.post(
        f"/api/v1/pets/{pet['id']}/media/upload-sessions",
        headers=headers,
        json={
            "filename": "lesson.mp3",
            "content_type": "audio/mpeg",
            "size_bytes": len(content),
        },
    )
    assert created.status_code == 200, created.text
    session = created.json()
    split = len(b"first-audio-chunk")
    for index, chunk in enumerate((content[:split], content[split:])):
        response = client.put(
            f"/api/v1/pets/{pet['id']}/media/upload-sessions/{session['id']}/chunks/{index}",
            headers={**headers, "Content-Type": "application/octet-stream"},
            content=chunk,
        )
        assert response.status_code == 200, response.text
    status = client.get(
        f"/api/v1/pets/{pet['id']}/media/upload-sessions/{session['id']}",
        headers=headers,
    )
    assert status.json()["received"] == [0, 1]
    completed = client.post(
        f"/api/v1/pets/{pet['id']}/media/upload-sessions/{session['id']}/complete",
        headers=headers,
    )
    assert completed.status_code == 200, completed.text
    body = completed.json()
    assert body["size_bytes"] == len(content)
    assert (tmp_path / "uploads" / body["storage_key"]).read_bytes() == content


def test_deleting_media_record_removes_owned_file_and_thumbnail(tmp_path, monkeypatch):
    monkeypatch.setattr(settings, "DATA_DIR", tmp_path)
    client = TestClient(app)
    headers, pet = _account(client, "delete")
    image = Image.new("RGB", (900, 600), "blue")
    raw = io.BytesIO()
    image.save(raw, "JPEG", quality=95)
    upload = client.post(
        f"/api/v1/pets/{pet['id']}/media/upload",
        headers=headers,
        files={"file": ("delete.jpg", raw.getvalue(), "image/jpeg")},
    ).json()
    photo = client.post(
        f"/api/v1/pets/{pet['id']}/photos",
        headers=headers,
        json={
            "name": upload["name"],
            "url": upload["url"],
            "type": "image",
            "storage_key": upload["storage_key"],
            "metadata": {
                "thumbnail_storage_key": upload["thumbnail_storage_key"],
                "thumbnail_url": upload["thumbnail_url"],
            },
        },
    ).json()
    main = tmp_path / "uploads" / upload["storage_key"]
    thumbnail = tmp_path / "uploads" / upload["thumbnail_storage_key"]
    assert main.is_file() and thumbnail.is_file()
    response = client.delete(
        f"/api/v1/pets/{pet['id']}/photos/{photo['id']}", headers=headers
    )
    assert response.status_code == 200
    assert not main.exists() and not thumbnail.exists()


def test_video_upload_generates_thumbnail_when_ffmpeg_is_available(tmp_path, monkeypatch):
    ffmpeg = shutil.which("ffmpeg")
    if not ffmpeg:
        return
    monkeypatch.setattr(settings, "DATA_DIR", tmp_path)
    video = tmp_path / "sample.mp4"
    subprocess.run(
        [
            ffmpeg, "-v", "error", "-f", "lavfi", "-i", "color=c=green:s=320x240:d=0.4",
            "-pix_fmt", "yuv420p", "-y", str(video),
        ],
        check=True,
        timeout=20,
    )
    client = TestClient(app)
    headers, pet = _account(client, "video")
    response = client.post(
        f"/api/v1/pets/{pet['id']}/media/upload",
        headers=headers,
        files={"file": ("sample.mp4", video.read_bytes(), "video/mp4")},
    )
    assert response.status_code == 200, response.text
    body = response.json()
    assert body["thumbnail_url"].endswith(".thumb.jpg")
    assert (tmp_path / "uploads" / body["thumbnail_storage_key"]).stat().st_size > 0
