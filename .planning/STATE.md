# Hay!Pet 2.0 项目状态

## 当前阶段

**Phase 2: 前端骨架** - ✅ 已完成

## 路线图

| 阶段 | 内容 | 状态 | 备注 |
|---|---|---|---|
| Phase 1 | Skills & Plugins | ✅ 已完成 | .claude-plugin + skills/haypet-dev |
| Phase 2 | 前端骨架 | ✅ 已完成 | Vue 3 + Ant Design Vue + 演示模式 |
| Phase 3 | 后端骨架 | ⏳ 待执行 | FastAPI + SQLite + Auth |
| Phase 4 | 后端核心 API | ⏳ 待执行 | Pets + Weight + Events CRUD |
| Phase 5 | 后端扩展 API | ⏳ 待执行 | Expenses + Reminders + Photos |
| Phase 6 | 前后端联调 | ⏳ 待执行 | 替换 Mock 数据 |
| Phase 7 | 同步系统 | ⏳ 待执行 | WebSocket + 多端同步 |
| Phase 8 | 备份系统 | ⏳ 待执行 | rclone + AES-256 |
| Phase 9 | AI 集成 | ⏳ 待执行 | 宠物健康分析 |
| Phase 10 | 测试与部署 | ⏳ 待执行 | Docker + 文档 |
| Phase 11 | Flutter 移动端 | ⏳ 未来 | iOS/Android/Windows/Mac |

## 已完成

### Phase 1: Skills & Plugins ✅
- [x] 创建 .claude-plugin/marketplace.json
- [x] 创建 skills/haypet-dev/SKILL.md
- [x] 创建 CLAUDE.md

### 项目初始化 ✅
- [x] 创建 .gitignore (排除 reference/)
- [x] 创建 AGENTS.md
- [x] 创建 PROJECT.md
- [x] 创建 config.json (GSD 配置)
- [x] 创建研究文档 (STACK/FEATURES/ARCHITECTURE/PITFALLS)
- [x] 创建需求文档 (REQUIREMENTS.md)
- [x] 创建路线图 (ROADMAP.md)
- [x] 旧代码移至 reference/hay-pet-v1/
- [x] UI 素材移至 reference/ui-design/

### Phase 2: 前端骨架 ✅
- [x] Vue 3 + TypeScript 项目初始化
- [x] 安装 Ant Design Vue 4.x + 相关依赖
- [x] 配置 Vite (别名 + API 代理)
- [x] Design Token 系统 (tokens.css)
- [x] 全局样式 (global.css)
- [x] AppShell 布局 (参照 BeeCount)
- [x] AppHeader (顶部导航 + 宠物选择器)
- [x] MobileBottomNav (底部 Tab 栏)
- [x] Pinia 状态管理 (auth/pet/settings)
- [x] API 客户端封装 (Axios)
- [x] 宠物切换改为 Context 模式 (参照 BeeCount LedgersContext)
- [x] 演示模式 (Demo Mode) 完整实现
- [x] Mock 数据文件 (mock/data.ts)
- [x] 所有功能页面 UI + Mock 数据

## 演示模式说明

### 三种运行模式

| 模式 | 触发条件 | 数据来源 | 用途 |
|---|---|---|---|
| **演示模式** | 未登录 | Mock 数据 | 分享给他人看效果 |
| **开发模式** | 本地开发 | Mock 数据 | 开发测试 |
| **生产模式** | 已登录 | 真实 API | 正式使用 |

### Mock 数据清单

| 模块 | 文件 | 数据量 |
|---|---|---|
| Pets | mock/data.ts | 3 只宠物 |
| Weight | mock/data.ts | 每只 4-8 条记录 |
| Events | mock/data.ts | 每只 2-5 条事件 |
| Expenses | mock/data.ts | 每只 3-6 条花费 |
| Reminders | mock/data.ts | 每只 2-4 条提醒 |
| Photos | mock/data.ts | 每只 2-4 张照片 |

### 页面功能

| 页面 | 功能 | Mock 数据 |
|---|---|---|
| HomeView | 概览仪表盘 | 统计卡片 + 快速操作 + 最近事件 |
| WeightView | 体重追踪 | 统计卡片 + 体重记录表格 |
| EventsView | 健康事件 | 类型标签 + 事件表格 |
| ExpensesView | 花费记录 | 分类统计 + 花费表格 |
| RemindersView | 提醒事项 | 待办/已完成列表 |
| PhotosView | 照片相册 | 照片网格 |
| SettingsView | 设置 | 体重单位/日期格式/退出登录 |
| LoginView | 登录 | 登录/注册表单 |

## 架构设计

### 宠物切换机制 (参照 BeeCount LedgersContext)

```typescript
// pet.ts (Pinia Store)
const activePetId = ref<string | null>(localStorage.getItem('activePetId'))
const currentPet = computed(() => pets.value.find(p => p.id === activePetId.value))

function setActivePet(id: string) {
  activePetId.value = id
  localStorage.setItem('activePetId', id)
}
```

### 页面结构

```
/login     → LoginView (独立页面)
/          → AppShell (持久化布局)
  /home    → HomeView (概览仪表盘)
  /weight  → WeightView (体重追踪)
  /events  → EventsView (健康事件)
  /expenses → ExpensesView (花费记录)
  /reminders → RemindersView (提醒事项)
  /photos  → PhotosView (照片相册)
  /settings → SettingsView (设置)
```

## 决策记录

### 2026-06-23

1. **技术栈选型**: FastAPI + SQLite + Vue 3 + Ant Design Vue
   - 理由: 参照 BeeCount-Cloud 成熟架构，单容器部署，零外部依赖

2. **UI 框架**: 从 Element Plus 切换到 Ant Design Vue
   - 理由: 企业级组件库，完善的 TypeScript 支持，Design Token 系统

3. **前端架构**: 参照 BeeCount 的 AppShell 模式
   - AppHeader: 顶部导航 + 宠物选择器
   - MobileBottomNav: 底部 Tab 栏 (移动端)
   - 响应式设计: 桌面端顶部导航，移动端底部 Tab

4. **宠物切换**: 从路由模式改为 Context 模式 (参照 BeeCount LedgersContext)
   - 理由: 切换更流畅，无页面刷新，移动端体验更好
   - 实现: activePetId 存 Pinia + localStorage，currentPet 派生

5. **演示模式**: 三种运行模式 (演示/开发/生产)
   - 未登录自动进入演示模式，显示 Mock 数据
   - 登录后切换到真实数据
   - URL 带 `?demo` 可强制演示模式

6. **跨平台策略**: 先 Web，后续 Flutter
   - 阶段 1: Vue 3 Web 端 + Docker 部署
   - 阶段 2: Flutter 移动端 (共享 API)

## 下一步

1. 实现后端骨架 (FastAPI + SQLite)
2. 实现后端 API (Pets + Weight + Events + Expenses + Reminders + Photos)
3. 前后端联调
4. Docker 部署

## 参考资源

| 路径 | 用途 |
|---|---|
| reference/BeeCount-Cloud/ | 后端架构 + Web 前端参考 |
| reference/BeeCount/ | Flutter 移动端参考 |
| reference/hay-pet-v1/ | 旧版代码参考 |
| reference/honeycomb/ | Skills/Plugins 参考 |
| reference/ui-design/ | UI 设计素材 |
