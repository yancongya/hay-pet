"""PAT checks against disposable SQLite, without running an app lifespan."""

import hashlib
import json
from datetime import datetime, timedelta
from types import SimpleNamespace
from uuid import uuid4

import pytest
from sqlalchemy import create_engine, event
from sqlalchemy.orm import sessionmaker
from starlette.requests import Request

from src.database import Base
from src.mcp import auth
from src.models.pat import PersonalAccessToken
from src.models.user import User


NOW = datetime(2026, 11, 3, 12, 0, 0)
READ = auth.SCOPE_MCP_READ
WRITE = auth.SCOPE_MCP_WRITE


@pytest.fixture
def mcp_db(tmp_path, monkeypatch):
    engine = create_engine(f"sqlite:///{tmp_path / 'mcp-auth.db'}")
    factory = sessionmaker(bind=engine, autocommit=False, autoflush=False)
    Base.metadata.create_all(engine)
    monkeypatch.setattr(auth, "SessionLocal", factory)
    monkeypatch.setattr(auth, "utc_now", lambda: NOW)
    try:
        yield factory
    finally:
        engine.dispose()


@pytest.fixture
def accounts(mcp_db):
    accounts = []
    with mcp_db() as db:
        for name in ("owner", "other"):
            user = User(
                username=name,
                email=f"{name}@example.test",
                hashed_password="unused-isolated-test-password",
                is_enabled=True,
            )
            db.add(user)
            db.flush()
            token = f"hpmcp_{uuid4().hex}"
            pat = PersonalAccessToken(
                user_id=user.id,
                name=name,
                token_hash=hashlib.sha256(token.encode()).hexdigest(),
                prefix=token[:12],
                scopes=json.dumps([READ, WRITE]),
                expires_at=NOW + timedelta(days=1),
            )
            db.add(pat)
            db.flush()
            accounts.append(
                SimpleNamespace(user_id=user.id, pat_id=pat.id, token=token)
            )
        db.commit()
    return accounts


def _change_credentials(factory, account, change, other):
    with factory() as db:
        user = db.get(User, account.user_id)
        pat = db.get(PersonalAccessToken, account.pat_id)
        if change == "disabled":
            user.is_enabled = False
        elif change == "missing_user":
            db.delete(user)
        elif change == "revoked":
            pat.revoked_at = NOW
        elif change == "expired":
            pat.expires_at = NOW - timedelta(seconds=1)
        elif change == "expires_now":
            pat.expires_at = NOW
        elif change == "missing_pat":
            db.delete(pat)
        elif change == "changed_hash":
            pat.token_hash = hashlib.sha256(uuid4().bytes).hexdigest()
        elif change == "changed_owner":
            pat.user_id = other.user_id
        elif change == "replaced_pat":
            replacement = PersonalAccessToken(
                user_id=pat.user_id,
                name=pat.name,
                token_hash=pat.token_hash,
                prefix=pat.prefix,
                scopes=pat.scopes,
            )
            db.delete(pat)
            db.flush()
            db.add(replacement)
        else:
            raise AssertionError(f"Unknown credential change: {change}")
        db.commit()


def _context(scope, mode):
    request = Request(scope) if mode == "request" else None
    return SimpleNamespace(request_context=SimpleNamespace(request=request))


async def _http(token, callback, path="/sse"):
    scope = {
        "type": "http",
        "asgi": {"version": "3.0"},
        "http_version": "1.1",
        "method": "GET" if path == "/sse" else "POST",
        "scheme": "http",
        "path": path,
        "query_string": b"",
        "headers": [(b"authorization", f"Bearer {token}".encode())] if token else [],
        "client": ("127.0.0.1", 12345),
        "server": ("testserver", 80),
    }
    messages = []

    async def receive():
        return {"type": "http.request", "body": b"", "more_body": False}

    async def send(message):
        messages.append(message)

    async def app(scope, receive, send):
        await callback(scope)
        await send({"type": "http.response.start", "status": 204, "headers": []})
        await send({"type": "http.response.body", "body": b""})

    await auth.PATAuthMiddleware(app)(scope, receive, send)
    return messages, scope


