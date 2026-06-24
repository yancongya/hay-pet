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

## Phase 3: 前端重构 (Tab + 共享组件) ✅ 已完成

**目标:** 重构 Tab 结构，创建共享组件库

### 完成情况
- [x] StatsCard - 统计卡片
- [x] StatsGrid - 统计卡片网格
- [x] DateNavigator - 日期导航
- [x] RecordList - 通用记录列表
- [x] RecordRow - 通用记录行
- [x] ChartCard - 图表卡片容器
- [x] LineChart - 折线图 (ECharts)
- [x] PieChart - 饼图 (ECharts)
- [x] BarChart - 柱状图 (ECharts)
- [x] FilterTags - 筛选标签
- [x] ViewToggle - 视图切换
- [x] EmptyState - 空状态
- [x] 更新路由配置 + 导航菜单
- [x] DetailsView - 明细页面基础版
- [x] InsightsView - 洞察页面基础版

---

## Phase 3.5: UI/UX 可爱风格重构 ✅ 已完成

**目标:** 可爱手绘宠物主题 + Lucide 图标 + 手机端适配 + 性能优化

### 完成情况
- [x] tokens.css 可爱宠物主题设计系统
- [x] global.css 手绘风格全局样式 + Ant Design 覆盖
- [x] AppShell flex 布局重构
- [x] 所有组件 emoji → Lucide 图标迁移 (lucide-vue-next)
- [x] 图标 hover 动画 (自定义 CSS，轻量级)
  - icon-hover: hover 图标本身 → 缩放+旋转
  - icon-hover-parent: hover 父容器时图标动画
- [x] 移除重型动画库 (@animated-color-icons/lucide-vue 14.7MB)
- [x] 端口改为 5180 避免冲突
- [x] DetailsView 明细页过滤功能重写

### 技术决策
- **图标库**: lucide-vue-next (轻量，tree-shaken)，不使用 @animated-color-icons/lucide-vue (14.7MB)
- **动画方案**: 自定义 CSS transition，不用动画库 (首屏秒进)
- **端口**: 5180 (5173 被 WXWork 占用)

---

## Phase 3.6: 手绘风格 UI 改造 ⏳ 待执行

**目标:** 参考喵喵记账的手绘风格，将 UI 改造为可爱手绘风格，保持框架不变

### 计划 (2-3天)

#### 3.6.1 设计系统更新 (tokens.css + global.css)
- [ ] 新增手绘字体 (ZCOOL KuaiLe / Ma Shan Zheng)
- [ ] 新增手绘边框变量 (虚线/点线)
- [ ] 新增手绘阴影变量
- [ ] 新增不规则圆角变量

#### 3.6.2 全局样式覆盖 (global.css)
- [ ] 卡片样式改造 (虚线边框 + 不规则圆角)
- [ ] 按钮样式改造 (手绘风格)
- [ ] 输入框样式改造
- [ ] 表格样式改造
- [ ] 标签样式改造

#### 3.6.3 组件逐个改造
- [ ] StatsCard.vue - 手绘边框、阴影、不规则圆角
- [ ] RecordRow.vue - 手绘边框、动画效果
- [ ] EmptyState.vue - 手绘图标风格
- [ ] DateNavigator.vue - 手绘按钮风格
- [ ] StatsGrid.vue - 手绘网格样式
- [ ] FilterTags.vue - 手绘标签样式
- [ ] ViewToggle.vue - 手绘切换按钮

#### 3.6.4 布局组件改造
- [ ] AppHeader.vue - Logo 手绘描边效果
- [ ] MobileBottomNav.vue - 底部导航手绘风格
- [ ] AppShell.vue - 背景纹理

#### 3.6.5 页面组件改造
- [ ] HomeView.vue - 欢迎横幅 + 快速操作手绘风格
- [ ] DetailsView.vue - 列表项手绘边框
- [ ] InsightsView.vue - 图表容器手绘风格
- [ ] PetProfileView.vue - 表单手绘风格
- [ ] SettingsView.vue - 设置项手绘风格
- [ ] RemindersView.vue - 提醒列表手绘风格
- [ ] PhotosView.vue - 照片网格手绘边框

