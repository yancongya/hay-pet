#!/usr/bin/env python3
"""Real MCP SDK/SSE smoke against an owned, disposable FastAPI process."""

from __future__ import annotations

import argparse
import asyncio
from contextlib import asynccontextmanager
from datetime import datetime, timedelta, timezone
from importlib.metadata import version
import json
import logging
import os
from pathlib import Path
import secrets
import signal
import socket
import subprocess
import sys
import tempfile
import time
from types import SimpleNamespace
from unittest.mock import patch
import uuid


ROOT = Path(__file__).resolve().parents[1]
TIMEOUT = 8
AUTH_ERRORS = ("Invalid or revoked PAT", "User account is disabled")


class SmokeFailure(Exception):
    """Only fixed, non-secret diagnostics may be included in this exception."""


def require(condition, message):
    if not condition:
        raise SmokeFailure(message)


def load_dependencies():
    global anyio, httpx, ClientSession, sse_transport
    import anyio
    import httpx
    from mcp import ClientSession
    from mcp.client import sse as sse_transport
    from mcp.server.fastmcp import FastMCP  # noqa: F401
    import uvicorn  # noqa: F401

    require(version("mcp") == "1.6.0", "This smoke requires the pinned mcp==1.6.0.")


def error_summary(exc):
    children = getattr(exc, "exceptions", None)
    if children:
        return [item for child in children for item in error_summary(child)]
    item = {"type": type(exc).__name__}
    if isinstance(exc, SmokeFailure):
        item["message"] = str(exc)
    elif isinstance(exc, ImportError):
        item["module"] = exc.name
    return [item]


def interrupt(signum, frame):
    raise KeyboardInterrupt


class TransportObserver:
    """Observe real SDK HTTP responses, never implement or replace MCP traffic."""

    def __init__(self):
        self.responses = []
        self.tool_response = asyncio.Event()
        self.client = None

    def client_factory(self, **kwargs):
        self.client = httpx.AsyncClient(
            **kwargs, trust_env=False, timeout=TIMEOUT,
            event_hooks={"response": [self.on_response]},
        )
        return self.client

    async def on_response(self, response):
        request = response.request
        item = {"method": request.method, "path": request.url.path,
                "status": response.status_code}
        if request.method == "POST":
            # Inspect only SDK-generated messages; do not retain headers or IDs.
            message = json.loads(request.content)
            item["rpc_method"] = message.get("method")
            if item["rpc_method"] == "tools/call":
                item["tool"] = message.get("params", {}).get("name")
        self.responses.append(item)
        if item.get("tool") == "list_pets":
            self.tool_response.set()

    def reset(self):
        self.responses.clear()
        self.tool_response.clear()

    def last_tool_response(self):
        return next((item for item in reversed(self.responses)
                     if item.get("tool") == "list_pets"), None)


@asynccontextmanager
async def sdk_session(origin, pat, observer):
    # SDK 1.6 has no HTTP-client factory and swallows post_writer HTTP errors.
    # Attach a passive response hook only to its module-local httpx reference.
    transport_httpx = SimpleNamespace(
        AsyncClient=observer.client_factory, Timeout=httpx.Timeout,
    )
    with patch.object(sse_transport, "httpx", transport_httpx):
        async with sse_transport.sse_client(
            f"{origin}/api/v1/mcp/sse",
            headers={"Authorization": f"Bearer {pat}"},
            timeout=TIMEOUT, sse_read_timeout=60,
        ) as (read, write):
            async with ClientSession(
                read, write, read_timeout_seconds=timedelta(seconds=TIMEOUT),
            ) as session:
                await session.initialize()
                yield session


async def list_pets(session, expected, observer):
    observer.reset()
    result = await session.call_tool("list_pets", {})
    require(not result.isError, "Valid PAT list_pets returned a tool error.")
    require(len(result.content) == 1 and result.content[0].type == "text",
            "list_pets did not return a single JSON text result.")
    pets = json.loads(result.content[0].text)
    require(pets == expected, "MCP list_pets differs from this account's API data.")
    await asyncio.wait_for(observer.tool_response.wait(), TIMEOUT)
    require(observer.last_tool_response()["status"] == 202,
            "Valid SDK tools/call was not accepted over HTTP.")
    return {"pet_ids": [pet["id"] for pet in pets],
            "http": observer.last_tool_response(), "is_error": False}


