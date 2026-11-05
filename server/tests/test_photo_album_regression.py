import io
import json
import math
from pathlib import Path
import shutil
import struct
import wave

import pytest
from fastapi.testclient import TestClient
from PIL import Image
from sqlalchemy import insert
from sqlalchemy.orm import Session

from src.config import settings
from src.database import get_db
from src.main import app
from src.models.photo import Photo
from src.models.weight import WeightRecord


RECORDS = [
    ("weight", "weights", {"weight": 44.5, "unit": "g"}),
    ("expense", "expenses", {"amount": 18.5, "category": "food"}),
    ("event", "events", {"record_type": "checkup", "description": "Media check"}),
]


def _account(client, username):
    response = client.post("/api/v1/auth/register", json={
        "username": username,
        "email": f"{username}@example.com",
        "password": "test123456",
    })
    assert response.status_code in (200, 201), response.text
    body = response.json()
    return {"Authorization": f"Bearer {body['access_token']}"}, body["user"]


@pytest.fixture
def catalog():
    with TestClient(app) as client:
        headers, user = _account(client, "photo_album")
        response = client.post("/api/v1/pets", headers=headers,
                               json={"name": "Album check", "type": "parrot"})
        assert response.status_code == 200, response.text
        base = f"/api/v1/pets/{response.json()['id']}"
        yield client, headers, base
        shutil.rmtree(Path(settings.DATA_DIR) / "uploads" / user["id"],
                      ignore_errors=True)


def _post_photo(catalog, **data):
    client, headers, base = catalog
    response = client.post(f"{base}/photos", headers=headers, json={
        "name": "Album item", "url": "/uploads/image.jpg", **data,
    })
    assert response.status_code == 200, response.text
    return response.json()


def _list(catalog, **params):
    client, headers, base = catalog
    response = client.get(f"{base}/photos", headers=headers, params=params)
    assert response.status_code == 200, response.text
    return response.json()


def _record(catalog, kind, payload, images):
    client, headers, base = catalog
    response = client.post(f"{base}/{kind}", headers=headers, json={
        **payload, "date": "2026-11-03T10:00:00", "images": images,
    })
    assert response.status_code == 200, response.text
    return response.json()


def _wav():
    output = io.BytesIO()
    with wave.open(output, "wb") as audio:
        audio.setnchannels(1)
        audio.setsampwidth(2)
        audio.setframerate(8000)
        audio.writeframes(b"".join(
            struct.pack("<h", int(4000 * math.sin(2 * math.pi * 440 * i / 8000)))
            for i in range(800)
        ))
    return output.getvalue()


@pytest.mark.parametrize("content_type", ["audio/wav", "audio/x-wav", "application/octet-stream"])
def test_wav_catalog_storage_download_and_lesson_reference_survive(catalog, content_type):
    client, headers, base = catalog
    content = _wav()
    upload = client.post(f"{base}/media/upload", headers=headers,
                         files={"file": ("lesson.wav", content, content_type)})
    assert upload.status_code == 200, upload.text
    uploaded = upload.json()
    assert uploaded["type"] == "audio"
    media = _post_photo(catalog, **{
        key: uploaded[key]
        for key in ("name", "url", "type", "mime_type", "size_bytes", "storage_key")
    }, source="course", category="course_audio", metadata={"origin": "online_lessons"})
    assert _list(catalog)[0]["id"] == media["id"]
    detail = client.get(f"{base}/photos/{media['id']}", headers=headers)
    assert detail.json()["type"] == "audio"
    assert detail.json()["metadata"] == {"origin": "online_lessons"}
    downloaded = client.get(media["url"], headers=headers)
    assert downloaded.status_code == 200
    assert downloaded.content == content
    with wave.open(io.BytesIO(downloaded.content), "rb") as audio:
        assert audio.getnframes() == 800
    stats = client.get("/api/v1/storage/me", headers=headers).json()
    assert stats["media_count"] == 1
    assert stats["media_bytes"] == len(content)
    lesson = client.post(f"{base}/events", headers=headers, json={
        "record_type": "online_lesson", "description": "Playback",
        "date": "2026-11-03T10:00:00",
        "metadata": {"audio_id": media["id"], "played_seconds": 1},
    })
    assert lesson.status_code == 200, lesson.text
    assert lesson.json()["metadata"]["audio_id"] == media["id"]
    # The explicit album view must not redefine the shared lesson catalog.
    assert _list(catalog, media_type="visual") == []
    assert _list(catalog, media_type="audio")[0]["id"] == media["id"]


