"""Real avatar upload, published configuration and ZIP restoration access."""

import io
import json
from pathlib import Path
from uuid import uuid4

from PIL import Image
import pytest

from src.config import settings
from src.models.user import User
from test_private_media import CONTENT, ENDPOINT, _assert_private, _grant, _upload, media_api
from test_record_push_projection import _account, _database


SVG = b'''<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 32 32">
<defs><linearGradient id="paint"><stop offset="0" stop-color="#008877"/>
<stop offset="1" stop-color="#bb3344"/></linearGradient></defs>
<circle cx="16" cy="16" r="12" fill="url(#paint)"/><title>Account avatar</title></svg>'''


def _png():
    data = io.BytesIO()
    Image.new("RGB", (32, 24), "green").save(data, "PNG")
    return data.getvalue()


def _avatar(api, *, global_=False, suffix="png", content=None):
    content = content if content is not None else SVG if suffix == "svg" else _png()
    endpoint = "/api/v1/pet-config/avatars" if global_ else "/api/v1/pet-config/me/avatars"
    response = api.client.post(endpoint, headers=api.headers, data={"name": "Uploaded avatar"},
                               files={"file": (f"avatar.{suffix}", content,
                                               "image/svg+xml" if suffix == "svg" else "image/png")})
    assert response.status_code == 200
    return response.json()["avatar_presets"][-1]["asset"], content


def _signed(api, headers, path):
    response = api.client.post(ENDPOINT, headers=headers, json={"paths": [path]})
    assert response.status_code == 200
    return response.json()["items"][0]["url"]


def _assert_read(api, headers, path, content, mime):
    url = _signed(api, headers, path)
    for target, auth in ((url, {}), (path, headers)):
        response = api.client.get(target, headers=auth)
        assert response.status_code == 200
        assert response.content == content
        assert response.headers["content-type"] == mime
        assert response.headers["content-disposition"].startswith("inline;")
        _assert_private(response)
        head = api.client.head(target, headers=auth)
        assert head.status_code == 200 and head.content == b""
        assert int(head.headers["content-length"]) == len(content)
    assert api.client.get(path).status_code == 401
    return url


@pytest.mark.parametrize("suffix,mime", [("png", "image/png"), ("svg", "image/svg+xml")])
def test_account_avatar_real_upload_read_and_cross_account_denial(media_api, suffix, mime):
    api = media_api
    path, content = _avatar(api, suffix=suffix)
    assert path.startswith(f"/uploads/defaults/accounts/{api.user_id}/")
    _assert_read(api, api.headers, path, content, mime)
    other, _, pet_id = _account(api.client, "avatar_foreign")
    # A persisted record URL still cannot confer ownership of another account's file.
    created = api.client.post(f"/api/v1/pets/{pet_id}/events", headers=other,
                              json={"record_type": "daily", "description": "Foreign claim",
                                    "date": "2026-11-05", "images": [path]})
    assert created.status_code == 200
    assert api.client.get(path, headers=other).status_code == 404
    assert api.client.post(ENDPOINT, headers=other, json={"paths": [path]}).status_code == 404


@pytest.mark.parametrize("suffix,mime", [("png", "image/png"), ("svg", "image/svg+xml")])
def test_global_avatar_publication_removal_and_rollback(media_api, suffix, mime):
    api = media_api
    path, content = _avatar(api, global_=True, suffix=suffix)
    other, other_id, _ = _account(api.client, "global_avatar_reader")
    old = _assert_read(api, other, path, content, mime)
    published = api.client.get("/api/v1/pet-config").json()
    version = published["version"]
    assert any(item["asset"] == path for item in published["avatar_presets"])
    forbidden = api.client.post("/api/v1/pet-config/avatars", headers=other, data={"name": "Denied"},
                                files={"file": ("avatar.png", _png(), "image/png")})
    assert forbidden.status_code == 403
    with _database() as db:
        db.get(User, other_id).is_enabled = False
        db.commit()
    assert api.client.get(old).status_code == 403
    with _database() as db:
        db.get(User, other_id).is_enabled = True
        db.commit()
    published["avatar_presets"] = [item for item in published["avatar_presets"] if item["asset"] != path]
    assert api.client.put("/api/v1/pet-config", headers=api.headers,
                           json={"config": published}).status_code == 200
    assert api.client.get(old).status_code == 404
    assert api.client.post(ENDPOINT, headers=other, json={"paths": [path]}).status_code == 404
    assert (Path(settings.DATA_DIR) / path.lstrip("/")).is_file()
    assert api.client.post(f"/api/v1/pet-config/history/{version}/rollback", headers=api.headers).status_code == 200
    _assert_read(api, other, path, content, mime)


