---
name: haypet-design
description: Hay!Pet 2.0 设计系统技能。定义统一的设计Token、组件模式、悬停效果、动画标准。当用户要修改UI样式、添加动画效果、调整设计Token、统一组件风格时使用。触发关键词："设计规范"、"样式统一"、"动画效果"、"悬停效果"、"design system"。
---

# Hay!Pet 设计系统技能

## 设计原则

**手绘风格 (Sketch Style)**：温暖、可爱、有趣的手绘视觉风格，使用不规则圆角、柔和阴影、手写字体。

## 核心规则

### 1. 边框规则 - 必须遵守

```css
/* ✅ 正确：始终使用实线边框 */
border: 2px solid var(--color-border);

/* ❌ 错误：禁止使用虚线 */
border: 2px dashed var(--color-border);  /* 禁止 */
border: 2px dotted var(--color-border);  /* 禁止 */
```

**规则说明：**
- 所有边框必须使用 `solid` 实线
- 禁止使用 `dashed` 虚线或 `dotted` 点线
- 边框宽度：`2px`（默认）、`1.5px`（细边框）
- 边框颜色：`var(--color-border)` 或 `var(--color-primary)`（强调）

### 2. 悬停效果标准

#### 2.1 卡片类组件

```css
/* StatsCard, ChartCard, PetCard 等 */
.card:hover {
  transform: translateY(-2px);
  box-shadow: var(--sketch-shadow-lg);
  border-color: var(--color-primary);
}

.card:active {
  transform: translateY(-1px);
  box-shadow: var(--sketch-shadow);
}
```

#### 2.2 行类组件

```css
/* RecordRow, ListItem 等 */
.row:hover {
  transform: translateX(2px);
  box-shadow: var(--sketch-shadow-lg);
  border-color: var(--color-primary);
}

.row:active {
  transform: translateX(1px);
  box-shadow: var(--sketch-shadow);
}
```

#### 2.3 图标动画

```css
/* 图标本身 hover */
.icon-hover:hover {
  transform: scale(1.08) rotate(-5deg);
}

/* 父容器 hover 时图标动画 */
.parent:hover .icon-hover {
  transform: scale(1.08) rotate(-5deg);
}
```

#### 2.4 按钮反馈

```css
/* 所有按钮点击时 */
.ant-btn:active {
  transform: scale(0.97);
}
```

### 3. 动画标准

#### 3.1 持续时间

| 场景 | Token | 值 | 用途 |
|------|-------|-----|------|
| 快速 | `--duration-fast` | 0.2s | 按钮、输入框 |
| 正常 | `--duration-normal` | 0.3s | 卡片、行 |
| 慢速 | `--duration-slow` | 0.5s | 页面切换 |

#### 3.2 缓动函数

| Token | 值 | 用途 |
|-------|-----|------|
| `--ease-out` | `cubic-bezier(0.34, 1.56, 0.64, 1)` | 普通过渡 |
| `--ease-bounce` | `cubic-bezier(0.68, -0.55, 0.265, 1.55)` | 弹性效果 |

#### 3.3 标准动画

```css
/* 浮动动画 - 用于空状态图标 */
@keyframes float {
  0%, 100% { transform: translateY(0) rotate(0deg); }
  50% { transform: translateY(-6px) rotate(-2deg); }
}

/* 弹性进入 */
@keyframes bounceIn {
  0% { opacity: 0; transform: scale(0.8); }
  50% { transform: scale(1.05); }
  100% { opacity: 1; transform: scale(1); }
}

/* 脉动效果 */
@keyframes pulse {
  0%, 100% { transform: scale(1); }
  50% { transform: scale(1.05); }
}
```

### 4. Token 使用规范

#### 4.1 圆角

| Token | 值 | 用途 |
|-------|-----|------|
| `--sketch-radius` | `14px 10px 16px 12px` | 卡片、容器 |
| `--sketch-radius-sm` | `10px 8px 12px 10px` | 按钮、输入框、图标 |
| `--sketch-radius-lg` | `18px 14px 20px 16px` | 模态框、大卡片 |
| `--radius-full` | `9999px` | 圆形按钮、头像 |

#### 4.2 阴影

| Token | 值 | 用途 |
|-------|-----|------|
| `--sketch-shadow` | `2px 2px 0 rgba(255, 140, 66, 0.12)` | 默认阴影 |
| `--sketch-shadow-lg` | `2px 3px 0 rgba(255, 140, 66, 0.18)` | 悬停阴影 |

#### 4.3 字体