async def _must_not_run(scope):
    pytest.fail("Unauthenticated request reached the MCP application")


@pytest.mark.asyncio
@pytest.mark.parametrize("path", ["/sse", "/messages/"])
@pytest.mark.parametrize(
    "change, status",
    [
        ("disabled", 403),
        ("missing_user", 401),
        ("revoked", 401),
        ("expired", 401),
        ("expires_now", 401),
        ("missing_pat", 401),
        ("changed_hash", 401),
    ],
)
async def test_initial_auth_rejects_invalid_credentials(
    mcp_db, accounts, path, change, status
):
    owner, other = accounts
    _change_credentials(mcp_db, owner, change, other)
    messages, _ = await _http(owner.token, _must_not_run, path)
    assert messages[0]["status"] == status
    assert json.loads(messages[1]["body"])["error"]["code"] == status
    with mcp_db() as db:
        pat = db.get(PersonalAccessToken, owner.pat_id)
        if pat is not None:
            assert pat.last_used_at is None


@pytest.mark.asyncio
@pytest.mark.parametrize(
    "token, status", [(None, 401), ("jwt-not-a-pat", 403), ("hpmcp_unknown", 401)]
)
async def test_initial_auth_requires_a_known_pat(mcp_db, token, status):
    messages, _ = await _http(token, _must_not_run)
    assert messages[0]["status"] == status


@pytest.mark.asyncio
@pytest.mark.parametrize("mode", ["request", "contextvar"])
@pytest.mark.parametrize("path", ["/sse", "/messages/"])
async def test_valid_credentials_allow_calls(mcp_db, accounts, mode, path):
    owner, _ = accounts

    async def call(scope):
        ctx = _context(scope, mode)
        user = auth.get_mcp_user_from_context(ctx)
        assert user.id == owner.user_id
        assert user.is_enabled
        assert auth.get_mcp_scopes_from_context(ctx) == {READ, WRITE}
        auth.require_mcp_scope(ctx, READ)
        auth.require_mcp_scope(ctx, WRITE)

    messages, _ = await _http(owner.token, call, path)
    assert messages[0]["status"] == 204
    with mcp_db() as db:
        pat = db.get(PersonalAccessToken, owner.pat_id)
        assert pat.last_used_at == NOW
        assert pat.last_used_ip == "127.0.0.1"


@pytest.mark.asyncio
@pytest.mark.parametrize("mode", ["request", "contextvar"])
@pytest.mark.parametrize(
    "change",
    [
        "disabled", "missing_user", "revoked", "expired", "expires_now",
        "missing_pat", "changed_hash", "changed_owner", "replaced_pat",
    ],
)
async def test_connected_context_rechecks_credentials(mcp_db, accounts, mode, change):
    owner, other = accounts

    async def call(scope):
        ctx = _context(scope, mode)
        assert auth.get_mcp_user_from_context(ctx).id == owner.user_id
        auth.require_mcp_scope(ctx, WRITE)
        _change_credentials(mcp_db, owner, change, other)
        for check in (
            lambda: auth.get_mcp_user_from_context(ctx),
            lambda: auth.get_mcp_scopes_from_context(ctx),
            lambda: auth.require_mcp_scope(ctx, READ),
            lambda: auth.require_mcp_scope(ctx, WRITE),
        ):
            with pytest.raises(PermissionError):
                check()

    messages, _ = await _http(owner.token, call)
    assert messages[0]["status"] == 204


