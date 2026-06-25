# Hay!Pet 设计一致性规则

本文件定义设计系统强制规则，供 AI 代理在代码审查和开发时遵守。

## 强制规则

### 1. 边框规则

```css
/* ✅ 正确 */
border: 2px solid var(--color-border);
border: 1.5px solid var(--color-border);  /* 细边框 */
border: 2px solid var(--color-primary);   /* 强调边框 */

/* ❌ 禁止 */
border: 2px dashed var(--color-border);
border: 2px dotted var(--color-border);
border: 3px dashed var(--color-primary-border);
```

**执行标准：**
- 所有边框必须使用 `solid` 实线
- 禁止使用 `dashed` 虚线或 `dotted` 点线
- 默认边框宽度：`2px`
- 细边框：`1.5px`

### 2. 悬停效果规则

#### 卡片类组件

```css
/* 必须使用 translateY(-2px) */
.card:hover {
  transform: translateY(-2px);
  box-shadow: var(--sketch-shadow-lg);
}
```

#### 行类组件

```css
/* 必须使用 translateX(2px) */
.row:hover {
  transform: translateX(2px);
  box-shadow: var(--sketch-shadow-lg);
}
```

#### 图标动画

```css
/* 必须使用 scale(1.08) rotate(-5deg) */
.icon:hover {
  transform: scale(1.08) rotate(-5deg);
}
```

#### 按钮反馈

```css
/* 必须使用 scale(0.97) */
.button:active {
  transform: scale(0.97);
}
```

### 3. Token 使用规则

#### 颜色

```css
/* ✅ 正确：使用 Token */
color: var(--color-text);
background: var(--color-primary);
border-color: var(--color-border);

/* ❌ 禁止：硬编码颜色 */
color: #2d3436;
background: #ff8c42;
border-color: #f0ebe3;
```

#### 圆角

```css
/* ✅ 正确：使用 Token */
border-radius: var(--sketch-radius);
border-radius: var(--sketch-radius-sm);
border-radius: var(--sketch-radius-lg);

/* ❌ 禁止：硬编码圆角 */
border-radius: 14px 10px 16px 12px;
border-radius: 10px;
```

#### 阴影

```css
/* ✅ 正确：使用 Token */
box-shadow: var(--sketch-shadow);
box-shadow: var(--sketch-shadow-lg);

/* ❌ 禁止：硬编码阴影 */
box-shadow: 2px 2px 0 rgba(255, 140, 66, 0.12);
```

#### 字体

```css
/* ✅ 正确：使用 Token */
font-family: var(--font-handwrite);

/* ❌ 禁止：硬编码字体 */
font-family: 'ZCOOL KuaiLe', cursive;
```

### 4. 动画规则

#### 持续时间

```css
/* ✅ 正确：使用 Token */
transition: all var(--duration-fast) var(--ease-bounce);
transition: all var(--duration-normal) var(--ease-out);

/* ❌ 禁止：硬编码时间 */
transition: all 0.2s ease;
transition: all 0.3s cubic-bezier(0.68, -0.55, 0.265, 1.55);
```

#### 性能优化

```css
/* ✅ 推荐：只动画 transform 和 opacity */
transition: transform 0.3s ease, opacity 0.3s ease;

/* ⚠️ 避免：动画 width, height, margin 等 */
transition: width 0.3s ease;  /* 性能差 */
```

### 5. 按钮尺寸规则

```css
/* ✅ 正确：主要 CTA 按钮保留 min-height */
.ant-btn,
.tx-btn,
.mobile-nav-btn,
.primary-btn {
  min-height: var(--touch-target-min);
}

/* ✅ 正确：小型按钮必须设 min-height: auto */
.action-btn,
.icon-cell,
.tx-tab,
.tx-cat,
.tx-close,
.remove-btn,
.month-nav-btn,
.month-today-btn,
.nav-btn,
.today-btn {
  min-height: auto !important;
}

/* ❌ 禁止：不对小型按钮取消 min-height */
/* 全局 button { min-height: 44px } 会导致小型按钮拉伸为圆点 */
```

**执行标准：**
- `global.css` 中精确匹配主要 CTA 按钮的 `min-height`
- 所有小型按钮（图标按钮、导航按钮、操作按钮）必须设 `min-height: auto !important`
- 每个组件的 `<style scoped>` 中给小型按钮加 `min-height: auto !important` 覆盖全局

## 检查清单

### 代码审查时检查

- [ ] 所有边框使用 `solid` 实线
- [ ] 所有悬停效果符合组件类型标准
- [ ] 所有颜色使用 Token
- [ ] 所有圆角使用 Token
- [ ] 所有阴影使用 Token
- [ ] 所有字体使用 Token
- [ ] 所有动画时间使用 Token
- [ ] 所有小型按钮设 `min-height: auto !important`
- [ ] 无硬编码样式值
- [ ] 无 `!important` 滥用（仅用于 min-height 覆盖）
- [ ] 动画符合性能标准

### 新组件开发检查

- [ ] 继承全局设计风格
- [ ] 使用正确的组件模式（卡片/行/按钮）
- [ ] 添加适当的悬停效果
- [ ] 添加点击反馈
- [ ] 使用响应式设计

## 组件分类

### 卡片类组件

**特征：**
- 使用 `sketch-radius` 圆角
- 使用 `sketch-shadow` 阴影
- 悬停时 `translateY(-2px)`

**示例：**
- StatsCard
- ChartCard
- PetCard

### 行类组件

**特征：**
- 使用 `sketch-radius` 圆角
- 使用 `sketch-shadow` 阴影
- 悬停时 `translateX(2px)`

**示例：**
- RecordRow
- ListItem

### 按钮类组件

**特征：**
- 使用 `sketch-radius-sm` 圆角
- 使用 `sketch-shadow` 阴影
- 点击时 `scale(0.97)`

**示例：**
- 主按钮
- 次按钮
- 图标按钮

## 反模式

### 禁止行为

- ❌ 使用虚线边框 `dashed`
- ❌ 使用点线边框 `dotted`
- ❌ 硬编码颜色值
- ❌ 硬编码圆角值
- ❌ 硬编码阴影值
- ❌ 硬编码字体名称
- ❌ 硬编码动画时间
- ❌ 在移动端隐藏关键操作
- ❌ 使用内联样式定义复杂动画

### 常见错误

```css
/* 错误 1：虚线边框 */
border: 2px dashed var(--color-border);

/* 错误 2：硬编码颜色 */
background: #ff8c42;

/* 错误 3：硬编码圆角 */
border-radius: 14px 10px 16px 12px;

/* 错误 4：硬编码阴影 */
box-shadow: 2px 2px 0 rgba(255, 140, 66, 0.12);

/* 错误 5：硬编码动画 */
transition: all 0.3s cubic-bezier(0.68, -0.55, 0.265, 1.55);
```

## 修正方法

### 虚线边框修正

```css
/* 修正前 */
border: 2px dashed var(--color-border);

/* 修正后 */
border: 2px solid var(--color-border);
```

### 硬编码颜色修正

```css
/* 修正前 */
background: #ff8c42;

/* 修正后 */
background: var(--color-primary);
```

### 硬编码圆角修正

```css
/* 修正前 */
border-radius: 14px 10px 16px 12px;

/* 修正后 */
border-radius: var(--sketch-radius);
```

## 参考资源

- `skills/haypet-design/SKILL.md` - 完整设计规范
- `frontend/src/styles/tokens.css` - 设计 Token 定义
- `frontend/src/styles/global.css` - 全局样式
