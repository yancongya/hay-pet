"""Private media using isolated real authentication, ownership and upload APIs."""

from datetime import datetime, timedelta, timezone
import importlib
import logging
import os
from types import SimpleNamespace
from urllib.parse import parse_qs, urlsplit
from uuid import uuid4

from fastapi.testclient import TestClient
from jose import jwt
import pytest
from starlette.routing import Mount
from uvicorn.protocols.utils import get_path_with_query_string

from src.api.media_access import MediaAccessLogFilter, PRIVATE_HEADERS, PrivateFileResponse
from src.config import settings
from src.main import app
from src.models.pet import Pet
from src.models.sync import SyncChange
from src.models.user import User
from src.services import media_access, pet_lifecycle
from src.services.sync_changes import append_sync_change
from src.utils.time import utc_now
from test_record_push_projection import _account, _database

ENDPOINT = "/api/v1/media/read-urls"
CONTENT = bytes(range(128))


def _upload(api, filename="clip.webm", content=CONTENT, mime="video/webm"):
    response = api.client.post(
        f"/api/v1/pets/{api.pet_id}/media/upload", headers=api.headers,
        files={"file": (filename, content, mime)},
    )
    assert response.status_code == 200
    return response.json()


@pytest.fixture
def media_api(tmp_path, monkeypatch):
    monkeypatch.setattr(settings, "DATA_DIR", str(tmp_path))
    monkeypatch.setattr("src.api.photos.generate_video_thumbnail", lambda _: None)
    with TestClient(app) as client:
        headers, user_id, pet_id = _account(client, "private_media_owner")
        api = SimpleNamespace(client=client, headers=headers, user_id=user_id, pet_id=pet_id,
                              now=datetime(2030, 1, 2, 3, 4, 5, tzinfo=timezone.utc))
        monkeypatch.setattr(media_access, "media_now", lambda: api.now)
        api.upload = _upload(api)
        api.path = api.upload["url"]
        api.key = api.upload["storage_key"]
        api.file = tmp_path / "uploads" / api.key
        yield api


def _grant(api, path=None):
    response = api.client.post(ENDPOINT, headers=api.headers, json={"paths": [path or api.path]})
    assert response.status_code == 200
    return response.json()["items"][0]


def _token(url):
    return parse_qs(urlsplit(url).query)["access"][0]


def _assert_private(response):
    for name, value in PRIVATE_HEADERS.items():
        assert response.headers[name] == value


def test_contract_order_deduplication_and_exact_expiry(media_api):
    api = media_api
    second = _upload(api, "second.mp3", b"second", "audio/mpeg")["url"]
    response = api.client.post(ENDPOINT, headers=api.headers,
                               json={"paths": [second, api.path, second, api.path]})
    assert response.status_code == 200
    _assert_private(response)
    items = response.json()["items"]
    assert set(response.json()) == {"items"}
    assert [item["path"] for item in items] == [second, api.path]
    for item in items:
        assert set(item) == {"path", "url", "expires_at"}
        assert item["url"].startswith(item["path"] + "?access=")
        assert datetime.fromisoformat(item["expires_at"]) == api.now + timedelta(minutes=10)
        assert api.client.get(item["url"]).status_code == 200
    assert api.client.post(ENDPOINT, headers=api.headers, json={"paths": []}).json() == {"items": []}
    assert len(api.client.post(ENDPOINT, headers=api.headers,
                              json={"paths": [api.path] * 100}).json()["items"]) == 1


def test_one_hundred_distinct_files_are_signed_in_order(media_api):
    api = media_api
    paths = []
    for index in range(100):
        file = api.file.with_name(f"batch-{index}.webm")
        file.write_bytes(CONTENT)
        paths.append(f"/uploads/{api.user_id}/{api.pet_id}/{file.name}")
    paths.reverse()
    response = api.client.post(ENDPOINT, headers=api.headers, json={"paths": paths})
    assert response.status_code == 200
    items = response.json()["items"]
    assert [item["path"] for item in items] == paths
    assert len({item["url"] for item in items}) == 100
    assert len({item["expires_at"] for item in items}) == 1


