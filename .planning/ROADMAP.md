# Hay!Pet 2.0 路线图

## Phase 1: 后端骨架 (3-5天)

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

## Phase 2: 核心 API (3-5天)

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

## Phase 3: 前端骨架 (3-5天)

**目标:** 搭建 Vue 3 + Ant Design Vue 前端

### 计划
1. 创建 frontend/ 项目 (Vite + Vue 3 + TypeScript)
2. 安装 Ant Design Vue + 相关依赖
3. 配置 Design Token 系统
4. 实现路由配置
5. 实现 API 客户端封装 (Axios)
6. 实现 Pinia 状态管理 (auth, pet)

### 成功标准
- [ ] `npm run dev` 启动成功
- [ ] 登录页面渲染正常
- [ ] API 调用正常

---

## Phase 4: 核心页面 (5-7天)

**目标:** 实现登录、首页、宠物档案、体重追踪

### 计划
1. 实现 LoginView (登录/注册)
2. 实现 HomeView (Dashboard)
3. 实现 PetProfileView (宠物档案)
4. 实现 WeightTrackingView (体重追踪)
5. 对接后端 API

### 成功标准
- [ ] 登录流程完整
- [ ] 首页显示宠物信息
- [ ] 体重记录 CRUD 正常
- [ ] 体重图表显示正常

---

## Phase 5: 扩展 API (3-5天)

**目标:** 实现健康事件、花费记录、提醒事项

### 计划
1. 实现 EventRecord 模型 + API
2. 实现 ExpenseRecord 模型 + API
3. 实现 Reminder 模型 + API
4. 实现 RecordType 模型 + API
5. 编写单元测试

### 成功标准
- [ ] `/api/v1/events` CRUD 测试通过
- [ ] `/api/v1/expenses` CRUD 测试通过
- [ ] `/api/v1/reminders` CRUD 测试通过

---

## Phase 6: 扩展页面 (5-7天)

**目标:** 实现健康事件、花费、提醒、相册页面

### 计划
1. 实现 EventRecordsView (健康事件)
2. 实现 ExpenseTrackingView (花费记录)
3. 实现 RemindersView (提醒事项)
4. 实现 PhotoAlbumView (照片相册)
5. 对接后端 API

### 成功标准
- [ ] 健康事件 CRUD 正常
- [ ] 花费记录 CRUD 正常
- [ ] 提醒事项 CRUD 正常
- [ ] 照片上传/浏览正常

---

## Phase 7: 同步系统 (3-5天)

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

## Phase 8: 备份系统 (2-3天)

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

## Phase 9: AI 集成 (2-3天)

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

## Phase 10: Skills & Plugins (1-2天)

**目标:** 创建 Claude Code 插件和 Skills

### 计划
1. 创建 .claude-plugin/marketplace.json
2. 创建 skills/haypet-dev/SKILL.md
3. 创建 CLAUDE.md 开发指引

### 成功标准
- [ ] Claude Code 可识别插件
- [ ] SKILL.md 内容完整

---

## Phase 11: 测试与部署 (2-3天)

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

| 阶段 | 工时 | 累计 |
|---|---|---|
| Phase 1: 后端骨架 | 3-5天 | 3-5天 |
| Phase 2: 核心 API | 3-5天 | 6-10天 |
| Phase 3: 前端骨架 | 3-5天 | 9-15天 |
| Phase 4: 核心页面 | 5-7天 | 14-22天 |
| Phase 5: 扩展 API | 3-5天 | 17-27天 |
| Phase 6: 扩展页面 | 5-7天 | 22-34天 |
| Phase 7: 同步系统 | 3-5天 | 25-39天 |
| Phase 8: 备份系统 | 2-3天 | 27-42天 |
| Phase 9: AI 集成 | 2-3天 | 29-45天 |
| Phase 10: Skills | 1-2天 | 30-47天 |
| Phase 11: 测试部署 | 2-3天 | 32-50天 |

**总计: 约 4-7 周**
