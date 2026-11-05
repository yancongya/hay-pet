"""Real HTTP contracts and isolated filesystem/process recovery for uploads."""

from concurrent.futures import ThreadPoolExecutor
import hashlib
import io
import json
import multiprocessing
import os
from pathlib import Path
import time
from types import SimpleNamespace
from uuid import uuid4

from fastapi.testclient import TestClient
from PIL import Image
import pytest


def _hash(content):
    return hashlib.sha256(content).hexdigest()


def _account(client):
    identity = uuid4().hex
    response = client.post("/api/v1/auth/register", json={
        "username": f"upload_{identity}", "email": f"{identity}@example.com",
        "password": "test123456",
    })
    assert response.status_code == 200, response.text
    headers = {"Authorization": f"Bearer {response.json()['access_token']}"}
    pet = client.post("/api/v1/pets", headers=headers, json={"name": "Upload test", "type": "cat"})
    assert pet.status_code == 200, pet.text
    return headers, pet.json()["id"]


@pytest.fixture
def api(tmp_path, monkeypatch):
    from src.api import photos
    from src.config import settings
    from src.main import app
    from src.services import media_upload_sessions as sessions

    monkeypatch.setattr(settings, "DATA_DIR", tmp_path)
    monkeypatch.setattr(sessions, "UPLOAD_CHUNK_BYTES", 8)
    monkeypatch.setattr(photos, "UPLOAD_CHUNK_BYTES", 8)
    client = TestClient(app, raise_server_exceptions=False)
    try:
        headers, pet_id = _account(client)
        yield SimpleNamespace(client=client, headers=headers, pet_id=pet_id, root=tmp_path,
                              base=f"/api/v1/pets/{pet_id}/media/upload-sessions")
    finally:
        client.close()


def _payload(content=b"0123456789", **overrides):
    return {"filename": "sample.mp3", "content_type": "audio/mpeg", "size_bytes": len(content),
            "upload_key": _hash(b"task" + content), "sha256": _hash(content), **overrides}


def _create(api, payload):
    response = api.client.post(api.base, headers=api.headers, json=payload)
    assert response.status_code == 200, response.text
    return response.json()


def _send(api, session, content):
    size = session["chunk_size"]
    for index, offset in enumerate(range(0, len(content), size)):
        response = api.client.put(f"{api.base}/{session['id']}/chunks/{index}",
                                  headers=api.headers, content=content[offset:offset + size])
        assert response.status_code == 200, response.text


def _complete(api, session):
    return api.client.post(f"{api.base}/{session['id']}/complete", headers=api.headers)


def _directory(api, session):
    return next((api.root / "upload-sessions").glob(f"*/{api.pet_id}/{session['id']}"))


def test_create_resume_and_complete_exact_replays(api):
    content = b"0123456789"
    payload = _payload(content)
    session = _create(api, payload)
    assert session == {"id": payload["upload_key"], "state": "uploading", "chunk_size": 8,
                       "received": [], "size_bytes": len(content), "sha256": _hash(content),
                       "upload_key": payload["upload_key"], "result": None}
    assert _create(api, payload) == session
    assert _create(api, {**payload, "upload_key": payload["upload_key"].upper()}) == session
    url = f"{api.base}/{session['id']}"
    assert api.client.put(url + "/chunks/0", headers=api.headers, content=content[:8]).status_code == 200
    assert _create(api, payload)["received"] == [0]
    assert api.client.get(url, headers=api.headers).json()["received"] == [0]
    _send(api, session, content)
    response = _complete(api, session)
    assert response.status_code == 200, response.text
    result = response.json()
    assert result["input_sha256"] == result["stored_sha256"] == _hash(content)
    assert (api.root / "uploads" / result["storage_key"]).read_bytes() == content
    assert api.client.get(result["url"], headers=api.headers).content == content
    for _ in range(2):
        assert _complete(api, session).json() == result
        for replay in (_create(api, payload), api.client.get(url, headers=api.headers).json()):
            assert replay == {**session, "state": "completed", "received": [0, 1], "result": result}
    _send(api, session, content)
    assert api.client.put(url + "/chunks/1", headers=api.headers, content=b"xx").status_code == 409
    assert len(list((api.root / "uploads").rglob("*.mp3"))) == 1
    assert not list(_directory(api, session).glob("*.part"))
    assert not (_directory(api, session) / "processing").exists()


