---
name: haypet-mobile
description: Hay!Pet 2.0 手机端适配技能。当用户要优化移动端 UI、添加响应式布局、适配手机屏幕、优化触摸交互时使用。触发关键词:"手机端适配"、"移动端优化"、"响应式布局"、"mobile responsive"、"触摸交互"。
---

# Hay!Pet 手机端适配技能

## 设计原则

**移动端优先 (Mobile First)**：先设计手机端体验，再扩展到桌面端。

## 断点系统

基于 Ant Design Vue 的响应式断点：

| 断点 | 宽度 | 设备 | 布局策略 |
|------|------|------|----------|
| xs | < 576px | 手机竖屏 | 单列、底部导航、全宽卡片 |
| sm | 576-768px | 手机横屏 / 小平板 | 单列、侧边收起 |
| md | 768-992px | 平板 | 侧边栏可显示、双列 |
| lg | 992-1200px | 桌面 | 完整侧边栏 |
| xl | > 1200px | 大屏 | 宽松布局 |

## 移动端布局结构

```
┌─────────────────────────┐
│      Header (56px)      │  ← 简化：Logo + 汉堡菜单
├─────────────────────────┤
│                         │
│      Main Content       │  ← 独立滚动
│      (flex: 1)          │
│                         │
├─────────────────────────┤
│   Bottom Nav (64px)     │  ← 固定底部：5 个主入口
└─────────────────────────┘
```

## 关键组件适配

### 1. AppHeader 移动端

```vue
<template>
  <!-- 桌面端：完整导航 -->
  <header v-if="!isMobile" class="desktop-header">
    <Logo />
    <DesktopNav />
    <Actions />
  </header>

  <!-- 移动端：简化 Header -->
  <header v-else class="mobile-header">
    <Logo />
    <a-button type="text" @click="toggleDrawer">
      <MenuOutlined />
    </a-button>
  </header>

  <!-- 移动端：侧滑抽屉 -->
  <a-drawer v-model:open="drawerVisible" placement="left" :width="280">
    <MobileNav @navigate="drawerVisible = false" />
  </a-drawer>
</template>
```

### 2. MobileBottomNav 固定底部导航

```vue
<template>
  <nav class="mobile-bottom-nav">
    <div
      v-for="item in navItems"
      :key="item.path"
      class="nav-item"
      :class="{ active: currentPath === item.path }"
      @click="navigateTo(item.path)"
    >
      <span class="nav-icon">{{ item.icon }}</span>
      <span class="nav-label">{{ item.label }}</span>
    </div>
  </nav>
</template>

<style scoped>
.mobile-bottom-nav {
  position: fixed;
  bottom: 0;
  left: 0;
  right: 0;
  height: 64px;
  background: white;
  border-top: 1px solid var(--color-border);
  display: flex;
  align-items: center;
  justify-content: space-around;
  z-index: 100;
  padding-bottom: env(safe-area-inset-bottom); /* iPhone 底部安全区 */
}

.nav-item {
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 2px;
  padding: 8px 12px;
  color: var(--color-text-tertiary);
  transition: color 0.2s;
}

.nav-item.active {
  color: var(--color-primary);
}

.nav-icon {
  font-size: 22px;
}

.nav-label {
  font-size: 10px;
  font-weight: 600;
}
</style>
```

### 3. StatsCard 移动端

```css
/* 移动端：2 列网格 */
@media (max-width: 576px) {
  .stats-grid {
    grid-template-columns: repeat(2, 1fr);
    gap: 8px;
  }

  .stats-card {
    padding: 12px;
  }

  .stats-icon {
    width: 40px;
    height: 40px;
    font-size: 20px;
  }

  .stats-value {
    font-size: 20px;
  }
}
```

### 4. RecordRow 移动端

```css
@media (max-width: 576px) {
  .record-row {
    padding: 12px;
    gap: 10px;
  }

  .record-icon {
    width: 40px;
    height: 40px;
  }

  .record-actions {
    opacity: 1; /* 移动端始终显示操作按钮 */
  }
}
```

### 5. DetailsView 移动端

