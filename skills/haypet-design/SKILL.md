---
name: haypet-design
description: Hay!Pet Web 视觉治理。修改 Sketch 产品风格、设计 Token、组件外观、主题或动效时使用；复用实际组件，保留独立报告设计，响应式布局和触摸目标交给 haypet-mobile。
---

# Hay!Pet 视觉设计

## 职责与入口

本 Skill 负责 Web 的视觉身份、Token、主题和动效，不提供复制粘贴组件模板。
开发与验收遵循 [development-standards](../../docs/development-standards.md)；
按 [Skills 路由](../README.md) 仅加载相关能力：

- 响应式布局、安全区和触摸目标：[haypet-mobile](../haypet-mobile/SKILL.md)。
- Flutter / MD3：[haypet-flutter](../haypet-flutter/SKILL.md)、[开发指南](../../docs/flutter/DEVELOPMENT_GUIDE.md)。
- 明确的 BeeCount 对齐：[beecount-align](../beecount-align/SKILL.md) 和对应功能契约。
- 完成声明与浏览器证据：[haypet-check](../haypet-check/SKILL.md)。

## 实际设计来源

先读调用方和现有组件接口，再调整其所属样式；以下是源码入口，不是每次都要修改的清单。

| 范围 | 现有来源 |
| --- | --- |
| 语义颜色、字体、Sketch 边框/圆角/阴影、动效变量 | [tokens.css](../../frontend/src/styles/tokens.css) |
| 全局样式、Ant Design 覆盖、公共动画 | [global.css](../../frontend/src/styles/global.css) |
| 主题与语言状态、根主题应用 | [settings.ts](../../frontend/src/stores/settings.ts)、[App.vue](../../frontend/src/App.vue) |
| 摘要与图表 | [StatsGrid.vue](../../frontend/src/components/common/StatsGrid.vue)、[StatsCard.vue](../../frontend/src/components/common/StatsCard.vue)、[ChartCard.vue](../../frontend/src/components/common/ChartCard.vue) |
| 记录行、列表和空状态 | [RecordRow.vue](../../frontend/src/components/common/RecordRow.vue)、[RecordList.vue](../../frontend/src/components/common/RecordList.vue)、[EmptyState.vue](../../frontend/src/components/common/EmptyState.vue) |
| 时间范围、日期导航、筛选与视图切换 | [TimeScopeSelector.vue](../../frontend/src/components/common/TimeScopeSelector.vue)、[DateNavigator.vue](../../frontend/src/components/common/DateNavigator.vue)、[FilterTags.vue](../../frontend/src/components/common/FilterTags.vue)、[ViewToggle.vue](../../frontend/src/components/common/ViewToggle.vue) |
| 日期与日期时间输入 | [DatePickerInput.vue](../../frontend/src/components/common/DatePickerInput.vue)、[DateTimePickerInput.vue](../../frontend/src/components/common/DateTimePickerInput.vue) |
| 记录表单、业务提示与确认流程 | [RecordForm.vue](../../frontend/src/components/record/RecordForm.vue)、[DetailsView.vue](../../frontend/src/views/DetailsView.vue)，复用现有 Ant Design `message` / `Modal.confirm` |
| 登录/注册的主题与语言入口 | [LoginView.vue](../../frontend/src/views/LoginView.vue) |

日期输入保留现有封装、字段格式和本地化；不要按旧规则将现有日期组件全部替换成原生 input，
也不要另建平行选择器。按钮、Tab、提示和弹窗同样以当前调用方为准，不复制 Skill 中的假组件。

## 产品身份与边界

- 保留温暖、可爱、克制的 Sketch 身份：不规则圆角、手绘边框、柔和或偏移阴影及手写标题。不要借治理任务改造成另一套视觉语言。
- 常规界面复用语义 Token；标题/标签与正文分别按现有用途选择 `--font-handwrite` 和 `--font-family`，不强制所有文本使用手写字体。
- 字号使用现有固定尺寸 Token、固定 `px` 或 `rem`；不使用 `vw`、`vmin` 或含视口单位的 `clamp()` 缩放字体。空间不足先调整布局和换行。
- `--border-sketch` 系列是常规组件默认风格，不是全站只能实线的禁令。报告票据的虚线、点线、撕边、打孔及 doodle 装饰由对应设计拥有，不能批量改成普通卡片。
- 既有图标和素材继续复用；新工具按钮优先使用项目现有图标库和可访问名称，不因规范整理替换整套资源。
- 桌面精细指针下，紧凑控件的可见图标或边框可以较小；可见尺寸不等于命中区域。粗指针的实际点击区域按 [移动端规则](../haypet-mobile/SKILL.md) 验证。
- 不再强制小按钮设置 `min-height: auto !important`，也不新增全局 `!important` 尺寸补丁。现有全局覆盖是待核对的实现，不是新组件模板；仅在获准范围内定位具体级联冲突。

## 独立报告设计

| 表面 | 自有设计与流程 |
| --- | --- |
| 洞察打印/分享报告 | [InsightReportPrintDialog.vue](../../frontend/src/components/share/InsightReportPrintDialog.vue)：花费票据、体重健康报告、事件笔记保持各自排版；保留打印动画、滚动、二维码/条码、下载、复制链接和系统分享 |
| 单项报告页面 | [ReportDetailView.vue](../../frontend/src/views/ReportDetailView.vue)、[report-poster.css](../../frontend/src/styles/report-poster.css)：保留各报告类型和图片导出路径 |
| 互动年报 | [AnnualReportView.vue](../../frontend/src/views/AnnualReportView.vue)、[YearPickerDialog.vue](../../frontend/src/components/report/YearPickerDialog.vue)、[ShareDialog.vue](../../frontend/src/components/share/ShareDialog.vue)、[report-doodles](../../frontend/public/report-doodles/)：保留年份选择、翻页/滑动/键盘导航、doodle 视觉和分享 |

报告专用纸张、墨色、字体和装饰可以保留局部变量/样式，不强行映射成普通页面主题。
暗色模式检查要区分外层操作界面与有意保持纸色的报告内容；两者都须可读，导出不能被主题污染。
不要因局部样式清理合并报告设计、删掉装饰或改变交互流程。

## 状态与动效

- 保留适合当前组件的交互反馈，不要求每张卡片、每行、每个图标统一平移、旋转或缩放；纯展示内容不伪装成按钮。
- 悬停增强仅适用于可悬停的精细指针，例如 `(hover: hover) and (pointer: fine)`。触摸、键盘焦点、按下和禁用状态不能依赖 hover。
- 普通过渡复用动效 Token，优先动画 `transform` / `opacity`；报告专属时序在报告组件维护，不全局覆盖。
- 保留 `prefers-reduced-motion: reduce` 分支，检查公共动画和组件自有动画；关闭动效后仍能看见最终内容并执行所有操作。

## 主题与验证

主题/语言通过现有 settings store 与 App 根层应用；保留登录、注册和应用内已有切换入口，
不为每个页面复制一套状态或工具栏。检查明暗主题下背景、边框、文字、占位符、图标、焦点及弹出层。
优先使用组件 props 和 Token；确需覆盖子组件内部时，限定所属容器并使用 Vue `:deep()`，不写宽泛全局覆盖。

按 [脚本目录](../../scripts/README.md) 选择相关检查，并按 [haypet-check](../haypet-check/SKILL.md)
检查真实账号下的正常、加载、空、失败、禁用状态，以及明暗主题、中英文、减少动态效果和移动端布局。
文档治理不等于 UI 已通过；组件和浏览器证据按实际执行范围报告，demo 仅用于明确的视觉 fallback。
