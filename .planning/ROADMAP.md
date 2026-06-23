# Hay!Pet 2.0 路线图

## Phase 1: Skills & Plugins ✅ 已完成

**目标:** 创建 Claude Code 插件和 Skills，指导后续开发

### 完成情况
- [x] 创建 .claude-plugin/marketplace.json
- [x] 创建 skills/haypet-dev/SKILL.md
- [x] 创建 CLAUDE.md
- [x] 创建 AGENTS.md

---

## Phase 2: 前端骨架 ✅ 已完成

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
- [x] 宠物切换 Context 模式
- [x] 演示模式 (Mock 数据)
- [x] 所有功能页面基础 UI

---

## Phase 2.5: 宠物档案功能 ✅ 已完成

**目标:** 实现宠物档案管理和设置功能

### 完成情况
- [x] PetProfileView - 面板内直接编辑
- [x] 宠物基本信息 (头像/昵称/类型/品种/性别/生日)
- [x] 健康信息 (绝育状态/过敏信息/病史)
- [x] 标签管理 (合并性格/习惯)
- [x] 成长数据统计 (年龄/陪伴时长/星座)
- [x] HomeView 宠物档案摘要卡片
- [x] SettingsView 宠物管理

---

## Phase 3: 前端重构 (Tab + 共享组件) ⏳ 待执行

**目标:** 重构 Tab 结构，创建共享组件库

### 新 Tab 结构
```
概览 | 档案 | 明细 | 洞察 | 相册 | 提醒
```

### 计划

#### 3.1 共享组件库 (2-3天)
- [ ] StatsCard - 统计卡片
- [ ] StatsGrid - 统计卡片网格
- [ ] DateNavigator - 日期导航
- [ ] RecordList - 通用记录列表
- [ ] RecordRow - 通用记录行
- [ ] ChartCard - 图表卡片容器
- [ ] LineChart - 折线图 (ECharts)
- [ ] PieChart - 饼图 (ECharts)
- [ ] BarChart - 柱状图 (ECharts)
- [ ] DonutChart - 环形图 (纯 CSS)
- [ ] FilterTags - 筛选标签
- [ ] ViewToggle - 视图切换
- [ ] EmptyState - 空状态

#### 3.2 路由重构 (0.5天)
- [ ] 更新路由配置
- [ ] 更新导航菜单
- [ ] 删除旧页面

### 成功标准
- [ ] 新 Tab 结构正常工作
- [ ] 共享组件可复用
- [ ] 路由切换正常

---

## Phase 4: 核心页面升级 ⏳ 待执行

**目标:** 使用共享组件升级核心页面

### 计划

#### 4.1 明细页面 (2-3天)
- [ ] DetailsView - 统一记录列表
- [ ] 类型筛选 (全部/体重/花费/事件)
- [ ] 日期分组显示
- [ ] 统一记录行样式
- [ ] 点击记录可编辑
- [ ] 记录按钮 → 选择类型后打开表单

#### 4.2 洞察页面 (2-3天)
- [ ] InsightsView - 数据分析
- [ ] 类型切换 (体重/花费/事件)
- [ ] 日期导航
- [ ] 图表展示 (根据类型)
- [ ] 统计卡片 (根据类型)
- [ ] 数据表格 (可排序/分页)

#### 4.3 提醒页面 (2-3天)
- [ ] RemindersView - 提醒事项
- [ ] 统计卡片 (总数/待办/完成率)
- [ ] 分类筛选
- [ ] 紧急/待办/已完成分组
- [ ] 完成按钮
- [ ] 循环提醒设置
- [ ] 添加/编辑表单

#### 4.4 相册页面 (3-4天)
- [ ] PhotosView - 照片管理
- [ ] 统计卡片 (总数/本月/收藏)
- [ ] 3种视图 (网格/时间线/瀑布流)
- [ ] 分类标签管理
- [ ] 批量操作 (收藏/删除)
- [ ] 上传功能

### 成功标准
- [ ] 明细页面正常显示所有记录类型
- [ ] 洞察页面图表正常显示
- [ ] 提醒页面 CRUD 正常
- [ ] 相册页面 3 种视图正常

---

## Phase 5: 设置功能完善 ⏳ 待执行

**目标:** 完善设置页面功能

### 计划

#### 5.1 主题设置 (1天)
- [ ] 亮色/暗色模式切换
- [ ] 跟随系统主题
- [ ] 主题持久化 (localStorage)

#### 5.2 AI 设置 (2天)
- [ ] AI 服务商配置 (OpenAI/Claude/DeepSeek/通义千问)
- [ ] API Key 管理 (安全存储)
- [ ] 模型选择
- [ ] 连接测试

#### 5.3 数据管理 (1天)
- [ ] 导出全部数据 (JSON/ZIP)
- [ ] 导入数据 (CSV/JSON)
- [ ] 清除数据 (确认弹窗)

### 成功标准
- [ ] 主题切换正常
- [ ] AI 配置保存正常
- [ ] 数据导入导出正常

