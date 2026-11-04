"""Password operations must target one authorized account in an isolated DB."""

import pytest
from fastapi.testclient import TestClient

from src.main import app


@pytest.fixture
def accounts():
    # Use the overridden request DB without starting application background jobs.
    client = TestClient(app)
    users = []
    for name in ("operator", "target", "unrelated"):
        response = client.post("/api/v1/auth/register", json={
            "username": name, "email": f"{name}@example.com",
            "password": "original123",
        })
        assert response.status_code == 200
        users.append(response.json())
    assert users[0]["user"]["is_admin"]
    yield client, users
    client.close()


def headers(session):
    return {"Authorization": f"Bearer {session['access_token']}"}


def login(client, session, password):
    return client.post("/api/v1/auth/login", json={
        "username": session["user"]["username"], "password": password,
    })


def test_admin_reset_only_changes_target_member(accounts):
    client, (admin, target, other) = accounts
    response = client.post(
        f"/api/v1/auth/members/{target['user']['id']}/password",
        headers=headers(admin), json={"new_password": "replacement123"},
    )
    assert response.status_code == 200
    assert login(client, target, "original123").status_code == 401
    assert login(client, target, "replacement123").json()["user"]["id"] == target["user"]["id"]
    for untouched in (admin, other):
        assert login(client, untouched, "original123").status_code == 200
        assert login(client, untouched, "replacement123").status_code == 401


def test_reset_requires_enabled_admin_and_existing_other_member(accounts):
    client, (admin, target, other) = accounts
    path = f"/api/v1/auth/members/{other['user']['id']}/password"
    body = {"new_password": "replacement123"}
    assert client.post(path, json=body).status_code == 401
    assert client.post(path, headers=headers(target), json=body).status_code == 403
    assert client.post("/api/v1/auth/members/missing/password", headers=headers(admin), json=body).status_code == 404
    assert client.post(f"/api/v1/auth/members/{admin['user']['id']}/password", headers=headers(admin), json=body).status_code == 400
    assert client.patch(f"/api/v1/auth/members/{target['user']['id']}", headers=headers(admin), json={"is_admin": True, "is_enabled": False}).status_code == 200
    assert client.post(path, headers=headers(target), json=body).status_code == 403
    assert client.get("/api/v1/auth/me", headers=headers(target)).status_code == 403
    for untouched in (admin, other):
        assert login(client, untouched, "original123").status_code == 200


@pytest.mark.parametrize("old_password", ["", "incorrect123"])
def test_self_change_requires_correct_old_password(accounts, old_password):
    client, (_, target, _) = accounts
    response = client.post("/api/v1/auth/change-password", headers=headers(target), json={
        "old_password": old_password, "new_password": "replacement123",
    })
    assert response.status_code == 400
    assert login(client, target, "original123").status_code == 200


@pytest.mark.parametrize("new_password", ["", "short"])
def test_password_length_validated_by_both_endpoints(accounts, new_password):
    client, (admin, target, _) = accounts
    response = client.post("/api/v1/auth/change-password", headers=headers(target), json={
        "old_password": "original123", "new_password": new_password,
    })
    assert response.status_code == 422
    response = client.post(f"/api/v1/auth/members/{target['user']['id']}/password", headers=headers(admin), json={"new_password": new_password})
    assert response.status_code == 422
    assert login(client, target, "original123").status_code == 200


def test_self_change_preserves_other_accounts(accounts):
    client, (admin, target, other) = accounts
    response = client.post("/api/v1/auth/change-password", headers=headers(admin), json={
        "old_password": "original123", "new_password": "replacement123",
    })
    assert response.status_code == 200
    assert login(client, admin, "original123").status_code == 401
    assert login(client, admin, "replacement123").status_code == 200
    for untouched in (target, other):
        assert login(client, untouched, "original123").status_code == 200


def test_reset_does_not_reenable_disabled_target(accounts):
    client, (admin, target, _) = accounts
    path = f"/api/v1/auth/members/{target['user']['id']}"
    assert client.patch(path, headers=headers(admin), json={"is_enabled": False}).status_code == 200
    assert client.post(f"{path}/password", headers=headers(admin), json={"new_password": "replacement123"}).status_code == 200
    assert login(client, target, "replacement123").status_code == 403
    assert client.get("/api/v1/auth/me", headers=headers(target)).status_code == 403