def test_current_pet_bearer_grant_and_same_account_relogin(media_api):
    api = media_api
    url = _grant(api)["url"]
    login = api.client.post("/api/v1/auth/login", json={
        "username": "private_media_owner@haypet.invalid", "password": "isolated-test-password",
    })
    assert login.status_code == 200
    for path, headers in [(api.path, api.headers), (url, {}),
                          (api.path, {"Authorization": f"Bearer {login.json()['access_token']}"})]:
        response = api.client.get(path, headers=headers)
        assert response.status_code == 200
        assert response.content == CONTENT
        assert response.headers["content-type"] == "video/webm"
        assert response.headers["content-disposition"].startswith("inline;")
        _assert_private(response)


@pytest.mark.parametrize("headers", [{}, {"Authorization": "Bearer invalid"},
                                     {"Authorization": "Basic invalid"}])
def test_unauthenticated_requests(media_api, headers):
    api = media_api
    for method in ("get", "head"):
        response = getattr(api.client, method)(api.path, headers=headers)
        assert response.status_code == 401
        _assert_private(response)
    assert api.client.post(ENDPOINT, headers=headers, json={"paths": [api.path]}).status_code == 401


def test_foreign_and_unknown_sources_are_indistinguishable(media_api):
    api = media_api
    other_headers, _, other_pet = _account(api.client, "private_media_other")
    grant_url = _grant(api)["url"]
    assert api.client.get(grant_url, headers=other_headers).status_code == 404
    assert api.client.get(grant_url, headers=api.headers).status_code == 200
    paths = [api.path, api.path.replace(api.pet_id, other_pet),
             api.path.replace(api.pet_id, str(uuid4())), api.path.rsplit("/", 1)[0] + "/missing.webm"]
    for path in paths:
        response = api.client.get(path, headers=other_headers)
        assert response.status_code == 404
        assert response.json() == {"detail": "Not Found"}
        signed = api.client.post(ENDPOINT, headers=other_headers, json={"paths": [path]})
        assert signed.status_code == 404
        assert signed.json() == response.json()
    missing = api.client.post(ENDPOINT, headers=api.headers, json={"paths": [api.path, paths[-1]]})
    assert missing.status_code == 404 and missing.json() == {"detail": "Not Found"}


@pytest.mark.parametrize("state", ["disabled", "inactive", "revoked", "deleted"])
def test_live_user_state_checked_on_every_access(media_api, state):
    api = media_api
    url = _grant(api)["url"]
    if state == "revoked":
        response = api.client.post("/api/v1/auth/change-password", headers=api.headers,
                                   json={"old_password": "isolated-test-password",
                                         "new_password": "new-isolated-test-password"})
        assert response.status_code == 200
    else:
        with _database() as db:
            user = db.get(User, api.user_id)
            if state == "disabled":
                user.is_enabled = False
            elif state == "inactive":
                user.is_active = False
            else:
                db.query(User).filter_by(id=api.user_id).delete()
            db.commit()
    expected = 403 if state in {"disabled", "inactive"} else 401
    assert api.client.get(url).status_code == expected
    assert api.client.get(api.path, headers=api.headers).status_code == expected
    assert api.client.post(ENDPOINT, headers=api.headers, json={"paths": [api.path]}).status_code == expected


def test_exact_expiry_and_refresh_without_sleep(media_api):
    api = media_api
    url = _grant(api)["url"]
    api.now += timedelta(seconds=599)
    assert api.client.get(url).status_code == 200
    api.now += timedelta(seconds=1)
    assert api.client.get(url).status_code == 401
    assert api.client.get(_grant(api)["url"]).status_code == 200


