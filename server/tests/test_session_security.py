"""Exercise revocation through HTTP, AI, PAT and already-open sync sockets."""

from datetime import timedelta

import pytest
from fastapi import Depends, FastAPI
from fastapi.testclient import TestClient
from jose import jwt
from sqlalchemy import create_engine, inspect, text
from sqlalchemy.orm import Session
from starlette.websockets import WebSocketDisconnect

from src.api import ai_chat, auth, pats
from src.config import settings
from src.database import get_db
from src.main import app
from src.migrations.runtime_schema import ensure_runtime_schema
from src.models.user import User
from src.routers import ws
from src.utils.time import utc_now
from src.utils.auth import revoke_user_sessions
from src.websocket_manager import ws_manager


@pytest.fixture
def clients():
    # A shared portal allows HTTP revocation to close a connected WebSocket.
    test_app = FastAPI()
    for router in (auth.router, pats.router, ai_chat.router, ws.router):
        test_app.include_router(router)
    test_app.dependency_overrides.update(app.dependency_overrides)

    @test_app.post("/test-external-revocation/{user_id}")
    async def external_revocation(user_id: str, db: Session = Depends(get_db)):
        # Simulate another worker updating the DB without this manager's close signal.
        revoke_user_sessions(db, user_id)
        db.commit()
        await ws_manager.send_to_user(user_id, {"private": "must not be sent"})
        return {"ok": True}
    with TestClient(test_app) as client:
        sessions = []
        for username in ("admin", "target", "other"):
            result = client.post("/api/v1/auth/register", json={
                "username": username, "email": f"{username}@example.com",
                "password": "original123",
            })
            assert result.status_code == 200
            sessions.append(result.json())
        yield client, sessions


def headers(session):
    return {"Authorization": f"Bearer {session['access_token']}"}


def reset(client, admin, target):
    result = client.post(
        f"/api/v1/auth/members/{target['user']['id']}/password",
        headers=headers(admin), json={"new_password": "replacement123"},
    )
    assert result.status_code == 200


def test_reset_invalidates_target_jwt_and_pat_but_not_other_accounts(clients):
    client, (admin, target, other) = clients
    pat = client.post("/api/v1/pats", headers=headers(target), json={
        "name": "before reset", "scopes": ["mcp:read"],
    })
    assert pat.status_code == 200
    reset(client, admin, target)
    assert client.get("/api/v1/auth/me", headers=headers(target)).status_code == 401
    for session in (admin, other):
        assert client.get("/api/v1/auth/me", headers=headers(session)).status_code == 200
    fresh = client.post("/api/v1/auth/login", json={"username": "target", "password": "replacement123"}).json()
    assert client.get("/api/v1/auth/me", headers=headers(fresh)).json()["id"] == target["user"]["id"]
    assert client.get("/api/v1/pats", headers=headers(fresh)).json() == []
    # A later reset must also invalidate a token issued after the first one.
    reset(client, admin, target)
    assert client.get("/api/v1/auth/me", headers=headers(fresh)).status_code == 401


def test_self_change_invalidates_calling_session(clients):
    client, (_, target, _) = clients
    response = client.post("/api/v1/auth/change-password", headers=headers(target), json={
        "old_password": "original123", "new_password": "replacement123",
    })
    assert response.status_code == 200
    assert client.get("/api/v1/auth/me", headers=headers(target)).status_code == 401


def test_disable_then_reenable_does_not_revive_old_session(clients):
    client, (admin, target, _) = clients
    path = f"/api/v1/auth/members/{target['user']['id']}"
    for enabled, status in ((False, 403), (True, 401)):
        assert client.patch(path, headers=headers(admin), json={"is_enabled": enabled}).status_code == 200
        assert client.get("/api/v1/auth/me", headers=headers(target)).status_code == status


