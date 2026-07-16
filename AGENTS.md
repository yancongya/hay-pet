# AGENTS.md — Hay!Pet 2.0

> Current source of truth: `docs/development-standards.md` for development workflow and `skills/README.md` for skill routing. Use real backend accounts for feature verification; demo/mock is visual fallback only.

## Agent Skill Loading

Use the smallest skill set that covers the task. Do not load every Hay!Pet skill by default.

Default entry:

- Use local `haypet-development` as the Codex entry/router skill for Hay!Pet work.
- Then add only the focused repo skill needed for the task.

Focused skills:

| Task | Skill |
| --- | --- |
| General backend/Web feature or repo orientation | `skills/haypet-dev/SKILL.md` |
| Flutter screens, providers, repositories, Drift, MD3 | `skills/haypet-flutter/SKILL.md` |
| BeeCount UI/behavior/sync reference | `skills/beecount-align/SKILL.md` |
| Config center, taxonomy, category/tag/icon/color/sort | `skills/haypet-config-taxonomy/SKILL.md` |
| Web visual styling, animation, design tokens | `skills/haypet-design/SKILL.md` |
| Web mobile responsive/touch layout | `skills/haypet-mobile/SKILL.md` |
| Any completion claim, full-app/page regression, cross-client acceptance, or final record-flow verification | `skills/haypet-check/SKILL.md` |

If a skill conflicts with `docs/development-standards.md`, the docs win and the skill should be updated.

## Project Overview

Hay!Pet 2.0 is a self-hosted pet growth tracking and intelligent analysis platform.
Monorepo with `server/` (FastAPI backend) and `frontend/` (Vue 3 frontend).

## Tech Stack

### Backend (`server/`)
- **Framework**: FastAPI + Uvicorn
- **Database**: SQLite (WAL mode) / PostgreSQL (optional)
- **ORM**: SQLAlchemy 2.0 + Alembic migrations
- **Auth**: JWT (access_token + refresh_token)
- **Language**: Python 3.11+
- **Linting**: Ruff
- **Testing**: pytest

### Frontend (`frontend/`)
- **Framework**: Vue 3 + Vite + TypeScript
- **UI Library**: Ant Design Vue 4.x
- **Icons**: lucide-vue-next (lightweight, tree-shaken)
- **State Management**: Pinia (Composition API style)
- **Routing**: Vue Router 4
- **Charts**: ECharts + Chart.js
- **HTTP Client**: Axios
- **Testing**: Vitest + @vue/test-utils

## Build / Dev / Test Commands

### Backend (from `server/`)

```bash
make setup              # Create venv + install dependencies
make migrate            # Run Alembic migrations
make dev                # Start dev server (port 8080)
make test               # Run pytest
make lint               # Run Ruff linter
make typecheck          # Run mypy
```

### Frontend (from `frontend/`)

```bash
npm install             # Install dependencies
npm run dev             # Start Vite dev server (port 5180)
npm run build           # Production build → dist/
npm run preview         # Preview production build
npm run test            # Run Vitest
npm run lint            # Run ESLint
npm run typecheck       # Run vue-tsc
```

## Project Structure