def test_tampered_wrong_file_duplicate_empty_grants(media_api):
    api = media_api
    grant = _grant(api)
    token = _token(grant["url"])
    header, claims, signature = token.split(".")
    signature = ("A" if signature[0] != "A" else "B") + signature[1:]
    second = _upload(api)["url"]
    for url in (f"{api.path}?access={header}.{claims}.{signature}", f"{second}?access={token}",
                grant["url"] + "&access=" + token, api.path + "?access="):
        assert api.client.get(url).status_code == 401


def test_api_jwts_and_grants_cannot_authenticate_each_other(media_api):
    api = media_api
    token = _token(_grant(api)["url"])
    headers = {"Authorization": f"Bearer {token}"}
    assert api.client.get("/api/v1/auth/me", headers=headers).status_code == 401
    assert api.client.post(ENDPOINT, headers=headers, json={"paths": [api.path]}).status_code == 401
    assert api.client.get(api.path, headers=headers).status_code == 401
    api_token = api.headers["Authorization"].removeprefix("Bearer ")
    assert api.client.get(api.path, params={"access": api_token}).status_code == 401
    forged = jwt.encode(jwt.get_unverified_claims(token), settings.JWT_SECRET, algorithm="HS256")
    assert api.client.get(api.path, params={"access": forged}).status_code == 401


@pytest.mark.parametrize("claim,value", [
    ("aud", "haypet:api"), ("purpose", "login"), ("session_version", True),
    ("sub", "unknown-user"), ("exp", None), ("iat", "invalid"),
])
def test_grant_claim_validation(media_api, claim, value):
    api = media_api
    claims = jwt.get_unverified_claims(_token(_grant(api)["url"]))
    claims[claim] = value
    token = jwt.encode(claims, media_access._signing_key(), algorithm="HS256")
    assert api.client.get(api.path, params={"access": token}).status_code == 401


def test_proven_deleted_pet_retains_source_and_existing_grant(media_api, monkeypatch):
    api = media_api
    old = _grant(api)["url"]
    assert api.client.delete(f"/api/v1/pets/{api.pet_id}", headers=api.headers).status_code == 200
    calls = []
    predicate = pet_lifecycle.verified_parent_deletion

    def proven(db, pet_id, user_id):
        calls.append((pet_id, user_id))
        return predicate(db, pet_id, user_id)

    monkeypatch.setattr(media_access, "verified_parent_deletion", proven)
    assert api.client.get(old).content == CONTENT
    assert api.client.get(api.path, headers=api.headers).content == CONTENT
    assert api.client.get(_grant(api)["url"]).content == CONTENT
    assert len(calls) == 4 and set(calls) == {(api.pet_id, api.user_id)}
    assert api.file.read_bytes() == CONTENT


@pytest.mark.parametrize("state", ["missing-proof", "later-update", "foreign-history", "foreign-current"])
def test_lost_or_ambiguous_ownership_invalidates_existing_grant(media_api, state):
    api = media_api
    url = _grant(api)["url"]
    _, other_user, _ = _account(api.client, "private_media_collision")
    if state != "foreign-current":
        assert api.client.delete(f"/api/v1/pets/{api.pet_id}", headers=api.headers).status_code == 200
    with _database() as db:
        if state == "missing-proof":
            db.query(SyncChange).filter_by(entity_type="pet", entity_id=api.pet_id).delete()
        elif state == "foreign-current":
            db.get(Pet, api.pet_id).user_id = other_user
        else:
            append_sync_change(db, user_id=other_user if state == "foreign-history" else api.user_id,
                               entity_type="pet", entity_id=api.pet_id, action="update",
                               data=None, updated_at=utc_now())
        db.commit()
    for path, headers in [(url, {}), (api.path, api.headers)]:
        response = api.client.get(path, headers=headers)
        assert response.status_code == 404 and response.json() == {"detail": "Not Found"}
    assert api.client.post(ENDPOINT, headers=api.headers, json={"paths": [api.path]}).status_code == 404


