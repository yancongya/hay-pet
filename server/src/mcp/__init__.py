import os

if os.getenv("HAYPET_DISABLE_MCP") != "1":
    from .server import app as mcp_app
else:
    mcp_app = None

__all__ = ["mcp_app"]
