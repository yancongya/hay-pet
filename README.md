# Hay!Pet 2.0

宠物成长记录与智能分析平台，包含 FastAPI 后端、Vue Web 客户端和 Flutter 客户端。

## 本地开发

后端使用 Python 3.11+，当前默认且受支持的数据库是 SQLite。运行时通过 SQLAlchemy `create_all` 和兼容性 schema helper 初始化；项目当前没有 Alembic 迁移目录。

```bash
cd server
make setup
make dev
```

Web 使用 Vite，默认端口 `5180`，并将 `/api` 与 `/uploads` 代理到 `http://localhost:8080`：

```bash
cd frontend
npm ci
npm run dev
```

Flutter Web 可在 macOS/Linux 直接启动：

```bash
cd flutter
flutter pub get
flutter run -d web-server --web-port 5190 --web-hostname 127.0.0.1 --dart-define=HAYPET_DEMO_PREVIEW=false
```

Windows 可使用仓库 PowerShell 启动器：

```powershell
powershell -ExecutionPolicy Bypass -File scripts/flutter-dev.ps1 -Port 5190 -RealData
```

真实账号模式需要先启动 FastAPI，并在 Web/Flutter 中登录同一后端账号。Demo 模式仅用于视觉预览，不作为功能验收依据。

## Docker

```bash
docker compose up -d --build
docker compose logs -f haypet
```

服务通过 `http://localhost:5180` 提供 Web 与 API。SQLite 数据位于 `./data`。首次启动且数据库没有用户时会创建管理员并输出初始密码；部署前请设置强随机 `JWT_SECRET`，登录后立即修改初始密码。PostgreSQL 旧 overlay 仅保留参考，缺少驱动和迁移验证，不能作为可用部署入口。

## 回归验证

```bash
# 后端契约、Flutter 同步、配置和标签真实账号 smoke
bash scripts/smoke-sync-e2e.sh

# 追加 Flutter Web 双窗口、Vue、WebSocket、媒体、网课、报告和 AI 巡检
HAYPET_RUN_WEB_SMOKE=1 HAYPET_RUN_AUTH_JOURNEY=1 bash scripts/smoke-sync-e2e.sh
```

完整脚本清单和证据边界见 [`scripts/README.md`](scripts/README.md)。浏览器、模拟器和原生设备检查说明见 [`docs/flutter/TESTING_PLATFORMS.md`](docs/flutter/TESTING_PLATFORMS.md)。

## 目录

```text
server/       FastAPI、SQLAlchemy、API、服务和后端测试
frontend/     Vue 3、Vite、Pinia 和 Web 测试
flutter/      Flutter 客户端、Drift、本地化和客户端测试
docs/         当前开发、功能、部署、验收文档及唯一计划 PLAN.md
.planning/    兼容入口、架构/需求/研究与历史归档
skills/       Hay!Pet 专项 Skills 与任务路由
scripts/      启动、测试、smoke 和维护脚本
reference/    只读参考项目，不是 Hay!Pet 当前实现来源
```

## 文档

- [文档索引](docs/README.md)
- [开发规范](docs/development-standards.md)
- [仓库治理](docs/repository-governance.md)
- [部署指南](docs/deployment.md)
- [当前计划与进展](docs/PLAN.md)
- [Plan / Goal 协作方式](docs/development-standards.md#planning-and-execution)

API 契约以 `server/src/` 和运行中的 FastAPI OpenAPI 文档为准。
