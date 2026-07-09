"""Test MCP tool calls through SSE transport.

Usage:
    1. Start server: python -m src.main (or uvicorn src.main:app)
    2. Run test: python test_mcp_sse.py
"""

import asyncio
import json
import os
import sys

import httpx

os.environ.setdefault("NO_PROXY", "127.0.0.1,localhost")
os.environ.setdefault("no_proxy", "127.0.0.1,localhost")
os.environ.pop("ALL_PROXY", None)
os.environ.pop("all_proxy", None)

BASE_URL = "http://127.0.0.1:8080"
MCP_SSE_URL = f"{BASE_URL}/api/v1/mcp/sse"


async def get_test_pat() -> str:
    """Get or create a test PAT token."""
    async with httpx.AsyncClient(trust_env=False) as client:
        username = f"mcp_test_{int(asyncio.get_event_loop().time())}"
        try:
            resp = await client.post(
                f"{BASE_URL}/api/v1/auth/register",
                json={
                    "username": username,
                    "email": f"{username}@example.com",
                    "password": "test123456",
                    "name": "MCP Tester",
                },
            )
            if resp.status_code == 200:
                print(f"[OK] Registered user: {username}")
            else:
                print(f"[WARN] Register: {resp.status_code} {resp.text}")
        except Exception as e:
            print(f"[ERROR] Cannot connect to server: {e}")
            sys.exit(1)

        resp = await client.post(
            f"{BASE_URL}/api/v1/auth/login",
            json={"username": username, "password": "test123456"},
        )
        if resp.status_code != 200:
            print(f"[ERROR] Login failed: {resp.status_code} {resp.text}")
            sys.exit(1)

        token = resp.json()["access_token"]
        headers = {"Authorization": f"Bearer {token}"}

        resp = await client.post(
            f"{BASE_URL}/api/v1/pats",
            json={
                "name": "MCP Test Token",
                "scopes": ["mcp:read", "mcp:write"],
                "expires_in_days": 30,
            },
            headers=headers,
        )
        if resp.status_code != 200:
            print(f"[ERROR] Create PAT failed: {resp.status_code} {resp.text}")
            sys.exit(1)

        pat_data = resp.json()
        pat_token = pat_data.get("token") or pat_data.get("plain_token")
        print(f"[OK] Created PAT: {pat_token[:20]}...")
        return pat_token


async def test_mcp_sse(pat_token: str):
    """Test MCP tool call through SSE using the official MCP client."""
    print("\n--- Testing MCP via official mcp client ---")

    try:
        from mcp.client.sse import sse_client
    except ImportError:
        print("[ERROR] mcp.client.sse not available")
        return

    headers = {"Authorization": f"Bearer {pat_token}"}

    try:
        async with sse_client(url=MCP_SSE_URL, headers=headers) as (
            read_stream,
            write_stream,
        ):
            from mcp import ClientSession

            async with ClientSession(read_stream, write_stream) as session:
                # Initialize
                print("\n[1] Initializing MCP session...")
                result = await session.initialize()
                print(
                    f"    Server: {result.serverInfo.name} v{result.serverInfo.version}"
                )
                print(f"    Protocol: {result.protocolVersion}")

                # List tools
                print("\n[2] Listing tools...")
                tools = await session.list_tools()
                print(f"    Found {len(tools.tools)} tools:")
                for t in tools.tools:
                    print(
                        f"      - {t.name}: {t.description[:60] if t.description else 'no desc'}..."
                    )

                # Call list_pets
                print("\n[3] Calling list_pets...")
                result = await session.call_tool("list_pets", {})
                print(
                    f"    Result type: {result.content[0].type if result.content else 'empty'}"
                )
                if result.content and result.content[0].type == "text":
                    text = result.content[0].text
                    print(f"    Result: {text[:300]}")

                print("\n[SUCCESS] MCP tool call through SSE works!")

    except Exception as e:
        print(f"\n[ERROR] {type(e).__name__}: {e}")
        import traceback

        traceback.print_exc()


async def main():
    print("=" * 60)
    print("MCP SSE Tool Call Test")
    print("=" * 60)
    pat_token = await get_test_pat()
    await test_mcp_sse(pat_token)


if __name__ == "__main__":
    asyncio.run(main())