```
hay!pet/
├── server/                       # FastAPI backend
│   ├── src/
│   │   ├── models.py             # SQLAlchemy models
│   │   ├── database.py           # DB connection (SQLite + WAL)
│   │   ├── config.py             # Pydantic settings
│   │   ├── security.py           # JWT + password hashing
│   │   ├── main.py               # FastAPI entry
│   │   ├── routers/              # API routes
│   │   ├── services/             # Business logic
│   │   └── projection.py         # Read projections (CQRS)
│   ├── alembic/                  # DB migrations
│   ├── tests/                    # pytest tests
│   ├── server.py                 # uvicorn entry
│   ├── requirements.txt
│   └── Makefile
│
├── frontend/                     # Vue 3 frontend
│   ├── src/
│   │   ├── api/                  # API client (Axios)
│   │   ├── stores/               # Pinia stores
│   │   │   ├── pet.ts            # 宠物管理
│   │   │   ├── weight.ts         # 体重记录 (useRecordStore)
│   │   │   ├── expenses.ts       # 花费记录 (useRecordStore)
│   │   │   ├── events.ts         # 事件记录 + 打卡系统 (useRecordStore)
│   │   │   ├── photos.ts         # 照片/视频
│   │   │   ├── settings.ts       # 全局设置 + MediaSettings
│   │   │   ├── perPetSettings.ts # 宠物级配置 (per-pet)
│   │   │   └── auth.ts           # 认证
│   │   ├── views/                # Page components
│   │   ├── components/           # Reusable components
│   │   ├── composables/          # Vue composables
│   │   │   ├── useRecordStore.ts # 通用 CRUD store (单例共享)
│   │   │   ├── useRecordForm.ts  # 全局记录表单状态
│   │   │   ├── useDatabaseStats.ts # 数据库占用统计
│   │   │   └── useInfiniteScroll.ts # 无限滚动
│   │   ├── router/               # Vue Router config
│   │   ├── styles/               # Design tokens + global CSS
│   │   ├── types/                # TypeScript types
│   │   ├── utils/                # Utility functions
│   │   ├── App.vue
│   │   └── main.ts
│   ├── package.json
│   └── vite.config.ts
│
├── reference/                    # Reference code (git-ignored)
│   ├── BeeCount-Cloud/           # Backend architecture reference
│   ├── hay-pet-v1/               # Old Hay!Pet code
│   ├── honeycomb/                # Skills/Plugins reference
│   └── ui-design/                # UI design assets
│
├── .planning/                    # GSD project planning
│   ├── PROJECT.md                # Project definition
│   ├── REQUIREMENTS.md           # Requirements (REQ-IDs)
│   ├── ROADMAP.md                # Phase roadmap
│   ├── STATE.md                  # Project state
│   └── research/                 # Domain research
│
├── .claude-plugin/               # Claude Code plugin
├── skills/                       # AI Skills
├── docs/                         # Documentation
├── docker-compose.yml            # Docker deployment
├── Makefile                      # Root commands
├── CLAUDE.md                     # Claude Code guide
└── .env.example                  # Environment template
```

## Skills / Plugins

Hay!Pet 使用 honeycomb 风格的 skills 系统，skills 位于 `skills/` 目录。

### Available Skills

| Skill | Description | Trigger Keywords |
|-------|-------------|------------------|
| `haypet-dev` | 全栈开发规范 | "开发 Hay!Pet", "添加功能", "修改 API" |
| `haypet-mobile` | 手机端适配规范 | "手机端适配", "响应式布局", "移动端优化" |
| `haypet-design` | 设计系统规范 | "设计规范", "样式统一", "动画效果", "悬停效果" |
| `beecount-align` | 强制对齐 BeeCount | "参考 BeeCount", "对齐实现", "复刻功能" |
| `haypet-check` | 全应用验收、逐字段契约与跨端回归 | "检查项目", "测试/验收", "确认完成", "跨端对齐" |
| `haypet-flutter` | Flutter 移动端开发 | "Flutter 移动端", "开发 App", "对齐 BeeCount Flutter" |

### Default Skill Stack For Flutter UI Work

当任务涉及 Flutter 前端、移动端壳层、底栏、Header、页面布局或视觉对齐时，默认按下面顺序执行：
1. `beecount-align`
2. `haypet-mobile`
3. `haypet-design`
4. `haypet-flutter`
5. `haypet-check`

硬规则：
- 先看 BeeCount 对应实现，再改 Hay!Pet Flutter。
- 先对齐移动端结构和交互，再细化视觉。
- 最后必须跑检查或说明为什么没跑。
- 任何底栏、Header、卡片、表单、页面壳层改动，都不能只凭 Flutter 直觉实现，必须受上述 skills 约束。

### Flutter Preview Rules

Flutter web 预览默认使用固定端口热更新流程，不以静态 `build/web` 作为日常调试入口。

- 默认启动脚本：`scripts/flutter-dev.ps1`
- 默认入口脚本：`scripts/flutter-launch.ps1`
- 默认预览端口：`5190`
- 默认预览模式：`web-server`，访问 `http://localhost:5190/`
- 日常视觉检查默认带 `--dart-define=HAYPET_DEMO_PREVIEW=true`，用于展示 demo/mock 数据
- 真实账号/空访客数据检查使用：`scripts/flutter-dev.ps1 -RealData`
- 需要 Chrome 调试/热重载时使用：`scripts/flutter-dev.ps1 -Mode chrome`
- 做最终视觉确认时，不要把旧的静态产物当成最新结果
- 如果需要静态验收，再单独走 `flutter build web --debug --pwa-strategy=none` + 重新服务产物
- 启动失败时优先检查 Flutter SDK、`package_config.json`、端口占用和日志文件锁，不要先假设是页面代码问题