```css
@media (max-width: 576px) {
  .fixed-toolbar {
    position: sticky;
    top: 0;
    padding: 12px;
    margin: 0;
  }

  .stats-row {
    gap: 6px;
  }

  .filter-card {
    padding: 8px 10px;
  }

  .filter-icon {
    font-size: 18px;
  }

  .filter-count {
    font-size: 16px;
  }
}
```

## 设计一致性

移动端组件必须遵循 `skills/haypet-design/SKILL.md` 中的设计规则：

- **边框**：实线 2px solid，禁止虚线
- **悬停**：移动端使用 :active 反馈，使用 scale(0.97)
- **字体**：使用 `--font-handwrite`
- **颜色**：使用设计Token，禁止硬编码

## 触摸交互优化

### 1. 点击目标尺寸

最小点击区域：**44px × 44px** (Apple HIG 标准)

```css
/* 确保可点击元素足够大 */
.nav-item,
.action-btn,
.filter-card {
  min-height: 44px;
  min-width: 44px;
}
```

### 2. 反馈效果

```css
/* 点击反馈 */
.action-card:active {
  transform: scale(0.96);
  opacity: 0.9;
}

/* 长按反馈 */
.record-row:active {
  background: var(--color-primary-bg);
}
```

### 3. 手势支持

```vue
<!-- 左滑删除 -->
<div
  class="record-row"
  @touchstart="handleTouchStart"
  @touchmove="handleTouchMove"
  @touchend="handleTouchEnd"
>
  <div class="record-content" :style="{ transform: `translateX(${swipeOffset}px)` }">
    <!-- 内容 -->
  </div>
  <div class="delete-action" v-if="showDelete">
    <DeleteOutlined />
  </div>
</div>
```

## 安全区域适配

```css
/* iPhone 刘海屏 / 底部横条 */
.mobile-bottom-nav {
  padding-bottom: env(safe-area-inset-bottom);
}

.mobile-header {
  padding-top: env(safe-area-inset-top);
}
```

## 页面级适配

### HomeView

```css
@media (max-width: 576px) {
  .welcome-banner {
    padding: 16px;
  }

  .welcome-title {
    font-size: 20px;
  }

  .welcome-decoration {
    font-size: 40px;
    opacity: 0.2;
  }

  .actions-grid {
    grid-template-columns: repeat(2, 1fr);
    gap: 8px;
  }

  .action-card {
    padding: 16px 8px;
  }
}
```

### PetProfileView

```css
@media (max-width: 576px) {
  .avatar-section {
    padding: 20px;
  }

  .avatar {
    width: 80px;
    height: 80px;
  }

  .avatar .emoji {
    font-size: 44px;
  }

  .info-grid {
    grid-template-columns: 1fr;
    gap: 12px;
  }
}
```

### DetailsView

```css
@media (max-width: 576px) {
  .scroll-container {
    padding: 0 0 80px 0; /* 为底部导航留空间 */
  }

  .group-date {
    font-size: 12px;
    padding: 0 8px;
  }
}
```

## 性能优化

### 1. 图片懒加载

```vue
<img v-lazy="imageUrl" alt="宠物照片" />
```

### 2. 虚拟滚动 (长列表)

```vue
<RecycleScroller
  :items="records"
  :item-size="60"
  key-field="id"
>
  <template #default="{ item }">
    <RecordRow :record="item" />
  </template>
</RecycleScroller>
```

### 3. 防抖处理

```typescript
// 搜索输入防抖
const debouncedSearch = useDebounceFn((value: string) => {
  searchStore(value)
}, 300)
```

## 测试清单

- [ ] iPhone SE (375px) - 小屏手机
- [ ] iPhone 14 (390px) - 标准手机
- [ ] iPhone 14 Pro Max (430px) - 大屏手机
- [ ] iPad (768px) - 平板竖屏
- [ ] iPad Pro (1024px) - 平板横屏
- [ ] 桌面 (1280px+) - 桌面端

## 反模式

- ❌ 不要固定宽度 (如 `width: 375px`)，用百分比或 flex
- ❌ 不要用 `px` 做字体大小，用 `rem` 或 `vw`
- ❌ 不要忽略安全区域 (iPhone 底部横条)
- ❌ 不要让点击目标小于 44px
- ❌ 不要在移动端隐藏关键操作，要适配而不是隐藏
