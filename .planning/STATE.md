# Hay!Pet 2.0 项目状态

## 当前阶段

**Phase 2: 前端骨架** - 进行中

## 路线图

| 阶段 | 内容 | 状态 | 备注 |
|---|---|---|---|
| Phase 1 | Skills & Plugins | ✅ 已完成 | .claude-plugin + skills/haypet-dev |
| Phase 2 | 前端骨架 | 🔄 进行中 | Vue 3 + Ant Design Vue + Mock 数据 |
| Phase 3 | 前端核心页面 | ⏳ 待执行 | Home/Weight/Events/Expenses/Reminders/Photos |
| Phase 4 | 后端骨架 | ⏳ 待执行 | FastAPI + SQLite + Auth |
| Phase 5 | 后端核心 API | ⏳ 待执行 | Pets + Weight + Events CRUD |
| Phase 6 | 后端扩展 API | ⏳ 待执行 | Expenses + Reminders + Photos |
| Phase 7 | 前后端联调 | ⏳ 待执行 | 替换 Mock 数据 |
| Phase 8 | 同步系统 | ⏳ 待执行 | WebSocket + 多端同步 |
| Phase 9 | 备份系统 | ⏳ 待执行 | rclone + AES-256 |
| Phase 10 | AI 集成 | ⏳ 待执行 | 宠物健康分析 |
| Phase 11 | 测试与部署 | ⏳ 待执行 | Docker + 文档 |
| Phase 12 | Flutter 移动端 | ⏳ 未来 | iOS/Android/Windows/Mac |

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

### Phase 2: 前端骨架 (进行中)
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
- [x] Mock 数据 (DEV_MODE)
- [x] HomeView (概览仪表盘)
- [ ] WeightView (体重追踪) - 占位
- [ ] EventsView (健康事件) - 占位
- [ ] ExpensesView (花费记录) - 占位
- [ ] RemindersView (提醒事项) - 占位
- [ ] PhotosView (照片相册) - 占位
- [ ] SettingsView (设置) - 已创建
- [ ] LoginView (登录) - 已创建

## 当前问题

1. 切换宠物时数据已能动态变化 (Mock 数据按宠物 ID 返回不同数据)
2. 各功能页面还是占位状态，需要完善 UI 和交互
3. 后端未启动，所有数据都是 Mock

## 下一步

1. 完善各功能页面的 UI (至少有基本的 CRUD 界面)
2. 确认前端设计满意后，开始实现后端

## 决策记录

### 2026-06-23

1. **技术栈选型**: FastAPI + SQLite + Vue 3 + Ant Design Vue
   - 理由: 参照 BeeCount-Cloud 成熟架构，单容器部署，零外部依赖

2. **UI 框架**: 从 Element Plus 切换到 Ant Design Vue
   - 理由: 企业级组件库，完善的 TypeScript 支持，Design Token 系统

3. **数据库**: 从 Supabase 切换到自建 SQLite
   - 理由: 数据自主掌控，无第三方依赖，支持离线使用

4. **前端架构**: 参照 BeeCount 的 AppShell 模式
   - AppHeader: 顶部导航 + 宠物选择器
   - MobileBottomNav: 底部 Tab 栏 (移动端)
   - 响应式设计: 桌面端顶部导航，移动端底部 Tab

5. **跨平台策略**: 先 Web，后续 Flutter
   - 阶段 1: Vue 3 Web 端 + Docker 部署
   - 阶段 2: Flutter 移动端 (共享 API)

## 参考资源

| 路径 | 用途 |
|---|---|
| reference/BeeCount-Cloud/ | 后端架构 + Web 前端参考 |
| reference/BeeCount/ | Flutter 移动端参考 |
| reference/hay-pet-v1/ | 旧版代码参考 |
| reference/honeycomb/ | Skills/Plugins 参考 |
| reference/ui-design/ | UI 设计素材 |