| Token | 用途 |
|-------|------|
| `--font-handwrite` | 手绘风格文本（标题、标签） |
| `--font-family` | 正文文本 |

#### 4.4 颜色

```css
/* 主要颜色 */
--color-primary: #ff8c42;        /* 主色 - 橙色 */
--color-primary-hover: #ffa366;  /* 主色悬停 */
--color-primary-bg: #fff5eb;     /* 主色背景 */

/* 辅助颜色 */
--color-secondary: #ff6b9d;      /* 粉色 */
--color-success: #7ec8a0;        /* 绿色 */
--color-warning: #ffb347;        /* 黄色 */
--color-error: #ff6b6b;          /* 红色 */

/* 中性颜色 */
--color-text: #2d3436;           /* 主文本 */
--color-text-secondary: #636e72; /* 次要文本 */
--color-border: #f0ebe3;         /* 边框 */
```

### 5. 日期/时间组件规范（对齐 BeeCount）

**规则：全部使用原生 HTML `<input>`，禁止引入日期选择库**

```css
/* ✅ 正确：原生 date/datetime-local input */
<input type="date" class="tx-date-input" />
<input type="datetime-local" class="tx-date-input" />

/* ❌ 禁止：第三方日期组件 */
<a-date-picker />           /* 禁止 */
<el-date-picker />          /* 禁止 */
<DatePicker />              /* 禁止 */
```

| 场景 | input type | 格式 |
|------|-----------|------|
| 记录日期时间 | `datetime-local` | `YYYY-MM-DDTHH:mm` |
| 出生日期 | `date` | `YYYY-MM-DD` |
| 开始饲养日期 | `date` | `YYYY-MM-DD` |
| 下次提醒日期 | `date` | `YYYY-MM-DD` |

**统一样式**（已在 global.css 定义）：
```css
input[type="date"],
input[type="datetime-local"] {
  width: 100%; height: 40px;
  padding: 6px 12px;
  border-radius: 10px;
  border: 1.5px solid var(--color-border);
  font-family: var(--font-handwrite);
}
```

### 6. 暗色模式适配规范 - 必须遵守

#### 6.1 核心原则

**所有页面和组件必须同时支持亮色/暗色模式，使用 CSS 变量而非硬编码颜色。**

#### 6.2 Scoped 样式穿透规则

Vue SFC 的 `<style scoped>` 无法直接影响子组件内部元素，必须使用 `:deep()` 穿透：

```vue
<style scoped>
/* ✅ 正确：使用 :deep() 穿透 Ant Design 组件 */
:deep(.ant-card-body) {
  color: var(--color-text);
}

:deep(.ant-input) {
  background: var(--color-bg);
  border-color: var(--color-border);
  color: var(--color-text);
}

:deep(.ant-input::placeholder) {
  color: var(--color-text-tertiary);
}

/* ❌ 错误：scoped 样式无法生效 */
.ant-card-body {
  color: var(--color-text);  /* 无效！ */
}
</style>
```

### 7. Material 3 / MD3 Alignment

When the Flutter client is updated toward Material 3, keep these rules:

- Use `ThemeData(useMaterial3: true)` with a single source of truth in `ColorScheme`.
- Prefer semantic tokens over per-widget hardcoded colors.
- Cards, sheets, menus, dialogs, buttons, and navigation controls must inherit the same surface, border, and radius system.
- MD3 styling must not erase BeeCount alignment. Keep layout density, tab order, and content hierarchy based on BeeCount, then express them with Flutter/MD3 widgets.
- Avoid mixing legacy M2 defaults with MD3 widgets in the same surface unless a transition is explicitly planned.
- For dashboard-style surfaces, keep panels restrained and readable; do not add decorative gradients or marketing-style whitespace.

### 8. Flutter Design Review Checklist

Before approving a Flutter visual change:

1. Confirm the page content hierarchy matches the corresponding BeeCount screen.
2. Confirm the page is not using stale mock layout as a proxy for final data.
3. Confirm the theme reads correctly in light and dark modes.
4. Confirm repeated taps on filter chips, tabs, or toggles produce the intended deselect behavior.
5. Confirm the page can still be scanned quickly on a phone viewport.
6. For details/timeline screens, confirm period controls stay visible, reflect the current scroll position, and do not hide continuous records behind hard month filters.

#### 6.3 暗色模式必须覆盖的属性

每个页面/组件必须为以下元素设置 CSS 变量：