### Flutter Record Entry Rules

修改 Flutter 添加/编辑记录面板时必须遵守：

- 先参考 `reference/BeeCount/lib/pages/transaction/transaction_editor_page.dart`、`reference/BeeCount/lib/widgets/biz/amount_editor_sheet.dart`、`reference/BeeCount/lib/widgets/category/category_selector.dart`。
- 记录入口使用全屏编辑体验，不使用居中小弹窗。
- 使用 MD3 页面结构：`Dialog.fullscreen` 或 route-level `Scaffold`、`AppBar` 关闭/保存、`SegmentedButton` 类型切换、Material surface 分组。
- 信息顺序对齐 BeeCount：顶部类型切换 → 分类/图标网格 → 数值/详情 → 日期时间 → 备注 → 附件。
- 体重记录没有分类网格；体重单位来自设置/provider，不在添加记录面板内切换 kg/g/lb。
- 日期时间选择器必须中文化/本地化，禁止硬编码英文 `Select Date`、`Cancel`、`Next`、`OK`、`Select date & time`。
- 附件入口对齐 BeeCount：无附件时显示一行添加入口，有附件后显示缩略图列表；支持照片、相册、视频选择/录制入口。
- 修改后至少运行 `dart format`、`git diff --check`、`flutter analyze lib/widgets/record`，或说明未运行原因。

### Skill Structure

```
skills/
├── haypet-dev/
│   ├── .claude-plugin/
│   │   └── plugin.json
│   └── SKILL.md
├── haypet-mobile/
│   ├── .claude-plugin/
│   │   └── plugin.json
│   └── SKILL.md
└── haypet-design/
    ├── .claude-plugin/
    │   └── plugin.json
    └── SKILL.md
```

### Using Skills

Skills 是纯 Markdown + YAML frontmatter 格式，可被任何 LLM agent 消化：
- **Claude Code**: `/plugin marketplace add` 一键安装
- **其他工具**: 直接读取 SKILL.md 内容作为 system prompt

## Code Conventions

### Backend (Python)

- **Style**: PEP 8, line length 100
- **Linting**: Ruff (`select = ["E", "F", "I", "UP", "B"]`)
- **Type Hints**: Full typing with SQLAlchemy Mapped[]
- **Models**: Single `models.py` file, use `Mapped[]` annotations
- **Routes**: Grouped by entity in `routers/` directory
- **Services**: Business logic in `services/` directory
- **Config**: Pydantic BaseSettings with `.env` support
- **Migrations**: Alembic, auto-generated from model changes

### Frontend (Vue/TypeScript)

- **Components**: Vue 3 SFC with `<script setup lang="ts">`
- **Stores**: Pinia Composition API style (`defineStore('name', () => {...})`)
- **Naming**:
  - Components: PascalCase (`PetForm.vue`)
  - Views: PascalCase with `View` suffix (`HomeView.vue`)
  - Stores: camelCase with `use` prefix (`usePetStore`)
  - Composables: camelCase with `use` prefix (`useAuth`)
- **Imports**: Use `@/` alias for src-relative imports
- **UI**: Ant Design Vue components (`a-button`, `a-table`, etc.)
- **Styling**: Design tokens in `styles/tokens.css`, scoped CSS in SFCs

### ⚠️ BeeCount 前端对齐规范（强制）

**所有前端开发必须以 BeeCount-Cloud (`reference/BeeCount-Cloud/frontend/`) 为基准进行对齐。修改任何前端组件前，必须先查阅 BeeCount 对应组件的实现。**

参考路径：
- Web 组件: `reference/BeeCount-Cloud/frontend/packages/web-features/src/components/`
- 页面布局: `reference/BeeCount-Cloud/frontend/apps/web/src/pages/sections/`
- UI 基础组件: `reference/BeeCount-Cloud/frontend/packages/ui/src/ui/`
- 表单/对话框: `reference/BeeCount-Cloud/frontend/packages/web-features/src/features/`
- 图标解析: `reference/BeeCount-Cloud/frontend/packages/web-features/src/lib/categoryIconMap.ts`

