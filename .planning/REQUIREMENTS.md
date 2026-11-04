# Hay!Pet 2.0 需求入口

整理日期：2026-11-03。本文描述能力目标并保留原始 ID 的追溯关系，**不是实现清单或验收状态表**。
优先级、当前范围、结果和缺口只在 [当前计划](../docs/PLAN.md) 及其引用的验收记录维护。

## 当前能力目标

- 在同一账号下管理多宠物档案、体重、花费、事件、提醒和媒体。
- 通过明细、洞察和报告查看实际记录；AI 结果须区分数据来源与服务模式。
- Web 与 Flutter 消费一致的后端、配置和账号私有数据契约；明确在线、离线、visitor 与 demo 的边界。
- 提供可验证的数据同步、导入导出、备份恢复、设备和账号管理路径。
- 支持响应式 Web 与 Flutter 原生客户端；浏览器、模拟器和真机证据分别记录。

逐字段行为以 [Flutter 功能契约](../docs/flutter/features/)、[数据契约](../docs/flutter/DATA_CONTRACT.md) 和实际后端/API 来源为准。
新增需求先补对应契约，再由路线图安排；不要把历史勾选状态或一个页面的存在当成需求已满足。

## 原始 ID 追溯

原始全文及 `REQ-001` 至 `REQ-063` 均保留在 [归档需求文档](archive/2026-11-03-planning-baseline/REQUIREMENTS.md)。
下表只索引原意，不重新编号，也不承诺所有历史提案都进入当前迭代。

| 原始分组 | 原始需求 ID | 需求主题 |
| --- | --- | --- |
| [R-001](archive/2026-11-03-planning-baseline/REQUIREMENTS.md#r-001-用户认证) | REQ-001 至 REQ-005 | 认证、会话与设备 |
| [R-002](archive/2026-11-03-planning-baseline/REQUIREMENTS.md#r-002-宠物档案) | REQ-006 至 REQ-010 | 宠物档案与切换 |
| [R-003](archive/2026-11-03-planning-baseline/REQUIREMENTS.md#r-003-体重追踪) | REQ-011 至 REQ-015 | 体重记录与统计 |
| [R-004](archive/2026-11-03-planning-baseline/REQUIREMENTS.md#r-004-健康事件) | REQ-016 至 REQ-020 | 健康事件与分类 |
| [R-005](archive/2026-11-03-planning-baseline/REQUIREMENTS.md#r-005-花费记录) | REQ-021 至 REQ-024 | 花费记录与统计 |
| [R-006](archive/2026-11-03-planning-baseline/REQUIREMENTS.md#r-006-提醒事项) | REQ-025 至 REQ-027 | 提醒与完成状态 |
| [R-007](archive/2026-11-03-planning-baseline/REQUIREMENTS.md#r-007-照片相册) | REQ-028 至 REQ-030 | 照片上传与相册 |
| [R-008](archive/2026-11-03-planning-baseline/REQUIREMENTS.md#r-008-数据导入导出) | REQ-031 至 REQ-034 | JSON/CSV 导入导出 |
| [R-009](archive/2026-11-03-planning-baseline/REQUIREMENTS.md#r-009-设置管理) | REQ-035 至 REQ-037 | 单位、日期和偏好 |
| [R-010](archive/2026-11-03-planning-baseline/REQUIREMENTS.md#r-010-前端-ui) | REQ-038 至 REQ-040 | Web UI、响应式与设计 Token |
| [R-011](archive/2026-11-03-planning-baseline/REQUIREMENTS.md#r-011-ai-分析) | REQ-041 至 REQ-044 | AI 分析与配置 |
| [R-012](archive/2026-11-03-planning-baseline/REQUIREMENTS.md#r-012-多端同步) | REQ-045 至 REQ-047 | 实时、增量与冲突处理 |
| [R-013](archive/2026-11-03-planning-baseline/REQUIREMENTS.md#r-013-数据备份) | REQ-048 至 REQ-052 | 远端、加密、调度、历史与恢复 |
| [R-014](archive/2026-11-03-planning-baseline/REQUIREMENTS.md#r-014-高级功能) | REQ-053 至 REQ-056 | 2FA、MCP、裁剪与视频 |
| [R-015](archive/2026-11-03-planning-baseline/REQUIREMENTS.md#r-015-国际化) | REQ-057 至 REQ-058 | 多语言与本地化格式 |
| [R-016](archive/2026-11-03-planning-baseline/REQUIREMENTS.md#r-016-高级-ai) | REQ-059 至 REQ-061 | 高级 AI 与健康报告 |
| [R-017](archive/2026-11-03-planning-baseline/REQUIREMENTS.md#r-017-社交功能) | REQ-062 至 REQ-063 | 宠物共享与邀请 |

## 历史假设与验收边界

- 原文的 v1/v2/v3 分期不再决定当前阶段；其中“原生 App 范围外”已被当前 Flutter 原生路线取代。
- `REQ-048` 的 rclone 方案、`REQ-004` 的固定 Token 时长等属于原始方案细节，不是当前实现事实；参见 [项目架构](PROJECT.md)。
- 2FA、邀请、指定云端 AI 能力等历史提案不能从需求 ID 推导为已实现；需在当前契约、路线图与验收证据中逐项确认。
- [配置同步策略](research/CONFIG_SYNC_TEST_STRATEGY.md)、账号私有标签和 [原生运行契约](../docs/flutter/features/native-runtime.md) 补充原始列表未覆盖的细节。
- 真实账号、双端 UI、视觉、模拟器和真机是不同证据级别；遵循 [开发规范](../docs/development-standards.md) 与 [验收门禁](../skills/haypet-check/SKILL.md)，不在本页复制易过期的完成百分比。
