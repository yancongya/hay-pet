# AGENTS.md — Hay!Pet 2.0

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
│   │   ├── views/                # Page components
│   │   ├── components/           # Reusable components
│   │   ├── composables/          # Vue composables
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

### Skill Structure

```
skills/
├── haypet-dev/
│   ├── .claude-plugin/
│   │   └── plugin.json
│   └── SKILL.md
└── haypet-mobile/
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