async def denied_existing_call(session, observer, *, require_tool_error=False):
    observer.reset()
    call = asyncio.create_task(session.call_tool("list_pets", {}))
    http_response = asyncio.create_task(observer.tool_response.wait())
    try:
        done, _ = await asyncio.wait(
            {call, http_response}, timeout=TIMEOUT,
            return_when=asyncio.FIRST_COMPLETED,
        )
        require(bool(done), "No definitive HTTP/tool denial before deadline.")
        response = observer.last_tool_response()
        if response and response["status"] in (401, 403):
            require(not require_tool_error,
                    "Live POST PAT was rejected before tool identity revalidation.")
            # This status is evidence; cancelling the pending SDK call is cleanup.
            return {"evidence": "http_denial", "http": response}
        result = await asyncio.wait_for(call, TIMEOUT)
        require(result.isError, "Invalidated SSE identity still executed list_pets.")
        require(len(result.content) == 1 and result.content[0].type == "text",
                "Auth tool denial must contain only its error text.")
        message = result.content[0].text
        reason = next((reason for reason in AUTH_ERRORS
                       if message == f"Error executing tool list_pets: {reason}"), None)
        require(reason is not None, "Tool error was not an explicit authentication denial.")
        await asyncio.wait_for(http_response, TIMEOUT)
        require(observer.last_tool_response()["status"] == 202,
                "Tool denial did not follow an accepted SDK tools/call.")
        return {"evidence": "tool_denial", "http": observer.last_tool_response(),
                "is_error": True, "reason": reason}
    finally:
        call.cancel()
        http_response.cancel()
        await asyncio.gather(call, http_response, return_exceptions=True)


async def denied_reconnect(origin, pat):
    observer = TransportObserver()
    try:
        with anyio.fail_after(TIMEOUT):
            async with sdk_session(origin, pat, observer):
                raise SmokeFailure("Invalidated PAT established a new MCP session.")
    except Exception:
        denial = next((item for item in observer.responses
                       if item["method"] == "GET" and item["status"] in (401, 403)), None)
        if denial:
            return {"evidence": "http_denial", "http": denial}
        raise


