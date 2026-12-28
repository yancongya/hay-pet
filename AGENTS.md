# AGENTS.md - HeyPet 2.0

HeyPet 是 FastAPI + Vue 3 + Flutter 的宠物成长记录平台。本文只保留
AI 协作入口和不可违反的项目边界；具体开发、测试和验收规则分别见：

- `docs/development-standards.md`：开发、真实账号、同步和提交规范
- `docs/repository-governance.md`：目录、脚本、文档、证据和归档规则
- `docs/PLAN.md`：唯一当前计划、进展与未验证项；不再要求 GSD 插件
- `skills/README.md`：本仓库 Skill 路由
- `docs/flutter/DATA_CONTRACT.md`：Flutter 数据模式与远端契约
- `docs/flutter/DEVELOPMENT_GUIDE.md`：Flutter 功能实现流程
- `skills/haypet-check/SKILL.md`：完成声明和跨端验收门禁

## Skill 路由

使用最小 Skill 集，不要把所有 Skill 叠加加载：

| 任务 | 必要入口 |
| --- | --- |
| 任意 HeyPet 工作 | 外部 `haypet-development` 入口 Skill |
| 后端/Web 结构 | `skills/haypet-dev/SKILL.md` |
| Flutter 页面、Provider、Drift | `skills/haypet-flutter/SKILL.md` |
| 配置、分类、标签、图标、排序 | `skills/haypet-config-taxonomy/SKILL.md` |
| BeeCount 结构或交互对齐 | `skills/beecount-align/SKILL.md` |
| Web 视觉或动画 | `skills/haypet-design/SKILL.md` |
| Web 移动端响应式 | `skills/haypet-mobile/SKILL.md` |
| 完成声明、全线回归、跨端检查 | `skills/haypet-check/SKILL.md` |

若 Skill 与 `docs/development-standards.md` 冲突，以文档为准，并在同一变更中修正 Skill。

## 计划与执行

小修改直接处理；多步骤工作使用简短 plan；长任务只有用户明确要求时才使用 Goal。
暂停的 Goal 不自动恢复，不为绕过暂停新建替代任务。计划不自动授权提交、发版或部署。
具体规则只在 `docs/development-standards.md` 的 Planning and Execution 节维护。
旧 GSD 文档只供追溯，不加载 GSD phase 工作流来处理新任务。

## 不可违反的项目边界

- 默认使用真实 FastAPI 账号开发和验证。Demo/mock 仅用于明确标记的临时交互沙盒，不作为真实账号/跨端验收依据。
- Web 和 Flutter 的跨端结论必须使用同一后端、同一账号，并核对认证 user ID。
- 先确认后端契约、Web 来源、Flutter 来源和 BeeCount 参考，再写跨端功能。
- 不覆盖、回滚或清理用户已有的无关工作区修改。
- 不把单元测试、`flutter analyze`、API 200 或 mock 截图写成真实账号/跨端/设备通过。
- 任何完成声明都必须经过 `skills/haypet-check` 的证据分级，并明确未验证项。
- 认证密码、Token、API Key、Cloudflare/NAS 凭据必须使用全局 `bwvault` 和 `bwvault-cli` Skill；不得写入仓库或要求用户重复提供。

## 规范入口

### 常用开发命令

```bash
# 后端
(cd server && .venv/bin/python -m pytest tests -q)

# Web
npm --prefix frontend run typecheck
npm --prefix frontend run test:run
npm --prefix frontend run build

# Flutter
bash scripts/run-flutter-test.sh
(cd flutter && flutter analyze)

# 全栈真实账号回归
bash scripts/smoke-sync-e2e.sh
HAYPET_RUN_WEB_SMOKE=1 HAYPET_RUN_AUTH_JOURNEY=1 bash scripts/smoke-sync-e2e.sh

# 仓库边界
git diff --check
```

完整命令、平台边界和 legacy 入口见 `scripts/README.md`。

### 运行入口

- Web Vite：`frontend/`，默认端口 `5180`，代理 FastAPI `8080`
- Flutter Web：macOS/Linux 使用 `flutter/README.md` 中的 SDK 命令；Windows 使用 `scripts/flutter-dev.ps1`，默认端口 `5190`
- FastAPI：`server/server.py` 或 `server/Makefile` 的 `dev`
- Flutter 真正的设备验证：`scripts/test-native.sh <device-id>`

### 目录约定

- `server/`：FastAPI、模型、API、服务和契约测试
- `frontend/`：Vue 页面、组件、Pinia、API 和 Web 测试
- `flutter/`：Flutter 客户端、Drift、Provider、原生配置和测试
- `docs/`：当前开发、功能文档和 `PLAN.md`；入口见 `docs/README.md`
- `.planning/`：兼容入口、架构/需求/研究和历史归档；不再新增 GSD phase/state
- `skills/`：仓库级专项 Skill，不重复复制完整开发规则
- `scripts/`：脚本入口；运行截图和 JSON 证据输出到 `output/playwright/`
- `reference/`：只读参考项目，不作为 HeyPet 当前实现来源
- `.omo/`、`.playwright-cli/`、`output/playwright/`：本地运行产物，不是当前计划或完成证据

## 完成前检查

对功能改动，至少完成对应层的自动化检查，并根据范围补充真实账号、浏览器、Flutter Web、模拟器或真机验证。提交前必须：

1. 更新受影响的功能契约和 `docs/PLAN.md`（如当前计划或验收状态变化）。
2. 保留本轮真实证据，不能用历史截图代替当前结果。
3. 运行 `git diff --check`。
4. 只提交本轮相关路径；脏工作区中的无关修改必须保持原状。

不要把 `.planning/archive/`、`.omo/`、`.playwright-cli/` 的历史或运行产物重新当成当前执行计划。
