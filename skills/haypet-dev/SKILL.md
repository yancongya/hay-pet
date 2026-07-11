---
name: haypet-dev
description: Hay!Pet 2.0 全栈开发技能。当用户要开发 Hay!Pet 功能、修改数据库、添加 API、重构前端时使用。触发关键词:"开发 Hay!Pet"、"添加宠物功能"、"修改 API"、"重构前端"、"haypet development"。
---

# Hay!Pet 2.0 开发技能

## Routing Note

This is a repo/full-stack orientation skill. For active development policy, real-account verification, skill routing, and mock/demo boundaries, `docs/development-standards.md` is the source of truth. Do not duplicate those rules here.

When selecting test identity, do not equate real-account verification with one
global shared user. Prefer a personal account for local work, resettable
scenario accounts for shared acceptance, and unique accounts/databases for CI.
Require the same backend and user ID only for cross-client interoperability
claims. Never commit passwords, JWTs, or local environment files.

## 项目是什么

Hay!Pet 是一个**自托管的宠物成长记录与智能分析平台**。单仓双端架构:Python 后端 + Vue 3 前端,一个 Docker 容器跑起来。

## 技术选型

| 层 | 选型 | 为什么 |
|---|------|--------|
| Web framework | FastAPI | Pydantic v2 校验、async 原生、OpenAPI 自动生成 |
| ORM | SQLAlchemy 2.x | 久经考验、async 支持、Alembic 配套迁移 |
| Migrations | Alembic | 不要自己搞 schema_migrations 表 |
| Auth | JWT (PyJWT) + passlib | 无状态、单镜像无 redis 依赖 |
| Database | SQLite (WAL 模式) | 零配置、单文件、WAL 支持高并发 |
| Frontend | Vue 3 + Vite + TypeScript | 响应式、类型安全、快速开发 |
| UI Library | Ant Design Vue 4.x | 企业级组件、完善的 TypeScript 支持 |
| State | Pinia (Composition API) | Vue 3 官方推荐、类型推导好 |
| Charts | ECharts + Chart.js | 丰富的图表类型 |
| Lint/Type/Test | Ruff + mypy + pytest (后端) / ESLint + vue-tsc + Vitest (前端) | 标配 |

## 仓库布局

```
hay!pet/
├── server/                       # FastAPI 后端
│   ├── src/
│   │   ├── models.py             # SQLAlchemy 模型 (单文件,小项目不拆)
│   │   ├── database.py           # engine / session / Base
│   │   ├── config.py             # pydantic-settings,所有 env 集中定义
│   │   ├── security.py           # 密码哈希 + JWT 签发/校验
│   │   ├── main.py               # FastAPI app + lifespan
│   │   ├── routers/              # API 路由 (按组拆分)
│   │   │   └── <group>/
│   │   │       ├── __init__.py   # 聚合 APIRouter
│   │   │       ├── _shared.py    # 共享 imports/helpers/router 实例
│   │   │       └── <entity>.py   # 单一资源的 POST/PATCH/DELETE
│   │   └── services/             # 业务逻辑
│   ├── alembic/                  # 数据库迁移
│   ├── tests/                    # pytest 测试
│   ├── server.py                 # 极简 entry: from src.main import app
│   ├── requirements.txt
│   ├── Makefile
│   └── Dockerfile
│
├── frontend/                     # Vue 3 前端
│   ├── src/
│   │   ├── api/                  # API 客户端 (Axios 封装)
│   │   ├── stores/               # Pinia 状态管理
│   │   ├── views/                # 页面组件
│   │   ├── components/           # 通用组件
│   │   ├── composables/          # 组合式函数
│   │   ├── router/               # Vue Router 配置
│   │   ├── styles/               # Design Tokens + 全局样式
│   │   ├── types/                # TypeScript 类型定义
│   │   ├── utils/                # 工具函数
│   │   ├── App.vue
│   │   └── main.ts
│   ├── package.json
│   └── vite.config.ts
│
├── reference/                    # 参考代码 (git 排除)
├── .planning/                    # GSD 项目规划
├── skills/                       # AI Skills
├── docs/                         # 文档
├── docker-compose.yml
├── Makefile                      # 根命令
├── AGENTS.md                     # AI 助手指引
└── .env.example
```

## 开发命令

### 后端 (从 server/)

```bash
make setup              # 创建 venv + 安装依赖
make migrate            # 运行 Alembic 迁移
make dev                # 启动开发服务器 (端口 8080)
make test               # 运行 pytest
make lint               # 运行 Ruff linter
make typecheck          # 运行 mypy
```

### 前端 (从 frontend/)

```bash
npm install             # 安装依赖
npm run dev             # 启动 Vite 开发服务器 (端口 5173)
npm run build           # 生产构建 → dist/
npm run test            # 运行 Vitest
npm run lint            # 运行 ESLint
npm run typecheck       # 运行 vue-tsc
```

## 代码规范

## 设计系统

设计规范详见 `skills/haypet-design/SKILL.md`。规则详见 `.agents/rules.md`。

**关键规则：**
- 边框始终使用实线，禁止虚线
- 悬停效果按组件类型标准化
- 所有样式使用设计Token，禁止硬编码
- 小型按钮必须设 `min-height: auto !important`（全局 button min-height 44px 会导致拉伸）

### 后端 (Python)

