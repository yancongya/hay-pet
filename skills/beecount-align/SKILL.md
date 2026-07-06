---
name: beecount-align
description: 强制对齐 BeeCount 参考实现。任何后端/前端/MCP/测试开发前必须先查阅 BeeCount 对应代码。触发关键词:"参考 BeeCount"、"对齐实现"、"复刻功能"、"开发功能"。
---

# BeeCount 对齐规范 (强制)

## 核心原则

**任何功能开发前，必须先查阅 BeeCount 参考实现！**

## 检查清单

### 1. 后端开发

```
reference/BeeCount-Cloud/src/
├── routers/          # API 路由 → 对齐路径和响应格式
├── models.py         # 数据模型 → 对齐字段命名
├── services/         # 业务逻辑 → 对齐实现模式
├── security.py       # 认证机制 → 对齐 JWT + PAT
├── mcp/              # MCP 实现 → 对齐工具命名和架构
└── tests/            # 测试 → 参考测试模式
```

### 2. 前端开发

```
reference/BeeCount-Cloud/frontend/
├── packages/web-features/src/components/  # 组件 → 对齐结构
├── apps/web/src/pages/                    # 页面 → 对齐布局
├── packages/ui/src/ui/                    # 基础 UI → 对齐样式
├── packages/web-features/src/features/    # 功能模块 → 对齐交互
└── packages/web-features/src/lib/         # 工具函数 → 对齐实现
```

### 3. MCP 开发

```
reference/BeeCount-Cloud/src/mcp/
├── server.py         # MCP 服务器 → 对齐架构
├── auth.py           # PAT 认证 → 对齐中间件
├── tools/            # 工具实现 → 对齐命名和功能
└── models/           # 模型 → 对齐 PAT + 日志
```

### 4. 测试开发

```
reference/BeeCount-Cloud/tests/
├── test_*.py         # 单元测试 → 对齐测试模式
└── conftest.py       # 测试配置 → 对齐 fixtures
```

## 强制流程

```
1. 接到任务
   ↓
2. 搜索 BeeCount 对应实现
   ↓
3. 阅读并理解实现模式
   ↓
4. 在 Hay!Pet 中复刻（适配技术栈）
   ↓
5. 运行 check 验证
```

## 搜索命令

```bash
# 后端搜索
find reference/BeeCount-Cloud/src -name "*.py" | xargs grep -l "关键词"

# 前端搜索
find reference/BeeCount-Cloud/frontend -name "*.ts" -o -name "*.tsx" | xargs grep -l "关键词"

# MCP 搜索
grep -r "关键词" reference/BeeCount-Cloud/src/mcp/
```

## 禁止行为

- ❌ 不看 BeeCount 就开始写代码
- ❌ 自创 API 路径命名
- ❌ 自创组件结构
- ❌ 自创认证机制
- ❌ 自创 MCP 工具命名
- ❌ 忽略 BeeCount 的错误处理模式
- ❌ 忽略 BeeCount 的测试模式

## 对齐验证

开发完成后检查：
1. API 路径是否与 BeeCount 一致
2. 请求/响应格式是否与 BeeCount 一致
3. 组件结构是否与 BeeCount 一致
4. 错误处理是否与 BeeCount 一致
5. 测试覆盖是否与 BeeCount 一致

## Flutter / MD3 Special Case

BeeCount alignment still applies when Hay!Pet is implemented in Flutter or MD3.

- Keep the page hierarchy, tab order, and density aligned to BeeCount first.
- Use Flutter/MD3 as the implementation vehicle, not as the design source.
- Do not add shell elements that BeeCount does not have, such as extra overview cards on a detail/transaction screen.
- Filter chips should follow BeeCount behavior: the active category can be cleared by tapping it again, and a separate "All" chip is optional only if the target screen uses one.
- Details/timeline pages should follow BeeCount `TransactionList`: list mode renders the full mixed timeline, visible date headers drive the current period label, and month/quarter/year controls jump rather than hard-filter. Calendar mode may be scoped to the selected month like BeeCount `CalendarPage`.
- Insights/analytics pages should follow BeeCount `AnalyticsPage` hierarchy: compact top controls, summary, primary trend, then ranking/breakdown. Copy the hierarchy and density, not BeeCount's income/expense/balance business semantics.
- When a page has a mock/demo mode, verify the real target layout before using the demo data as a reference for structure.
- If a screen still shows stale header content, inspect the widget tree and provider selection before assuming the code change failed.