class Scenario:
    def __init__(self, api, report, run_id):
        self.api = api
        self.report = report
        self.run_id = run_id

    async def request(self, method, path, token=None, body=None, expected=200):
        response = await self.api.request(
            method, f"/api/v1{path}", json=body,
            headers={"Authorization": f"Bearer {token}"} if token else {},
        )
        require(response.status_code == expected,
                f"{method} {path}: expected HTTP {expected}, got {response.status_code}.")
        return response.json()

    async def account(self, label):
        password = secrets.token_urlsafe(24)
        name = f"mcp_{self.run_id}_{label}"
        auth = await self.request("POST", "/auth/register", body={
            "username": name, "email": f"{name}@example.com", "password": password,
        })
        jwt = auth["access_token"]
        me = await self.request("GET", "/auth/me", jwt)
        require(me["id"] == auth["user"]["id"], "Registered account identity differs from /me.")
        pet = await self.request("POST", "/pets", jwt, {"name": f"{label}-{self.run_id}"})
        require(pet["user_id"] == me["id"], "API-created pet has the wrong owner.")
        pets = await self.request("GET", "/pets", jwt)
        require(pets == [pet], "New account does not have exactly its own seeded pet.")
        pat = await self.request("POST", "/pats", jwt, {
            "name": "mcp-session-smoke", "scopes": ["mcp:read"], "expires_in_days": 1,
        })
        require(pat["token"].startswith("hpmcp_"), "PAT API returned an unexpected token type.")
        self.report["accounts"].append({"label": label, "user_id": me["id"],
                                        "pet_id": pet["id"], "pat_id": pat["id"]})
        return {"jwt": jwt, "password": password, "username": name,
                "user_id": me["id"], "pat": pat,
                "pets": [{key: pet[key] for key in ("id", "name", "type", "species")}]}

    async def run(self, origin, admin_password):
        admin = await self.request("POST", "/auth/login", body={
            "username": "admin", "password": admin_password,
        })
        require(admin["user"]["is_admin"], "Temporary bootstrap account is not an admin.")
        control = await self.account("control")
        control_observer = TransportObserver()
        async with sdk_session(origin, control["pat"]["token"], control_observer) as control_session:
            tools = await control_session.list_tools()
            require("list_pets" in {tool.name for tool in tools.tools}, "MCP list_pets is missing.")
            self.report["tool_discovery"] = {"list_pets": True}
            for action in ("password_change", "admin_password_reset", "disable", "revoke"):
                self.report["stage"] = action
                target = await self.account(action)
                require(target["user_id"] != control["user_id"], "Account IDs are not isolated.")
                case = {"action": action, "user_id": target["user_id"], "status": "running"}
                self.report["cases"].append(case)
                old_observer, bound_observer = TransportObserver(), TransportObserver()
                async with sdk_session(origin, target["pat"]["token"], old_observer) as old:
                    async with sdk_session(origin, target["pat"]["token"], bound_observer) as bound:
                        case["target_before"] = await list_pets(old, target["pets"], old_observer)
                        case["bound_before"] = await list_pets(bound, target["pets"], bound_observer)
                        case["control_before"] = await list_pets(
                            control_session, control["pets"], control_observer,
                        )
                        new_password = secrets.token_urlsafe(24)
                        if action == "password_change":
                            await self.request("POST", "/auth/change-password", target["jwt"], {
                                "old_password": target["password"], "new_password": new_password,
                            })
                        elif action == "admin_password_reset":
                            await self.request("POST", f"/auth/members/{target['user_id']}/password",
                                               admin["access_token"], {"new_password": new_password})
                        elif action == "disable":
                            changed = await self.request("PATCH", f"/auth/members/{target['user_id']}",
                                                         admin["access_token"], {"is_enabled": False})
                            require(changed["is_enabled"] is False, "Disable API did not disable account.")
                        else:
                            await self.request("DELETE", f"/pats/{target['pat']['id']}", target["jwt"])
                        case["mutation_http_status"] = 200
                        case["existing_session"] = await denied_existing_call(old, old_observer)
                        # A live B credential may POST to A's old endpoint, but cannot
                        # replace the identity captured by A's still-open SSE channel.
                        bound_observer.client.headers["Authorization"] = f"Bearer {control['pat']['token']}"
                        case["bound_identity"] = await denied_existing_call(
                            bound, bound_observer, require_tool_error=True,
                        )
                        case["reconnect"] = await denied_reconnect(origin, target["pat"]["token"])
                        case["control_after"] = await list_pets(
                            control_session, control["pets"], control_observer,
                        )
                if action in ("password_change", "admin_password_reset"):
                    await self.request("GET", "/auth/me", target["jwt"], expected=401)
                    refreshed = await self.request("POST", "/auth/login", body={
                        "username": target["username"], "password": new_password,
                    })
                    require(refreshed["user"]["id"] == target["user_id"], "Relogin changed account identity.")
                    case["old_jwt_status"] = 401
                    case["new_password_login_status"] = 200
                case["status"] = "passed"


async def wait_ready(origin, process):
    async with httpx.AsyncClient(trust_env=False, timeout=1) as api:
        deadline = time.monotonic() + 30
        while time.monotonic() < deadline:
            require(process.poll() is None, "Temporary backend exited during startup.")
            try:
                response = await api.get(f"{origin}/healthz")
                if response.status_code == 200:
                    return
            except httpx.TransportError:
                pass
            await asyncio.sleep(0.2)
    raise SmokeFailure("Temporary backend failed readiness deadline.")


