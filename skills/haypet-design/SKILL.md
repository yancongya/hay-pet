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