#### 强制对齐项

| 组件/功能 | BeeCount 做法 | Hay!Pet 必须遵守 |
|----------|-------------|------------------|
| **日期选择** | 原生 `<input type="datetime-local">` 零依赖 | 在 Ant Design 基础上对齐，优先使用原生 input，样式用 CSS Token 统一 |
| **分类图标** | Material Symbols 字体图标 + `icon` 字段存储图标名 | 使用 Lucide 图标 + `iconName` 字段存储图标组件名 |
| **自定义分类** | `CategoryPickerDialog` 图标网格选择器 | 必须提供图标网格选择器，禁止纯文字输入 |
| **分类弹窗** | Dialog 内嵌图标网格 (4-6列) + 名称输入 | 布局对齐 BeeCount CategoryPickerDialog |
| **表单弹窗** | Dialog + Header(标题+关闭) + Scrollable Body + Footer(取消/保存) | 对齐此三段式结构 |
| **表单布局** | 桌面端 2列 grid (`md:grid-cols-2`)，手机端单列 | 日期+备注等字段并排 |
| **金额输入** | 大号居中显示，突出金额 | 花费金额必须大号突出 |
| **分类网格** | 圆形图标 (52-56px) + 标签，选中态 ring + tinted bg | 对齐圆形网格 + 颜色选中态 |
| **按钮 min-height** | 无全局 min-height 限制 | 所有按钮必须设 `min-height: auto` 覆盖全局 44px |
| **弹窗结构** | Teleport to body + overlay + dialog | 使用 Teleport，不使用 Ant Design Modal |
| **Hero 卡片** | 渐变背景 + glow blob + 网格布局 | 对齐渐变 + 光晕 + stat tiles |
| **图表布局** | `grid gap-4 lg:grid-cols-[1fr_1fr]` 并排 | 图表必须并排网格布局 |
| **分区标题** | 水平线 + 大写小字 + 水平线 | 使用 divider 样式 |
| **卡片样式** | `rounded-xl border bg-card` | 使用 sketch-radius + border + bg-elevated |
| **数字字体** | `font-mono tabular-nums` | 使用 `var(--font-handwrite)` |
| **Hover 效果** | 卡片 translateY(-0.5px) + shadow-md | 卡片 translateY(-2px) + sketch-shadow-lg |
| **响应式断点** | sm(576) md(768) lg(1200) | 对齐相同断点 |

#### 操作流程

修改前端组件时：
1. `reference/BeeCount-Cloud/frontend/` 中搜索同类组件
2. 阅读组件的前 200 行理解结构
3. 提取 Tailwind 类 → 转换为 Hay!Pet CSS Token
4. 确保对齐 BeeCount 的交互模式和视觉层级
5. 所有按钮加 `min-height: auto` 防止拉伸
6. 运行 `npm run typecheck` 验证

#### 禁止行为

- ❌ 引入第三方日期选择库（date-fns, dayjs picker）
- ❌ 使用 emoji 作为图标（改用 Lucide 组件）
- ❌ 使用 dashed 虚线边框
- ❌ 硬编码颜色值（使用 CSS Token）
- ❌ 表单按钮不设 min-height 导致拉伸
- ❌ 分类选择使用下拉框（改用圆形图标网格）

### ⚠️ BeeCount 后端对齐规范（强制）

**所有后端开发必须以 BeeCount-Cloud (`reference/BeeCount-Cloud/src/`) 为基准进行对齐。修改任何后端代码前，必须先查阅 BeeCount 对应实现。**

参考路径：
- API 路由: `reference/BeeCount-Cloud/src/routers/`
- 数据模型: `reference/BeeCount-Cloud/src/models.py`
- 业务逻辑: `reference/BeeCount-Cloud/src/services/`
- MCP 实现: `reference/BeeCount-Cloud/src/mcp/`
- 认证机制: `reference/BeeCount-Cloud/src/security.py`
- 测试文件: `reference/BeeCount-Cloud/tests/`

#### 强制对齐项