@pytest.mark.asyncio
@pytest.mark.parametrize("mode", ["request", "contextvar"])
async def test_connected_context_uses_latest_user_and_scopes(mcp_db, accounts, mode):
    owner, _ = accounts

    async def call(scope):
        ctx = _context(scope, mode)
        cached_user = auth.get_mcp_user_from_context(ctx)
        auth.require_mcp_scope(ctx, WRITE)
        with mcp_db() as db:
            db.get(User, owner.user_id).username = "updated-owner"
            db.get(PersonalAccessToken, owner.pat_id).scopes = json.dumps([READ])
            db.commit()
        user = auth.get_mcp_user_from_context(ctx)
        assert user is not cached_user
        assert user.username == "updated-owner"
        assert auth.get_mcp_scopes_from_context(ctx) == {READ}
        auth.require_mcp_scope(ctx, READ)
        with pytest.raises(PermissionError, match="Requires mcp:write"):
            auth.require_mcp_scope(ctx, WRITE)
        with mcp_db() as db:
            db.get(PersonalAccessToken, owner.pat_id).scopes = "[]"
            db.commit()
        assert auth.get_mcp_scopes_from_context(ctx) == set()
        with pytest.raises(PermissionError, match="Requires mcp:read"):
            auth.require_mcp_scope(ctx, READ)

    await _http(owner.token, call)


@pytest.mark.asyncio
@pytest.mark.parametrize("mode", ["request", "contextvar"])
@pytest.mark.parametrize("change", ["disabled", "revoked", "missing_user"])
async def test_other_accounts_remain_authorized(mcp_db, accounts, mode, change):
    owner, other = accounts

    async def call(scope):
        ctx = _context(scope, mode)
        _change_credentials(mcp_db, other, change, owner)
        assert auth.get_mcp_user_from_context(ctx).id == owner.user_id
        auth.require_mcp_scope(ctx, WRITE)

    messages, _ = await _http(owner.token, call)
    assert messages[0]["status"] == 204


@pytest.mark.asyncio
@pytest.mark.parametrize(
    "scopes", ['{"mcp:write": false}', '"mcp:write"', "null", "[[]]", "invalid-json"]
)
async def test_malformed_scopes_fail_closed(mcp_db, accounts, scopes):
    owner, _ = accounts

    async def call(scope):
        with mcp_db() as db:
            db.get(PersonalAccessToken, owner.pat_id).scopes = scopes
            db.commit()
        for mode in ("request", "contextvar"):
            ctx = _context(scope, mode)
            with pytest.raises(PermissionError):
                auth.require_mcp_scope(ctx, WRITE)

    await _http(owner.token, call)
    messages, _ = await _http(owner.token, _must_not_run)
    assert messages[0]["status"] == 401


@pytest.mark.asyncio
async def test_request_cannot_borrow_another_context_identity(mcp_db, accounts):
    owner, _ = accounts

    async def call(scope):
        unbound_scope = dict(scope)
        for key in tuple(unbound_scope):
            if key.startswith("hp_mcp_"):
                del unbound_scope[key]
        # An arbitrary request with the same header is not middleware-authenticated.
        ctx = _context(unbound_scope, "request")
        with pytest.raises(PermissionError):
            auth.get_mcp_user_from_context(ctx)
        with pytest.raises(PermissionError):
            auth.require_mcp_scope(ctx, READ)

    await _http(owner.token, call)


@pytest.mark.asyncio
async def test_cached_user_scopes_and_headers_do_not_change_bound_identity(mcp_db, accounts):
    owner, other = accounts

    async def call(scope):
        with mcp_db() as db:
            db.get(PersonalAccessToken, owner.pat_id).scopes = json.dumps([READ])
            other_user = db.get(User, other.user_id)
            db.commit()
            db.refresh(other_user)
            db.expunge(other_user)
        scope["hp_mcp_user"] = other_user
        scope["hp_mcp_scopes"] = {READ, WRITE}
        scope["hp_mcp_pat_id"] = other.pat_id
        scope["headers"] = [(b"authorization", f"Bearer {other.token}".encode())]
        ctx = _context(scope, "request")
        assert auth.get_mcp_user_from_context(ctx).id == owner.user_id
        assert auth.get_mcp_scopes_from_context(ctx) == {READ}
        with pytest.raises(PermissionError, match="Requires mcp:write"):
            auth.require_mcp_scope(ctx, WRITE)

    await _http(owner.token, call)


