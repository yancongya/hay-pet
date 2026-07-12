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

## Phase 3.6: 手绘风格 UI 改造 + 导航重构 ✅ 已完成

**目标:** 参考喵喵记账的手绘风格，改造 UI 并重构手机端导航

### 完成情况

#### 3.6.1 设计系统更新 ✅
- [x] 新增手绘字体 (ZCOOL KuaiLe / Ma Shan Zheng)
- [x] 新增不规则圆角变量 (sketch-radius / sketch-radius-sm / sketch-radius-lg)
- [x] 新增手绘阴影变量 (sketch-shadow / sketch-shadow-lg)
- [x] 保持实线边框（虚线太夸张，用户要求去掉）

#### 3.6.2 全局样式覆盖 ✅
- [x] 卡片样式改造 (不规则圆角 + 手绘阴影)
- [x] 按钮样式改造 (手绘风格)
- [x] 输入框样式改造
- [x] 标签样式改造
- [x] 菜单/下拉/模态框/表格改造

#### 3.6.3 组件逐个改造 ✅
- [x] StatsCard.vue - 不规则圆角、手绘阴影
- [x] RecordRow.vue - 不规则圆角、hover 动画
- [x] EmptyState.vue - 手绘图标容器
- [x] DateNavigator.vue - 手绘按钮风格

#### 3.6.4 布局组件改造 ✅
- [x] AppHeader.vue - 完全重写，手机端/桌面端分离布局
- [x] MobileBottomNav.vue - 浮动胶囊横条样式 (iOS 风格)
- [x] AppShell.vue - 移动端底部间距适配

#### 3.6.5 页面组件改造 ✅
- [x] HomeView.vue - 宠物档案卡片、快速操作、列表手绘风格
- [x] DetailsView.vue - 去掉添加按钮，改用全局 RecordForm composable

#### 3.6.6 导航重构 ✅
- [x] 底部导航顺序: 概览 档案 明细 **记录** 洞察 相册 提醒
- [x] 中间「记录」按钮：凸起圆形，点击打开 RecordForm
- [x] 手机端 Header：左侧宠物头像圆形 + 标题 + 右侧设置圆形
- [x] 移除手机端冗余汉堡菜单按钮
- [x] useRecordForm composable 全局共享 RecordForm 状态

### 技术决策
- **边框**: 实线（虚线太夸张，用户反馈后改回）
- **浮动底栏**: iOS 风格胶囊横条，`border-radius: 24px`，底部居中悬浮
- **Header**: 手机端/桌面端完全分离模板，避免互相干扰
- **RecordForm**: 全局 composable 管理状态，底部「记录」按钮和明细页共享

---

## Phase 3.7: 头像/封面系统 + 档案完善 ✅ 已完成

**目标:** AvatarUpload 裁剪组件、封面模糊背景、真实头像同步、档案字段完善

### 完成情况

#### 3.7.1 AvatarUpload 组件 ✅
- [x] 文件选择、预览、图片类型/大小验证 (5MB)
- [x] 裁剪面板：拖动定位 + 滚轮缩放 + 滑块控制
- [x] 点击已有头像 → 直接打开裁剪面板重新调整
- [x] 「重新选择」按钮切换图片
- [x] Canvas 输出 400x400 (头像) / 800x400 (封面)

#### 3.7.2 封面背景 ✅
- [x] 头像区域 blur 模糊作为封面背景
- [x] Hover 显示调节面板（模糊 0-30px / 透明度 0.3-1.0）
- [x] 面板内含封面缩略图 AvatarUpload，可点击更换

#### 3.7.3 真实默认图片 ✅
- [x] public/defaults/ 下载真实猫狗照片
- [x] Mock 数据每只宠物设置 avatar_url + cover_url
- [x] 删除 SVG data URI 生成逻辑

#### 3.7.4 头像全局同步 ✅
- [x] PetProfileView 修改头像 → petStore.updatePet({ avatar_url })
- [x] PetProfileView 修改封面 → petStore.updatePet({ cover_url })
- [x] AppHeader 手机端圆形头像 + 桌面端宠物选择器
- [x] AppHeader 下拉菜单每只宠物显示真实照片
- [x] HomeView 概览宠物档案卡片显示真实照片
- [x] SettingsView 宠物管理列表显示真实照片

#### 3.7.5 档案完善 ✅
- [x] Pet 类型添加 contract_date 字段
- [x] 档案编辑添加「开始饲养日期」
- [x] 标签随机颜色 + hover 效果