def test_only_exact_current_global_reference_authorizes_access(media_api):
    api = media_api
    path, content = _avatar(api, global_=True)
    stored = Path(settings.DATA_DIR) / path.lstrip("/")
    unreferenced = stored.with_name(uuid4().hex + ".png")
    unreferenced.write_bytes(content)
    sibling = path.rsplit("/", 1)[0] + "/" + unreferenced.name
    assert api.client.post(ENDPOINT, headers=api.headers, json={"paths": [sibling]}).status_code == 404
    config = api.client.get("/api/v1/pet-config").json()
    for alias in (path + "?x=1", "https://foreign.invalid" + path, path.replace(".png", "%2epng")):
        config["avatar_presets"] = [{"id": "alias", "name": "Alias", "asset": alias}]
        assert api.client.put("/api/v1/pet-config", headers=api.headers,
                               json={"config": config}).status_code == 200
        assert api.client.get(path, headers=api.headers).status_code == 404


def test_global_reference_does_not_publish_account_media(media_api):
    api = media_api
    path, _ = _avatar(api)
    other, _, _ = _account(api.client, "global_claim_reader")
    config = api.client.get("/api/v1/pet-config").json()
    config["avatar_presets"].append({"id": "claim", "name": "Claim", "asset": path})
    assert api.client.put("/api/v1/pet-config", headers=api.headers,
                           json={"config": config}).status_code == 200
    assert api.client.get(path, headers=other).status_code == 404


@pytest.mark.parametrize("suffix", ["png", "svg"])
def test_real_zip_roundtrip_restored_account_media_and_avatar(media_api, suffix):
    api = media_api
    source_avatar, avatar_bytes = _avatar(api, suffix=suffix)
    photo = api.client.post(f"/api/v1/pets/{api.pet_id}/photos", headers=api.headers,
                            json={key: api.upload[key] for key in
                                  ("name", "url", "type", "mime_type", "size_bytes", "storage_key")})
    assert photo.status_code == 200
    exported = api.client.get("/api/v1/data/export?format=zip", headers=api.headers)
    assert exported.status_code == 200
    target, target_id, _ = _account(api.client, "restored_account")
    response = api.client.post("/api/v1/data/import", headers=target,
                               files={"file": ("account.zip", exported.content, "application/zip")})
    assert response.status_code == 200
    payload = api.client.get("/api/v1/data/export", headers=target).json()
    restored = payload["photos"][0]
    assert restored["storage_key"].startswith(f"accounts/{target_id}/")
    _assert_read(api, target, restored["url"], CONTENT, "video/webm")
    avatar = payload["account_config_override"]["avatar_presets"][0]["asset"]
    assert avatar.startswith(f"/uploads/defaults/accounts/{target_id}/")
    _assert_read(api, target, avatar, avatar_bytes, "image/svg+xml" if suffix == "svg" else "image/png")
    for path in (restored["url"], avatar):
        assert api.client.get(path, headers=api.headers).status_code == 404
        assert api.client.post(ENDPOINT, headers=api.headers, json={"paths": [path]}).status_code == 404
    assert api.client.get(source_avatar, headers=target).status_code == 404


def test_real_zip_roundtrip_restores_private_thumbnail(media_api):
    api = media_api
    uploaded = _upload(api, "photo.png", _png(), "image/png")
    thumbnail = api.client.get(uploaded["thumbnail_url"], headers=api.headers).content
    assert Image.open(io.BytesIO(thumbnail)).format == "JPEG"
    payload = {key: uploaded[key] for key in
               ("name", "url", "type", "mime_type", "size_bytes", "storage_key")}
    payload["metadata"] = {key: uploaded[key] for key in
                           ("thumbnail_url", "thumbnail_storage_key")}
    assert api.client.post(f"/api/v1/pets/{api.pet_id}/photos", headers=api.headers,
                           json=payload).status_code == 200
    exported = api.client.get("/api/v1/data/export?format=zip", headers=api.headers)
    target, target_id, _ = _account(api.client, "restored_thumbnail")
    assert api.client.post("/api/v1/data/import", headers=target,
                           files={"file": ("account.zip", exported.content,
                                           "application/zip")}).status_code == 200
    restored = api.client.get("/api/v1/data/export", headers=target).json()["photos"][0]
    metadata = json.loads(restored["metadata_json"])
    key = metadata["thumbnail_storage_key"]
    assert key.startswith(f"accounts/{target_id}/") and key.endswith(".thumb.jpg")
    _assert_read(api, target, metadata["thumbnail_url"], thumbnail, "image/jpeg")
    assert api.client.get(metadata["thumbnail_url"], headers=api.headers).status_code == 404
    assert api.client.post(ENDPOINT, headers=api.headers,
                           json={"paths": [metadata["thumbnail_url"]]}).status_code == 404


