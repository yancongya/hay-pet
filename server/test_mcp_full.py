"""Comprehensive MCP SSE test — full coverage of all tools."""

import asyncio
import json
import sys
import os

os.environ.setdefault("NO_PROXY", "127.0.0.1,localhost")
os.environ.setdefault("no_proxy", "127.0.0.1,localhost")
os.environ.pop("ALL_PROXY", None)
os.environ.pop("all_proxy", None)
os.environ.setdefault("PYTHONIOENCODING", "utf-8")
sys.stdout.reconfigure(encoding="utf-8", errors="replace")

import httpx

BASE = "http://127.0.0.1:8080"


async def setup_user_and_pat() -> tuple[str, str, str]:
    async with httpx.AsyncClient(trust_env=False) as c:
        u = f"mcp_full_{int(asyncio.get_event_loop().time())}"
        await c.post(
            f"{BASE}/api/v1/auth/register",
            json={"username": u, "email": f"{u}@x.com", "password": "test123456"},
        )
        r = await c.post(
            f"{BASE}/api/v1/auth/login", json={"username": u, "password": "test123456"}
        )
        jwt = r.json()["access_token"]
        r = await c.post(
            f"{BASE}/api/v1/pats",
            json={"name": "full-test", "scopes": ["mcp:read", "mcp:write"]},
            headers={"Authorization": f"Bearer {jwt}"},
        )
        pat = r.json()["token"]
        r = await c.post(
            f"{BASE}/api/v1/pets",
            json={"name": "MCP测试猫", "type": "cat", "species": "英短"},
            headers={"Authorization": f"Bearer {jwt}"},
        )
        pet = r.json()
        return pat, jwt, pet.get("id")


def tool_result(result, expect_json=True):
    """Extract text from MCP tool result, return (ok, text, parsed)."""
    if result.isError:
        return False, result.content[0].text, None
    text = result.content[0].text
    if not expect_json:
        return True, text, None
    try:
        return True, text, json.loads(text)
    except json.JSONDecodeError:
        return False, text, None