---

## Phase 6: 后端骨架 ⏳ 待执行

**目标:** 搭建 FastAPI + SQLite 后端

### 计划 (3-5天)
- [ ] 创建 server/ 目录结构
- [ ] 配置 Python 虚拟环境 + 依赖
- [ ] 实现 SQLAlchemy 数据库连接 (SQLite WAL)
- [ ] 实现 User 模型 + Alembic 迁移
- [ ] 实现 JWT 认证 (登录/注册/刷新)
- [ ] 创建 Makefile 开发命令

### 成功标准
- [ ] `make dev` 启动成功
- [ ] `/healthz` 返回 200
- [ ] `/api/v1/auth/login` 登录成功

---

## Phase 7: 后端 API ⏳ 待执行

**目标:** 实现完整 CRUD API

### 计划 (5-7天)
- [ ] Pet API (宠物 CRUD)
- [ ] Weight API (体重记录 CRUD)
- [ ] Event API (健康事件 CRUD)
- [ ] Expense API (花费记录 CRUD)
- [ ] Reminder API (提醒事项 CRUD)
- [ ] Photo API (照片上传/查询)
- [ ] Profile API (用户偏好)
- [ ] 单元测试

### 成功标准
- [ ] 所有 API 端点正常工作
- [ ] `make test` 全部通过

---

## Phase 8: 前后端联调 ⏳ 待执行

**目标:** 前端对接后端 API，替换 Mock 数据

### 计划 (3-5天)
- [ ] 修改 isDemoMode() 逻辑
- [ ] 测试所有 API 调用
- [ ] 修复联调问题
- [ ] 完善错误处理

### 成功标准
- [ ] 所有 CRUD 操作正常
- [ ] 错误提示正常显示
- [ ] 登录流程完整

---

## Phase 9: 同步与备份 ⏳ 待执行

**目标:** 实现多端同步和数据备份

### 计划 (3-5天)
- [ ] sync_changes 表
- [ ] WebSocket 连接管理
- [ ] 增量同步逻辑
- [ ] 冲突解决 (LWW)
- [ ] rclone 多远端配置
- [ ] AES-256 加密备份
- [ ] 定时备份 (APScheduler)

### 成功标准
- [ ] WebSocket 连接正常
- [ ] 多端数据同步正常
- [ ] 备份/恢复正常

---

## Phase 10: AI 集成 ⏳ 待执行

**目标:** 实现宠物健康 AI 分析

### 计划 (2-3天)
- [ ] AI 服务抽象层
- [ ] OpenAI/Claude/DeepSeek 适配器
- [ ] 健康趋势分析
- [ ] 体重异常检测
- [ ] 流式输出

### 成功标准
- [ ] AI 分析接口返回正常
- [ ] 流式输出正常

---

## Phase 11: 测试与部署 ⏳ 待执行

**目标:** 完善测试和部署配置

### 计划 (2-3天)
- [ ] 补充单元测试
- [ ] 创建 Dockerfile
- [ ] 创建 docker-compose.yml
- [ ] 编写部署文档
- [ ] 创建 .env.example

### 成功标准
- [ ] `make test` 全部通过
- [ ] Docker 构建成功
- [ ] Docker Compose 启动正常

---

## Phase 12: Flutter 移动端 ⏳ 未来

**目标:** 使用 Flutter 开发移动端 App

### 计划
- [ ] 创建 Flutter 项目
- [ ] 实现核心页面
- [ ] 共享同一套后端 API
- [ ] 发布 iOS/Android/Windows/Mac

---

## 总计预估

| 阶段 | 内容 | 工时 | 状态 |
|---|---|---|---|
| Phase 1 | Skills & Plugins | 1-2天 | ✅ 已完成 |
| Phase 2 | 前端骨架 | 3-5天 | ✅ 已完成 |
| Phase 2.5 | 宠物档案功能 | 2-3天 | ✅ 已完成 |
| Phase 3 | 前端重构 (Tab + 共享组件) | 3-4天 | ⏳ 待执行 |
| Phase 4 | 核心页面升级 | 7-10天 | ⏳ 待执行 |
| Phase 5 | 设置功能完善 | 4-5天 | ⏳ 待执行 |
| Phase 6 | 后端骨架 | 3-5天 | ⏳ 待执行 |
| Phase 7 | 后端 API | 5-7天 | ⏳ 待执行 |
| Phase 8 | 前后端联调 | 3-5天 | ⏳ 待执行 |
| Phase 9 | 同步与备份 | 3-5天 | ⏳ 待执行 |
| Phase 10 | AI 集成 | 2-3天 | ⏳ 待执行 |
| Phase 11 | 测试与部署 | 2-3天 | ⏳ 待执行 |
| Phase 12 | Flutter 移动端 | 2-3周 | ⏳ 未来 |

**总计 (Web 端): 约 5-7 周**
**总计 (含移动端): 约 7-10 周**
