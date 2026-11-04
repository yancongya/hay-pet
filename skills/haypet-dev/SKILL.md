---
name: haypet-dev
description: Hay!Pet 后端和 Vue 实现入口。用于 API、模型、服务、页面与状态管理改动；Flutter 和验收分别使用专项 Skill。
---

# Hay!Pet Backend and Web

先读 `docs/development-standards.md`；目录与脚本归属见
`docs/repository-governance.md` 和 `scripts/README.md`。
当前计划仅查 `docs/PLAN.md`；Plan/Goal 规则见开发规范，不再调用 GSD phase 工作流。

## 实现定位

| 责任 | 当前源码 |
| --- | --- |
| FastAPI 应用和注册路由 | `server/src/main.py` |
| SQLAlchemy 模型、Pydantic schema | `server/src/models/`、`server/src/schemas/` |
| API 与跨端同步 | `server/src/api/`、`server/src/routers/` |
| 认证、配置、数据库 | `server/src/utils/auth.py`、`config.py`、`database.py` |
| 业务与媒体/备份 | `server/src/services/` |
| SQLite 兼容升级 | `server/src/migrations/runtime_schema.py` |
| Vue 页面和共享组件 | `frontend/src/views/`、`frontend/src/components/` |
| API、状态、派生数据 | `frontend/src/api/`、`stores/`、`composables/` |
| 主题和本地化 | `frontend/src/styles/`、`frontend/src/locales/` |

没有 Alembic 项目配置，不能运行或推荐 `make migrate`。
涉及 schema 变更时审查模型注册和现有兼容升级，并验证旧库升级与新库初始化；
不能只验证空数据库。PostgreSQL 旧 overlay 不代表数据库已获支持。

## 必须复用的契约

- API 返回形状由 endpoint/schema 决定；Axios 拦截器已解包
  `response.data`，不要再次解构或统一假设为 `{ data, error }`。
- 跨组件记录状态复用现有 record store/composable，不在页面内创建另一份
  mock 或私有统计来源。先追踪 provider/调用链，再改实现。
- 系统配置与账号私有分类/标签不是同一种资源。修改分类、图标、颜色或排序时
  加载 `skills/haypet-config-taxonomy/SKILL.md`，复用后端及同步契约。
- 存储数据读取真实统计接口；媒体使用实际字节数，客户端缓存与服务端占用分开。
  禁止恢复“每张图片按固定体积估算”的旧方式。
- 复用现有共享头像/media resolver、日期/单位格式器和组件；配置枚举不能直接显示
  为英文 ID，缺省值应有明确空态。
- Vue 使用现有 Composition API、Ant Design Vue 和 Lucide 组件。
  主题和响应式专项规则按需加载 `haypet-design`、`haypet-mobile`。

## 验证

后端更新先补权限、所有权和 partial update/同步测试；Web 更新验证最终组件文本、
保存请求与刷新状态。命令使用 `scripts/README.md` 的规范入口。
任何完成声明都必须执行 `skills/haypet-check/SKILL.md`，不以静态检查代替真实账号 UI。
