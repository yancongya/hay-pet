# Hay!Pet 2.0 — Claude Code 指引

本文件给 Claude Code 和其他 AI 助手一个快速定位,告诉你**改什么在哪里改**、**绕不过去的契约**。

> 当前开发规范以 `docs/development-standards.md` 为准；skills 路由看 `skills/README.md`。旧的 demo/mock-first 工作方式不再作为功能验收路径。

## 项目概述

Hay!Pet 是一个自托管的宠物成长记录与智能分析平台。单仓双端架构:
- **后端**: FastAPI + SQLite + SQLAlchemy (Python 3.11+)
- **前端**: Vue 3 + Ant Design Vue + Pinia (TypeScript)

## 改代码之前必读

### 后端改动

如果要改后端 API, 先看:
1. `server/src/models.py` — 数据模型
2. `server/src/routers/` — API 路由
3. `.planning/REQUIREMENTS.md` — 需求定义

### 前端改动

如果要改前端, 先看:
1. `frontend/src/views/` — 页面组件
2. `frontend/src/stores/` — Pinia 状态
3. `frontend/src/api/` — API 客户端
4. `skills/haypet-dev/SKILL.md` — 开发规范

## 代码约定

### 后端 (server/)

**路由组织**: 每个 API 组是 `src/routers/<group>/` 包形式:
```
<group>/
  __init__.py     聚合 router
  _shared.py      共享 imports / helpers / 常量 / router 实例
  <entity>.py     按资源拆分的 endpoint 文件
```

**模型**: 单个 `models.py` 文件, 用 `Mapped[]` 注解:
```python
class Pet(Base):
    __tablename__ = "pets"
    id: Mapped[str] = mapped_column(String(36), primary_key=True)
    name: Mapped[str] = mapped_column(String(50))
```

**迁移**: Alembic 自动生成, 不要手写 SQL:
```bash
alembic revision --autogenerate -m "add pets table"
alembic upgrade head
```

### 前端 (frontend/)

**组件**: Vue 3 SFC + `<script setup lang="ts">`:
```vue
<script setup lang="ts">
import { ref } from 'vue'
import { message } from 'ant-design-vue'

const name = ref('')
</script>

<template>
  <a-input v-model:value="name" />
</template>
```

**状态管理**: Pinia Composition API:
```typescript
export const usePetStore = defineStore('pet', () => {
  const pets = ref<Pet[]>([])
  return { pets }
})
```

**命名规范**:
- 组件: PascalCase (`PetForm.vue`)
- 页面: PascalCase + `View` (`HomeView.vue`)
- Store: camelCase + `use` (`usePetStore`)

## 测试

- **后端**: `cd server && make test` (pytest)
- **前端**: `cd frontend && npm run test` (Vitest)

## 常见任务

### 添加新的 API 端点

1. 在 `server/src/models.py` 添加/修改模型
2. 运行 `alembic revision --autogenerate` 生成迁移
3. 在 `server/src/routers/<group>/` 添加路由文件
4. 在 `server/tests/` 添加测试

### 添加新的前端页面

1. 在 `frontend/src/views/` 创建 `XxxView.vue`
2. 在 `frontend/src/router/` 添加路由
3. 在 `frontend/src/api/` 添加 API 调用
4. 在 `frontend/src/stores/` 添加状态管理 (如需)

### 修改数据库结构

1. 修改 `server/src/models.py`
2. 运行 `alembic revision --autogenerate -m "描述"`
3. 运行 `alembic upgrade head` 应用迁移
4. 更新相关的 API 和前端

## 工具命令

```bash
# 后端
cd server
make setup              # 初始化环境
make migrate            # 运行迁移
make dev                # 启动开发服务器
make test               # 运行测试
make lint               # 代码检查

# 前端
cd frontend
npm install             # 安装依赖
npm run dev             # 启动开发服务器
npm run build           # 生产构建
npm run test            # 运行测试

# Docker
docker compose up -d    # 启动服务
docker compose logs     # 查看日志
```

## 参考资源

- `reference/BeeCount-Cloud/` — 后端架构参考
- `reference/hay-pet-v1/` — 旧版代码参考
- `skills/haypet-dev/SKILL.md` — 开发规范
- `AGENTS.md` — AI 助手指引
- `.planning/` — 项目规划文档
