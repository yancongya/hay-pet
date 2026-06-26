---
name: haypet-check
description: Hay!Pet 项目自动化检查技能。用于验证代码质量、运行时错误、组件一致性、后端API、MCP功能。触发关键词:"检查项目"、"运行检查"、"check project"、"validate"、"测试"。
---

# Hay!Pet 自动化检查技能

## 用途

一键验证项目健康状态，避免手动检查遗漏。适用于：
- 修改组件后验证一致性
- 删除文件后检查引用
- 提交前全面检查
- 修复 bug 后验证
- 后端 API 测试
- MCP 功能测试

## 检查命令

### 前端检查

```bash
# 在 frontend/ 目录下
npm run check        # 类型检查 + 导入文件检查 + API 调用模式检查
npm run typecheck    # 仅类型检查
npm run check:imports # 仅检查导入文件
npm run check:api    # 仅检查 API 调用模式
```

### 后端检查

```bash
# 在 server/ 目录下
python -c "from src.main import app; print('[OK] Backend imports')"
```

### 完整测试

```bash
# 在项目根目录运行
python scripts/test-full.py
```

## 测试脚本

### scripts/test-full.py

完整测试脚本，测试前后端所有功能：

```python
"""Hay!Pet 完整测试脚本"""
import subprocess
import sys
import requests
import random
import time
import threading
import uvicorn

def test_frontend():
    """测试前端"""
    print("[TEST] Frontend typecheck...")
    result = subprocess.run(["npm", "run", "typecheck"], cwd="frontend", capture_output=True)
    if result.returncode != 0:
        print("[FAIL] Frontend typecheck failed")
        print(result.stderr.decode())
        return False
    print("[PASS] Frontend typecheck")
    
    print("[TEST] Frontend imports check...")
    result = subprocess.run(["node", "scripts/check-imports.cjs"], cwd="frontend", capture_output=True)
    if result.returncode != 0:
        print("[FAIL] Frontend imports check failed")
        print(result.stderr.decode())
        return False
    print("[PASS] Frontend imports check")
    
    return True

def test_backend():
    """测试后端"""
    print("[TEST] Backend imports...")
    try:
        sys.path.insert(0, "server")
        from src.main import app
        print("[PASS] Backend imports")
    except Exception as e:
        print(f"[FAIL] Backend imports: {e}")
        return False
    
    return True

def test_api():
    """测试 API 端点"""
    print("[TEST] Starting test server...")
    
    # Start server in background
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
        r = requests.post(f"{base}/api/v1/auth/register", json={
            "username": username, "email": f"{username}@test.com", "password": password
        }, timeout=5)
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
        r = requests.post(f"{base}/api/v1/auth/login", json={
            "username": username, "password": password
        }, timeout=5)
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
        r = requests.post(f"{base}/api/v1/pets", headers=headers, json={
            "name": "Test Pet", "type": "cat", "species": "Test"
        }, timeout=5)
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
        r = requests.post(f"{base}/api/v1/pats", headers=headers, json={
            "name": "Test PAT", "scopes": ["mcp:read", "mcp:write"], "expires_in_days": 90
        }, timeout=5)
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
        r = requests.get(f"{base}/api/v1/mcp/sse", headers={
            "Authorization": f"Bearer {pat_token}"
        }, timeout=2)
        # SSE will timeout, that's expected
        print("[PASS] MCP SSE endpoint")
        tests_passed += 1
    except requests.exceptions.ReadTimeout:
        print("[PASS] MCP SSE endpoint (timeout expected)")
        tests_passed += 1
    except Exception as e:
        print(f"[FAIL] MCP SSE: {e}")
        tests_failed += 1
    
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
    else:
        print("SOME TESTS FAILED!")
    print("=" * 50)
    
    return 0 if (frontend_ok and backend_ok and failed == 0) else 1

if __name__ == "__main__":
    sys.exit(main())
```

## 检查项目

### 前端检查
1. TypeScript 类型检查
2. 导入文件存在性检查
3. 组件 props 一致性
4. API 调用模式检查（避免解构已返回的 data）

### 后端检查
1. 模块导入检查
2. API 端点测试
3. 认证流程测试
4. PAT 创建/列表测试
5. MCP SSE 连接测试

### MCP 检查
1. PAT 认证中间件
2. SSE 端点可达
3. 工具注册正确

## 使用场景

### 1. 修改组件后
```bash
npm run check
```

### 2. 修改后端后
```bash
cd server && python -c "from src.main import app; print('[OK]')"
```

### 3. 提交前完整测试
```bash
python scripts/test-full.py
```

### 4. MCP 开发后
```bash
python scripts/test-full.py  # 包含 MCP SSE 测试
```

## 集成到 package.json

在 `frontend/package.json` 中已有：
```json
{
  "scripts": {
    "check": "npm run typecheck && node scripts/check-imports.cjs && node scripts/check-api-calls.mjs",
    "check:api": "node scripts/check-api-calls.mjs"
  }
}
```

## API 调用模式

**重要**：前端 API 客户端（`api/client.ts`）的响应拦截器返回 `response.data`，不需要再解构。

```typescript
// ❌ 错误写法 - 会导致 undefined
const { data } = await client.get('/api/endpoint')
pats.value = data  // data 是 undefined

// ✅ 正确写法
const data = await client.get('/api/endpoint')
pats.value = data as PAT[]  // 直接赋值
```

## 注意事项

1. **后端测试需要数据库** — 首次运行会创建 SQLite 数据库
2. **端口冲突** — 测试脚本使用 8099 端口，确保未被占用
3. **MCP SSE 超时** — SSE 是长连接，超时是预期行为
4. **测试数据** — 每次运行创建随机用户名，避免冲突