| 元素 | 必须覆盖的属性 | 使用的 Token |
|------|--------------|-------------|
| 页面背景 | `background` | `var(--color-bg)` 或渐变 |
| 卡片容器 | `background`, `border-color`, `color` | `var(--color-bg-elevated)`, `var(--color-border)`, `var(--color-text)` |
| 输入框 | `background`, `border-color`, `color` | `var(--color-bg)`, `var(--color-border)`, `var(--color-text)` |
| 占位符文本 | `color` | `var(--color-text-tertiary)` |
| 图标前缀 | `color` | `var(--color-text-tertiary)` |
| 标签文本 | `color` | `var(--color-text-secondary)` |
| 主文本 | `color` | `var(--color-text)` |
| 次要文本 | `color` | `var(--color-text-secondary)` |
| 分隔符文本 | `color` | `var(--color-text-tertiary)` |

#### 6.4 暗色模式组件模板

```vue
<style scoped>
/* 页面容器 */
.page {
  background: var(--color-bg);
  color: var(--color-text);
}

/* 卡片 */
.card {
  background: var(--color-bg-elevated);
  border-color: var(--color-border);
  color: var(--color-text);
}

/* 穿透 Ant Design 组件 */
:deep(.ant-card-body) {
  color: var(--color-text);
}

:deep(.ant-tabs-tab) {
  color: var(--color-text-secondary);
}

:deep(.ant-tabs-tab-active .ant-tabs-tab-btn) {
  color: var(--color-primary);
}

:deep(.ant-form-item-label > label) {
  color: var(--color-text-secondary);
}

:deep(.ant-input),
:deep(.ant-input-affix-wrapper) {
  background: var(--color-bg);
  border-color: var(--color-border);
  color: var(--color-text);
}

:deep(.ant-input::placeholder) {
  color: var(--color-text-tertiary);
}

:deep(.ant-input-prefix) {
  color: var(--color-text-tertiary);
}

:deep(.ant-divider-inner-text) {
  color: var(--color-text-tertiary);
}
</style>
```

#### 6.5 独立页面工具栏规范

登录、注册等独立页面必须提供右上角工具栏，包含主题切换和语言切换按钮：

```vue
<script setup lang="ts">
import { useSettingsStore } from '@/stores/settings'
import { Sun, Moon, Monitor } from 'lucide-vue-next'

const settingsStore = useSettingsStore()
const themeIcons = { light: Sun, dark: Moon, system: Monitor }

function cycleTheme() {
  const order: Array<'light' | 'dark' | 'system'> = ['light', 'dark', 'system']
  const idx = order.indexOf(settingsStore.theme)
  settingsStore.setTheme(order[(idx + 1) % 3])
}

function toggleLanguage() {
  settingsStore.setLanguage(settingsStore.language === 'zh-CN' ? 'en' : 'zh-CN')
}
</script>

<template>
  <div class="page">
    <!-- 右上角工具栏 -->
    <div class="toolbar">
      <button class="toolbar-btn" @click="cycleTheme">
        <component :is="themeIcons[settingsStore.theme]" :size="18" />
      </button>
      <button class="toolbar-btn lang-btn" @click="toggleLanguage">
        {{ settingsStore.language === 'zh-CN' ? '中' : 'En' }}
      </button>
    </div>
    <!-- 页面内容 -->
  </div>
</template>

<style scoped>
.toolbar {
  position: absolute;
  top: 16px;
  right: 16px;
  display: flex;
  gap: 8px;
}

.toolbar-btn {
  width: 36px;
  height: 36px;
  min-height: 36px;
  border-radius: 50%;
  display: flex;
  align-items: center;
  justify-content: center;
  border: 1.5px solid var(--color-border);
  background: var(--color-bg-elevated);
  cursor: pointer;
  color: var(--color-text-secondary);
  transition: all 0.2s ease;
  padding: 0;
}

.toolbar-btn:hover {
  background: var(--color-primary-bg);
  color: var(--color-primary);
  border-color: var(--color-primary);
  transform: rotate(30deg);
}

.toolbar-btn.lang-btn {
  font-size: 13px;
  font-weight: 700;
  font-family: var(--font-handwrite);
  letter-spacing: -0.5px;
}

.toolbar-btn.lang-btn:hover {
  transform: scale(1.1);
}
</style>
```

#### 6.6 暗色模式检查清单

开发新页面/组件时必须检查：

