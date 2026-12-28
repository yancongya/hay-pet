# 新增记录横向拖动切换（2026-12-28）

## 行为

新增记录页面的体重 / 花费 / 事件沿同一顺序左右拖动，顶部 Tab 及未被控件占用的内容区均可触发。拖动期间当前内容按方向产生轻微位移、取消时恢复；释放后达到距离或速度阈值才切换一个相邻 Tab，首尾不环绕。选择 Tab 仍可点击，遵循系统减少动画设置。

沿用原有 `_switchType` 和唯一编辑页面、controller、草稿媒体 lease。体重/花费数字分别保留，原有共享备注、日期和附件行为不改变，不因拖动重新写入、同步、提交或释放草稿。不同时挂载多个输入表单。历史记录编辑始终锁定类型；保存、附件处理中不允许切换。

使用 Flutter 水平手势识别器，触点位于系统边缘（最少 24dp，且尊重系统 gestureInsets）、输入框、附件和日期、数字键盘、任务周期控件内部不参与父级横拖识别。日期选择器/媒体查看器为实际临时路由；内嵌分类详情打开时正文横拖禁用，底层纵向列表滚动不抢夺。已接受的拖动若收到 PointerCancel 仍不得提交切换。保留此前真实页面预测返回行为。

## 检查

- `flutter/test/record_tab_swipe_test.dart` 新增 6 项实际 widget 交互：实时位移及取消、
  双向相邻/边界、独立金额重量和共享备注、输入/附件/日期/系统边缘保护、
  编辑和附件忙态锁、320dp 2x 字体下横向切换及分类纵向滚动。
- 主工作区合并后运行三文件：
  `record_tab_swipe_test.dart`、`record_form_dialog_contract_test.dart`、
  `miuix_back_navigation_test.dart`，29/29 全通过。
- 源码与新测试定向静态分析无问题、git diff --check 通过。
- 证据：`output/qa-runtime/record-tab-swipe-20261228/focused-tests-first.log`、
  `final-evidence.json`。实测渲染通过 widget 中 Transform 位移与选中状态断言，
  本批未截取独立视觉截图，未在实体手机执行或构建 APK。
