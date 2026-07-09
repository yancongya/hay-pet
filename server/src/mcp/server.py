"""Hay!Pet MCP server — registers all tools, exports ASGI app.

Mount point: app.mount("/api/v1/mcp", mcp_server.app)
Endpoints: /api/v1/mcp/sse (SSE channel), /api/v1/mcp/messages/ (POST)
"""

import asyncio
import json
import logging
import time
from datetime import datetime, timezone
from typing import Any, Awaitable, Callable

from mcp.server.fastmcp import Context, FastMCP
from mcp.server.sse import SseServerTransport
from starlette.applications import Starlette
from starlette.requests import Request
from starlette.routing import Mount, Route

try:
    from mcp.server.transport_security import TransportSecuritySettings
except ImportError:  # mcp<1.28 does not expose transport_security.
    TransportSecuritySettings = None

from ..database import SessionLocal
from ..models.mcp_log import MCPCallLog
from ..models.user import User
from .auth import (
    PATAuthMiddleware,
    get_mcp_call_meta_from_context,
    get_mcp_user_from_context,
    require_mcp_scope,
    SCOPE_MCP_READ,
    SCOPE_MCP_WRITE,
)
from .tools import read_tools, write_tools

logger = logging.getLogger(__name__)

# Create MCP server.
# Newer MCP releases enable DNS rebinding protection by default; PAT auth
# middleware still enforces access, so disable it when the installed SDK supports
# the transport_security setting. Older compatible SDKs do not expose this API.
_fastmcp_settings: dict[str, Any] = {}
if TransportSecuritySettings is not None:
    _fastmcp_settings["transport_security"] = TransportSecuritySettings(
        enable_dns_rebinding_protection=False,
    )
mcp = FastMCP("Hay!Pet MCP Server", **_fastmcp_settings)


# ============================================================================
# Call logging
# ============================================================================

_ARG_SUMMARY_MAX_TOTAL = 200
_ARG_VALUE_MAX_LEN = 30


def _summarize_args(kwargs: dict[str, Any]) -> str | None:
    """Summarize arguments for logging (truncate long values)."""
    if not kwargs:
        return None
    parts: list[str] = []
    for k, v in kwargs.items():
        if v is None:
            continue
        if isinstance(v, str):
            shown = (
                v if len(v) <= _ARG_VALUE_MAX_LEN else v[: _ARG_VALUE_MAX_LEN - 1] + "…"
            )
        elif isinstance(v, (list, tuple)):
            shown = f"[{len(v)}]"
        elif isinstance(v, dict):
            shown = f"{{...{len(v)}}}"
        else:
            shown = repr(v)
        parts.append(f"{k}={shown}")
    if not parts:
        return None
    s = ", ".join(parts)
    return (
        s if len(s) <= _ARG_SUMMARY_MAX_TOTAL else s[: _ARG_SUMMARY_MAX_TOTAL - 1] + "…"
    )


def _write_call_log(
    *,
    user_id: str,
    pat_id: str | None,
    pat_prefix: str | None,
    pat_name: str | None,
    tool_name: str,
    status: str,
    error: BaseException | None,
    args_summary: str | None,
    duration_ms: int,
    client_ip: str | None,
) -> None:
    """Write MCP call log to database."""
    try:
        with SessionLocal() as db:
            err_msg: str | None = None
            if error is not None:
                detail = f"{error.__class__.__name__}: {error}"
                err_msg = detail[:500]
            db.add(
                MCPCallLog(
                    user_id=user_id,
                    pat_id=pat_id,
                    pat_prefix=pat_prefix,
                    pat_name=pat_name,
                    tool_name=tool_name,
                    args_summary=args_summary,
                    status=status,
                    error_message=err_msg,
                    duration_ms=duration_ms,
                    client_ip=client_ip,
                    called_at=datetime.now(timezone.utc),
                )
            )
            db.commit()
    except Exception:
        logger.exception("mcp: failed to write call log for tool=%s", tool_name)


async def _logged_call(
    ctx: Context,
    *,
    name: str,
    scope: str,
    call_args: dict[str, Any],
    body: Callable[[User], Awaitable[Any]],
) -> Any:
    """Common wrapper for all tools — scope check + timing + audit logging."""
    user = get_mcp_user_from_context(ctx)
    require_mcp_scope(ctx, scope)
    meta = get_mcp_call_meta_from_context(ctx)
    summary = _summarize_args(call_args)
    start = time.perf_counter()
    err: BaseException | None = None
    try:
        return await body(user)
    except BaseException as exc:
        err = exc
        raise
    finally:
        duration_ms = int((time.perf_counter() - start) * 1000)
        asyncio.create_task(
            asyncio.to_thread(
                _write_call_log,
                user_id=user.id,
                pat_id=meta.get("pat_id"),
                pat_prefix=meta.get("pat_prefix"),
                pat_name=meta.get("pat_name"),
                tool_name=name,
                status="error" if err is not None else "ok",
                error=err,
                args_summary=summary,
                duration_ms=duration_ms,
                client_ip=meta.get("client_ip"),
            )
        )


