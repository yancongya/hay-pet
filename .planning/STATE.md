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

### Phase 2.5: 宠物档案功能 ✅
- [x] PetProfileView - 面板内直接编辑
  - 头像区域 (hover 显示相机图标)
  - 统计卡片 (年龄/陪伴时长/星座)
  - 基本信息 (编辑/显示模式切换)
  - 标签管理 (合并性格/习惯，支持添加/删除)
  - 健康信息 (编辑/显示模式切换)
- [x] HomeView - 宠物档案摘要卡片
- [x] SettingsView - 宠物管理 (创建后跳转档案页)
- [x] PetEditDialog - 统一创建/编辑弹窗 (设置页使用)

## 设计规范

### 宠物档案页设计

**编辑方式：面板内直接编辑**

```
┌─────────────────────────────────────────────┐
│ [头像]        🐱 小白                        │
│               英国短毛猫                     │
├─────────────────────────────────────────────┤
│ 🎂 2岁3个月  │ 📝 3年  │ ⭐ 双鱼座         │
├─────────────────────────────────────────────┤
│ 基本信息                    [编辑] [取消] [保存] │
├─────────────────────────────────────────────┤
│ 昵称: 小白                                  │
│ 类型: 🐱 猫                                 │
│ 品种: 英国短毛猫                             │
│ 性别: 公                                    │
│ 出生日期: 2022-03-15                        │
│ 备注: 很乖的蓝猫                            │
├─────────────────────────────────────────────┤
│ 标签                                        │
│ [粘人] [安静] [爱睡觉] [+ 添加标签]         │
├─────────────────────────────────────────────┤
│ 健康信息                    [编辑] [取消] [保存] │
├─────────────────────────────────────────────┤
│ 绝育状态: 已绝育                            │
│ 过敏信息: 无                                │
│ 病史: 2023年做过绝育手术                    │
└─────────────────────────────────────────────┘
```

### 标签设计

**合并性格标签和习惯标签为统一标签：**

```vue
<!-- 标签列表 -->
<a-tag v-for="tag in tags" closable @close="removeTag(tag)">
  {{ tag }}
</a-tag>

<!-- 添加标签 -->
<a-input v-model:value="newTagValue" @press-enter="addTag" />
```

### 头像设计

**Hover 显示相机图标：**

```vue
<div class="avatar-wrapper" @click="handleAvatarClick">
  <div class="avatar">
    <span class="emoji">{{ getPetEmoji(type) }}</span>
  </div>
  <div class="avatar-overlay">
    <CameraOutlined />
  </div>
</div>
```

### 编辑流程

**创建宠物：**
```
设置页 → 添加宠物 → 打开弹窗 → 填写表单 → 保存
→ 自动切换到新宠物 → 跳转到档案页
```

**编辑宠物：**
```
档案页 → 点击"编辑" → 表单变为可编辑 → 修改 → 保存
```

**删除宠物：**
```
设置页 → 点击"删除" → 确认弹窗 → 删除
```

## 组件结构

```
components/
├── layout/
│   ├── AppShell.vue          # 持久化布局壳
│   ├── AppHeader.vue         # 顶部导航 + 宠物选择器
│   └── MobileBottomNav.vue   # 底部 Tab 栏 (移动端)
├── pet/
│   └── PetEditDialog.vue     # 宠物创建/编辑弹窗 (设置页使用)
└── common/
    └── ...
```

## 页面结构

```
/login     → LoginView (独立页面)
/          → AppShell (持久化布局)
  /home    → HomeView (概览 + 宠物档案摘要)
  /profile → PetProfileView (宠物档案 + 面板内编辑)
  /weight  → WeightView (体重追踪)
  /events  → EventsView (健康事件)
  /expenses → ExpensesView (花费记录)
  /reminders → RemindersView (提醒事项)
  /photos  → PhotosView (照片相册)
  /settings → SettingsView (设置 + 宠物管理)
```

## 下一步

1. 实现后端骨架 (FastAPI + SQLite)
2. 实现后端 API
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