async def run_backend(port, report):
    origin = f"http://127.0.0.1:{port}"
    report["stage"] = "port_preflight"
    with tempfile.TemporaryDirectory(prefix="haypet-mcp-") as temporary:
        report["temporary_directory"] = temporary
        with socket.socket() as listener, tempfile.TemporaryFile() as log:
            listener.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
            try:
                listener.bind(("127.0.0.1", port))
            except OSError as exc:
                raise SmokeFailure(f"Port {port} is occupied; existing services are never reused.") from exc
            listener.listen(128)
            admin_password = secrets.token_urlsafe(24)
            environment = dict(os.environ, HAYPET_DISABLE_MCP="0",
                               DATABASE_URL=f"sqlite:///{temporary}/haypet.db",
                               DATA_DIR=f"{temporary}/data", WEB_STATIC_DIR=f"{temporary}/static",
                               JWT_SECRET=secrets.token_urlsafe(48),
                               BOOTSTRAP_ADMIN_EMAIL="mcp-smoke-admin@example.com",
                               BOOTSTRAP_ADMIN_PASSWORD=admin_password,
                               PYTHONDONTWRITEBYTECODE="1")
            # Reserve and pass the socket so no other listener can win a bind race.
            process = subprocess.Popen(
                [sys.executable, "-m", "uvicorn", "src.main:app", "--fd", str(listener.fileno()),
                 "--no-access-log", "--timeout-graceful-shutdown", "2"],
                cwd=ROOT / "server", env=environment, pass_fds=(listener.fileno(),),
                stdout=log, stderr=log,
            )
            listener.close()
            report["backend_pid"] = process.pid
            try:
                report["stage"] = "backend_startup"
                await wait_ready(origin, process)
                async with httpx.AsyncClient(base_url=origin, timeout=TIMEOUT, trust_env=False) as api:
                    with anyio.fail_after(120):
                        await Scenario(api, report, report["run_id"]).run(origin, admin_password)
            finally:
                if process.poll() is None:
                    process.terminate()
                    try:
                        process.wait(timeout=6)
                    except subprocess.TimeoutExpired:
                        process.kill()
                        process.wait(timeout=3)
                report["cleanup"] = {"backend_stopped": process.poll() is not None,
                                     "backend_exit_code": process.returncode}
    report["cleanup"]["temporary_directory_removed"] = not Path(temporary).exists()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--port", type=int, default=int(os.getenv("HAYPET_MCP_API_PORT", "18085")))
    parser.add_argument("--output-dir", type=Path, default=None)
    parser.add_argument("--check-dependencies", action="store_true")
    args = parser.parse_args()
    logging.disable(logging.CRITICAL)
    run_id = uuid.uuid4().hex[:12]
    report = {"schema_version": 1, "run_id": run_id,
              "started_at": datetime.now(timezone.utc).isoformat(),
              "backend_origin": f"http://127.0.0.1:{args.port}",
              "data_mode": "disposable_sqlite_real_api_accounts", "transport": "sdk_sse",
              "mcp_enabled": True, "status": "failed", "stage": "dependencies",
              "parent_mcp_disabled": os.getenv("HAYPET_DISABLE_MCP") == "1",
              "accounts": [], "cases": [],
              "unverified": ["browser_ui", "flutter", "native_devices", "production", "canonical_full_run"]}
    output = args.output_dir or Path(os.getenv("HAYPET_UI_AUDIT_DIR") or
                                    ROOT / "output/playwright" / f"mcp-{run_id}")
    previous_handler = signal.signal(signal.SIGTERM, interrupt)
    try:
        load_dependencies()
        report["sdk_version"] = version("mcp")
        if args.check_dependencies:
            print("[smoke-mcp] Dependencies available: mcp==1.6.0, httpx, anyio, uvicorn")
            return 0
        require(os.name == "posix", "Owned socket/process runner requires macOS/Linux.")
        require(1024 <= args.port <= 65535, "Use an unprivileged port in 1024..65535.")
        asyncio.run(run_backend(args.port, report))
        report["status"] = "passed"
        report["stage"] = "complete"
    except (Exception, KeyboardInterrupt) as exc:
        report["errors"] = error_summary(exc)
    finally:
        signal.signal(signal.SIGTERM, previous_handler)
        if not args.check_dependencies:
            temporary = report.pop("temporary_directory", None)
            if temporary:
                report.setdefault("cleanup", {})["temporary_directory_removed"] = not Path(temporary).exists()
            report["finished_at"] = datetime.now(timezone.utc).isoformat()
            report["command"] = [sys.executable, str(Path(__file__).resolve()),
                                 "--port", str(args.port), "--output-dir", str(output.resolve())]
            output.mkdir(parents=True, exist_ok=True)
            evidence = output / "mcp-session.json"
            evidence.write_text(json.dumps(report, indent=2, ensure_ascii=True) + "\n")
            print(f"[smoke-mcp] {report['status']}: {evidence.resolve()}")
    if report["status"] != "passed":
        print(f"[smoke-mcp] Failed at {report['stage']}: {json.dumps(report.get('errors', []))}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