# ============================================================================
# Read tools — mcp:read scope
# ============================================================================


@mcp.tool()
async def list_pets(ctx: Context) -> str:
    """List all pets for the authenticated user. Returns pet id, name, type, species."""
    user = get_mcp_user_from_context(ctx)
    require_mcp_scope(ctx, SCOPE_MCP_READ)
    return await asyncio.to_thread(read_tools.list_pets, user.id)


@mcp.tool()
async def get_pet(ctx: Context, pet_id: str) -> str:
    """Get detailed information about a specific pet."""
    return await _logged_call(
        ctx,
        name="get_pet",
        scope=SCOPE_MCP_READ,
        call_args={"pet_id": pet_id},
        body=lambda user: asyncio.to_thread(read_tools.get_pet, pet_id, user.id),
    )


@mcp.tool()
async def list_weights(
    ctx: Context,
    pet_id: str | None = None,
    limit: int = 50,
) -> str:
    """List weight records. Optionally filter by pet_id."""
    return await _logged_call(
        ctx,
        name="list_weights",
        scope=SCOPE_MCP_READ,
        call_args={"pet_id": pet_id, "limit": limit},
        body=lambda user: asyncio.to_thread(
            read_tools.list_weights, pet_id, user.id, limit
        ),
    )


@mcp.tool()
async def list_expenses(
    ctx: Context,
    pet_id: str | None = None,
    limit: int = 50,
) -> str:
    """List expense records. Optionally filter by pet_id."""
    return await _logged_call(
        ctx,
        name="list_expenses",
        scope=SCOPE_MCP_READ,
        call_args={"pet_id": pet_id, "limit": limit},
        body=lambda user: asyncio.to_thread(
            read_tools.list_expenses, pet_id, user.id, limit
        ),
    )


@mcp.tool()
async def list_events(
    ctx: Context,
    pet_id: str | None = None,
    limit: int = 50,
) -> str:
    """List event records. Optionally filter by pet_id."""
    return await _logged_call(
        ctx,
        name="list_events",
        scope=SCOPE_MCP_READ,
        call_args={"pet_id": pet_id, "limit": limit},
        body=lambda user: asyncio.to_thread(
            read_tools.list_events, pet_id, user.id, limit
        ),
    )


@mcp.tool()
async def list_photos(
    ctx: Context,
    pet_id: str | None = None,
    limit: int = 50,
) -> str:
    """List photos. Optionally filter by pet_id."""
    return await _logged_call(
        ctx,
        name="list_photos",
        scope=SCOPE_MCP_READ,
        call_args={"pet_id": pet_id, "limit": limit},
        body=lambda user: asyncio.to_thread(
            read_tools.list_photos, pet_id, user.id, limit
        ),
    )


@mcp.tool()
async def get_pet_stats(ctx: Context, pet_id: str) -> str:
    """Get statistics for a specific pet (weight trends, expense totals, etc)."""
    return await _logged_call(
        ctx,
        name="get_pet_stats",
        scope=SCOPE_MCP_READ,
        call_args={"pet_id": pet_id},
        body=lambda user: asyncio.to_thread(read_tools.get_pet_stats, pet_id, user.id),
    )


@mcp.tool()
async def search(ctx: Context, pet_id: str, q: str, limit: int = 20) -> str:
    """Search across all records (pets, weights, expenses, events, photos)."""
    return await _logged_call(
        ctx,
        name="search",
        scope=SCOPE_MCP_READ,
        call_args={"pet_id": pet_id, "q": q, "limit": limit},
        body=lambda user: asyncio.to_thread(read_tools.search, pet_id, user.id, q),
    )


# ============================================================================
# Write tools — mcp:write scope
# ============================================================================


@mcp.tool()
async def create_weight(
    ctx: Context,
    pet_id: str,
    weight: float,
    date: str | None = None,
    note: str | None = None,
) -> str:
    """Record a weight measurement for a pet."""
    call_kwargs = {"pet_id": pet_id, "weight": weight, "date": date, "note": note}
    return await _logged_call(
        ctx,
        name="create_weight",
        scope=SCOPE_MCP_WRITE,
        call_args=call_kwargs,
        body=lambda user: asyncio.to_thread(
            write_tools.create_weight, user.id, pet_id, weight, date, note
        ),
    )


