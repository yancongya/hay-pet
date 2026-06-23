# Hay!Pet 2.0 路线图

## Phase 1: Skills & Plugins (1-2天)

**目标:** 创建 Claude Code 插件和 Skills，指导后续开发

### 计划
1. 从 reference/honeycomb 复制 .claude-plugin 结构
2. 创建 .claude-plugin/marketplace.json
3. 创建 skills/haypet-dev/SKILL.md (开发规范)
4. 创建 CLAUDE.md (项目指引)
5. 创建 AGENTS.md (AI 助手指引) ✅ 已完成

### 成功标准
- [ ] .claude-plugin/marketplace.json 配置正确
- [ ] skills/haypet-dev/SKILL.md 包含完整开发规范
- [ ] CLAUDE.md 包含项目架构和代码约定
- [ ] Claude Code 可识别并加载插件

---

## Phase 2: 前端骨架 (3-5天)

**目标:** 搭建 Vue 3 + Ant Design Vue 前端框架

### 计划
1. 创建 frontend/ 项目 (Vite + Vue 3 + TypeScript)
2. 安装 Ant Design Vue 4.x + 相关依赖
3. 配置 Design Token 系统 (tokens.css)
4. 实现路由配置 (vue-router)
5. 实现 API 客户端封装 (Axios)
6. 实现 Pinia 状态管理 (auth, pet, settings)
7. 实现基础布局 (Sidebar + Content)

### 成功标准
- [ ] `npm run dev` 启动成功
- [ ] 路由切换正常
- [ ] API 客户端封装完成
- [ ] 基础布局渲染正常

---

## Phase 3: 前端核心页面 (5-7天)

**目标:** 实现登录、首页、宠物档案、体重追踪页面

### 计划
1. 实现 LoginView (登录/注册表单)
2. 实现 HomeView (Dashboard 卡片布局)
3. 实现 PetProfileView (宠物信息编辑)
4. 实现 WeightTrackingView (体重记录 + 图表)
5. 使用 Mock 数据验证 UI

### 成功标准
- [ ] 登录页面表单验证正常
- [ ] 首页 Dashboard 卡片显示正常
- [ ] 宠物档案编辑功能正常
- [ ] 体重图表 (ECharts) 渲染正常

---

## Phase 4: 前端扩展页面 (5-7天)

**目标:** 实现健康事件、花费、提醒、相册、设置页面

### 计划
1. 实现 EventRecordsView (健康事件 + 日历/时间线/表格)
2. 实现 ExpenseTrackingView (花费记录 + 图表)
3. 实现 RemindersView (提醒事项)
4. 实现 PhotoAlbumView (照片相册)
5. 实现 AiSummaryView (AI 分析)
6. 实现 SettingsView (设置管理)

### 成功标准
- [ ] 健康事件三种视图切换正常
- [ ] 花费记录图表显示正常
- [ ] 提醒事项 CRUD 界面正常
- [ ] 照片上传/浏览界面正常

---

## Phase 5: 后端骨架 (3-5天)

**目标:** 搭建 FastAPI 后端基础架构

### 计划
1. 创建 server/ 目录结构
2. 配置 Python 虚拟环境 + 依赖
3. 实现 SQLAlchemy 数据库连接 (SQLite WAL)
4. 实现 User 模型 + Alembic 迁移
5. 实现 JWT 认证 (登录/注册/刷新)
6. 创建 Makefile 开发命令

### 成功标准
- [ ] `make dev-api` 启动成功
- [ ] `/healthz` 返回 200
- [ ] `/api/v1/auth/register` 注册成功
- [ ] `/api/v1/auth/login` 登录成功
- [ ] `/api/v1/auth/refresh` 刷新 token 成功

---

## Phase 6: 后端核心 API (3-5天)

**目标:** 实现宠物和体重记录 CRUD

### 计划
1. 实现 Pet 模型 + 迁移
2. 实现 WeightRecord 模型 + 迁移
3. 实现宠物 CRUD API
4. 实现体重记录 CRUD API
5. 编写单元测试

### 成功标准
- [ ] `/api/v1/pets` CRUD 测试通过
- [ ] `/api/v1/weight` CRUD 测试通过
- [ ] `make test` 全部通过

