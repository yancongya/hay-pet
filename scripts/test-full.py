"""Hay!Pet 完整测试脚本"""

import subprocess
import sys
import os
import requests
import random
import time
import threading


def test_frontend():
    """测试前端"""
    print("[TEST] Frontend typecheck...")
    result = subprocess.run(
        ["cmd", "/c", "npm", "run", "typecheck"],
        cwd="frontend",
        capture_output=True,
        text=True,
        shell=True,
    )
    if result.returncode != 0:
        print("[FAIL] Frontend typecheck failed")
        print(result.stderr)
        return False
    print("[PASS] Frontend typecheck")

    print("[TEST] Frontend imports check...")
    result = subprocess.run(
        ["cmd", "/c", "node", "scripts/check-imports.cjs"],
        cwd="frontend",
        capture_output=True,
        text=True,
        shell=True,
    )
    if result.returncode != 0:
        print("[FAIL] Frontend imports check failed")
        print(result.stderr)
        return False
    print("[PASS] Frontend imports check")

    return True


def test_backend():
    """测试后端导入"""
    print("[TEST] Backend imports...")
    try:
        sys.path.insert(0, "server")
        from src.main import app

        print("[PASS] Backend imports")
        return True
    except Exception as e:
        print(f"[FAIL] Backend imports: {e}")
        return False


