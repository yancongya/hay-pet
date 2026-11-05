from datetime import datetime, timedelta, timezone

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
    login = client.post(
        "/api/v1/auth/login",
        json={"username": username, "password": "test123456"},
    )
    headers = {"Authorization": f"Bearer {login.json()['access_token']}"}
    response = client.post("/api/v1/pets", headers=headers,
                           json={"name": "Sync pet", "type": "parrot"})
    assert response.status_code == 200
    return headers


def _change(
    entity_id: str,
    updated_at: datetime,
    *,
    action: str = "update",
    device_id: str = "device-a",
    value: str = "new",
) -> dict:
    return {
        "entity_type": "event",
        "entity_id": entity_id,
        "action": action,
        "data": {} if action == "delete" else {
            "record_type": "care", "description": value, "date": "2026-11-03",
        },
        "device_id": device_id,
        "updated_at": updated_at.astimezone(timezone.utc).isoformat(),
    }


def _push(client: TestClient, headers: dict[str, str], *changes: dict):
    pet_id = client.get("/api/v1/pets", headers=headers).json()[0]["id"]
    for change in changes:
        if change["data"] is not None:
            change["data"]["pet_id"] = pet_id
    return client.post(
        "/api/v1/sync/push", headers=headers, json={"changes": list(changes)}
    )


def _event_changes(client: TestClient, headers: dict[str, str]) -> list[dict]:
    changes = client.get("/api/v1/sync/pull?cursor=0", headers=headers).json()["changes"]
    pet = client.get("/api/v1/pets", headers=headers).json()[0]
    assert changes[0]["entity_type"] == "pet"
    assert changes[0]["action"] == "create"
    assert changes[0]["data"] == pet
    assert all(change["entity_type"] == "event" for change in changes[1:])
    return changes[1:]


def test_lww_rejects_stale_update_and_pull_keeps_winner():
    client = TestClient(app)
    headers = _headers(client, "edge_lww")
    now = datetime.now(timezone.utc) - timedelta(minutes=1)

    assert _push(client, headers, _change("event-1", now, value="winner")).json()[
        "results"
    ][0]["status"] == "accepted"
    stale = _push(
        client,
        headers,
        _change("event-1", now - timedelta(seconds=1), value="stale"),
    )

    assert stale.json()["results"][0] == {
        "entity_type": "event",
        "entity_id": "event-1",
        "status": "rejected",
        "reason": "older_than_existing",
    }
    assert [c["data"]["description"] for c in _event_changes(client, headers)] == ["winner"]


def test_equal_timestamp_duplicate_is_skipped_without_duplicate_event():
    client = TestClient(app)
    headers = _headers(client, "edge_duplicate")
    now = datetime.now(timezone.utc) - timedelta(minutes=1)
    change = _change("event-1", now)

    first = _push(client, headers, change)
    duplicate = _push(client, headers, change)

    assert first.json()["results"][0]["status"] == "accepted"
    assert duplicate.json()["results"][0]["status"] == "skipped"
    assert len(_event_changes(client, headers)) == 1


def test_tombstone_rejects_older_update_and_prevents_resurrection():
    client = TestClient(app)
    headers = _headers(client, "edge_tombstone")
    now = datetime.now(timezone.utc) - timedelta(minutes=1)

    # An offline create/delete sends only the explicit parent, not an unowned ID.
    deleted = _push(client, headers, _change("event-1", now, action="delete"))
    assert deleted.json()["results"][0]["status"] == "accepted"
    resurrection = _push(
        client,
        headers,
        _change("event-1", now - timedelta(seconds=1), value="resurrected"),
    )

    assert resurrection.json()["results"][0]["reason"] == "older_than_existing"
    changes = _event_changes(client, headers)
    pet_id = client.get("/api/v1/pets", headers=headers).json()[0]["id"]
    assert [(change["action"], change["data"]) for change in changes] == [("delete", {"pet_id": pet_id})]


def test_pull_and_lww_state_are_isolated_per_account():
    client = TestClient(app)
    first = _headers(client, "edge_account_a")
    second = _headers(client, "edge_account_b")
    now = datetime.now(timezone.utc) - timedelta(minutes=1)

    _push(client, first, _change("shared-id", now, value="account-a"))
    second_push = _push(
        client,
        second,
        _change("shared-id", now - timedelta(seconds=5), value="account-b"),
    )

    assert second_push.json()["results"][0]["status"] == "rejected"
    assert _event_changes(client, second) == []
    assert _push(client, second, _change("own-id", now, value="account-b")).json()["results"][0]["status"] == "accepted"
    assert _event_changes(client, first)[0][
        "data"
    ]["description"] == "account-a"
    assert _event_changes(client, second)[0][
        "data"
    ]["description"] == "account-b"


def test_revoked_device_cannot_heartbeat_or_push():
    client = TestClient(app)
    headers = _headers(client, "edge_revoked")
    device = client.post(
        "/api/v1/devices",
        headers=headers,
        json={"name": "Edge phone", "platform": "android"},
    ).json()
    client.post(f"/api/v1/devices/{device['id']}/revoke", headers=headers)

    heartbeat = client.post(
        f"/api/v1/devices/{device['id']}/heartbeat", headers=headers
    )
    pushed = _push(
        client,
        headers,
        _change("event-1", datetime.now(timezone.utc), device_id=device["id"]),
    )

    assert heartbeat.status_code == 404
    assert pushed.json()["results"][0]["reason"] == "device_revoked"
    assert _event_changes(client, headers) == []