@pytest.mark.parametrize("updates", [
    {"upload_key": None}, {"sha256": None}, {"upload_key": "g" * 64},
    {"upload_key": "a" * 63}, {"upload_key": "a" * 64 + "\n"},
    {"upload_key": "\uff41" * 64}, {"sha256": "A" * 64}, {"sha256": "z" * 64},
    {"sha256": "a" * 65},
])
def test_identity_pair_rejects_invalid_values(api, updates):
    assert api.client.post(api.base, headers=api.headers, json=_payload(**updates)).status_code == 422
    assert not (api.root / "upload-sessions").exists()


@pytest.mark.parametrize("updates", [
    {"filename": "different.mp3"}, {"content_type": "audio/wav"},
    {"content_type": "text/plain"}, {"size_bytes": 11}, {"sha256": "a" * 64},
])
@pytest.mark.parametrize("completed", [False, True])
def test_reused_key_must_match_all_immutable_metadata(api, updates, completed):
    content = b"0123456789"
    payload = _payload(content)
    session = _create(api, payload)
    if completed:
        _send(api, session, content)
        assert _complete(api, session).status_code == 200
    before = (_directory(api, session) / "session.json").read_bytes()
    response = api.client.post(api.base, headers=api.headers, json={**payload, **updates})
    assert response.status_code == 409
    assert (_directory(api, session) / "session.json").read_bytes() == before


@pytest.mark.parametrize("index,content,status", [
    (-1, b"01234567", 400), (2, b"01", 400), (0, b"short", 400),
    (1, b"01234567", 400), (0, b"012345678", 413), (0, b"", 413),
])
def test_fixed_chunk_layout_is_enforced(api, index, content, status):
    session = _create(api, _payload())
    response = api.client.put(f"{api.base}/{session['id']}/chunks/{index}",
                              headers=api.headers, content=content)
    assert response.status_code == status, response.text
    assert api.client.get(f"{api.base}/{session['id']}", headers=api.headers).json()["received"] == []


def test_out_of_order_chunks_conflict_and_missing_chunk(api):
    session = _create(api, _payload())
    url = f"{api.base}/{session['id']}"
    assert api.client.put(url + "/chunks/1", headers=api.headers, content=b"89").status_code == 200
    assert _complete(api, session).status_code == 409
    assert api.client.put(url + "/chunks/1", headers=api.headers, content=b"xx").status_code == 409
    assert api.client.put(url + "/chunks/0", headers=api.headers, content=b"01234567").status_code == 200
    assert _complete(api, session).status_code == 200


def test_hash_checked_before_processing_or_publishing(api, monkeypatch):
    from src.api import photos

    session = _create(api, _payload(sha256="0" * 64))
    _send(api, session, b"0123456789")
    monkeypatch.setattr(photos, "_store_media_content", lambda **kwargs: pytest.fail("must not process"))
    assert _complete(api, session).status_code == 409
    assert not (api.root / "uploads").exists()


def test_legacy_sessions_keep_small_chunks_but_bound_storage(api):
    payload = {key: value for key, value in _payload(b"abcdef").items() if key not in {"sha256", "upload_key"}}
    session = _create(api, payload)
    assert session["sha256"] is None and session["upload_key"] is None
    assert _create(api, payload)["id"] != session["id"]
    url = f"{api.base}/{session['id']}"
    assert api.client.put(url + "/chunks/0", headers=api.headers, content=b"abc").status_code == 200
    assert api.client.put(url + "/chunks/1", headers=api.headers, content=b"defg").status_code == 413
    assert api.client.put(url + "/chunks/4096", headers=api.headers, content=b"d").status_code == 400
    assert api.client.put(url + "/chunks/1", headers=api.headers, content=b"def").status_code == 200
    result = _complete(api, session)
    assert result.status_code == 200
    assert result.json()["input_sha256"] == _hash(b"abcdef")
    assert _complete(api, session).json() == result.json()