@pytest.mark.asyncio
@pytest.mark.parametrize("mode", ["request", "contextvar"])
async def test_nested_connections_keep_their_own_identity(mcp_db, accounts, mode):
    owner, other = accounts

    async def outer_call(scope):
        outer_ctx = _context(scope, mode)
        assert auth.get_mcp_user_from_context(outer_ctx).id == owner.user_id

        async def inner_call(inner_scope):
            inner_ctx = _context(inner_scope, mode)
            assert auth.get_mcp_user_from_context(inner_ctx).id == other.user_id
            _change_credentials(mcp_db, owner, "revoked", other)
            auth.require_mcp_scope(inner_ctx, WRITE)

        await _http(other.token, inner_call)
        with pytest.raises(PermissionError):
            auth.require_mcp_scope(outer_ctx, WRITE)

    await _http(owner.token, outer_call)


@pytest.mark.asyncio
@pytest.mark.parametrize("mode", ["request", "contextvar"])
async def test_tool_revalidation_is_read_only(mcp_db, accounts, mode):
    owner, _ = accounts

    async def call(scope):
        statements = []

        def record_sql(conn, cursor, statement, parameters, context, executemany):
            statements.append(statement)

        engine = mcp_db.kw["bind"]
        event.listen(engine, "before_cursor_execute", record_sql)
        try:
            ctx = _context(scope, mode)
            assert auth.get_mcp_user_from_context(ctx).id == owner.user_id
            auth.require_mcp_scope(ctx, WRITE)
        finally:
            event.remove(engine, "before_cursor_execute", record_sql)
        assert statements
        assert all(statement.lstrip().upper().startswith("SELECT ") for statement in statements)

    await _http(owner.token, call)


@pytest.mark.asyncio
@pytest.mark.parametrize("raises", [False, True])
async def test_context_is_reset_when_request_finishes(mcp_db, accounts, raises):
    owner, _ = accounts

    async def call(scope):
        ctx = _context(scope, "contextvar")
        assert auth.get_mcp_user_from_context(ctx).id == owner.user_id
        if raises:
            raise RuntimeError("tool failed")

    if raises:
        with pytest.raises(RuntimeError, match="tool failed"):
            await _http(owner.token, call)
    else:
        await _http(owner.token, call)
    ctx = _context({}, "contextvar")
    with pytest.raises(PermissionError):
        auth.get_mcp_user_from_context(ctx)
    with pytest.raises(PermissionError):
        auth.require_mcp_scope(ctx, READ)


@pytest.mark.asyncio
async def test_websocket_transport_is_rejected_without_http_or_database(monkeypatch):
    async def app(scope, receive, send):
        pytest.fail("WebSocket reached the HTTP/SSE application")

    async def receive():
        return {"type": "websocket.connect"}

    def forbidden(*args, **kwargs):
        pytest.fail("WebSocket rejection must not construct Request or query the DB")

    monkeypatch.setattr(auth, "Request", forbidden)
    monkeypatch.setattr(auth, "SessionLocal", forbidden)
    messages = []

    async def send(message):
        messages.append(message)

    await auth.PATAuthMiddleware(app)({"type": "websocket"}, receive, send)
    assert len(messages) == 1
    assert messages[0]["type"] == "websocket.close"
    assert messages[0]["code"] == 1008


@pytest.mark.asyncio
async def test_lifespan_scope_is_forwarded_without_authentication(monkeypatch):
    calls = []

    async def app(scope, receive, send):
        calls.append(scope)

    def forbidden():
        pytest.fail("Lifespan forwarding must not open a DB session")

    monkeypatch.setattr(auth, "SessionLocal", forbidden)
    scope = {"type": "lifespan"}
    await auth.PATAuthMiddleware(app)(scope, None, None)
    assert calls == [scope]
