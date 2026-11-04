---
name: beecount-align
description: Hay!Pet 的 BeeCount 只读参考检索。用于明确要求 BeeCount 对齐、功能契约已指定参考，或需要比较同步、移动端层级、分类交互和测试模式的任务；不要求无关业务复制 BeeCount 路由或模型。
---

# BeeCount 参考与对齐

## 适用边界

以 `docs/development-standards.md` 和 Hay!Pet 功能契约为准。
BeeCount 提供结构、交互和工程纪律参考，不是 Hay!Pet 的业务或 API 真相源。

- 用户或功能契约明确要求对齐时，先阅读对应参考实现，保留已约定的页面层级、交互顺序和信息密度。
- 无对应业务时，说明不适用；不要为无关功能强制搜索或复制 BeeCount。
- `reference/` 只读，不修改参考项目，也不从参考路径导入运行时代码。
- 不为追求一致而改名 Hay!Pet 的路由、字段、模型、认证或 MCP 工具；契约变更必须由本项目需求和兼容性决定。
- 参考目录未就绪时报告缺口，不自动拉取、更新或修改子模块。

## 按需定位

| 范围 | 只读入口 | 比较重点 |
| --- | --- | --- |
| 后端与同步 | `reference/BeeCount-Cloud/src/routers/`、`reference/BeeCount-Cloud/src/services/`、`reference/BeeCount-Cloud/src/models.py` | 事务、错误处理、同步协议与权限边界，不复制账本业务模型 |
| 认证与 MCP | `reference/BeeCount-Cloud/src/security.py`、`reference/BeeCount-Cloud/src/mcp/` | JWT/PAT 校验、工具授权和调用组织，不强制相同命名 |
| Web 交互 | `reference/BeeCount-Cloud/frontend/` | 对应组件的行为和状态，不替代 Hay!Pet 设计 Token |
| Flutter 页面 | `docs/flutter/COMPONENT_MAP.md` 及对应功能契约中的 BeeCount 路径 | 已约定的移动端层级、筛选、预览和导航行为 |
| 测试 | `reference/BeeCount-Cloud/tests/` | fixtures、隔离、幂等及错误场景，按 Hay!Pet 契约断言 |
| 发版与更新 | 两个参考项目的 `.github/workflows/release.yml`、`reference/BeeCount/lib/services/update/` | 区分完整安装包、Web/API 发布与代码补丁；实施边界见 `docs/deployment.md` |

从 Hay!Pet 仓库根目录检索，例如：

```bash
rg -n -g '*.py' 'cursor|sync_id|idempot' reference/BeeCount-Cloud/src reference/BeeCount-Cloud/tests
rg -n -g '*.ts' -g '*.tsx' 'category|tag' reference/BeeCount-Cloud/frontend
rg -n -g '*.dart' 'TransactionList|CalendarPage|AnalyticsPage' reference/BeeCount/lib
```

## 工作流程

1. 先确认 Hay!Pet 当前入口、数据契约和需保留的行为。
2. 只阅读与本次任务有关的 BeeCount 文件，记录路径、可借鉴点和不适用部分。
3. 在 Hay!Pet 自有模块内适配，复用现有 API、权限、状态管理和组件。
4. 按本项目契约验证，而不是以路由、字段或截图与 BeeCount 相同作为通过标准。

发版参考需记录本地参考 commit，不把旧快照称为上游最新；不复制备用签名、
unsigned 正式包或放宽锁文件安装的回退。部署沿用项目与全局工具职责，
不因参考项目有发布脚本而直接发版、拉取参考更新或创建新的 Tunnel 服务。

同步参考重点见 `docs/development-standards.md` 的 BeeCount Alignment：
稳定同步 ID、待提交队列、追加式变更流、游标拉取、幂等合并、局部更新测试和结构化日志。
这些原则不要求复制账本、账户或收支模型。

## Flutter / MD3 对齐

Flutter/MD3 是实现方式；已确认的 BeeCount 页面层级由对应 Hay!Pet 契约维护：

- `docs/flutter/features/record-entry.md`：记录输入、连续明细、周期跳转和日历行为。
- `docs/flutter/features/insights.md`：紧凑控制区、摘要、主趋势和排名层级。
- `docs/flutter/features/photos.md`：移动端相册与媒体预览。
- 其他页面按 `docs/flutter/COMPONENT_MAP.md` 定位，不将某个页面的布局限制推广到所有领域。

保留契约要求的筛选行为和信息密度，避免无需求地增加外壳、概览卡片或额外控件。
布局未更新时先检查实际 widget tree、模式和 provider 来源；不要用 demo 数据掩盖真实路径问题。

## 验证

使用 `skills/haypet-check/SKILL.md`，按本次改动验证业务语义、权限、错误处理和测试覆盖。
默认以真实后端账号验证；demo/mock 仅用于明确标记的视觉 fallback。
区分参考阅读、自动化测试、真实账号、跨端及设备证据，不以结构相似推导功能完成。