---

## Phase 7: 后端扩展 API (3-5天)

**目标:** 实现健康事件、花费记录、提醒事项、照片 API

### 计划
1. 实现 EventRecord 模型 + API
2. 实现 ExpenseRecord 模型 + API
3. 实现 Reminder 模型 + API
4. 实现 RecordType 模型 + API
5. 实现 Photo 模型 + API
6. 编写单元测试

### 成功标准
- [ ] `/api/v1/events` CRUD 测试通过
- [ ] `/api/v1/expenses` CRUD 测试通过
- [ ] `/api/v1/reminders` CRUD 测试通过
- [ ] `/api/v1/photos` 上传/查询测试通过

---

## Phase 8: 前后端联调 (3-5天)

**目标:** 前端对接后端 API，替换 Mock 数据

### 计划
1. 前端 API 层对接后端接口
2. 实现登录流程完整联调
3. 实现宠物 CRUD 联调
4. 实现体重记录联调
5. 实现健康事件/花费/提醒联调
6. 实现照片上传联调

### 成功标准
- [ ] 登录 → 首页 → 各功能页面流程完整
- [ ] 所有 CRUD 操作正常
- [ ] 照片上传/显示正常

---

## Phase 9: 同步系统 (3-5天)

**目标:** 实现多端实时同步

### 计划
1. 实现 sync_changes 表
2. 实现 WebSocket 连接管理
3. 实现增量同步逻辑
4. 实现冲突解决 (LWW)
5. 前端实现离线队列

### 成功标准
- [ ] WebSocket 连接正常
- [ ] 多端数据同步正常
- [ ] 断线重连后数据一致

---

## Phase 10: 备份系统 (2-3天)

**目标:** 实现数据备份与恢复

### 计划
1. 实现 rclone 配置管理
2. 实现备份打包 (SQLite + 附件)
3. 实现 AES-256 加密
4. 实现定时备份 (APScheduler)
5. 实现备份历史管理
6. 实现一键恢复

### 成功标准
- [ ] 手动备份成功
- [ ] 定时备份正常执行
- [ ] 恢复数据完整

---

## Phase 11: AI 集成 (2-3天)

**目标:** 实现宠物健康 AI 分析

### 计划
1. 实现 AI 服务抽象层
2. 实现 OpenAI/Claude/DeepSeek 适配器
3. 实现健康趋势分析
4. 实现体重异常检测
5. 实现 AI 配置管理

### 成功标准
- [ ] AI 分析接口返回正常
- [ ] 健康趋势预测可用
- [ ] 体重异常检测可用

---

## Phase 12: 测试与部署 (2-3天)

**目标:** 完善测试和部署配置

### 计划
1. 补充单元测试
2. 创建 Dockerfile
3. 创建 docker-compose.yml
4. 编写部署文档
5. 创建 .env.example

### 成功标准
- [ ] `make test` 全部通过
- [ ] Docker 构建成功
- [ ] Docker Compose 启动正常
- [ ] 部署文档完整

---

## 总计预估

| 阶段 | 内容 | 工时 | 累计 |
|---|---|---|---|
| Phase 1 | Skills & Plugins | 1-2天 | 1-2天 |
| Phase 2 | 前端骨架 | 3-5天 | 4-7天 |
| Phase 3 | 前端核心页面 | 5-7天 | 9-14天 |
| Phase 4 | 前端扩展页面 | 5-7天 | 14-21天 |
| Phase 5 | 后端骨架 | 3-5天 | 17-26天 |
| Phase 6 | 后端核心 API | 3-5天 | 20-31天 |
| Phase 7 | 后端扩展 API | 3-5天 | 23-36天 |
| Phase 8 | 前后端联调 | 3-5天 | 26-41天 |
| Phase 9 | 同步系统 | 3-5天 | 29-46天 |
| Phase 10 | 备份系统 | 2-3天 | 31-49天 |
| Phase 11 | AI 集成 | 2-3天 | 33-52天 |
| Phase 12 | 测试与部署 | 2-3天 | 35-55天 |

**总计: 约 5-8 周**