def test_preupgrade_legacy_manifest_remains_resumable(api):
    session = _create(api, {"filename": "old.mp3", "content_type": "audio/mpeg", "size_bytes": 6})
    directory = _directory(api, session)
    (directory / "session.json").write_text(json.dumps({
        "filename": "old.mp3", "content_type": "audio/mpeg", "size_bytes": 6,
    }))
    (directory / "0.part").write_bytes(b"abc")
    assert api.client.get(f"{api.base}/{session['id']}", headers=api.headers).json()["received"] == [0]
    assert api.client.put(f"{api.base}/{session['id']}/chunks/1", headers=api.headers, content=b"def").status_code == 200
    assert _complete(api, session).status_code == 200


@pytest.mark.parametrize("completed", [False, True])
def test_ownership_checks_precede_replay(api, completed):
    content = b"0123456789"
    payload = _payload(content)
    session = _create(api, payload)
    _send(api, session, content)
    if completed:
        assert _complete(api, session).status_code == 200
    other_headers, other_pet = _account(api.client)
    before = (_directory(api, session) / "session.json").read_bytes()
    for headers, expected in ((other_headers, 404), ({}, 401)):
        assert api.client.post(api.base, headers=headers, json=payload).status_code == expected
        assert api.client.get(f"{api.base}/{session['id']}", headers=headers).status_code == expected
        assert api.client.put(f"{api.base}/{session['id']}/chunks/0", headers=headers, content=content[:8]).status_code == expected
        assert api.client.post(f"{api.base}/{session['id']}/complete", headers=headers).status_code == expected
    other_base = f"/api/v1/pets/{other_pet}/media/upload-sessions"
    assert api.client.get(f"{other_base}/{session['id']}", headers=other_headers).status_code == 404
    other_session = api.client.post(other_base, headers=other_headers, json=payload)
    assert other_session.status_code == 200 and other_session.json()["state"] == "uploading"
    assert (_directory(api, session) / "session.json").read_bytes() == before
    assert api.client.delete(f"/api/v1/pets/{api.pet_id}", headers=api.headers).status_code == 200
    assert api.client.post(api.base, headers=api.headers, json=payload).status_code == 404
    assert api.client.get(f"{api.base}/{session['id']}", headers=api.headers).status_code == 404
    assert _complete(api, session).status_code == 404


@pytest.mark.parametrize("failure", ["deleted", "changed"])
def test_completed_file_loss_is_explicit_and_never_recreates_content(api, failure):
    content = b"0123456789"
    payload = _payload(content)
    session = _create(api, payload)
    _send(api, session, content)
    result = _complete(api, session).json()
    path = api.root / "uploads" / result["storage_key"]
    if failure == "deleted":
        path.unlink()
    else:
        path.write_bytes(b"xxxxxxxxxx")
    receipt = (_directory(api, session) / "session.json").read_bytes()
    for response in (
        _complete(api, session),
        api.client.get(f"{api.base}/{session['id']}", headers=api.headers),
        api.client.post(api.base, headers=api.headers, json=payload),
    ):
        assert response.status_code == 409
        assert response.json()["detail"] == "Completed upload media is missing or changed"
    assert (_directory(api, session) / "session.json").read_bytes() == receipt
    assert not path.exists() if failure == "deleted" else path.read_bytes() == b"xxxxxxxxxx"


@pytest.mark.parametrize("revoked", [False, True])
def test_disabled_account_or_revoked_token_cannot_replay_completed_session(api, revoked):
    from src.database import get_db
    from src.main import app
    from src.models.pet import Pet
    from src.models.user import User

    session = _create(api, _payload())
    _send(api, session, b"0123456789")
    assert _complete(api, session).status_code == 200
    dependency = app.dependency_overrides[get_db]()
    db = next(dependency)
    try:
        user = db.get(User, db.get(Pet, api.pet_id).user_id)
        if revoked:
            user.session_version += 1
        else:
            user.is_enabled = False
        db.commit()
    finally:
        dependency.close()
    status = 401 if revoked else 403
    assert _complete(api, session).status_code == status
    assert api.client.get(f"{api.base}/{session['id']}", headers=api.headers).status_code == status
    assert api.client.post(api.base, headers=api.headers, json=_payload()).status_code == status