def test_current_pet_with_foreign_history_is_ambiguous(media_api):
    api = media_api
    _, other_user, _ = _account(api.client, "private_media_collision")
    with _database() as db:
        append_sync_change(db, user_id=other_user, entity_type="pet", entity_id=api.pet_id,
                           action="delete", data=None, updated_at=utc_now())
        db.commit()
    assert api.client.get(api.path, headers=api.headers).status_code == 404


@pytest.mark.parametrize("path", [
    "https://foreign.invalid/uploads/u/p/f.png", "//foreign.invalid/uploads/u/p/f.png",
    "/uploads/u/p/../f.png", "/uploads/u/p/./f.png", "/uploads/u//f.png",
    "/uploads/u/p/%66.png", "/uploads/u/p/%2e%2e", "/uploads/u/p/%252e%252e",
    "/uploads/u/p/f.png?access=opaque", "/uploads/u/p/f.png#fragment", "/uploads/u/p/f.png/",
    "/uploads/u/p/f\\.png", "/uploads/u/p/f\x00.png", "/uploads/u/p/f .png",
    "/uploads/u/p/f.png.", "/uploads/", "", 123, None,
])
def test_malformed_batch_rejected_before_file_work(media_api, monkeypatch, path):
    api = media_api
    monkeypatch.setattr(media_access, "open_media_source", lambda _: pytest.fail("Filesystem touched"))
    response = api.client.post(ENDPOINT, headers=api.headers, json={"paths": [api.path, path]})
    assert response.status_code == 422 and "items" not in response.json()


@pytest.mark.parametrize("body", [{}, {"paths": "bad"}, {"paths": [], "extra": 1},
                                  {"paths": ["/uploads/u/p/f.png"] * 101}])
def test_batch_shape_and_limit(media_api, body):
    assert media_api.client.post(ENDPOINT, headers=media_api.headers, json=body).status_code == 422


@pytest.mark.parametrize("alias", ["encoded-name", "encoded-slash", "encoded-dot", "double-encoding", "backslash"])
def test_raw_path_aliases_rejected_before_file_work(media_api, monkeypatch, alias):
    api = media_api
    paths = {
        "encoded-name": api.path.replace("/uploads/", "/%75ploads/"),
        "encoded-slash": api.path.replace("/uploads/", "/uploads%2F"),
        "encoded-dot": api.path.replace(".webm", "%2Ewebm"),
        "double-encoding": api.path.replace(".webm", "%252Ewebm"),
        "backslash": api.path.replace(".webm", "%5C.webm"),
    }
    monkeypatch.setattr(media_access, "open_media_source", lambda _: pytest.fail("Opened an alias"))
    assert api.client.get(paths[alias], headers=api.headers).status_code == 404


@pytest.mark.parametrize("target", ["file", "pet", "user", "root", "hardlink", "directory", "case-alias"])
def test_filesystem_aliases_and_nonfiles_denied(media_api, tmp_path, target):
    api = media_api
    url = _grant(api)["url"]
    if target in {"file", "hardlink", "directory"}:
        api.file.unlink()
        outside = tmp_path / "outside.webm"
        outside.write_bytes(b"not private media")
        if target == "file":
            api.file.symlink_to(outside)
        elif target == "hardlink":
            os.link(outside, api.file)
        else:
            api.file.mkdir()
    elif target == "case-alias":
        api.file.rename(api.file.with_name(api.file.name.upper()))
    else:
        directory = {"pet": api.file.parent, "user": api.file.parent.parent,
                     "root": tmp_path / "uploads"}[target]
        replacement = tmp_path / "moved"
        directory.rename(replacement)
        directory.symlink_to(replacement, target_is_directory=True)
    assert api.client.get(url).status_code == 404
    assert api.client.get(api.path, headers=api.headers).status_code == 404
    assert api.client.post(ENDPOINT, headers=api.headers, json={"paths": [api.path]}).status_code == 404