@pytest.mark.parametrize("media_type,expected", [
    ("visual", {"image", "video"}), ("image", {"image"}),
    ("video", {"video"}), ("audio", {"audio"}),
])
def test_explicit_media_filters_keep_default_catalog(catalog, media_type, expected):
    for kind, extension in (("image", "jpg"), ("video", "mp4"), ("audio", "wav")):
        _post_photo(catalog, type=kind, url=f"/uploads/sample.{extension}")
    assert {item["type"] for item in _list(catalog)} == {"image", "video", "audio"}
    assert {item["type"] for item in _list(catalog, media_type=media_type)} == expected


def test_invalid_album_filter_is_rejected(catalog):
    client, headers, base = catalog
    assert client.get(f"{base}/photos?media_type=document", headers=headers).status_code == 422


@pytest.mark.parametrize("record_type,kind,payload", RECORDS)
def test_record_registration_reuses_persisted_id_without_resetting_edits(catalog, record_type, kind, payload):
    client, headers, base = catalog
    record = _record(catalog, kind, payload, ["/uploads/image.jpg"])
    projection = dict(source="record", record_id=record["id"], record_type=record_type)
    first = _post_photo(catalog, **projection)
    edited = client.put(f"{base}/photos/{first['id']}", headers=headers,
                        json={"tags": ["private-tag"], "is_favorite": True})
    assert edited.status_code == 200, edited.text
    repeated = _post_photo(catalog, **projection, tags=[record_type], is_favorite=False)
    assert repeated["id"] == first["id"]
    assert repeated["tags"] == ["private-tag"]
    assert repeated["is_favorite"] is True
    assert [item["id"] for item in _list(catalog)] == [first["id"]]


@pytest.mark.parametrize("record_type,kind,payload", RECORDS)
@pytest.mark.parametrize("removal", ["clear", "null", "delete"])
def test_removed_record_attachments_disappear_without_deleting_media(catalog, record_type, kind, payload, removal):
    client, headers, base = catalog
    record = _record(catalog, kind, payload, ["/uploads/image.jpg"])
    photo = _post_photo(catalog, source="record", record_id=record["id"],
                        record_type=record_type)
    assert len(_list(catalog)) == 1
    record_url = f"{base}/{kind}/{record['id']}"
    assert client.put(record_url, headers=headers, json={"notes": "Keep media"}).status_code == 200
    assert _list(catalog)[0]["id"] == photo["id"]
    response = (client.put(record_url, headers=headers, json={"images": [] if removal == "clear" else None})
                if removal != "delete" else client.delete(record_url, headers=headers))
    assert response.status_code == 200, response.text
    assert _list(catalog) == []
    # Projection visibility must not destroy the durable media catalog entry.
    assert client.get(f"{base}/photos/{photo['id']}", headers=headers).status_code == 200
    assert client.get("/api/v1/storage/me", headers=headers).json()["media_count"] == 1
    previous = client.get("/api/v1/sync/pull?cursor=0", headers=headers).json()
    rejected = client.put(f"{base}/photos/{photo['id']}", headers=headers,
                          json={"is_favorite": True})
    assert rejected.status_code in (404, 409)
    assert client.get("/api/v1/sync/pull?cursor=0", headers=headers).json() == previous


def test_record_projection_rejects_foreign_pet_and_missing_attachment(catalog):
    client, headers, base = catalog
    pet = client.post("/api/v1/pets", headers=headers,
                      json={"name": "Other pet", "type": "parrot"}).json()
    record = _record((client, headers, f"/api/v1/pets/{pet['id']}"),
                     "weights", {"weight": 40}, ["/uploads/image.jpg"])
    data = {"name": "Invalid projection", "url": "/uploads/image.jpg",
            "source": "record", "record_type": "weight", "record_id": record["id"]}
    assert client.post(f"{base}/photos", headers=headers, json=data).status_code == 404
    own = _record(catalog, "weights", {"weight": 40}, [])
    data["record_id"] = own["id"]
    assert client.post(f"{base}/photos", headers=headers, json=data).status_code == 400


def test_legacy_record_projection_duplicates_are_hidden_not_deleted(catalog):
    client, headers, base = catalog
    record = _record(catalog, "weights", {"weight": 40}, ["/uploads/image.jpg"])
    first = _post_photo(catalog, source="record", record_type="weight", record_id=record["id"])
    dependency = app.dependency_overrides[get_db]()
    db = next(dependency)
    try:
        db.add(Photo(id="legacy-duplicate", pet_id=record["pet_id"], name="Duplicate",
                     url=first["url"], source="record", record_type="weight",
                     record_id=record["id"], tags=json.dumps(["old-tag"])))
        db.commit()
    finally:
        dependency.close()
    assert [item["id"] for item in _list(catalog)] == [first["id"]]
    assert client.get(f"{base}/photos/legacy-duplicate", headers=headers).status_code == 200
    assert client.get("/api/v1/storage/me", headers=headers).json()["media_count"] == 2


