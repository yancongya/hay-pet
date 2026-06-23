# Hay!Pet 2.0 项目状态

## 当前阶段

**Phase 2.5: 宠物档案功能** - 进行中

## 路线图

| 阶段 | 内容 | 状态 | 备注 |
|---|---|---|---|
| Phase 1 | Skills & Plugins | ✅ 已完成 | .claude-plugin + skills/haypet-dev |
| Phase 2 | 前端骨架 | ✅ 已完成 | Vue 3 + Ant Design Vue + 演示模式 |
| Phase 2.5 | 宠物档案功能 | 🔄 进行中 | 新增 Tab: 宠物档案 |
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

### Phase 2.5: 宠物档案功能 (进行中)
- [ ] PetProfileView - 宠物档案页面
- [ ] 宠物基本信息编辑 (头像/昵称/类型/品种/性别/生日)
- [ ] 健康信息 (绝育状态/过敏信息/病史)
- [ ] 性格标签管理
- [ ] 成长数据统计 (年龄/体重趋势/照片数量)
- [ ] 自动保存功能

## 宠物档案功能设计

### 功能清单

| 模块 | 功能 | 优先级 | 说明 |
|---|---|---|---|
| **基本信息** | 头像上传/裁剪 | 必要 | 参照旧版 PetProfileView |
| **基本信息** | 昵称/类型/品种 | 必要 | 下拉选择 + 自定义输入 |
| **基本信息** | 性别/出生日期 | 必要 | 日期选择器 |
| **基本信息** | 饲养开始日期 | 重要 | 计算契约时长 |
| **健康信息** | 绝育状态 | 重要 | 是/否/未知 |
| **健康信息** | 过敏信息 | 重要 | 文本输入 |
| **健康信息** | 病史记录 | 可选 | 文本域 |
| **标签系统** | 性格标签 | 有趣 | 多选标签 (活泼/粘人/独立等) |
| **标签系统** | 习惯标签 | 有趣 | 多选标签 (爱叫/怕生等) |
| **成长数据** | 年龄计算 | 参考 | 根据生日自动计算 |
| **成长数据** | 体重趋势 | 参考 | 迷你图表 |
| **成长数据** | 照片数量 | 参考 | 统计数字 |
| **编辑体验** | 自动保存 | 体验 | 1秒防抖自动保存 |
| **编辑体验** | 骨架屏 | 体验 | 加载状态 |

### Mock 数据扩展

需要在 `mock/data.ts` 中添加：

```typescript
// 宠物档案详细信息
export const MOCK_PET_PROFILES: Record<string, {
  neutered: boolean | null
  allergies: string
  medical_history: string
  personality_tags: string[]
  habit_tags: string[]
  contract_date: string
}> = {
  'pet-001': {
    neutered: true,
    allergies: '无',
    medical_history: '2023年做过绝育手术',
    personality_tags: ['粘人', '安静', '爱睡觉'],
    habit_tags: ['怕生', '喜欢晒太阳'],
    contract_date: '2022-03-20',
  },
  // ...
}
```

### 页面结构

```
PetProfileView.vue
├── 头像区域 (可点击上传)
├── 统计卡片 (年龄/契约时长/生日)
├── 基本信息卡片 (表单编辑)
├── 健康信息卡片 (表单编辑)
├── 标签管理卡片 (多选标签)
└── 备注卡片 (文本域)
```

### 导航更新

**当前导航：**
```
概览 | 体重 | 事件 | 花费 | 提醒 | 相册
```

**新增后：**
```
概览 | 档案 | 体重 | 事件 | 花费 | 提醒 | 相册
```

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
  /profile → PetProfileView (宠物档案) ← 新增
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

6. **宠物档案**: 新增独立 Tab，包含基本信息 + 健康信息 + 标签 + 成长数据
   - 参照旧版 PetProfileView + 市面宠物 App
   - 支持自动保存、骨架屏加载

7. **跨平台策略**: 先 Web，后续 Flutter
   - 阶段 1: Vue 3 Web 端 + Docker 部署
   - 阶段 2: Flutter 移动端 (共享 API)

## 下一步

1. 实现宠物档案页面 (PetProfileView)
2. 更新导航和路由
3. 扩展 Mock 数据
4. 实现后端骨架

## 参考资源

| 路径 | 用途 |
|---|---|
| reference/BeeCount-Cloud/ | 后端架构 + Web 前端参考 |
| reference/BeeCount/ | Flutter 移动端参考 |
| reference/hay-pet-v1/ | 旧版代码参考 (PetProfileView.vue) |
| reference/honeycomb/ | Skills/Plugins 参考 |
| reference/ui-design/ | UI 设计素材 |