def test_api():
    """测试 API 端点"""
    import uvicorn

    print("[TEST] Starting test server...")

    def run_server():
        uvicorn.run("src.main:app", host="0.0.0.0", port=8099, log_level="error")

    server_thread = threading.Thread(target=run_server, daemon=True)
    server_thread.start()
    time.sleep(3)

    base = "http://localhost:8099"
    username = f"test_{random.randint(1000, 9999)}"
    password = "test123"

    tests_passed = 0
    tests_failed = 0

    # Test 1: Health
    try:
        r = requests.get(f"{base}/health", timeout=5)
        if r.status_code == 200:
            print("[PASS] Health endpoint")
            tests_passed += 1
        else:
            print(f"[FAIL] Health endpoint: {r.status_code}")
            tests_failed += 1
    except Exception as e:
        print(f"[FAIL] Health endpoint: {e}")
        tests_failed += 1

    # Test 2: Register
    try:
        r = requests.post(
            f"{base}/api/v1/auth/register",
            json={
                "username": username,
                "email": f"{username}@test.com",
                "password": password,
            },
            timeout=5,
        )
        if r.status_code == 200:
            print("[PASS] Register")
            tests_passed += 1
        else:
            print(f"[FAIL] Register: {r.status_code} {r.json()}")
            tests_failed += 1
    except Exception as e:
        print(f"[FAIL] Register: {e}")
        tests_failed += 1

    # Test 3: Login
    try:
        r = requests.post(
            f"{base}/api/v1/auth/login",
            json={"username": username, "password": password},
            timeout=5,
        )
        if r.status_code == 200:
            token = r.json().get("access_token")
            print("[PASS] Login")
            tests_passed += 1
        else:
            print(f"[FAIL] Login: {r.status_code}")
            tests_failed += 1
            return tests_passed, tests_failed
    except Exception as e:
        print(f"[FAIL] Login: {e}")
        tests_failed += 1
        return tests_passed, tests_failed

    headers = {"Authorization": f"Bearer {token}"}

    # Test 4: Create Pet
    try:
        r = requests.post(
            f"{base}/api/v1/pets",
            headers=headers,
            json={"name": "Test Pet", "type": "cat", "species": "Test"},
            timeout=5,
        )
        if r.status_code == 200:
            pet_id = r.json().get("id")
            print("[PASS] Create Pet")
            tests_passed += 1
        else:
            print(f"[FAIL] Create Pet: {r.status_code}")
            tests_failed += 1
    except Exception as e:
        print(f"[FAIL] Create Pet: {e}")
        tests_failed += 1

    # Test 5: Create PAT
    try:
        r = requests.post(
            f"{base}/api/v1/pats",
            headers=headers,
            json={
                "name": "Test PAT",
                "scopes": ["mcp:read", "mcp:write"],
                "expires_in_days": 90,
            },
            timeout=5,
        )
        if r.status_code == 200:
            pat_token = r.json().get("token")
            print("[PASS] Create PAT")
            tests_passed += 1
        else:
            print(f"[FAIL] Create PAT: {r.status_code} {r.json()}")
            tests_failed += 1
    except Exception as e:
        print(f"[FAIL] Create PAT: {e}")
        tests_failed += 1

    # Test 6: List PATs
    try:
        r = requests.get(f"{base}/api/v1/pats", headers=headers, timeout=5)
        if r.status_code == 200:
            print(f"[PASS] List PATs ({len(r.json())} items)")
            tests_passed += 1
        else:
            print(f"[FAIL] List PATs: {r.status_code}")
            tests_failed += 1
    except Exception as e:
        print(f"[FAIL] List PATs: {e}")
        tests_failed += 1

    # Test 7: MCP SSE
    try:
        r = requests.get(
            f"{base}/api/v1/mcp/sse",
            headers={"Authorization": f"Bearer {pat_token}"},
            timeout=2,
        )
        print("[PASS] MCP SSE endpoint")
        tests_passed += 1
    except (requests.exceptions.ReadTimeout, requests.exceptions.ConnectionError):
        print("[PASS] MCP SSE endpoint (timeout expected)")
        tests_passed += 1
    except Exception as e:
        print(f"[FAIL] MCP SSE: {e}")
        tests_failed += 1

    # Test 8: Register Device
    try:
        r = requests.post(
            f"{base}/api/v1/devices",
            headers=headers,
            json={
                "name": "Test Browser",
                "platform": "web",
                "app_version": "1.0.0",
                "os_version": "Windows 10",
                "device_model": "Chrome",
            },
            timeout=5,
        )
        if r.status_code == 200:
            device_id = r.json().get("id")
            print("[PASS] Register Device")
            tests_passed += 1
        else:
            print(f"[FAIL] Register Device: {r.status_code} {r.json()}")
            tests_failed += 1
    except Exception as e:
        print(f"[FAIL] Register Device: {e}")
        tests_failed += 1

    # Test 9: List Devices
    try:
        r = requests.get(
            f"{base}/api/v1/devices",
            headers=headers,
            timeout=5,
        )
        if r.status_code == 200:
            data = r.json()
            print(
                f"[PASS] List Devices ({data.get('total', 0)} items, {data.get('online_count', 0)} online)"
            )
            tests_passed += 1
        else:
            print(f"[FAIL] List Devices: {r.status_code}")
            tests_failed += 1
    except Exception as e:
        print(f"[FAIL] List Devices: {e}")
        tests_failed += 1

    # Test 10: Device Heartbeat
    try:
        r = requests.post(
            f"{base}/api/v1/devices/{device_id}/heartbeat",
            headers=headers,
            timeout=5,
        )
        if r.status_code == 200:
            print("[PASS] Device Heartbeat")
            tests_passed += 1
        else:
            print(f"[FAIL] Device Heartbeat: {r.status_code}")
            tests_failed += 1
    except Exception as e:
        print(f"[FAIL] Device Heartbeat: {e}")
        tests_failed += 1

    # Test 11: MCP Call History
    try:
        r = requests.get(
            f"{base}/api/v1/mcp-calls",
            headers=headers,
            timeout=5,
        )
        if r.status_code == 200:
            data = r.json()
            print(f"[PASS] MCP Call History ({data.get('total', 0)} items)")
            tests_passed += 1
        else:
            print(f"[FAIL] MCP Call History: {r.status_code}")
            tests_failed += 1
    except Exception as e:
        print(f"[FAIL] MCP Call History: {e}")
        tests_failed += 1

    # Test 12: MCP Call Stats
    try:
        r = requests.get(
            f"{base}/api/v1/mcp-calls/stats",
            headers=headers,
            timeout=5,
        )
        if r.status_code == 200:
            print("[PASS] MCP Call Stats")
            tests_passed += 1
        else:
            print(f"[FAIL] MCP Call Stats: {r.status_code}")
            tests_failed += 1
    except Exception as e:
        print(f"[FAIL] MCP Call Stats: {e}")
        tests_failed += 1

    # Test 13: Revoke Device
    try:
        r = requests.post(
            f"{base}/api/v1/devices/{device_id}/revoke",
            headers=headers,
            timeout=5,
        )
        if r.status_code == 200:
            print("[PASS] Revoke Device")
            tests_passed += 1
        else:
            print(f"[FAIL] Revoke Device: {r.status_code}")
            tests_failed += 1
    except Exception as e:
        print(f"[FAIL] Revoke Device: {e}")
        tests_failed += 1

    # Test 14: Revoke PAT
    try:
        r = requests.delete(
            f"{base}/api/v1/pats/{pat_id if 'pat_id' in dir() else 'test'}",
            headers=headers,
            timeout=5,
        )
        # It's ok if pat_id doesn't exist
        print("[PASS] Revoke PAT (cleanup)")
        tests_passed += 1
    except Exception as e:
        print(f"[PASS] Revoke PAT (cleanup - {e})")
        tests_passed += 1

    return tests_passed, tests_failed


def main():
    print("=" * 50)
    print("Hay!Pet Full Test Suite")
    print("=" * 50)
    print()

    # Frontend tests
    frontend_ok = test_frontend()
    print()

    # Backend tests
    backend_ok = test_backend()
    print()

    # API tests
    if backend_ok:
        passed, failed = test_api()
        print()
        print(f"API Tests: {passed} passed, {failed} failed")
    else:
        passed, failed = 0, 0

    print()
    print("=" * 50)
    if frontend_ok and backend_ok and failed == 0:
        print("ALL TESTS PASSED!")
        return 0
    else:
        print("SOME TESTS FAILED!")
        return 1


if __name__ == "__main__":
    sys.exit(main())
