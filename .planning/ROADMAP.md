# Hay!Pet 2.0 路线图

## Phase 1: Skills & Plugins ✅ 已完成

**目标:** 创建 Claude Code 插件和 Skills，指导后续开发

### 完成情况
- [x] 创建 .claude-plugin/marketplace.json
- [x] 创建 skills/haypet-dev/SKILL.md
- [x] 创建 CLAUDE.md
- [x] 创建 AGENTS.md

---

## Phase 2: 前端骨架 🔄 进行中

**目标:** 搭建 Vue 3 + Ant Design Vue 前端框架，使用 Mock 数据

### 完成情况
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
- [x] LoginView (登录页面)
- [x] SettingsView (设置页面)

### 待完成
- [ ] WeightView (体重追踪) - 需要完善 UI
- [ ] EventsView (健康事件) - 需要完善 UI
- [ ] ExpensesView (花费记录) - 需要完善 UI
- [ ] RemindersView (提醒事项) - 需要完善 UI
- [ ] PhotosView (照片相册) - 需要完善 UI

---

## Phase 3: 前端核心页面 (5-7天)

**目标:** 完善各功能页面的 UI 和交互

### 计划
1. WeightView: 体重记录 + ECharts 图表 + 统计卡片
2. EventsView: 事件列表 + 日历视图 + 类型管理
3. ExpensesView: 花费记录 + 分类统计 + 图表
4. RemindersView: 提醒列表 + 完成状态 + 优先级
5. PhotosView: 照片网格 + 上传 + 预览

### 成功标准
- [ ] 所有页面有完整的 CRUD 界面
- [ ] 图表正常显示 (ECharts)
- [ ] 响应式布局正常 (桌面/移动端)
- [ ] Mock 数据可以正常切换

---

## Phase 4: 后端骨架 (3-5天)

**目标:** 搭建 FastAPI + SQLite 后端

### 计划
1. 创建 server/ 目录结构
2. 配置 Python 虚拟环境 + 依赖
3. 实现 SQLAlchemy 数据库连接 (SQLite WAL)
4. 实现 User 模型 + Alembic 迁移
5. 实现 JWT 认证 (登录/注册/刷新)
6. 创建 Makefile 开发命令

### 成功标准
- [ ] `make dev` 启动成功
- [ ] `/healthz` 返回 200
- [ ] `/api/v1/auth/login` 登录成功

---

## Phase 5: 后端核心 API (3-5天)

**目标:** 实现宠物和体重记录 CRUD

### 计划
1. 实现 Pet 模型 + API
2. 实现 WeightRecord 模型 + API
3. 实现 EventRecord 模型 + API
4. 编写单元测试

### 成功标准
- [ ] `/api/v1/pets` CRUD 测试通过
- [ ] `/api/v1/weight` CRUD 测试通过
- [ ] `/api/v1/events` CRUD 测试通过

---

## Phase 6: 后端扩展 API (3-5天)

**目标:** 实现花费、提醒、照片 API

### 计划
1. 实现 ExpenseRecord 模型 + API
2. 实现 Reminder 模型 + API
3. 实现 Photo 模型 + API
4. 编写单元测试

### 成功标准
- [ ] `/api/v1/expenses` CRUD 测试通过
- [ ] `/api/v1/reminders` CRUD 测试通过
- [ ] `/api/v1/photos` 上传/查询测试通过

---

## Phase 7: 前后端联调 (3-5天)

**目标:** 前端对接后端 API，替换 Mock 数据

### 计划
1. 修改 DEV_MODE = false
2. 测试所有 API 调用
3. 修复联调问题
4. 完善错误处理

### 成功标准
- [ ] 所有 CRUD 操作正常
- [ ] 错误提示正常显示
- [ ] 登录流程完整

---

## Phase 8: 同步系统 (3-5天)

**目标:** 实现多端实时同步

### 计划
1. 实现 sync_changes 表
2. 实现 WebSocket 连接管理
3. 实现增量同步逻辑
4. 实现冲突解决 (LWW)

### 成功标准
- [ ] WebSocket 连接正常
- [ ] 多端数据同步正常

---

## Phase 9: 备份系统 (2-3天)

**目标:** 实现数据备份与恢复

### 计划
1. 实现 rclone 配置管理
2. 实现备份打包 (SQLite + 附件)
3. 实现 AES-256 加密
4. 实现定时备份 (APScheduler)

### 成功标准
- [ ] 手动备份成功
- [ ] 定时备份正常执行

---

## Phase 10: AI 集成 (2-3天)

**目标:** 实现宠物健康 AI 分析

### 计划
1. 实现 AI 服务抽象层
2. 实现健康趋势分析
3. 实现体重异常检测

### 成功标准
- [ ] AI 分析接口返回正常
- [ ] 健康趋势预测可用

---

## Phase 11: 测试与部署 (2-3天)

**目标:** 完善测试和部署配置

### 计划
1. 补充单元测试
2. 创建 Dockerfile
3. 创建 docker-compose.yml
4. 编写部署文档

### 成功标准
- [ ] `make test` 全部通过
- [ ] Docker 构建成功
- [ ] Docker Compose 启动正常

---

## Phase 12: Flutter 移动端 (未来)

**目标:** 使用 Flutter 开发移动端 App

### 计划
1. 创建 Flutter 项目
2. 实现核心页面 (参考 BeeCount)
3. 共享同一套后端 API
4. 发布 iOS/Android/Windows/Mac

### 成功标准
- [ ] iOS App 正常运行
- [ ] Android App 正常运行
- [ ] 桌面端 App 正常运行

---

## 总计预估

| 阶段 | 内容 | 工时 | 状态 |
|---|---|---|---|
| Phase 1 | Skills & Plugins | 1-2天 | ✅ 已完成 |
| Phase 2 | 前端骨架 | 3-5天 | 🔄 进行中 |
| Phase 3 | 前端核心页面 | 5-7天 | ⏳ 待执行 |
| Phase 4 | 后端骨架 | 3-5天 | ⏳ 待执行 |
| Phase 5 | 后端核心 API | 3-5天 | ⏳ 待执行 |
| Phase 6 | 后端扩展 API | 3-5天 | ⏳ 待执行 |
| Phase 7 | 前后端联调 | 3-5天 | ⏳ 待执行 |
| Phase 8 | 同步系统 | 3-5天 | ⏳ 待执行 |
| Phase 9 | 备份系统 | 2-3天 | ⏳ 待执行 |
| Phase 10 | AI 集成 | 2-3天 | ⏳ 待执行 |
| Phase 11 | 测试与部署 | 2-3天 | ⏳ 待执行 |
| Phase 12 | Flutter 移动端 | 2-3周 | ⏳ 未来 |

**总计 (Web 端): 约 4-6 周**
**总计 (含移动端): 约 6-9 周**
