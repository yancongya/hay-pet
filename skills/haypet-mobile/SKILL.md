---
name: haypet-mobile
description: Hay!Pet Vue Web 响应式与触摸适配。处理布局、滚动、安全区、粗指针点击区域和移动端可用性；视觉身份、主题及动效由 haypet-design 维护，不扩展为全站重设计或 Flutter 规范。
---

# Hay!Pet Web 移动端适配

## 职责与入口

本 Skill 负责响应式布局、触摸区域、滚动和安全区，不复制组件样式模板。
视觉、字体、明暗主题及动效规则见 [haypet-design](../haypet-design/SKILL.md)；
数据与验收遵循 [development-standards](../../docs/development-standards.md)。
Flutter 工作使用 [haypet-flutter](../haypet-flutter/SKILL.md)，不套用 Web CSS。

## 从实际组件定位

| 范围 | 现有来源 |
| --- | --- |
| 外壳、滚动区、头部与底部导航 | [AppShell.vue](../../frontend/src/components/layout/AppShell.vue)、[AppHeader.vue](../../frontend/src/components/layout/AppHeader.vue)、[MobileBottomNav.vue](../../frontend/src/components/layout/MobileBottomNav.vue) |
| 设置子页返回与内容布局 | [SettingsPageLayout.vue](../../frontend/src/components/layout/SettingsPageLayout.vue) |
| 首页/档案摘要布局 | [HomeView.vue](../../frontend/src/views/HomeView.vue)、[PetProfileView.vue](../../frontend/src/views/PetProfileView.vue)、[StatsGrid.vue](../../frontend/src/components/common/StatsGrid.vue)、[StatsCard.vue](../../frontend/src/components/common/StatsCard.vue) |
| 明细筛选、列表及记录操作 | [DetailsView.vue](../../frontend/src/views/DetailsView.vue)、[RecordList.vue](../../frontend/src/components/common/RecordList.vue)、[RecordRow.vue](../../frontend/src/components/common/RecordRow.vue)、[TimeScopeSelector.vue](../../frontend/src/components/common/TimeScopeSelector.vue) |
| 表单与媒体预览 | [RecordForm.vue](../../frontend/src/components/record/RecordForm.vue)、[PhotosView.vue](../../frontend/src/views/PhotosView.vue) |
| 断点、触摸与安全区变量 | [tokens.css](../../frontend/src/styles/tokens.css)；同时核对 [global.css](../../frontend/src/styles/global.css) 和所属组件的实际媒体查询 |
| 长列表与图片加载 | [useInfiniteScroll.ts](../../frontend/src/composables/useInfiniteScroll.ts)、[LazyImage.vue](../../frontend/src/components/photo/LazyImage.vue)、[PhotoTimeline.vue](../../frontend/src/components/photo/PhotoTimeline.vue)、[PhotoWaterfall.vue](../../frontend/src/components/photo/PhotoWaterfall.vue) |

读取现有调用关系，保留导航、宠物切换、新增记录、AI 覆盖层、返回及弹窗流程。
不按旧示意图强制新增汉堡菜单/侧栏、固定入口数量，或重建已有外壳。

## 触摸目标

这里维护命中区域规则；桌面紧凑外观与触摸可用性不是互斥要求。

- 精细指针下，可见图标/边框允许紧凑；粗指针下，实际交互元素的命中区域两个方向都至少为 **44px**，复用 `--touch-target-min`。
- 在所属组件通过 padding 或可交互外层 wrapper 扩大区域，内部 glyph/frame 可保持原尺寸。wrapper 承担按钮/链接语义、焦点与点击，不嵌套交互元素，也不把装饰节点当作按钮。
- 扩大后的区域必须占有布局空间并与相邻控件分离；不要用负边距、绝对定位透明覆盖或越界伪元素制造重叠热区。弹窗、导航和滚动容器不能裁掉命中区域。
- 按指针能力适配，例如 `(pointer: coarse)`；混合输入设备也要检查触摸，不仅按视口宽度判断。hover 只能是增强，关键操作必须可直接触摸和键盘访问。
- 不给所有按钮统一取消最小高度，也不新增全局 `!important` 修复。检查现有全局覆盖与组件 computed styles；局部调整只能在获准范围内进行。
- 验证实际边界、中心及四边点击归属、焦点和相邻项，不以声明了 Token 或图标看起来够大作为通过证据。

## 布局与滚动

- 沿用所属组件的断点和 Token 语义，核对 JS 判断与 CSS 可见性是否一致；不要维护另一张脱离实际实现的强制断点表。
- 页面容器使用有上下限的流式宽度、Flex/Grid 和可换行内容，避免固定手机宽度。固定格式媒体和报告保留其比例及独立布局，不当作普通流式表单重排。
- 字体沿用设计 Skill 的固定尺寸或 `rem`，不用 `vw` 等视口单位缩字来掩盖溢出。检查长名称、中英文、数值/单位和按钮文本，不截掉关键操作文案。
- 核对 AppShell、头部、底部导航与当前滚动容器；安全区留白只在正确层计算，防止重复 padding 或内容被导航覆盖。
- 检查软键盘、横竖屏、sticky 控件和弹出层；打开/关闭表单或 AI 覆盖层后，滚动与导航状态应正确恢复。
- 记录编辑、删除、筛选等关键操作不能只在 hover 时出现。手势保留清晰的点击替代入口，不因适配新增整套滑动删除机制。
- 报告沿用 [设计 Skill 的独立报告入口](../haypet-design/SKILL.md)：检查翻页/滑动、关闭、打印/滚动、分享/导出，不因小屏去掉票据、打孔或 doodle 风格。
- 性能问题先复用实际图片懒加载和列表分页；搜索只在确有高频开销时使用现有防抖能力。不为文档示例安装虚拟列表、添加未注册的 `v-lazy`，或重写分页状态。

## 验证

按 [haypet-check](../haypet-check/SKILL.md) 与 [脚本目录](../../scripts/README.md) 记录证据。
开发与验收默认真实后端账号；demo 只能证明标记过的视觉 fallback，不是持久化或同步通过。

- 常用检查宽度：375px、390px、430px、768px、1024px、1280px 及以上；另查实际断点两侧与横屏，不把宽度标签当作真实设备证据。
- 覆盖页面全部区域和展开状态，而非只看首屏：滚动末尾、键盘打开、筛选、弹窗、菜单、空/加载/错误状态。
- 分别检查明暗主题、中英文和减少动态效果；沿用设计 Skill 的报告纸张例外，不强制把导出内容染成暗色。
- 检查可见尺寸与命中尺寸、热区是否重叠、水平 overflow、遮挡、裁切、焦点与实际点击对象。
- 报告截图必须实际查看；记录 viewport、指针模式、主题、动作与结果。浏览器触摸模拟不等于真机通过。
- 只报告本轮实际执行的检查；治理文档更新不要求或授权批量改动组件。