def test_web_default_image_type_does_not_misclassify_record_video(catalog):
    url = "/uploads/playback.MP4?download=frame.jpg"
    record = _record(catalog, "weights", {"weight": 40}, [url])
    video = _post_photo(catalog, url=url, source="record", record_type="weight",
                        record_id=record["id"])
    assert video["type"] == "video"
    assert [item["id"] for item in _list(catalog, media_type="video")] == [video["id"]]


def test_photo_crud_emits_account_scoped_sync_with_persisted_id(catalog):
    client, headers, base = catalog
    initial = client.get("/api/v1/sync/pull?cursor=0", headers=headers).json()
    assert [(row["entity_type"], row["entity_id"]) for row in initial["changes"]] == [
        ("pet", base.rsplit("/", 1)[-1]),
    ]
    pull_url = f"/api/v1/sync/pull?cursor={initial['cursor']}"
    other_headers, _ = _account(client, "photo_outsider")
    photo = _post_photo(catalog, type="audio", mime_type="audio/wav",
                        source="course", category="course_audio",
                        tags=["lesson-tag"], metadata={"origin": "online_lessons"})
    photo_url = f"{base}/photos/{photo['id']}"
    response = client.put(photo_url, headers=headers, json={"is_favorite": True})
    assert response.status_code == 200, response.text
    changes = client.get(pull_url, headers=headers).json()["changes"]
    assert [item["action"] for item in changes] == ["create", "update"]
    for change in changes:
        assert change["entity_type"] == "photo"
        assert change["entity_id"] == photo["id"]
        assert change["data"]["type"] == "audio"
        assert change["data"]["tags"] == ["lesson-tag"]
        assert change["data"]["metadata"] == {"origin": "online_lessons"}
    assert changes[-1]["data"]["is_favorite"] is True
    for method in (client.get, client.put, client.delete):
        kwargs = {"json": {"name": "Denied"}} if method == client.put else {}
        assert method(photo_url, headers=other_headers, **kwargs).status_code == 404
    assert client.get(f"{base}/photos?media_type=visual", headers=other_headers).status_code == 404
    assert client.get("/api/v1/sync/pull?cursor=0", headers=other_headers).json()["changes"] == []
    assert client.delete(photo_url, headers=headers).status_code == 200
    changes = client.get(pull_url, headers=headers).json()["changes"]
    assert [item["action"] for item in changes] == ["create", "update", "delete"]
    assert changes[-1]["entity_id"] == photo["id"]


@pytest.mark.parametrize("record_type,kind,payload", RECORDS)
def test_record_crud_maintains_canonical_ids_and_sync_without_client_photo_posts(catalog, record_type, kind, payload):
    client, headers, base = catalog
    urls = ["/uploads/first.jpg", "/uploads/second.mp4", "/uploads/lesson.wav"]
    record = _record(catalog, kind, payload, [*urls, urls[0], " "])
    photos = _list(catalog)
    assert {photo["url"] for photo in photos} == set(urls[:2])
    by_url = {photo["url"]: photo for photo in photos}
    assert {photo["source"] for photo in photos} == {"record"}
    assert {photo["record_type"] for photo in photos} == {record_type}
    assert {photo["record_id"] for photo in photos} == {record["id"]}
    first_id = by_url[urls[0]]["id"]
    second_id = by_url[urls[1]]["id"]
    assert not first_id.startswith("record-")
    updated = client.put(f"{base}/photos/{first_id}", headers=headers,
                         json={"tags": ["private-tag"], "is_favorite": True})
    assert updated.status_code == 200, updated.text
    record_url = f"{base}/{kind}/{record['id']}"
    assert client.put(record_url, headers=headers, json={"images": urls[1::-1]}).status_code == 200
    assert {photo["url"]: photo["id"] for photo in _list(catalog)} == {
        urls[0]: first_id, urls[1]: second_id,
    }
    assert client.put(record_url, headers=headers, json={"images": urls[1:2]}).status_code == 200
    assert [photo["id"] for photo in _list(catalog)] == [second_id]
    assert client.put(record_url, headers=headers, json={"images": urls[:2]}).status_code == 200
    restored = {photo["id"]: photo for photo in _list(catalog)}[first_id]
    assert restored["is_favorite"] is True
    assert restored["tags"] == ["private-tag"]
    assert client.delete(f"{base}/photos/{first_id}", headers=headers).status_code == 409
    assert client.delete(record_url, headers=headers).status_code == 200
    assert _list(catalog) == []
    changes = client.get("/api/v1/sync/pull?cursor=0", headers=headers).json()["changes"]
    assert [change["action"] for change in changes if change["entity_id"] == first_id] == [
        "create", "update", "delete", "create", "delete",
    ]
    # Listing is read-only; it must not materialize IDs or append change events.
    assert _list(catalog) == []
    assert client.get("/api/v1/sync/pull?cursor=0", headers=headers).json()["changes"] == changes