#### 3.7.6 其他优化 ✅
- [x] StatsCard 手机端 2x2 布局 + 图标水印纹理
- [x] HomeView 移除快捷操作面板，统计卡片点击跳转
- [x] RecordForm 弹窗边框统一实线
- [x] Pet Profile 编辑按钮改为文字链接（防溢出）
- [x] 全局 Modal 边框统一为实线

---

## Phase 3.8: 设计系统 + 明细页优化 ✅ 已完成

**目标:** 统一设计规范 + 明细页月份筛选 + 无限滚动 + 组件瘦身

### 完成情况

#### 3.8.1 设计系统技能 ✅
- [x] 创建 skills/haypet-design/SKILL.md - 完整设计规范
- [x] 创建 skills/haypet-design/.claude-plugin/plugin.json
- [x] 创建 .agents/rules.md 设计一致性强制规则
- [x] 更新 haypet-dev/SKILL.md 添加设计系统引用
- [x] 更新 haypet-mobile/SKILL.md 添加设计一致性要求

#### 3.8.2 样式清理 ✅
- [x] tokens.css 删除虚线边框变量 (--border-dashed, --border-dotted)
- [x] global.css 删除重复虚线边框CSS块（5处）
- [x] 全局扫描修复所有 dashed 边框为 solid（4处组件）

#### 3.8.3 ImageUpload.vue 按钮优化 ✅
- [x] 图标从 @ant-design/icons-vue 改为 lucide-vue-next
- [x] 预览/删除按钮 sketch 风格（原生button + 圆角 + 阴影）
- [x] 悬停缩放 1.1 + 点击反馈 scale(0.95)
- [x] 添加按钮样式优化（实线边框 + hover变色）

#### 3.8.4 RecordForm.vue Tab 图标 ✅
- [x] 体重/花费/事件 Tab 图标从 emoji 改为 Lucide（Scale/DollarSign/ClipboardList）
- [x] Tab 栏 sketch 风格（圆角 + 阴影 + 悬停/激活效果）

#### 3.8.5 RecordRow.vue 紧凑设计 ✅
- [x] 固定高度 52px，图片不改变行高
- [x] 图片缩略图改为行内显示（右侧，最多2张）
- [x] 图标缩小到 36px 容器 / 18px 图标
- [x] padding 缩减到 10px 12px
- [x] 操作按钮改为原生 button + sketch 风格

#### 3.8.6 DateNavigator.vue 升级 ✅
- [x] 图标从 @ant-design/icons-vue 改为 lucide-vue-next
- [x] 导航按钮 sketch 风格（原生button + 圆角 + hover变色）

#### 3.8.7 DetailsView.vue 明细页升级 ✅
- [x] 月份导航（参考 BeeCount selectedMonthProvider 模式）
- [x] 左右箭头切换月份 + "本月"按钮回到当前月
- [x] 统计卡片按当前月份计算（非全量总数）
- [x] 当月没数据自动跳到最近有数据的月份
- [x] 无限滚动加载（useInfiniteScroll composable）

#### 3.8.8 其他 ✅
- [x] useInfiniteScroll composable - IntersectionObserver 无限滚动
- [x] Mock 数据日期更新到 2026 年（4-6月分布）
- [x] RecordList.vue sketch 风格更新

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

## Phase 4.4: UI 修复 + 功能增强 ✅ 已完成

**目标:** 彻底修复按钮拉伸 + 内联编辑 + 媒体设置 + 搜索 + 视频支持

### 完成情况

#### 4.4.1 按钮拉伸彻底修复 ✅
- [x] global.css: 精确匹配主要 CTA 按钮，排除所有小型按钮
- [x] Ant Design 内置组件排除规则（picker-clear, modal-close, tabs-tab 等）
- [x] RecordRow/ImageUpload action-btn 添加 min-height: auto

#### 4.4.2 宠物档案 + 健康信息内联编辑 ✅
- [x] PetProfileView: 每个字段旁有编辑圆点，点击原位编辑
- [x] 健康信息: 每个字段独立编辑
- [x] 保存时自动创建事件记录（audit trail）
- [x] 新增 profile_change 事件类型

#### 4.4.3 设置页媒体阈值 ✅
- [x] settingsStore: MediaSettings 接口 + localStorage 持久化
- [x] SettingsView: 媒体设置卡片（头像/封面/照片/相册/视频大小阈值 + 视频开关）

#### 4.4.4 图片预览简化 ✅
- [x] RecordRow: Teleport overlay 替代 Ant Design Modal
- [x] ImageUpload: Teleport overlay 替代 Ant Design Modal

