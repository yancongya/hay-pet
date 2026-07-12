"""MCP HTTP+SSE request PAT authentication + user context injection.

Unlike FastAPI dependencies, MCP's sse_app is a standalone Starlette ASGI app.
PAT validation is done at ASGI middleware layer, injecting user into scope.
"""

from __future__ import annotations

import contextvars
import hashlib
import json
import logging
from datetime import datetime, timezone
from typing import Any

from starlette.requests import Request
from starlette.responses import JSONResponse
from starlette.types import ASGIApp, Receive, Scope, Send

from ..database import SessionLocal
from ..models.pat import PersonalAccessToken
from ..models.user import User
from ..utils.time import utc_now

logger = logging.getLogger(__name__)

SCOPE_MCP_READ = "mcp:read"
SCOPE_MCP_WRITE = "mcp:write"

_current_mcp_user: contextvars.ContextVar[User | None] = contextvars.ContextVar(
    "current_mcp_user",
    default=None,
)
_current_mcp_scopes: contextvars.ContextVar[frozenset[str]] = contextvars.ContextVar(
    "current_mcp_scopes",
    default=frozenset(),
)
_current_mcp_meta: contextvars.ContextVar[dict[str, Any] | None] = contextvars.ContextVar(
    "current_mcp_meta",
    default=None,
)


class PATAuthMiddleware:
    """Validate `Authorization: Bearer <PAT>`, inject user + scopes into scope.

    On failure: 401 JSON. On success:
      scope['hp_mcp_user'] = User
      scope['hp_mcp_scopes'] = set[str]
    """

    def __init__(self, app: ASGIApp) -> None:
        self.app = app

    async def __call__(self, scope: Scope, receive: Receive, send: Send) -> None:
        if scope["type"] not in ("http", "websocket"):
            await self.app(scope, receive, send)
            return

        request = Request(scope)
        token = self._extract_bearer(request)
        if token is None:
            await self._reject(send, 401, "Missing Authorization header")
            return
        if not token.startswith("hpmcp_"):
            await self._reject(send, 403, "MCP endpoint requires a PAT (hpmcp_...)")
            return

        try:
            user, scopes, pat_meta = _resolve_pat_sync(token, request)
        except _AuthError as exc:
            await self._reject(send, exc.code, exc.detail)
            return

        scope["hp_mcp_user"] = user
        scope["hp_mcp_scopes"] = scopes
        scope["hp_mcp_pat_id"] = pat_meta["id"]
        scope["hp_mcp_pat_prefix"] = pat_meta["prefix"]
        scope["hp_mcp_pat_name"] = pat_meta["name"]
        scope["hp_mcp_client_ip"] = pat_meta.get("client_ip")
        user_token = _current_mcp_user.set(user)
        scopes_token = _current_mcp_scopes.set(frozenset(scopes))
        meta_token = _current_mcp_meta.set(pat_meta)
        try:
            await self.app(scope, receive, send)
        finally:
            _current_mcp_user.reset(user_token)
            _current_mcp_scopes.reset(scopes_token)
            _current_mcp_meta.reset(meta_token)

    @staticmethod
    def _extract_bearer(request: Request) -> str | None:
        header = request.headers.get("authorization") or ""
        if not header.lower().startswith("bearer "):
            return None
        return header[7:].strip() or None

    @staticmethod
    async def _reject(send: Send, code: int, detail: str) -> None:
        resp = JSONResponse(
            {"error": {"code": code, "message": detail}}, status_code=code
        )
        await resp(scope={"type": "http"}, receive=None, send=send)


class _AuthError(Exception):
    def __init__(self, code: int, detail: str) -> None:
        self.code = code
        self.detail = detail


def _resolve_pat_sync(
    token: str, request: Request
) -> tuple[User, set[str], dict[str, Any]]:
    """Validate PAT and return (user, scopes, pat_meta)."""
    token_hash = hashlib.sha256(token.encode("utf-8")).hexdigest()

    with SessionLocal() as db:
        pat = (
            db.query(PersonalAccessToken)
            .filter(
                PersonalAccessToken.token_hash == token_hash,
                PersonalAccessToken.revoked_at.is_(None),
            )
            .first()
        )

        if not pat:
            raise _AuthError(401, "Invalid or revoked PAT")

        # Check expiration
        if pat.expires_at and pat.expires_at < utc_now():
            raise _AuthError(401, "PAT has expired")

        # Get user
        user = db.query(User).filter(User.id == pat.user_id).first()
        if not user:
            raise _AuthError(401, "User not found")

        # Parse scopes
        scopes = set(json.loads(pat.scopes) if pat.scopes else [])

        # Update last used
        pat.last_used_at = utc_now()
        client_ip = request.client.host if request.client else None
        pat.last_used_ip = client_ip
        db.commit()

        # After commit, SQLAlchemy expires all objects. We need to refresh
        # the user before expunging to avoid DetachedInstanceError.
        db.refresh(user)
        db.expunge(user)

        pat_meta = {
            "id": pat.id,
            "prefix": pat.prefix,
            "name": pat.name,
            "client_ip": client_ip,
        }

        return user, scopes, pat_meta


def get_mcp_user_from_context(ctx) -> User:
    """Extract user from MCP context."""
    request = getattr(ctx.request_context, "request", None)
    if request is not None:
        user = request.scope.get("hp_mcp_user")
    else:
        user = _current_mcp_user.get()
    if user is None:
        raise PermissionError("Missing MCP user context")
    return user


def get_mcp_scopes_from_context(ctx) -> set[str]:
    """Extract scopes from MCP context."""
    request = getattr(ctx.request_context, "request", None)
    if request is not None:
        return request.scope.get("hp_mcp_scopes", set())
    return set(_current_mcp_scopes.get())


def require_mcp_scope(ctx, scope: str) -> None:
    """Raise if required scope is not present."""
    scopes = get_mcp_scopes_from_context(ctx)
    if scope not in scopes:
        raise PermissionError(f"Requires {scope}")


def get_mcp_call_meta_from_context(ctx) -> dict[str, Any]:
    """Extract call metadata from MCP context for logging."""
    request = getattr(ctx.request_context, "request", None)
    if request is None:
        return _current_mcp_meta.get() or {}
    return {
        "pat_id": request.scope.get("hp_mcp_pat_id"),
        "pat_prefix": request.scope.get("hp_mcp_pat_prefix"),
        "pat_name": request.scope.get("hp_mcp_pat_name"),
        "client_ip": request.scope.get("hp_mcp_client_ip"),
    }