- [ ] 页面根元素设置 `color: var(--color-text)`
- [ ] 卡片设置 `background: var(--color-bg-elevated)`
- [ ] 输入框设置 `background: var(--color-bg)` 和 `color: var(--color-text)`
- [ ] 占位符使用 `:deep(.ant-input::placeholder)` 设置 `color: var(--color-text-tertiary)`
- [ ] 图标前缀使用 `:deep(.ant-input-prefix)` 设置 `color: var(--color-text-tertiary)`
- [ ] 标签文本使用 `:deep(.ant-form-item-label > label)` 设置 `color: var(--color-text-secondary)`
- [ ] 独立页面包含右上角主题/语言切换工具栏
- [ ] 无硬编码颜色值（如 `#2d3436`、`white`）

## 组件模板

### 卡片组件模板

```vue
<template>
  <div class="custom-card" @click="handleClick">
    <slot />
  </div>
</template>

<style scoped>
.custom-card {
  background: var(--color-bg-elevated);
  border-radius: var(--sketch-radius);
  border: 2px solid var(--color-border);
  padding: var(--space-lg);
  box-shadow: var(--sketch-shadow);
  transition: all var(--duration-normal) var(--ease-bounce);
  font-family: var(--font-handwrite);
  cursor: pointer;
}

.custom-card:hover {
  transform: translateY(-2px);
  box-shadow: var(--sketch-shadow-lg);
  border-color: var(--color-primary);
}

.custom-card:active {
  transform: translateY(-1px);
  box-shadow: var(--sketch-shadow);
}
</style>
```

### 行组件模板

```vue
<template>
  <div class="list-row" @click="handleClick">
    <div class="row-icon">
      <slot name="icon" />
    </div>
    <div class="row-content">
      <slot name="content" />
    </div>
    <div class="row-actions">
      <slot name="actions" />
    </div>
  </div>
</template>

<style scoped>
.list-row {
  display: flex;
  align-items: center;
  gap: 14px;
  padding: 14px 16px;
  background: white;
  border-radius: var(--sketch-radius);
  border: 2px solid var(--color-border);
  transition: all var(--duration-normal) var(--ease-bounce);
  cursor: pointer;
  box-shadow: var(--sketch-shadow);
  font-family: var(--font-handwrite);
}

.list-row:hover {
  transform: translateX(2px);
  box-shadow: var(--sketch-shadow-lg);
  border-color: var(--color-primary);
}

.list-row:active {
  transform: translateX(1px);
  box-shadow: var(--sketch-shadow);
}

.row-icon {
  width: 48px;
  height: 48px;
  border-radius: var(--sketch-radius-sm);
  display: flex;
  align-items: center;
  justify-content: center;
  flex-shrink: 0;
  transition: transform var(--duration-fast) var(--ease-bounce);
}

.list-row:hover .row-icon {
  transform: scale(1.08) rotate(-5deg);
}
</style>
```

### 按钮组件模板

```vue
<template>
  <button
    class="sketch-btn"
    :class="[type, size]"
    @click="handleClick"
  >
    <slot />
  </button>
</template>

<style scoped>
.sketch-btn {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  gap: 8px;
  border-radius: var(--sketch-radius-sm);
  font-family: var(--font-handwrite);
  font-weight: 600;
  border: 2px solid var(--color-border);
  box-shadow: var(--sketch-shadow);
  transition: all var(--duration-fast) var(--ease-bounce);
  cursor: pointer;
  min-height: auto;
}

.sketch-btn:active {
  transform: scale(0.97);
  box-shadow: none;
}

.sketch-btn.primary {
  background: linear-gradient(135deg, var(--color-primary) 0%, var(--color-primary-hover) 100%);
  border-color: var(--color-primary-hover);
  color: white;
}

.sketch-btn.primary:hover {
  background: linear-gradient(135deg, var(--color-primary-hover) 0%, var(--color-primary) 100%);
  transform: translateY(-1px);
  box-shadow: var(--sketch-shadow-lg);
}

.sketch-btn.small {
  min-height: 32px;
  padding: 4px 12px;
  font-size: 14px;
}

.sketch-btn.medium {
  min-height: 40px;
  padding: 8px 16px;
  font-size: 16px;
}
</style>
```

### Tab 组件模板