#### 4.4.5 视频上传支持 ✅
- [x] ImageUpload: accept 扩展为 image/*,video/*
- [x] 视频文件大小检查 + 缩略图显示

#### 4.4.6 明细页搜索 ✅
- [x] DetailsView: 搜索栏 + 300ms debounce + 空结果提示

#### 4.4.7 Mock 数据增强 ✅
- [x] 新增 profile_change 事件类型 + mock 数据
- [x] 视频类型照片 + 更多花费/事件记录

---

## Phase 5.1: 数据架构升级 ✅ 已完成

**目标:** useRecordStore 单例共享 + 数据库统计面板 + 事件审计 + 宠物级配置

### 完成情况

#### 5.1.1 useRecordStore 单例共享 ✅
- [x] runtimeRecords 改为 `Map<type, ref>` 共享模式
- [x] 所有组件共享同一份运行时数据
- [x] mock + runtime 合并去重

#### 5.1.2 数据库占用统计 ✅
- [x] useDatabaseStats — 直接读取 mock + localStorage
- [x] DatabaseStatsPanel — 堆叠横条 + hover tooltip + 9 分类
- [x] 图片 ~200KB/张，视频 ~3MB/个 真实估算

#### 5.1.3 事件审计 ✅
- [x] EVENT_TYPES: profile_change + settings_change
- [x] PetProfileView: 档案修改 → profile_change
- [x] SettingsView: 设置变更 → settings_change（体重单位/日期格式/媒体设置）
- [x] 三只宠物 mock 数据全部补充

#### 5.1.4 宠物级配置 + 媒体阈值 ✅
- [x] perPetSettingsStore — 每宠物独立配置
- [x] settingsStore — MediaSettings 接口 + localStorage 持久化
- [x] SettingsView: 媒体设置卡片

#### 5.1.5 视频支持 ✅
- [x] public/defaults/videos/ — 3 个测试 MP4
- [x] ImageUpload: 支持 video/*，视频缩略图
- [x] RecordRow: 视频预览 overlay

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

## Phase 7.5: 洞察页增强 ⏳ 待执行

**目标:** 对齐 BeeCount 洞察页深度，每个 tab 增加分析卡片

### 设计原则

- 体重评估不用 BMI — 用"自身历史基线 + 趋势分析"
- 核心信号是稳定性 — 突然增减比绝对值更重要
- 纯数据驱动 — 不依赖品种数据库

### 花费 Tab (4 张卡片)

- [ ] 月度趋势柱状图
- [ ] 年度热力图
- [ ] Top5 花费明细
- [ ] 环比变化 (本月 vs 上月)

### 事件 Tab (4 张卡片)

- [ ] 事件类型饼图 + 排行
- [ ] 月度事件趋势
- [ ] 年度热力图

### 体重 Tab (4 张卡片，自身历史基线方案)

- [ ] 体重趋势卡片 (线性回归 + 稳定性评分)
- [ ] 月度对比卡片
- [ ] 安全区间卡片 (均值±标准差 + 预警)
- [ ] 年度体重曲线

### 成功标准

- [ ] 每个 tab 至少 4 张分析卡片
- [ ] 手机端布局正常
- [ ] 暗色模式图表正常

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

## Phase 20: Flutter 移动端 (对齐 BeeCount) 🔄 当前

**目标:** 使用 Flutter 开发原生移动端 App，完全对齐 BeeCount Flutter 架构 (eference/BeeCount/)

### Phase 20.1: 项目脚手架 + 导航 (2-3天)
- [x] 创建 Flutter 项目 `flutter/`
- [x] 配置 Riverpod + go_router 依赖
- [x] 定义主题 + Design Tokens (对齐 Web CSS Token)
- [x] 底部导航基础 UI
- [x] API Service (JWT 认证 + FastAPI 后端)
- [x] Flutter SDK 3.44.4 / Dart 3.12.2 安装完成
- [x] 项目迁移到纯英文路径 `F:\dev\haypet`
- [x] Flutter SDK 固定到 `F:\dev\flutter-sdk\flutter`
- [x] 添加 Flutter 一键启动/停止脚本：`scripts/flutter-dev.ps1`、`scripts/flutter-stop.ps1`
- [x] `flutter pub get` / `flutter analyze` / `flutter test` 通过
- [x] Web/Server 基线检查通过：`npm run check`、`python -m pytest`

### Phase 20.2: 宠物档案 (2-3天)
- [x] Drift 数据模型 (Pet, WeightRecord, ExpenseRecord, EventRecord, Photo)
- [x] Pet CRUD + Repository 抽象（当前为内存实现）
- [x] 宠物列表/切换 + 头像占位 + 档案详情基础 UI
- [x] 类型/品种/颜色基础表单
- [x] Drift 本地实现
- [x] FastAPI `/api/v1/pets` 联调
- [x] 本地/远端同步策略：未登录使用 Drift，登录后优先 FastAPI 并写回本地缓存
- [x] API/sync 测试覆盖，`flutter test` 7 passed

### Phase 20.3: 体重追踪 (2天)
- [x] 体重记录 CRUD
- [x] fl_chart 折线图 + 趋势卡片
- [x] 单位转换 (g/kg/lb)
- [x] 月度/年度/全部维度切换

### Phase 20.3.1: 明细 tab 还原与布局对齐
- [x] 对照 Hay!Pet Web `DetailsView.vue` 和 BeeCount 客户端的 section 排布，梳理明细 tab 信息层级
- [x] 将 Flutter 明细页拆成清晰区块：统计卡片、筛选/维度切换、记录列表、空态
- [x] 统一记录卡片的标题/副标题/颜色/图标语义，与 Web 记录口径对齐
- [x] 还原最近记录、待办任务、月度筛选等核心交互
- [x] 保持 Flutter 原生实现，不移植 Vue/Ant Design 逻辑
- [x] 对齐 BeeCount `TransactionList`：列表模式保留全量 timeline，顶部月/季/年为当前视口周期指示和跳转控件，不作为硬过滤
- [x] 对齐 BeeCount `CalendarPage`：新增列表/日历切换，日历模式按月显示记录点位并展示选中日期记录

### Phase 20.4: 花费追踪 (2天)
- [x] 花费记录 CRUD
- [x] 饼图 + 分类排行
- [x] 月度趋势 + 热力图
- [x] 金额输入优化

### Phase 20.5: 事件系统 + 打卡 (2-3天)
- [x] 事件记录 CRUD
- [x] 打卡任务创建 + 打卡流程
- [x] 连续打卡 + 统计
- [x] 事件类型图标 + 颜色

### Phase 20.6: 相册 (2天)
- [x] 照片网格 + 标签筛选
- [x] 相机/相册选取
- [x] 照片预览 + 收藏
- [ ] 图片压缩

### Phase 20.7: 洞察 + 分享 (2天)
- [x] 洞察仪表盘 (体重/花费/事件 Tab)
- [x] 时间范围选择器 (月/季/年/全部)
- [x] 分享海报生成
- [x] 年度报告

### Phase 20.8: 设置真实功能 + 账号云同步
- [x] 设置首页采用 BeeCount 手机端 grouped list，但所有二级/三级面板必须是真功能或明确权限态
- [x] AI 设置：服务商管理、API Key、文本/视觉模型、连接测试、能力绑定、高级策略
- [ ] 云服务：离线包、备份目标、Hay!Pet Cloud 三段式；WebDAV/S3/Supabase 仅作为 JSON/ZIP 快照备份
- [x] Hay!Pet Cloud：登录账号后注册当前设备、heartbeat、pending changes、push/pull、WebSocket 实时刷新
- [ ] 数据管理：完整 JSON/ZIP 导出、导入预检/写入、配置迁移、存储统计、清理策略
- [x] 设备管理：deduped/sessions、当前设备、在线状态、最后活跃、撤销
- [x] 成员管理：admin 创建/授权/启用/删除，自我保护，后端支持后补成员密码重置
- [x] 开发者设置：PAT 管理、作用域、过期时间、撤销、调用日志入口
- [x] 日志中心：系统审计、同步日志、AI/MCP 调用日志、筛选和清理策略
- [x] 个性化：主题、语言、体重单位、日期格式、媒体限制、系统日志开关，并写 settings_change 审计
- [x] 关于/帮助：版本、数据模式、后端地址、帮助入口，不保留空白页
- [ ] Subagent 分批实现：后端/Web 契约、Flutter AI、设备身份、同步引擎、开发者设置、日志中心、数据管理深水区、集成验证

### Phase 20.9: 认证 + 发布 (2-3天)
- [ ] 登录/注册流程
- [ ] JWT Token 管理
- [ ] 生物识别锁
- [ ] Android/iOS 平台配置
- [ ] App Store / Play Store 准备

**预估总工时: 17-22 天**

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