def test_record_index_and_sync_roll_back_with_record_transaction(catalog, monkeypatch):
    client, headers, base = catalog
    before = client.get("/api/v1/sync/pull?cursor=0", headers=headers).json()

    def fail_after_flush(db):
        db.flush()
        raise RuntimeError("Intentional rollback regression")

    with monkeypatch.context() as patch:
        patch.setattr(Session, "commit", fail_after_flush)
        with pytest.raises(RuntimeError, match="Intentional rollback"):
            client.post(f"{base}/weights", headers=headers, json={
                "weight": 40, "date": "2026-11-03", "images": ["/uploads/image.jpg"],
            })
    assert client.get(f"{base}/weights", headers=headers).json() == []
    assert _list(catalog) == []
    assert client.get("/api/v1/sync/pull?cursor=0", headers=headers).json() == before


def test_record_index_retains_real_file_when_manual_catalog_entry_is_deleted(catalog):
    client, headers, base = catalog
    content = io.BytesIO()
    Image.new("RGB", (32, 24), "green").save(content, "JPEG")
    uploaded = client.post(f"{base}/media/upload", headers=headers, files={
        "file": ("shared.jpg", content.getvalue(), "image/jpeg"),
    }).json()
    manual = _post_photo(catalog, **{
        key: uploaded[key] for key in ("name", "url", "type", "mime_type", "size_bytes", "storage_key")
    }, metadata={"thumbnail_storage_key": uploaded["thumbnail_storage_key"]})
    record = _record(catalog, "weights", {"weight": 40}, [uploaded["url"]])
    projected = next(photo for photo in _list(catalog) if photo["source"] == "record")
    assert projected["storage_key"] == uploaded["storage_key"]
    assert projected["size_bytes"] == uploaded["size_bytes"]
    assert projected["metadata"]["thumbnail_url"] == uploaded["thumbnail_url"]
    downloaded = client.get(uploaded["url"], headers=headers).content
    assert client.delete(f"{base}/photos/{manual['id']}", headers=headers).status_code == 200
    response = client.get(uploaded["url"], headers=headers)
    assert response.status_code == 200
    assert response.content == downloaded
    assert client.get(uploaded["thumbnail_url"], headers=headers).status_code == 200
    assert client.delete(f"{base}/weights/{record['id']}", headers=headers).status_code == 200
    assert _list(catalog) == []
    assert client.get(uploaded["url"], headers=headers).content == downloaded


def test_legacy_missing_index_is_materialized_by_existing_photo_post_not_get(catalog):
    client, headers, base = catalog
    before = client.get("/api/v1/sync/pull?cursor=0", headers=headers).json()
    dependency = app.dependency_overrides[get_db]()
    db = next(dependency)
    try:
        # A pre-index database snapshot, deliberately bypassing ORM lifecycle hooks.
        db.execute(insert(WeightRecord).values(
            id="legacy-record", pet_id=base.rsplit("/", 1)[-1], weight=40,
            date="2026-11-03", images=json.dumps(["/uploads/image.jpg"]),
        ))
        db.commit()
    finally:
        dependency.close()
    assert _list(catalog) == []
    assert client.get("/api/v1/sync/pull?cursor=0", headers=headers).json() == before
    photo = _post_photo(catalog, source="record", record_type="weight", record_id="legacy-record")
    repeated = _post_photo(catalog, source="record", record_type="weight", record_id="legacy-record")
    assert repeated["id"] == photo["id"]
    assert [item["id"] for item in _list(catalog)] == [photo["id"]]
    changes = client.get(f"/api/v1/sync/pull?cursor={before['cursor']}", headers=headers).json()["changes"]
    assert [change["action"] for change in changes] == ["create"]
