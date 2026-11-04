# Hay!Pet 2.0

宠物成长记录与智能分析平台，包含自托管 FastAPI 后端、Vue Web 客户端和 Flutter 客户端。
围绕宠物档案、体重/花费/事件、媒体、提醒、分析报告和跨端数据管理组织功能。

本文只维护项目定位和经源码核对的架构入口，不维护完成清单。
核对日期：2026-11-03；源码存在不等于真实账号、跨端或原生设备验收通过。

## 当前架构

| 层 | 当前实现与源码入口 |
| --- | --- |
| 后端 | FastAPI + SQLAlchemy；路由由 [main.py](../server/src/main.py) 注册，业务入口分布在 [api/](../server/src/api/) 和 [routers/](../server/src/routers/)。模型在 [models/](../server/src/models/)。 |
| 数据库 | 当前默认且受支持的是 SQLite；[database.py](../server/src/database.py) 创建连接，启动时使用 `Base.metadata.create_all` 和 [runtime_schema.py](../server/src/migrations/runtime_schema.py)。没有 Alembic 迁移目录。 |
| Web | Vue 3 + TypeScript + Vite、Pinia、Ant Design Vue；依赖见 [package.json](../frontend/package.json)，请求入口见 [client.ts](../frontend/src/api/client.ts)，启动和检查见 [Web README](../frontend/README.md)。 |
| Flutter | Flutter + Riverpod；原生端使用 Drift 和同步 repository，Web 按 session 使用 API 或显式本地/demo 路径，不能把 Web 预览等同于原生离线能力。入口见 [repositories/](../flutter/lib/repositories/)、[sync_engine.dart](../flutter/lib/services/sync_engine.dart) 和 [数据契约](../docs/flutter/DATA_CONTRACT.md)。 |
| 同步 | 后端 [sync/](../server/src/routers/sync/) 提供推送/拉取，[ws.py](../server/src/routers/ws.py) 提供实时通知。Web 与 Flutter 必须使用同一后端和同一认证 user ID 才能声明跨端互通。 |
| 备份 | [backup/](../server/src/services/backup/) 包含快照、加密 ZIP、调度和 WebDAV/S3/Supabase 远端客户端；当前不是 rclone 驱动。远端连通和恢复结果须单独验收。 |
| 部署 | [Dockerfile](../Dockerfile) 构建 Web 并由 FastAPI 提供静态文件；[docker-compose.yml](../docker-compose.yml) 是 SQLite 部署入口。旧 PostgreSQL overlay 仅供历史参考，不是已支持的部署方案。 |

## 文档职责

- [REQUIREMENTS.md](REQUIREMENTS.md)：能力目标、原始需求 ID 追溯，不表示实现或完成状态。
- [当前计划](../docs/PLAN.md)：唯一待办、执行顺序、进展与验证缺口摘要；旧 STATE/ROADMAP 仅保留跳转。
- [文档索引](../docs/README.md)：开发、部署、功能契约和验收记录。
- [研究索引](research/README.md)：仍有用途的研究与验证策略，不是额外路线图。
- [仓库治理](../docs/repository-governance.md)：目录、文档、脚本和证据的归属。

默认使用真实后端账号开发；demo/mock 只用于明确标识的视觉 fallback。
功能细节与验收边界以 [开发规范](../docs/development-standards.md) 和对应功能契约为准。
`reference/` 只供比较，不能据此推断当前架构或已实现能力。

原始设计全文保存在 [2026-11-03 归档](archive/2026-11-03-planning-baseline/README.md)。
历史 API 表、目录树、依赖选型和完成声明不再作为当前实现来源。
