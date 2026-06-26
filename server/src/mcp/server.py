"""Hay!Pet MCP server — registers all tools, exports ASGI app.

Mount point: app.mount("/api/v1/mcp", mcp_server.app)
Endpoints: /api/v1/mcp/sse (SSE channel), /api/v1/mcp/messages/ (POST)
"""

from __future__ import annotations

import asyncio
import json
import logging
import time
from datetime import datetime
from typing import Any

from mcp.server.fastmcp import Context, FastMCP
from starlette.applications import Starlette
from starlette.routing import Mount

from ..database import SessionLocal
from ..models.mcp_log import MCPCallLog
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

# Create MCP server
mcp = FastMCP("Hay!Pet MCP Server")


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
    args_summary: str | None,
    duration_ms: int,
    client_ip: str | None,
    error_message: str | None = None,
) -> None:
    """Write MCP call log to database."""
    try:
        with SessionLocal() as db:
            db.add(
                MCPCallLog(
                    user_id=user_id,
                    pat_id=pat_id,
                    pat_prefix=pat_prefix,
                    pat_name=pat_name,
                    tool_name=tool_name,
                    args_summary=args_summary,
                    status=status,
                    error_message=error_message,
                    duration_ms=duration_ms,
                    client_ip=client_ip,
                )
            )
            db.commit()
    except Exception as e:
        logger.warning(f"Failed to write MCP call log: {e}")


# ============================================================================
# Tool registration helpers
# ============================================================================


def _register_read_tool(tool_func, tool_name: str):
    """Register a read tool with scope check and logging."""

    @mcp.tool(name=tool_name)
    async def wrapped(ctx: Context, **kwargs):
        require_mcp_scope(ctx, SCOPE_MCP_READ)
        user = get_mcp_user_from_context(ctx)
        meta = get_mcp_call_meta_from_context(ctx)

        start = time.time()
        try:
            result = await asyncio.to_thread(tool_func, user_id=user.id, **kwargs)
            duration = int((time.time() - start) * 1000)

            _write_call_log(
                user_id=user.id,
                pat_id=meta.get("pat_id"),
                pat_prefix=meta.get("pat_prefix"),
                pat_name=meta.get("pat_name"),
                tool_name=tool_name,
                status="ok",
                args_summary=_summarize_args(kwargs),
                duration_ms=duration,
                client_ip=meta.get("client_ip"),
            )
            return result
        except Exception as e:
            duration = int((time.time() - start) * 1000)
            _write_call_log(
                user_id=user.id,
                pat_id=meta.get("pat_id"),
                pat_prefix=meta.get("pat_prefix"),
                pat_name=meta.get("pat_name"),
                tool_name=tool_name,
                status="error",
                args_summary=_summarize_args(kwargs),
                duration_ms=duration,
                client_ip=meta.get("client_ip"),
                error_message=str(e)[:200],
            )
            raise

    return wrapped


def _register_write_tool(tool_func, tool_name: str):
    """Register a write tool with scope check and logging."""

    @mcp.tool(name=tool_name)
    async def wrapped(ctx: Context, **kwargs):
        require_mcp_scope(ctx, SCOPE_MCP_WRITE)
        user = get_mcp_user_from_context(ctx)
        meta = get_mcp_call_meta_from_context(ctx)

        start = time.time()
        try:
            result = await tool_func(user_id=user.id, **kwargs)
            duration = int((time.time() - start) * 1000)

            _write_call_log(
                user_id=user.id,
                pat_id=meta.get("pat_id"),
                pat_prefix=meta.get("pat_prefix"),
                pat_name=meta.get("pat_name"),
                tool_name=tool_name,
                status="ok",
                args_summary=_summarize_args(kwargs),
                duration_ms=duration,
                client_ip=meta.get("client_ip"),
            )
            return result
        except Exception as e:
            duration = int((time.time() - start) * 1000)
            _write_call_log(
                user_id=user.id,
                pat_id=meta.get("pat_id"),
                pat_prefix=meta.get("pat_prefix"),
                pat_name=meta.get("pat_name"),
                tool_name=tool_name,
                status="error",
                args_summary=_summarize_args(kwargs),
                duration_ms=duration,
                client_ip=meta.get("client_ip"),
                error_message=str(e)[:200],
            )
            raise

    return wrapped


# ============================================================================
# Register all tools
# ============================================================================

# Read tools
_register_read_tool(read_tools.list_pets, "list_pets")
_register_read_tool(read_tools.get_pet, "get_pet")
_register_read_tool(read_tools.list_weights, "list_weights")
_register_read_tool(read_tools.list_expenses, "list_expenses")
_register_read_tool(read_tools.list_events, "list_events")
_register_read_tool(read_tools.list_photos, "list_photos")
_register_read_tool(read_tools.get_pet_stats, "get_pet_stats")
_register_read_tool(read_tools.search, "search")

# Write tools
_register_write_tool(write_tools.create_weight, "create_weight")
_register_write_tool(write_tools.create_expense, "create_expense")
_register_write_tool(write_tools.create_event, "create_event")
_register_write_tool(write_tools.create_photo, "create_photo")
_register_write_tool(write_tools.update_record, "update_record")
_register_write_tool(write_tools.delete_record, "delete_record")
_register_write_tool(write_tools.parse_and_create, "parse_and_create")


# ============================================================================
# ASGI app with PAT auth middleware
# ============================================================================


def create_mcp_asgi_app() -> Starlette:
    """Create the MCP ASGI app with PAT auth middleware."""
    sse_app = mcp.sse_app()
    return PATAuthMiddleware(sse_app)


app = create_mcp_asgi_app()