def test_pinned_file_survives_later_path_swap(media_api, tmp_path, monkeypatch):
    api = media_api
    outside = tmp_path / "outside.webm"
    outside.write_bytes(b"foreign contents")
    original_call = PrivateFileResponse.__call__

    async def swap(self, scope, receive, send):
        try:
            api.file.rename(api.file.with_suffix(".retained"))
            api.file.symlink_to(outside)
        except PermissionError:
            if os.name != "nt":
                raise
            # Windows keeps the original file locked against replacement.
        return await original_call(self, scope, receive, send)

    monkeypatch.setattr(PrivateFileResponse, "__call__", swap)
    response = api.client.get(api.path, headers=api.headers)
    assert response.status_code == 200 and response.content == CONTENT


def test_missing_source(media_api):
    api = media_api
    url = _grant(api)["url"]
    api.file.unlink()
    for method in ("get", "head"):
        response = getattr(api.client, method)(url)
        assert response.status_code == 404
        _assert_private(response)
    response = api.client.post(ENDPOINT, headers=api.headers, json={"paths": [api.path]})
    assert response.status_code == 404 and response.json() == {"detail": "Not Found"}


@pytest.mark.parametrize("kind", ["legacy", "defaults", "restored"])
def test_unattributable_sources_cannot_be_claimed_by_record_urls(media_api, tmp_path, kind):
    api = media_api
    key = {"legacy": "legacy.webm", "defaults": "defaults/accounts/avatar.png",
           "restored": f"accounts/{api.user_id}/restored.webm"}[kind]
    path = "/uploads/" + key
    file = tmp_path / "uploads" / key
    file.parent.mkdir(parents=True, exist_ok=True)
    file.write_bytes(CONTENT)
    response = api.client.post(f"/api/v1/pets/{api.pet_id}/events", headers=api.headers,
                               json={"record_type": "daily", "description": "URL claim",
                                     "date": "2026-11-05", "images": [path]})
    assert response.status_code == 200
    assert api.client.get(path, headers=api.headers).status_code == 404
    assert api.client.post(ENDPOINT, headers=api.headers, json={"paths": [path]}).status_code == 404


@pytest.mark.parametrize("suffix", ["html", "xml", "js"])
def test_active_suffixes_are_downloads_not_active_content(media_api, suffix):
    api = media_api
    uploaded = _upload(api, f"active.{suffix}", b"<script>alert(1)</script>", "video/webm")
    response = api.client.get(_grant(api, uploaded["url"])["url"])
    assert response.status_code == 200
    assert response.headers["content-type"] == "application/octet-stream"
    assert response.headers["content-disposition"].startswith("attachment;")
    _assert_private(response)


def test_legacy_unsafe_svg_is_a_private_download_not_active_content(media_api):
    api = media_api
    legacy = api.file.with_name(uuid4().hex + ".svg")
    legacy.write_bytes(b'<svg xmlns="http://www.w3.org/2000/svg" onload="alert(1)"/>')
    path = api.path.rsplit("/", 1)[0] + "/" + legacy.name
    response = api.client.get(_grant(api, path)["url"])
    assert response.status_code == 200
    assert response.headers["content-type"] == "application/octet-stream"
    assert response.headers["content-disposition"].startswith("attachment;")
    _assert_private(response)


def test_foreign_origins_rejected(media_api):
    api = media_api
    url = _grant(api)["url"]
    for headers in ({"Origin": "https://foreign.invalid"}, {"Origin": "null"},
                    {"Sec-Fetch-Site": "same-site", "Referer": "https://foreign.invalid/page"},
                    {"Sec-Fetch-Site": "cross-site", "Referer": "https://foreign.invalid/page"}):
        assert api.client.get(url, headers=headers).status_code == 403
        assert api.client.post(ENDPOINT, headers={**api.headers, **headers},
                               json={"paths": [api.path]}).status_code == 403
    for origin in ("http://testserver", settings.CORS_ORIGINS[0]):
        assert api.client.get(url, headers={"Origin": origin}).status_code == 200
        assert api.client.get(url, headers={"Sec-Fetch-Site": "same-site",
                                            "Referer": origin + "/page"}).status_code == 200