@pytest.mark.parametrize("namespace", ["account", "global", "imported"])
@pytest.mark.parametrize("parent", [False, True])
def test_supported_namespaces_still_reject_symlink_aliases(media_api, tmp_path, namespace, parent):
    api = media_api
    if namespace == "imported":
        key = f"accounts/{api.user_id}/{uuid4().hex}.png"
        file = tmp_path / "uploads" / key
        file.parent.mkdir(parents=True)
        file.write_bytes(_png())
        path = "/uploads/" + key
    else:
        path, _ = _avatar(api, global_=namespace == "global")
        file = tmp_path / path.lstrip("/")
    url = _grant(api, path)["url"]
    source = file.parent if parent else file
    replacement = tmp_path / "relocated"
    source.rename(replacement)
    source.symlink_to(replacement, target_is_directory=parent)
    assert api.client.get(url).status_code == 404
    assert api.client.get(path, headers=api.headers).status_code == 404
    assert api.client.post(ENDPOINT, headers=api.headers, json={"paths": [path]}).status_code == 404


@pytest.mark.parametrize("template", [
    "accounts/{owner}/not-generated.png", "accounts/{owner}/{name}.tar.svg",
    "defaults/accounts/{owner}/not-generated.png", "defaults/accounts/{owner}/{name}.html",
    "defaults/accounts/other/{name}.png", "accounts/other/{name}.png",
    "defaults/global/not-generated.png", "defaults/global/{name}.html",
    "defaults/unknown/{name}.png",
])
def test_namespace_shape_filename_and_owner_guards(media_api, template):
    api = media_api
    key = template.format(owner=api.user_id, name=uuid4().hex)
    file = Path(settings.DATA_DIR) / "uploads" / key
    file.parent.mkdir(parents=True, exist_ok=True)
    file.write_bytes(_png())
    path = "/uploads/" + key
    assert api.client.get(path, headers=api.headers).status_code == 404
    assert api.client.post(ENDPOINT, headers=api.headers, json={"paths": [path]}).status_code == 404


@pytest.mark.parametrize("content", [
    b'<svg xmlns="http://www.w3.org/2000/svg" onload="alert(1)"/>',
    b'<svg xmlns="http://www.w3.org/2000/svg"><script>alert(1)</script></svg>',
    b'<svg xmlns="http://www.w3.org/2000/svg"><foreignObject/></svg>',
    b'<svg xmlns="http://www.w3.org/2000/svg"><image href="https://foreign.invalid/a"/></svg>',
    b'<svg xmlns="http://www.w3.org/2000/svg"><use href="https://foreign.invalid/a"/></svg>',
    b'<svg xmlns="http://www.w3.org/2000/svg"><path fill="url(https://foreign.invalid/a)"/></svg>',
    b'<svg xmlns="http://www.w3.org/2000/svg"><style>@import "https://foreign.invalid";</style></svg>',
    b'<?xml-stylesheet href="https://foreign.invalid/a"?><svg xmlns="http://www.w3.org/2000/svg"/>',
    b'<!DOCTYPE svg [<!ENTITY x SYSTEM "file:///etc/passwd">]><svg xmlns="http://www.w3.org/2000/svg">&x;</svg>',
    b'<html><script>alert(1)</script></html>',
])
@pytest.mark.parametrize("global_", [False, True])
def test_unsafe_svg_avatar_is_not_rendered_or_signed(media_api, content, global_):
    api = media_api
    root = Path(settings.DATA_DIR) / "uploads"
    before = {file for file in root.rglob("*") if file.is_file()}
    endpoint = "/api/v1/pet-config/avatars" if global_ else "/api/v1/pet-config/me/avatars"
    rejected = api.client.post(endpoint, headers=api.headers, data={"name": "Unsafe"},
                               files={"file": ("avatar.svg", content, "image/svg+xml")})
    assert rejected.status_code == 400
    assert {file for file in root.rglob("*") if file.is_file()} == before
    # Older or externally corrupted files are still rejected at read/sign time.
    path, _ = _avatar(api, global_=global_, suffix="svg")
    (Path(settings.DATA_DIR) / path.lstrip("/")).write_bytes(content)
    assert api.client.get(path, headers=api.headers).status_code == 404
    assert api.client.post(ENDPOINT, headers=api.headers, json={"paths": [path]}).status_code == 404


