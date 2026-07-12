from datetime import datetime, timedelta, timezone
from uuid import uuid4

from fastapi.testclient import TestClient

from src.main import app


def _headers(client: TestClient, username: str) -> dict[str, str]:
    client.post(
        "/api/v1/auth/register",
        json={
            "username": username,
            "email": f"{username}@example.com",
            "password": "test123456",
        },
    )
    response = client.post(
        "/api/v1/auth/login",
        json={"username": username, "password": "test123456"},
    )
    return {"Authorization": f"Bearer {response.json()['access_token']}"}


def _tag_payload(tag_id: str, **overrides) -> dict:
    payload = {
        "id": tag_id,
        "scope": "photo",
        "name": "Favorite",
        "icon": "Heart",
        "color": "#ff0000",
        "sort": 10,
        "enabled": True,
    }
    payload.update(overrides)
    return payload


def test_user_tag_crud_scope_uniqueness_and_soft_delete():
    client = TestClient(app)
    headers = _headers(client, "tag_crud")
    tag_id = str(uuid4())

    created = client.post(
        "/api/v1/tags", headers=headers, json=_tag_payload(tag_id)
    )
    assert created.status_code == 201
    assert created.json()["id"] == tag_id
    assert created.json()["normalized_name"] == "favorite"
    assert created.json()["version"] == 1

    duplicate = client.post(
        "/api/v1/tags",
        headers=headers,
        json=_tag_payload(str(uuid4()), name="  FAVORITE  "),
    )
    assert duplicate.status_code == 409
    assert client.post(
        "/api/v1/tags",
        headers=headers,
        json=_tag_payload(str(uuid4()), scope="event"),
    ).status_code == 201
    assert client.post(
        "/api/v1/tags",
        headers=headers,
        json=_tag_payload(str(uuid4()), scope="unknown"),
    ).status_code == 422

    updated = client.put(
        f"/api/v1/tags/{tag_id}", headers=headers, json={"name": "Best", "sort": 20}
    )
    assert updated.status_code == 200
    assert updated.json()["normalized_name"] == "best"
    assert updated.json()["version"] == 2

    deleted = client.delete(f"/api/v1/tags/{tag_id}", headers=headers)
    assert deleted.status_code == 204
    assert all(item["id"] != tag_id for item in client.get("/api/v1/tags", headers=headers).json())
    tombstones = client.get("/api/v1/tags?include_deleted=true", headers=headers).json()
    tombstone = next(item for item in tombstones if item["id"] == tag_id)
    assert tombstone["deleted_at"] is not None
    assert tombstone["enabled"] is False

    resurrect = client.post(
        "/api/v1/tags", headers=headers, json=_tag_payload(tag_id, name="Resurrected")
    )
    assert resurrect.status_code == 409
    assert "cannot be reused" in resurrect.json()["detail"]


def test_user_tags_are_account_isolated():
    client = TestClient(app)
    owner = _headers(client, "tag_owner")
    other = _headers(client, "tag_other")
    tag_id = str(uuid4())
    assert client.post("/api/v1/tags", headers=owner, json=_tag_payload(tag_id)).status_code == 201

    assert client.get("/api/v1/tags", headers=other).json() == []
    assert client.put(f"/api/v1/tags/{tag_id}", headers=other, json={"name": "Stolen"}).status_code == 404
    assert client.delete(f"/api/v1/tags/{tag_id}", headers=other).status_code == 404


def test_rest_writes_are_available_to_sync_pull():
    client = TestClient(app)
    headers = _headers(client, "tag_rest_pull")
    tag_id = str(uuid4())
    client.post("/api/v1/tags", headers=headers, json=_tag_payload(tag_id))

    pull = client.get("/api/v1/sync/pull?cursor=0", headers=headers)
    assert pull.status_code == 200
    change = pull.json()["changes"][0]
    assert change["entity_type"] == "user_tag"
    assert change["entity_id"] == tag_id
    assert change["action"] == "create"
    assert change["data"]["name"] == "Favorite"


def test_sync_push_projects_user_tag_and_rejects_stale_or_invalid_changes():
    client = TestClient(app)
    headers = _headers(client, "tag_sync_push")
    tag_id = str(uuid4())
    now = datetime.now(timezone.utc) - timedelta(minutes=1)
    timestamp = now.isoformat().replace("+00:00", "Z")

    change = {
        "entity_type": "user_tag",
        "entity_id": tag_id,
        "action": "create",
        "data": _tag_payload(tag_id, scope="online_lesson"),
        "device_id": "flutter-a",
        "updated_at": timestamp,
    }
    accepted = client.post("/api/v1/sync/push", headers=headers, json={"changes": [change]})
    assert accepted.json()["results"][0]["status"] == "accepted"
    tags = client.get("/api/v1/tags?scope=online_lesson", headers=headers).json()
    assert [tag["id"] for tag in tags] == [tag_id]

    repeated = client.post("/api/v1/sync/push", headers=headers, json={"changes": [change]})
    assert repeated.json()["results"][0]["status"] == "skipped"
    stale = {**change, "action": "update", "data": {"name": "Old"}}
    stale["updated_at"] = (now - timedelta(seconds=1)).isoformat().replace("+00:00", "Z")
    assert client.post("/api/v1/sync/push", headers=headers, json={"changes": [stale]}).json()["results"][0]["reason"] == "older_than_existing"

    invalid = {**change, "entity_id": str(uuid4()), "data": {"scope": "bad", "name": "No"}}
    assert client.post("/api/v1/sync/push", headers=headers, json={"changes": [invalid]}).json()["results"][0]["reason"] == "invalid_user_tag_payload"
    foreign = {**change, "entity_id": str(uuid4()), "data": {**_tag_payload(str(uuid4())), "user_id": "another-user"}}
    assert client.post("/api/v1/sync/push", headers=headers, json={"changes": [foreign]}).json()["results"][0]["reason"] in {"account_mismatch", "entity_id_mismatch"}


def test_sync_push_rejects_unknown_entity_and_action():
    client = TestClient(app)
    headers = _headers(client, "tag_sync_whitelist")
    base = {
        "entity_id": str(uuid4()),
        "data": {},
        "updated_at": datetime.now(timezone.utc).isoformat(),
    }
    response = client.post(
        "/api/v1/sync/push",
        headers=headers,
        json={"changes": [{**base, "entity_type": "secret", "action": "create"}, {**base, "entity_type": "pet", "action": "merge"}]},
    )
    assert [item["reason"] for item in response.json()["results"]] == [
        "unsupported_entity_type",
        "unsupported_action",
    ]