def test_no_upload_mount_or_spa_static_bypass(media_api, tmp_path, monkeypatch):
    api = media_api
    main = importlib.import_module("src.main")
    static = tmp_path / "static"
    static.mkdir()
    (static / "index.html").write_text("SPA only")
    (static / "uploads").mkdir()
    (static / "uploads" / "fake.webm").write_bytes(CONTENT)
    (static / "alias.webm").symlink_to(api.file)
    monkeypatch.setattr(main, "static_dir", static)
    assert not any(isinstance(route, Mount) and route.path == "/uploads" for route in app.routes)
    for path in ("/uploads", "/uploads/", "/uploads/fake.webm", "/UPLOADS/fake.webm",
                 "/uploads/unknown/path/file.webm",
                 "/uploads%2Ffake.webm", "/%75ploads/fake.webm",
                 "/%2Fuploads/fake.webm",
                 "/x/%2e%2e/%2e%2e/" + api.path.lstrip("/")):
        response = api.client.get(path)
        assert response.status_code in {401, 404}
        assert response.content != CONTENT and response.content != b"SPA only"
    assert api.client.get("/alias.webm").content != CONTENT
    os.link(api.file, static / "hardlink.webm")
    assert api.client.get("/hardlink.webm").content != CONTENT
    (static / "index.html").unlink()
    (static / "index.html").symlink_to(api.file)
    assert api.client.get("/").content != CONTENT
    assert api.client.get("/some-spa-page").content != CONTENT
    monkeypatch.setattr(main, "static_dir", tmp_path)
    assert api.client.get(api.path.replace("/uploads/", "/UPLOADS/")).status_code == 404
    assert api.client.get("/outside/%2e%2e/" + api.path.lstrip("/")).status_code == 404


def test_server_access_logging_redacts_grants_on_success_and_errors(media_api, caplog):
    api = media_api
    token = _token(_grant(api)["url"])
    logger = logging.getLogger("haypet.private-media.test-access")

    async def logged_app(scope, receive, send):
        async def logged_send(message):
            if message["type"] == "http.response.start":
                logger.info("%s", get_path_with_query_string(scope))
            await send(message)
        await app(scope, receive, logged_send)

    with TestClient(logged_app) as client, caplog.at_level(logging.INFO, logger=logger.name):
        assert client.get(api.path, params={"access": token}).status_code == 200
        assert client.get("/uploads/missing", params={"access": token}).status_code == 401
        assert client.get("/api/v1/auth/me", params={"access": token}).status_code == 401
        assert client.get(api.path + "?%61ccess=" + token).status_code == 200
    messages = [record.getMessage() for record in caplog.records if record.name == logger.name]
    assert len(messages) == 4
    assert all(token not in message and "REDACTED" in message for message in messages)
    assert all(token not in record.getMessage() for record in caplog.records)


def test_access_log_filter_preserves_uvicorn_arguments(media_api):
    token = _token(_grant(media_api)["url"])
    for parameter in ("access", "%61ccess"):
        record = logging.LogRecord("uvicorn.access", logging.INFO, __file__, 1,
                                   '%s - "%s %s HTTP/%s" %d',
                                   ("127.0.0.1", "GET", media_api.path + f"?{parameter}={token}&q=keep", "1.1", 200), None)
        assert MediaAccessLogFilter().filter(record)
        assert len(record.args) == 5 and record.args[-1] == 200
        assert token not in record.getMessage()
        assert "REDACTED" in record.getMessage() and "q=keep" in record.getMessage()