def test_avatar_raster_rejects_invalid_or_mismatched_bytes_before_write(media_api):
    api = media_api
    root = Path(settings.DATA_DIR) / "uploads"
    before = {file for file in root.rglob("*") if file.is_file()}
    for name, content, mime in [("fake.png", b"not an image", "image/png"),
                                ("wrong.jpg", _png(), "image/jpeg")]:
        response = api.client.post("/api/v1/pet-config/me/avatars", headers=api.headers,
                                   data={"name": "Invalid"}, files={"file": (name, content, mime)})
        assert response.status_code == 400
        assert {file for file in root.rglob("*") if file.is_file()} == before
    valid = api.client.post("/api/v1/pet-config/me/avatars", headers=api.headers,
                            data={"name": "Valid generic MIME"},
                            files={"file": ("avatar.png", _png(), "application/octet-stream")})
    assert valid.status_code == 200


def test_global_raster_requires_actual_image_and_validates_each_read(media_api):
    api = media_api
    path, _ = _avatar(api, global_=True)
    url = _grant(api, path)["url"]
    file = Path(settings.DATA_DIR) / path.lstrip("/")
    file.write_bytes(b"<script>not a PNG</script>")
    assert api.client.get(url).status_code == 404
    assert api.client.post(ENDPOINT, headers=api.headers, json={"paths": [path]}).status_code == 404


def _upload_svg(api, content, content_type, chunked):
    endpoint = f"/api/v1/pets/{api.pet_id}/media"
    if not chunked:
        return api.client.post(endpoint + "/upload", headers=api.headers,
                               files={"file": ("restored.svg", content, content_type)})
    session = api.client.post(endpoint + "/upload-sessions", headers=api.headers, json={
        "filename": "restored.svg", "content_type": content_type, "size_bytes": len(content),
    })
    assert session.status_code == 200
    endpoint += f"/upload-sessions/{session.json()['id']}"
    assert api.client.put(endpoint + "/chunks/0", headers=api.headers, content=content).status_code == 200
    return api.client.post(endpoint + "/complete", headers=api.headers)


@pytest.mark.parametrize("content_type", ["application/octet-stream", "image/svg+xml"])
@pytest.mark.parametrize("chunked", [False, True])
def test_safe_private_svg_can_be_reuploaded_and_read_for_recovery(media_api, content_type, chunked):
    api = media_api
    original, content = _avatar(api, suffix="svg")
    downloaded = api.client.get(_signed(api, api.headers, original))
    assert downloaded.status_code == 200 and downloaded.content == content
    response = _upload_svg(api, downloaded.content, content_type, chunked)
    assert response.status_code == 200
    uploaded = response.json()
    assert uploaded["type"] == "image" and uploaded["mime_type"] == "image/svg+xml"
    assert uploaded["storage_key"].startswith(f"{api.user_id}/{api.pet_id}/")
    assert uploaded["storage_key"].endswith(".svg") and uploaded["size_bytes"] == len(content)
    assert uploaded["compressed"] is False
    url = _assert_read(api, api.headers, uploaded["url"], content, "image/svg+xml")
    ranged = api.client.get(url, headers={"Range": "bytes=0-15"})
    assert ranged.status_code == 206 and ranged.content == content[:16]
    other, _, _ = _account(api.client, "recovered_svg_foreign")
    assert api.client.get(uploaded["url"], headers=other).status_code == 404
    assert api.client.post(ENDPOINT, headers=other, json={"paths": [uploaded["url"]]}).status_code == 404


@pytest.mark.parametrize("chunked", [False, True])
@pytest.mark.parametrize("content", [
    b'<svg xmlns="http://www.w3.org/2000/svg" onload="alert(1)"/>',
    b'<svg xmlns="http://www.w3.org/2000/svg"><script>alert(1)</script></svg>',
    b'<svg xmlns="http://www.w3.org/2000/svg"><use href="https://foreign.invalid/a"/></svg>',
    b'<html><script>alert(1)</script></html>',
])
def test_svg_media_upload_rejects_active_content_before_writing_source(media_api, content, chunked):
    api = media_api
    root = Path(settings.DATA_DIR) / "uploads"
    before = {file for file in root.rglob("*") if file.is_file()}
    assert _upload_svg(api, content, "application/octet-stream", chunked).status_code == 400
    assert {file for file in root.rglob("*") if file.is_file()} == before


def test_svg_media_upload_requires_authenticated_pet_owner(media_api):
    api = media_api
    endpoint = f"/api/v1/pets/{api.pet_id}/media/upload"
    files = {"file": ("restored.svg", SVG, "application/octet-stream")}
    assert api.client.post(endpoint, files=files).status_code == 401
    other, _, _ = _account(api.client, "svg_upload_foreign")
    assert api.client.post(endpoint, headers=other, files=files).status_code == 404