async def main():
    from mcp.client.sse import sse_client
    from mcp import ClientSession

    pat, jwt, pet_id = await setup_user_and_pat()
    print(f"PAT: {pat[:20]}...")
    print(f"Pet ID: {pet_id}")

    headers = {"Authorization": f"Bearer {pat}"}
    passed = 0
    failed = 0

    def check(name, result, condition=True):
        nonlocal passed, failed
        ok, text, data = tool_result(result)
        if not ok:
            print(f"    {name}: ERROR -> {text[:100]}")
            failed += 1
            return None
        if not condition(data):
            print(f"    {name}: FAIL -> {text[:100]}")
            failed += 1
            return None
        passed += 1
        return data

    async with sse_client(url=f"{BASE}/api/v1/mcp/sse", headers=headers) as (
        read,
        write,
    ):
        async with ClientSession(read, write) as session:
            # 1. Initialize
            print("\n[1] Initialize")
            init = await session.initialize()
            print(f"    Server: {init.serverInfo.name}")
            print(f"    Protocol: {init.protocolVersion}")
            passed += 1

            # 2. List Tools
            print("\n[2] List Tools")
            tools = await session.list_tools()
            tool_names = [t.name for t in tools.tools]
            print(f"    Found {len(tools.tools)} tools: {', '.join(tool_names)}")
            assert len(tools.tools) == 15
            passed += 1

            # 3. Read Tools
            print("\n[3] Read Tools")

            r = await session.call_tool("list_pets", {})
            data = check("list_pets", r, lambda d: isinstance(d, list))
            if data is not None:
                print(f"    list_pets: {len(data)} pets")

            if pet_id:
                r = await session.call_tool("get_pet", {"pet_id": pet_id})
                data = check("get_pet", r, lambda d: d and "name" in d)
                if data:
                    print(f"    get_pet: {data['name']} ({data['type']})")

                r = await session.call_tool("list_weights", {"pet_id": pet_id})
                data = check("list_weights", r, lambda d: isinstance(d, list))
                if data is not None:
                    print(f"    list_weights: {len(data)} records")

                r = await session.call_tool("list_expenses", {"pet_id": pet_id})
                data = check("list_expenses", r, lambda d: isinstance(d, list))
                if data is not None:
                    print(f"    list_expenses: {len(data)} records")

                r = await session.call_tool("list_events", {"pet_id": pet_id})
                data = check("list_events", r, lambda d: isinstance(d, list))
                if data is not None:
                    print(f"    list_events: {len(data)} records")

                r = await session.call_tool("list_photos", {"pet_id": pet_id})
                data = check("list_photos", r, lambda d: isinstance(d, list))
                if data is not None:
                    print(f"    list_photos: {len(data)} records")

                r = await session.call_tool("get_pet_stats", {"pet_id": pet_id})
                data = check("get_pet_stats", r, lambda d: d and "pet_name" in d)
                if data:
                    print(f"    get_pet_stats: {data['pet_name']}")

                r = await session.call_tool("search", {"pet_id": pet_id, "q": "test"})
                data = check("search", r, lambda d: isinstance(d, list))
                if data is not None:
                    print(f"    search: {len(data)} results")

            # 4. Write Tools
            print("\n[4] Write Tools")

            if pet_id:
                r = await session.call_tool(
                    "create_weight", {"pet_id": pet_id, "weight": 4.5, "unit": "kg"}
                )
                data = check("create_weight", r, lambda d: d and d.get("success"))
                if data:
                    print(f"    create_weight: 4.5kg -> OK")

                r = await session.call_tool(
                    "create_expense",
                    {"pet_id": pet_id, "amount": 128.5, "category": "food"},
                )
                data = check("create_expense", r, lambda d: d and d.get("success"))
                if data:
                    print(f"    create_expense: 128.5 food -> OK")

                r = await session.call_tool(
                    "create_event",
                    {
                        "pet_id": pet_id,
                        "event_type": "vaccination",
                        "description": "vaccine",
                    },
                )
                data = check("create_event", r, lambda d: d and d.get("success"))
                if data:
                    print(f"    create_event: vaccine -> OK")

                r = await session.call_tool(
                    "create_photo",
                    {
                        "pet_id": pet_id,
                        "url": "https://example.com/cat.jpg",
                        "caption": "cute cat",
                    },
                )
                data = check("create_photo", r, lambda d: d and d.get("success"))
                if data:
                    print(f"    create_photo: cute cat -> OK")

                r = await session.call_tool(
                    "parse_and_create", {"pet_id": pet_id, "text": "3.8kg"}
                )
                data = check("parse_and_create", r, lambda d: d and d.get("success"))
                if data:
                    print(f"    parse_and_create: 3.8kg -> OK")

                # Verify
                r = await session.call_tool("list_weights", {"pet_id": pet_id})
                data = check(
                    "verify_weights", r, lambda d: isinstance(d, list) and len(d) >= 2
                )
                if data:
                    print(f"    verify: {len(data)} weight records")

                r = await session.call_tool("list_expenses", {"pet_id": pet_id})
                data = check(
                    "verify_expenses", r, lambda d: isinstance(d, list) and len(d) >= 1
                )
                if data:
                    print(f"    verify: {len(data)} expense records")

            # 5. Error handling
            print("\n[5] Error Handling")
            r = await session.call_tool("get_pet", {"pet_id": "nonexistent"})
            ok, text, data = tool_result(r)
            if data and "error" in data:
                print(f"    get_pet(invalid): error returned -> OK")
                passed += 1
            elif "not found" in text.lower() or "error" in text.lower():
                print(f"    get_pet(invalid): error text -> OK")
                passed += 1
            else:
                print(f"    get_pet(invalid): unexpected -> {text[:100]}")
                failed += 1

            # Summary
            print(f"\n{'=' * 50}")
            print(f"Results: {passed} passed, {failed} failed")
            if failed == 0:
                print("ALL TESTS PASSED!")
            else:
                print(f"WARNING: {failed} tests failed!")


asyncio.run(main())