@pytest.mark.parametrize("recover_by", ["complete", "get", "create"])
def test_failure_after_publish_recovers_original_result_without_reprocessing(api, monkeypatch, recover_by):
    from src.api import photos
    from src.services.media_upload_sessions import MediaUploadSessions

    content = b"0123456789"
    payload = _payload(content)
    session = _create(api, payload)
    _send(api, session, content)
    original = MediaUploadSessions._write

    def fail_receipt(self, directory, metadata):
        if metadata.get("state") == "completed":
            raise OSError("injected crash before completed receipt")
        original(self, directory, metadata)

    with monkeypatch.context() as patch:
        patch.setattr(MediaUploadSessions, "_write", fail_receipt)
        assert _complete(api, session).status_code == 500
    prepared = json.loads((_directory(api, session) / "session.json").read_text())["prepared"]["result"]
    assert (api.root / "uploads" / prepared["storage_key"]).read_bytes() == content
    monkeypatch.setattr(photos, "_store_media_content", lambda **kwargs: pytest.fail("must replay prepared result"))
    if recover_by == "complete":
        assert _complete(api, session).json() == prepared
    elif recover_by == "get":
        assert api.client.get(f"{api.base}/{session['id']}", headers=api.headers).json()["result"] == prepared
    else:
        assert _create(api, payload)["result"] == prepared
    assert _complete(api, session).json() == prepared
    assert len(list((api.root / "uploads").rglob("*.mp3"))) == 1


def test_image_hashes_and_partial_publication_recovery(api, monkeypatch):
    from src.api import photos
    from src.services import media_upload_sessions as sessions

    monkeypatch.setattr(sessions, "UPLOAD_CHUNK_BYTES", 5 * 1024 * 1024)
    monkeypatch.setattr(photos, "UPLOAD_CHUNK_BYTES", 5 * 1024 * 1024)
    image = Image.effect_noise((400, 300), 70).convert("RGB")
    output = io.BytesIO()
    image.save(output, "JPEG", quality=100)
    content = output.getvalue()
    session = _create(api, _payload(content, filename="photo.jpg", content_type="image/jpeg"))
    _send(api, session, content)
    original = os.replace

    def fail_thumbnail(source, target):
        if "uploads" in Path(target).parts and str(target).endswith(".thumb.jpg"):
            raise OSError("injected crash during publish")
        original(source, target)

    with monkeypatch.context() as patch:
        patch.setattr(sessions.os, "replace", fail_thumbnail)
        assert _complete(api, session).status_code == 500
    receipt = json.loads((_directory(api, session) / "session.json").read_text())["prepared"]["result"]
    assert receipt["input_sha256"] == _hash(content)
    assert receipt["stored_sha256"] != receipt["input_sha256"]
    monkeypatch.setattr(photos, "_store_media_content", lambda **kwargs: pytest.fail("must not reprocess image"))
    assert _complete(api, session).json() == receipt
    assert _hash((api.root / "uploads" / receipt["storage_key"]).read_bytes()) == receipt["stored_sha256"]
    assert (api.root / "uploads" / receipt["thumbnail_storage_key"]).is_file()
    assert len(list((api.root / "uploads").rglob("*.jpg"))) == 2


def test_partial_atomic_chunk_write_is_not_received(api, monkeypatch):
    from src.services import media_upload_sessions as sessions

    session = _create(api, _payload())
    original = os.replace

    def fail_part(source, target):
        if str(target).endswith(".part"):
            raise OSError("injected chunk publish failure")
        original(source, target)

    with monkeypatch.context() as patch:
        patch.setattr(sessions.os, "replace", fail_part)
        assert api.client.put(f"{api.base}/{session['id']}/chunks/0", headers=api.headers, content=b"01234567").status_code == 500
    assert api.client.get(f"{api.base}/{session['id']}", headers=api.headers).json()["received"] == []
    assert not list(_directory(api, session).glob(".writing-*"))
    _send(api, session, b"0123456789")
    assert _complete(api, session).status_code == 200


def _process_in_worker(content, staging, storage_id, metadata):
    with (staging.parent / "processed-count").open("a") as stream:
        stream.write("processed\n")
    time.sleep(0.1)
    name = f"{storage_id}.mp3"
    (staging / name).write_bytes(content)
    return {"name": metadata["filename"], "url": f"/uploads/user/pet/{name}",
            "storage_key": f"user/pet/{name}", "size_bytes": len(content)}