@pytest.mark.parametrize("endpoint", ["/api/v1/ai-chat/chat", "/api/v1/ai-chat/chat/stream"])
def test_ai_cannot_bypass_disabled_or_revoked_session(clients, endpoint):
    client, (admin, target, _) = clients
    body = {"messages": [{"role": "user", "content": "my records"}]}
    assert client.post(endpoint, headers=headers(target), json=body).status_code == 200
    reset(client, admin, target)
    assert client.post(endpoint, headers=headers(target), json=body).status_code == 401
    fresh = client.post("/api/v1/auth/login", json={"username": "target", "password": "replacement123"}).json()
    client.patch(f"/api/v1/auth/members/{target['user']['id']}", headers=headers(admin), json={"is_enabled": False})
    assert client.post(endpoint, headers=headers(fresh), json=body).status_code == 403


@pytest.mark.parametrize("operation", ["reset", "disable", "delete", "external"])
def test_live_websocket_closes_and_cannot_reconnect(clients, operation):
    client, (admin, target, other) = clients
    token = target["access_token"]
    with client.websocket_connect(f"/ws?token={token}") as socket, client.websocket_connect(f"/ws?token={other['access_token']}") as unaffected:
        socket.send_json({"type": "ping"})
        assert socket.receive_json() == {"type": "pong"}
        if operation == "reset":
            reset(client, admin, target)
        elif operation == "disable":
            assert client.patch(f"/api/v1/auth/members/{target['user']['id']}", headers=headers(admin), json={"is_enabled": False}).status_code == 200
        elif operation == "delete":
            assert client.delete(f"/api/v1/auth/members/{target['user']['id']}", headers=headers(admin)).status_code == 200
        else:
            assert client.post(f"/test-external-revocation/{target['user']['id']}").status_code == 200
        with pytest.raises(WebSocketDisconnect) as closed:
            socket.receive_json()
        assert closed.value.code == 4001
        unaffected.send_json({"type": "ping"})
        assert unaffected.receive_json() == {"type": "pong"}
    with pytest.raises(WebSocketDisconnect):
        with client.websocket_connect(f"/ws?token={token}"):
            pytest.fail("Revoked socket was accepted")


def test_legacy_token_remains_compatible_only_until_first_revocation(clients):
    client, (admin, target, _) = clients
    legacy = jwt.encode({"sub": target["user"]["id"], "exp": utc_now() + timedelta(minutes=10)}, settings.JWT_SECRET, algorithm=settings.JWT_ALGORITHM)
    old = {"Authorization": f"Bearer {legacy}"}
    assert client.get("/api/v1/auth/me", headers=old).status_code == 200
    reset(client, admin, target)
    assert client.get("/api/v1/auth/me", headers=old).status_code == 401


def test_malformed_session_versions_are_not_treated_as_zero(clients):
    client, (_, target, _) = clients
    for version in (False, None, "0", -1):
        token = jwt.encode({"sub": target["user"]["id"], "exp": utc_now() + timedelta(minutes=10), "session_version": version}, settings.JWT_SECRET, algorithm=settings.JWT_ALGORITHM)
        assert client.get("/api/v1/auth/me", headers={"Authorization": f"Bearer {token}"}).status_code == 401


def test_runtime_upgrade_preserves_existing_user_and_is_idempotent(tmp_path):
    engine = create_engine(f"sqlite:///{tmp_path / 'old.db'}")
    with engine.begin() as connection:
        connection.execute(text("CREATE TABLE users (id VARCHAR PRIMARY KEY, username VARCHAR, email VARCHAR, hashed_password VARCHAR, is_active BOOLEAN, is_admin BOOLEAN, is_enabled BOOLEAN, created_at DATETIME, updated_at DATETIME)"))
        connection.execute(text("INSERT INTO users (id, username, email, hashed_password, is_active, is_admin, is_enabled) VALUES ('old', 'legacy', 'legacy@example.com', 'unchanged-hash', 1, 1, 1)"))
    ensure_runtime_schema(engine)
    ensure_runtime_schema(engine)
    assert [c["name"] for c in inspect(engine).get_columns("users")].count("session_version") == 1
    with Session(engine) as db:
        user = db.get(User, "old")
        assert user.username == "legacy"
        assert user.hashed_password == "unchanged-hash"
        assert user.session_version == 0
    engine.dispose()