| 功能 | BeeCount 做法 | Hay!Pet 必须遵守 |
|------|-------------|------------------|
| **API 路径** | `/api/v1/{resource}` | 对齐相同路径结构 |
| **认证** | JWT + PAT (MCP) | 对齐 JWT 机制，MCP 用 PAT |
| **错误处理** | HTTP 状态码 + JSON error | 对齐错误响应格式 |
| **MCP 工具** | 18 个工具 (11 读 + 7 写) | 对齐工具命名和功能 |
| **PAT 认证** | ASGI 中间件 + scope 检查 | 对齐 PAT 验证流程 |
| **审计日志** | MCPCallLog 模型 | 对齐日志记录格式 |
| **写入操作** | In-process ASGI self-call | 对齐写入架构 |

#### 操作流程

修改后端代码时：
1. `reference/BeeCount-Cloud/src/` 中搜索同类实现
2. 阅读代码理解实现模式
3. 在 Hay!Pet 中复刻（适配技术栈）
4. 确保对齐 BeeCount 的 API 设计和错误处理
5. 运行测试验证

#### 禁止行为

- ❌ 不看 BeeCount 就开始写后端代码
- ❌ 自创 API 路径命名（如 `/api/v1/pet-weight` 应为 `/api/v1/weights`）
- ❌ 自创认证机制（应参考 BeeCount 的 JWT + PAT）
- ❌ 忽略 BeeCount 的错误处理模式
- ❌ 自创 MCP 工具命名（应参考 BeeCount 的 18 个工具）

### Mobile Adaptation

- **Breakpoints**: xs(<576px), sm(576-768px), md(768-992px), lg(992-1200px), xl(>1200px)
- **Layout**: Mobile-first, bottom navigation on mobile, sidebar on desktop
- **Touch targets**: Minimum 44px × 44px (Apple HIG)
- **Safe areas**: Use `env(safe-area-inset-*)` for iPhone notches
- **See**: `skills/haypet-mobile/SKILL.md` for full guidelines

### API Design

- **Prefix**: `/api/v1/`
- **Auth**: Bearer token in Authorization header
- **Responses**: `{ data, error }` pattern
- **Errors**: HTTP status codes + JSON error messages

## Key Patterns

### Backend API Client

```python
# FastAPI dependency injection
from .database import get_db

@router.get("/pets")
def list_pets(db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    return db.query(Pet).filter(Pet.user_id == user.id).all()
```

### Frontend API Client

```typescript
// api/client.ts
import axios from 'axios'

const client = axios.create({ baseURL: '/api/v1' })

client.interceptors.request.use((config) => {
  const token = localStorage.getItem('access_token')
  if (token) config.headers.Authorization = `Bearer ${token}`
  return config
})

export default client
```

### Ant Design Vue Usage

```vue
<script setup lang="ts">
import { ref } from 'vue'
import { message } from 'ant-design-vue'

const name = ref('')

const handleSubmit = async () => {
  await api.createPet({ name: name.value })
  message.success('创建成功')
}
</script>

<template>
  <a-form @finish="handleSubmit">
    <a-form-item name="name" :rules="[{ required: true }]">
      <a-input v-model:value="name" placeholder="宠物名称" />
    </a-form-item>
    <a-button type="primary" html-type="submit">创建</a-button>
  </a-form>
</template>
```

## Environment Variables

- **Template**: `.env.example` → copy to `.env`
- **Backend prefix**: None (Pydantic reads `.env` directly)
- **Frontend prefix**: `VITE_` (Vite convention)
- **Key vars**:
  - `JWT_SECRET` - JWT signing key (>= 32 bytes)
  - `DATABASE_URL` - Database connection string
  - `VITE_API_BASE_URL` - Frontend API base URL

## Reference Resources

| Path | Purpose |
|---|---|
| `reference/BeeCount-Cloud/` | Backend architecture, sync, backup patterns |
| `reference/hay-pet-v1/` | Old Hay!Pet code (Vue 3 + Element Plus + Supabase) |
| `reference/honeycomb/` | Skills/Plugins structure reference |
| `reference/ui-design/` | UI design assets and inspiration |
| `.planning/` | GSD project planning documents |

Skills provide specialized instructions and workflows for specific tasks.
Use the skill tool to load a skill when a task matches its description.
