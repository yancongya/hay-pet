# Hay!Pet 2.0 - Claude Code 指引

当前规则入口：

1. `AGENTS.md`：协作边界和最小命令基线
2. `docs/development-standards.md`：真实账号、同步、数据模式和提交规范
3. `docs/repository-governance.md`：目录、脚本、文档和证据治理
4. `skills/README.md`：按任务选择专项 Skill

## 快速定位

| 工作面 | 入口 |
| --- | --- |
| FastAPI | `server/src/api/`、`server/src/routers/`、`server/src/services/` |
| Vue | `frontend/src/views/`、`frontend/src/components/`、`frontend/src/stores/`、`frontend/src/api/` |
| Flutter | `flutter/lib/screens/`、`flutter/lib/providers/`、`flutter/lib/repositories/`、`flutter/lib/database/` |
| 功能契约 | `docs/flutter/features/` |
| 当前计划 | `docs/PLAN.md`；Plan/Goal 规则见开发规范，不再使用 GSD phase 工作流 |
| 参考实现 | `reference/BeeCount/`、`reference/BeeCount-Cloud/` |

## 实现顺序

跨端功能按以下顺序处理：

1. 查阅当前功能契约和后端 API/模型。
2. 明确真实账号数据、权限、同步实体和字段映射。
3. 需要 BeeCount 对齐时先读对应 Flutter/Web 参考。
4. 先完成后端契约，再接 Web 和 Flutter 的实际数据路径。
5. 为字段显示、保存、刷新、重登和跨端同步补充测试。
6. 使用 `skills/haypet-check` 分级验证，不能只凭静态检查宣布完成。

## 命令

```bash
(cd server && .venv/bin/python -m pytest tests -q)
(cd frontend && npm run typecheck && npm run test:run && npm run build)
bash scripts/run-flutter-test.sh
(cd flutter && flutter analyze)
bash scripts/smoke-sync-e2e.sh
git diff --check
```

脚本职责、真实账号路径和 legacy 入口以 `scripts/README.md` 为准。不要直接编辑数据库来伪造跨端验收数据，除非任务本身是迁移或维护。