- **风格**: PEP 8, 行长度 100
- **Linting**: Ruff (`select = ["E", "F", "I", "UP", "B"]`)
- **类型注解**: 完整 typing, SQLAlchemy 用 `Mapped[]`
- **模型**: 单个 `models.py` 文件, 用 `Mapped[]` 注解
- **路由**: 按实体分组在 `routers/` 目录
- **服务**: 业务逻辑在 `services/` 目录
- **配置**: Pydantic BaseSettings + `.env` 支持
- **迁移**: Alembic, 从模型变更自动生成

### 前端 (Vue/TypeScript)

- **组件**: Vue 3 SFC + `<script setup lang="ts">`
- **状态**: Pinia Composition API (`defineStore('name', () => {...})`)
- **命名**:
  - 组件: PascalCase (`PetForm.vue`)
  - 页面: PascalCase + `View` 后缀 (`HomeView.vue`)
  - Store: camelCase + `use` 前缀 (`usePetStore`)
  - Composable: camelCase + `use` 前缀 (`useAuth`)
- **导入**: 用 `@/` 别名引用 src 相对路径
- **UI**: Ant Design Vue 组件 (`a-button`, `a-table` 等)
- **样式**: Design Tokens 在 `styles/tokens.css`, 组件用 scoped CSS

### API 设计

- **前缀**: `/api/v1/`
- **认证**: Bearer token 在 Authorization header
- **响应**: `{ data, error }` 模式
- **错误**: HTTP 状态码 + JSON 错误信息

### 数据架构

**useRecordStore 单例模式（强制）：**
- `useWeightStore` / `useExpensesStore` / `useEventsStore` 是普通函数（非 defineStore），每次调用创建新实例
- `useRecordStore` 内部用 `Map<type, ref>` 共享 runtimeRecords，确保所有组件看到同一份数据
- **禁止**在 composable 中直接 `require()` 或动态 import（Vite ESM 不支持）

**全局 vs 宠物级配置：**
- `settingsStore`（全局）：体重单位、日期格式、主题、媒体阈值、LLM 服务商（未来）
- `perPetSettingsStore`（per-pet）：自定义分类、标签、提醒默认设置
- localStorage 按 key 前缀隔离：`pet_settings_{petId}`

**事件审计（强制）：**
- 档案修改 → `record_type: 'profile_change'`
- 设置变更 → `record_type: 'settings_change'`
- SettingsView 用 `watch` 监听变更自动记录
- PetProfileView 在 `saveField()` 中手动记录

**数据库统计：**
- `useDatabaseStats` 直接读 mock 数据 + localStorage，不依赖 record store（避免循环依赖）
- 图片按 ~200KB/张估算，视频按 ~3MB/个估算

## 关键模式

### 后端 API 路由

```python
# FastAPI 依赖注入
from .database import get_db
from .security import get_current_user

@router.get("/pets")
def list_pets(db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    return db.query(Pet).filter(Pet.user_id == user.id).all()
```

### 前端 API 客户端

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

### Ant Design Vue 用法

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

## 数据库表结构

| 表名 | 用途 | 核心字段 |
|---|---|---|
| `users` | 用户认证 | id, email, password_hash, is_admin |
| `user_profiles` | 用户偏好 | user_id, display_name, ai_config_json |
| `pets` | 宠物档案 | id, user_id, name, type, species, birth_date |
| `weight_records` | 体重记录 | id, pet_id, weight, date |
| `event_records` | 健康事件 + 打卡任务 | id, pet_id, date, record_type, description, event_category, recurrence_type |
| `record_types` | 事件类型 | id, value, label, color, is_system |
| `expense_records` | 花费记录 | id, pet_id, category, amount, date |
| `reminders` | ~~已废弃~~ 提醒功能已合并到 event_records |
| `photos` | 照片 | id, pet_id, url, storage_path |

## 新增实体流程

如果要加一种新的实体 (比如 "vaccination_record"):

1. `server/src/models.py` 添加 SQLAlchemy 模型
2. `alembic revision --autogenerate` 生成迁移
3. `server/src/routers/<group>/<entity>.py` 添加 CRUD 端点
4. `server/tests/` 添加 pytest 测试
5. `frontend/src/api/<entity>.ts` 添加 API 客户端
6. `frontend/src/views/<Entity>View.vue` 添加页面
7. `frontend/src/stores/<entity>.ts` 添加 Pinia store (如需)

## 反模式 (不要做的事)

- ❌ 不要在 `server.py` 里写业务, 它只能是 `from src.main import app` 一行
- ❌ 不要用硬编码 SQL `CREATE TABLE` 做迁移, 全走 Alembic
- ❌ 不要在前端直接用 `fetch`, 用封装好的 Axios 客户端
- ❌ 不要在组件里直接调用 Supabase, 统一走后端 API
- ❌ 不要用 Element Plus, 项目已切换到 Ant Design Vue
- ❌ 不要把 `reference/` 目录提交到 git

## 参考资源

| 路径 | 用途 |
|---|---|
| `reference/BeeCount-Cloud/` | 后端架构、同步、备份参考 |
| `reference/hay-pet-v1/` | 旧版代码参考 (Vue 3 + Element Plus) |
| `reference/honeycomb/` | Skills/Plugins 结构参考 |
| `.planning/` | GSD 项目规划文档 |
| `AGENTS.md` | AI 助手指引 |