@mcp.tool()
async def create_expense(
    ctx: Context,
    pet_id: str,
    amount: float,
    category: str,
    date: str | None = None,
    note: str | None = None,
) -> str:
    """Record an expense for a pet."""
    call_kwargs = {
        "pet_id": pet_id,
        "amount": amount,
        "category": category,
        "date": date,
        "note": note,
    }
    return await _logged_call(
        ctx,
        name="create_expense",
        scope=SCOPE_MCP_WRITE,
        call_args=call_kwargs,
        body=lambda user: asyncio.to_thread(
            write_tools.create_expense, user.id, pet_id, amount, category, date, note
        ),
    )


@mcp.tool()
async def create_event(
    ctx: Context,
    pet_id: str,
    description: str,
    event_type: str = "normal",
    date: str | None = None,
) -> str:
    """Record an event for a pet (vaccination, checkup, etc)."""
    call_kwargs = {
        "pet_id": pet_id,
        "description": description,
        "event_type": event_type,
        "date": date,
    }
    return await _logged_call(
        ctx,
        name="create_event",
        scope=SCOPE_MCP_WRITE,
        call_args=call_kwargs,
        body=lambda user: asyncio.to_thread(
            write_tools.create_event,
            user.id,
            pet_id,
            description,
            event_type,
            date,
        ),
    )


@mcp.tool()
async def create_photo(
    ctx: Context, pet_id: str, url: str, caption: str | None = None
) -> str:
    """Add a photo record for a pet."""
    call_kwargs = {"pet_id": pet_id, "url": url, "caption": caption}
    return await _logged_call(
        ctx,
        name="create_photo",
        scope=SCOPE_MCP_WRITE,
        call_args=call_kwargs,
        body=lambda user: asyncio.to_thread(
            write_tools.create_photo, user.id, pet_id, url, caption
        ),
    )


@mcp.tool()
async def update_record(
    ctx: Context, record_type: str, record_id: str, updates: str
) -> str:
    """Update an existing record. record_type: weight/expense/event/photo. updates: JSON string of fields to update."""
    call_kwargs = {
        "record_type": record_type,
        "record_id": record_id,
        "updates": updates,
    }
    return await _logged_call(
        ctx,
        name="update_record",
        scope=SCOPE_MCP_WRITE,
        call_args=call_kwargs,
        body=lambda user: asyncio.to_thread(
            write_tools.update_record, user.id, record_type, record_id, updates
        ),
    )


@mcp.tool()
async def delete_record(ctx: Context, record_type: str, record_id: str) -> str:
    """Delete a record. record_type: weight/expense/event/photo."""
    call_kwargs = {"record_type": record_type, "record_id": record_id}
    return await _logged_call(
        ctx,
        name="delete_record",
        scope=SCOPE_MCP_WRITE,
        call_args=call_kwargs,
        body=lambda user: asyncio.to_thread(
            write_tools.delete_record, user.id, record_type, record_id
        ),
    )


@mcp.tool()
async def parse_and_create(ctx: Context, pet_id: str, text: str) -> str:
    """Parse natural language text and create appropriate records.
    Examples: 'Luna weight 4.5kg', 'bought cat food 120 yuan', 'vet visit tomorrow'"""
    call_kwargs = {"pet_id": pet_id, "text": text}
    return await _logged_call(
        ctx,
        name="parse_and_create",
        scope=SCOPE_MCP_WRITE,
        call_args=call_kwargs,
        body=lambda user: asyncio.to_thread(
            write_tools.parse_and_create, user.id, pet_id, text
        ),
    )


# ============================================================================
# ASGI app with PAT auth middleware
# ============================================================================


def create_mcp_asgi_app() -> Starlette:
    """Create the MCP ASGI app with PAT auth middleware."""
    sse = SseServerTransport("/api/v1/mcp/messages/")

    async def handle_sse(request: Request) -> None:
        async with sse.connect_sse(
            request.scope,
            request.receive,
            request._send,  # type: ignore[attr-defined]
        ) as streams:
            await mcp._mcp_server.run(  # noqa: SLF001 - MCP SDK lacks public hook.
                streams[0],
                streams[1],
                mcp._mcp_server.create_initialization_options(),  # noqa: SLF001
            )

    sse_app = Starlette(
        debug=mcp.settings.debug,
        routes=[
            Route("/sse", endpoint=handle_sse),
            Mount("/messages", app=sse.handle_post_message),
        ],
    )
    return PATAuthMiddleware(sse_app)


app = create_mcp_asgi_app()
