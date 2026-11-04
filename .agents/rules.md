# Hay!Pet 设计规则入口

本文件只做路由，不维护第二套样式政策。开发和验收规则以
`AGENTS.md`、`docs/development-standards.md` 为准；规范优先级见
`docs/repository-governance.md`，专项 Skill 选择见 `skills/README.md`。

## 按任务读取

| 任务 | 规范或实现来源 |
| --- | --- |
| Web 视觉、组件风格、主题和动画 | `skills/haypet-design/SKILL.md` |
| Web 响应式、触摸目标和安全区 | `skills/haypet-mobile/SKILL.md` |
| 颜色、字体、圆角、阴影和动效变量 | `frontend/src/styles/tokens.css` |
| 全局样式、组件库覆盖和减少动态效果 | `frontend/src/styles/global.css` |
| Flutter / MD3 页面 | `skills/haypet-flutter/SKILL.md`、`docs/flutter/DEVELOPMENT_GUIDE.md` 和对应功能契约 |
| 视觉、交互和完成声明 | `skills/haypet-check/SKILL.md` |

只加载本次任务需要的 Skill。Web CSS 规则不直接套用到 Flutter。

## 保留的设计意图

- 复用现有组件和语义 Token，避免在页面中复制颜色、字体、圆角、阴影或动画常量。
- 保持组件风格、明暗主题和交互反馈一致；具体边框、动效及尺寸规则只在上述来源维护。
- 移动端保留关键操作，检查安全区、文本溢出和触摸区域；不要只依赖悬停才能操作。
- 小型按钮同时检查视觉尺寸和触摸区域，避免被全局最小高度拉伸；具体尺寸及覆盖方式在设计/移动端 Skill 和全局样式中维护。
- 动画优先使用 `transform` / `opacity`，保留减少动态效果支持，避免无必要的布局抖动。

发现 Skill、Token 与实际组件不一致时，定位并报告具体来源，在获准范围内修正其所属规范；不要在本文件新增覆盖规则。