def _complete_worker(root, session_id, start, queue):
    from src.services.media_upload_sessions import MediaUploadSessions

    start.wait(10)
    try:
        queue.put(MediaUploadSessions(Path(root), "user", "pet").complete(session_id, _process_in_worker))
    except Exception as error:
        queue.put({"error": repr(error)})


def _crash_with_lock(root, session_id, ready):
    from src.services.media_upload_sessions import MediaUploadSessions

    store = MediaUploadSessions(Path(root), "user", "pet")
    with store._locked(store.directory(session_id)):
        ready.set()
        os._exit(23)


def _crash_after_publish(root, session_id):
    from src.services.media_upload_sessions import MediaUploadSessions

    store = MediaUploadSessions(Path(root), "user", "pet")
    original = store._write

    def write(directory, metadata):
        if metadata.get("state") == "completed":
            os._exit(24)
        original(directory, metadata)

    store._write = write
    store.complete(session_id, _process_in_worker)


def test_process_exit_after_publish_recovers_durable_prepared_result(tmp_path):
    from src.services.media_upload_sessions import MediaUploadSessions

    content = b"recover-after-process-exit"
    store = MediaUploadSessions(tmp_path, "user", "pet")
    session = store.create(**_payload(content))
    store.put(session["id"], 0, content)
    process = multiprocessing.get_context("spawn").Process(
        target=_crash_after_publish, args=(str(tmp_path), session["id"]),
    )
    process.start()
    try:
        process.join(15)
        assert process.exitcode == 24
        receipt = json.loads((store.directory(session["id"]) / "session.json").read_text())
        assert receipt["state"] == "uploading" and "prepared" in receipt
        result = receipt["prepared"]["result"]
        assert (tmp_path / "uploads" / result["storage_key"]).read_bytes() == content
        reopened = MediaUploadSessions(tmp_path, "user", "pet")
        assert reopened.get(session["id"])["result"] == result
        assert reopened.complete(session["id"], _process_in_worker) == result
        assert (store.directory(session["id"]) / "processed-count").read_text() == "processed\n"
    finally:
        if process.is_alive():
            process.terminate()
        process.join()


def test_process_restart_lock_release_and_concurrent_complete(tmp_path):
    from src.services.media_upload_sessions import MediaUploadSessions

    content = b"concurrent-process-content"
    store = MediaUploadSessions(tmp_path, "user", "pet")
    session = store.create(**_payload(content))
    store.put(session["id"], 0, content)
    context = multiprocessing.get_context("spawn")
    ready = context.Event()
    crashed = context.Process(target=_crash_with_lock, args=(str(tmp_path), session["id"], ready))
    crashed.start()
    try:
        assert ready.wait(10)
        crashed.join(10)
        assert crashed.exitcode == 23
    finally:
        if crashed.is_alive():
            crashed.terminate()
        crashed.join()
    start, queue = context.Event(), context.Queue()
    workers = [context.Process(target=_complete_worker, args=(str(tmp_path), session["id"], start, queue)) for _ in range(2)]
    try:
        for worker in workers:
            worker.start()
        start.set()
        results = [queue.get(timeout=15) for _ in workers]
        for worker in workers:
            worker.join(10)
            assert worker.exitcode == 0
        assert all("error" not in result for result in results), results
        assert results[0] == results[1]
        assert (store.directory(session["id"]) / "processed-count").read_text() == "processed\n"
        assert len(list((tmp_path / "uploads").rglob("*.mp3"))) == 1
        assert MediaUploadSessions(tmp_path, "user", "pet").get(session["id"])["result"] == results[0]
    finally:
        for worker in workers:
            if worker.is_alive():
                worker.terminate()
            worker.join()
        queue.close()
        queue.join_thread()


def test_thread_concurrent_create_returns_one_session(tmp_path):
    from src.services.media_upload_sessions import MediaUploadSessions

    def create():
        return MediaUploadSessions(tmp_path, "user", "pet").create(**_payload())

    with ThreadPoolExecutor(max_workers=4) as pool:
        sessions = list(pool.map(lambda _: create(), range(4)))
    assert all(session == sessions[0] for session in sessions)
    assert len(list((tmp_path / "upload-sessions").rglob("session.json"))) == 1