#### 3.6.6 手绘装饰元素
- [ ] 创建 SketchDecoration.vue 装饰组件
- [ ] 添加背景纸张纹理
- [ ] 添加手绘分隔线组件

### 成功标准
- [ ] 所有卡片使用虚线边框
- [ ] 所有按钮使用不规则圆角
- [ ] 字体使用手绘风格
- [ ] hover 动画添加轻微旋转效果
- [ ] 保持移动端响应式正常

### 技术约束
- **框架不变**: 保持 Vue 3 + Ant Design Vue
- **渐进式改造**: 从全局样式开始，逐个组件微调
- **保持可用性**: 手绘风格不影响功能和可访问性

---

## Phase 4: 核心页面升级 🔄 大部分完成

**目标:** 统一记录表单 + 图片同步相册 + 通用 Store 接口

### 参考设计
- BeeCount Web: TxForm 统一对话框 + 2-column grid 布局
- BeeCount Mobile: TabBar 类型切换 + CategorySelector
- 旧版 Hay!Pet: 体重/花费/事件三个独立表单（需合并）

### 完成情况

#### 4.1 数据模型扩展 ✅
- [x] WeightRecord 增加 images 字段
- [x] ExpenseRecord 增加 images 字段
- [x] EventRecord 增加 images 字段
- [x] Photo 增加 source ('manual' | 'record') + record_id + record_type 字段
- [x] 更新 MOCK 数据

#### 4.2 通用 Store Composable ✅
- [x] 创建 composables/useRecordStore.ts
- [x] 通用接口: addRecord / updateRecord / deleteRecord / currentRecords
- [x] 重构 stores/weight.ts 使用通用模式
- [x] 重构 stores/expenses.ts 使用通用模式
- [x] 重构 stores/events.ts 使用通用模式
- [x] 重构 stores/reminders.ts 使用通用模式

#### 4.3 RecordForm 组件 ✅
- [x] components/record/RecordForm.vue - 统一记录表单
  - TabBar 切换类型: [⚖️ 体重] [💰 花费] [📋 事件]
  - 公共字段: 日期时间、备注、图片
  - 体重专有: 体重值 + 单位
  - 花费专有: 金额 + 分类
  - 事件专有: 事件类型 + 下次日期
  - 编辑模式: 填充已有数据
- [x] components/record/ImageUpload.vue - 图片选择/预览/删除

#### 4.4 图片同步相册 ✅
- [x] stores/photos.ts 增加 syncFromRecord 方法
- [ ] RecordForm 保存时自动同步图片到相册 (待测试验证)
- [ ] 相册合并展示 manual + record 两种来源

#### 4.5 DetailsView 升级 ✅
- [x] 接入 RecordForm 组件
- [x] "+ 记录" 按钮打开 RecordForm
- [x] 点击记录行打开 RecordForm 编辑模式
- [x] 删除记录功能

#### 4.6 其他页面升级 ⏳ 待执行
- [ ] RemindersView - 统计卡片 + 分组 + 添加表单
- [ ] PhotosView - 统计卡片 + 3种视图 + 上传
- [ ] InsightsView - 数据表格 + 优化图表

### 成功标准
- [x] RecordForm 三种类型切换正常
- [x] 添加/编辑/删除记录正常
- [ ] 图片附件自动同步到相册 (待测试)
- [x] 通用 Store 接口可复用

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
| Phase 3 | 前端重构 (Tab + 共享组件) | 3-4天 | ✅ 已完成 |
| Phase 3.5 | UI/UX 可爱风格重构 | 2-3天 | ✅ 已完成 |
| Phase 4 | 核心页面升级 | 7-10天 | 🔄 进行中 |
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