```vue
<template>
  <div class="tx-tabs">
    <button
      v-for="tab in tabs"
      :key="tab.key"
      class="tx-tab"
      :class="{ active: activeTab === tab.key }"
      @click="emit('change', tab.key)"
    >
      <component :is="tab.icon" :size="15" />
      <span>{{ tab.label }}</span>
    </button>
  </div>
</template>

<style scoped>
.tx-tabs {
  display: flex;
  gap: 4px;
  padding: 12px 0 14px;
  border-bottom: 1px solid var(--color-border);
  margin-bottom: 16px;
}

.tx-tab {
  flex: 1;
  display: flex;
  align-items: center;
  justify-content: center;
  gap: 6px;
  padding: 8px;
  border-radius: 10px;
  font-size: 13px;
  font-weight: 600;
  color: var(--color-text-secondary);
  background: transparent;
  border: 1.5px solid transparent;
  cursor: pointer;
  transition: all var(--duration-fast) var(--ease-out);
  font-family: var(--font-handwrite);
  min-height: auto;
}

.tx-tab:hover:not(:disabled) {
  background: var(--color-bg);
  color: var(--color-text);
}

.tx-tab.active {
  background: var(--color-primary-bg);
  color: var(--color-primary);
  border-color: var(--color-primary-border);
}

.tx-tab:disabled {
  opacity: 0.4;
  cursor: not-allowed;
}
</style>
```

### Ghost 按钮组件模板

```vue
<template>
  <button
    class="btn-ghost"
    :title="tooltip"
    @click="handleClick"
  >
    <slot />
  </button>
</template>

<style scoped>
.btn-ghost {
  width: 30px;
  height: 30px;
  display: flex;
  align-items: center;
  justify-content: center;
  border-radius: 6px;
  border: 1.5px solid var(--color-border);
  background: transparent;
  color: var(--color-text-secondary);
  cursor: pointer;
  transition: all var(--duration-fast) var(--ease-out);
  min-height: auto;
}

.btn-ghost:hover {
  border-color: var(--color-primary);
  color: var(--color-primary);
  background: var(--color-primary-bg);
}

.btn-ghost:active {
  transform: scale(0.95);
}
</style>
```

### Toast 组件模板

```vue
<!-- 使用 message.success/error/warning API -->
message.success('已保存')
message.error('遇到了一点小问题')
```

### Dialog 组件模板

```vue
<!-- 使用 Modal.confirm API -->
<template>
  <div class="tx-dialog">
    <div class="tx-dialog-header">
      <span class="tx-dialog-title">{{ title }}</span>
      <button class="tx-close" @click="emit('close')">×</button>
    </div>
    <div class="tx-dialog-body">
      <slot />
    </div>
    <div class="tx-dialog-footer">
      <button class="btn-ghost" @click="emit('close')">再想想</button>
      <button class="sketch-btn primary" @click="emit('confirm')">好的</button>
    </div>
  </div>
</template>
```

## 检查清单

### 新组件开发检查

- [ ] 边框使用 `2px solid var(--color-border)`
- [ ] 圆角使用 `--sketch-radius` 系列
- [ ] 阴影使用 `--sketch-shadow` 系列
- [ ] 字体使用 `--font-handwrite`
- [ ] 悬停效果符合组件类型标准
- [ ] 点击反馈使用 `scale(0.97)`
- [ ] 过渡动画使用正确 token

### 暗色模式检查

- [ ] 页面根元素设置 `color: var(--color-text)`
- [ ] 卡片设置 `background: var(--color-bg-elevated)` + `border-color` + `color`
- [ ] 输入框使用 `:deep()` 穿透设置 `background`、`border-color`、`color`
- [ ] 占位符使用 `:deep(.ant-input::placeholder)` 设置颜色
- [ ] 图标前缀使用 `:deep(.ant-input-prefix)` 设置颜色
- [ ] 标签文本使用 `:deep(.ant-form-item-label > label)` 设置颜色
- [ ] 独立页面包含右上角主题/语言切换工具栏
- [ ] 所有颜色值使用 CSS 变量，无硬编码

### 样式审查检查

- [ ] 无硬编码颜色值
- [ ] 无硬编码圆角值
- [ ] 无虚线边框
- [ ] 无 `!important` 滥用
- [ ] 动画符合性能标准

## 反模式

- ❌ 禁止使用虚线边框 `dashed`
- ❌ 禁止使用点线边框 `dotted`
- ❌ 禁止硬编码颜色值（如 `#ff8c42`）
- ❌ 禁止硬编码圆角值（如 `14px`）
- ❌ 禁止使用内联样式定义动画
- ❌ 禁止在移动端隐藏关键操作
- ❌ 禁止小型按钮不设 `min-height: auto !important`（全局 44px 会导致拉伸）
- ❌ 禁止 scoped 样式直接设置子组件样式（必须使用 `:deep()`）
- ❌ 禁止输入框不设置暗色模式背景色（会导致暗色下文本不可见）
- ❌ 禁止独立页面不提供主题/语言切换入口
