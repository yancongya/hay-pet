# Hay!Pet 2.0 项目状态

## 当前阶段

**Phase 2.5: 宠物档案功能** - ✅ 已完成

## 路线图

| 阶段 | 内容 | 状态 | 备注 |
|---|---|---|---|
| Phase 1 | Skills & Plugins | ✅ 已完成 | .claude-plugin + skills/haypet-dev |
| Phase 2 | 前端骨架 | ✅ 已完成 | Vue 3 + Ant Design Vue + 演示模式 |
| Phase 2.5 | 宠物档案功能 | ✅ 已完成 | 档案 + 概览摘要 + 设置管理 |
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

### Phase 2.5: 宠物档案功能 ✅
- [x] PetProfileView - 宠物档案页面
- [x] 宠物基本信息 (头像/昵称/类型/品种/性别/生日)
- [x] 健康信息 (绝育状态/过敏信息/病史)
- [x] 性格标签 + 习惯标签
- [x] 成长数据统计 (年龄/陪伴时长/星座)
- [x] HomeView 宠物档案摘要卡片 (含契约时长)
- [x] SettingsView 宠物管理 (添加/编辑/删除)
- [x] PetEditDialog - 统一宠物创建/编辑弹窗组件
  - 支持自定义宠物类型
  - 支持自定义品种输入
  - 按类型预设品种列表
  - 创建/编辑模式复用
- [x] PetProfileView 复用 PetEditDialog
- [x] 统一使用设计 Tokens

## 设计规范

### 卡片样式规范

所有卡片使用统一的设计 Tokens：

```css
/* 卡片基础样式 */
border-radius: var(--radius-md);     /* 12px */
border: 1px solid var(--color-border);
background: var(--color-bg-elevated);

/* 间距 */
padding: var(--space-md);            /* 16px */
gap: var(--space-md);                /* 16px */

/* 文字 */
color: var(--color-text);            /* 主文字 */
color: var(--color-text-secondary);  /* 次要文字 */
color: var(--color-text-tertiary);   /* 辅助文字 */
```

### 组件规范

| 组件 | 圆角 | 间距 | 说明 |
|---|---|---|---|
| 卡片 | `var(--radius-md)` | `var(--space-md)` | 统一使用 |
| 按钮 | `var(--radius-md)` | - | 统一使用 |
| 标签 | `var(--radius-sm)` | - | 统一使用 |
| 弹窗 | `var(--radius-lg)` | `var(--space-lg)` | 统一使用 |

## 组件复用规范

### PetEditDialog 统一组件

**使用场景：**
- 设置页 → 添加宠物
- 设置页 → 编辑宠物
- 宠物档案页 → 编辑资料

**功能特性：**
- 创建模式：空表单
- 编辑模式：填充现有数据
- 支持自定义宠物类型
- 支持自定义品种输入
- 按类型预设品种列表
- 表单验证

**调用方式：**
```vue
<PetEditDialog
  v-model:visible="showDialog"
  mode="create"  <!-- 或 "edit" -->
  :pet="currentPet"  <!-- 编辑模式传入 -->
  @saved="handleSaved"
/>
```

## 交互流程

### 添加宠物

```
1. 设置页 → 点击"添加宠物"按钮
2. 打开 PetEditDialog (创建模式)
3. 填写表单 (名称/类型/品种/性别/生日/备注)
4. 点击"添加" → 保存 → 关闭弹窗
5. 刷新宠物列表 → 自动切换到新宠物
```

### 编辑宠物

```
1. 设置页 → 点击宠物列表项的"编辑"按钮
   或：宠物档案页 → 点击"编辑资料"按钮
2. 打开 PetEditDialog (编辑模式，填充现有数据)
3. 修改表单 (支持自定义类型/品种)
4. 点击"保存" → 保存 → 关闭弹窗
5. 刷新数据
```

### 删除宠物

```
1. 设置页 → 点击宠物列表项的"删除"按钮
2. 显示确认弹窗
3. 点击"删除" → 删除 → 关闭弹窗
4. 刷新列表 → 自动切换到其他宠物
```

### 切换宠物

```
1. Header 宠物选择器 → 下拉选择宠物
   或：设置页 → 点击宠物列表项
2. 更新 activePetId → 存入 localStorage
3. 所有页面自动响应变化
```

## 组件结构

```
components/
├── layout/
│   ├── AppShell.vue          # 持久化布局壳
│   ├── AppHeader.vue         # 顶部导航 + 宠物选择器
│   └── MobileBottomNav.vue   # 底部 Tab 栏 (移动端)
├── pet/
│   └── PetEditDialog.vue     # 宠物创建/编辑弹窗 (统一组件)
└── common/
    └── ...
```

## 页面结构

```
/login     → LoginView (独立页面)
/          → AppShell (持久化布局)
  /home    → HomeView (概览 + 宠物档案摘要)
  /profile → PetProfileView (宠物档案详情)
  /weight  → WeightView (体重追踪)
  /events  → EventsView (健康事件)
  /expenses → ExpensesView (花费记录)
  /reminders → RemindersView (提醒事项)
  /photos  → PhotosView (照片相册)
  /settings → SettingsView (设置 + 宠物管理)
```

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
