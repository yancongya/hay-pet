# Miuix 返回与平台预测返回（2026-12-28）

本批解决普通设置页手势预览与原本全屏 DialogRoute 返回不一致。沿用 Flutter
Navigator，并不另造 Miuix/Kotlin 路由栈。主题的 Android 默认
PredictiveBackPageTransitionsBuilder（Flutter SDK 3.44.4）仍然由框架提供；
iOS/macOS/桌面保持框架对应转场。

## 路由与原生配置依据

- 实际已有 DEV APK：包名 `io.github.yancongya.heypet.dev`，由本地 Android
  SDK aapt2 核验 compileSdk=36、targetSdk=36；merged 和 packaged manifest
  均未设置 enableOnBackInvokedCallback=false。Android 16/target36 已默认
  启用预测返回，因此本批不修改 manifest、不重建原生包。
- 参考 [Android 16 行为变化](https://developer.android.com/about/versions/16/behavior-changes-16)、
  [Flutter 默认 Android 转场](https://docs.flutter.dev/release/breaking-changes/default-android-page-transition)；
  以及固定 Miuix upstream `11f6898ce364ff38a8b5f4bfb0e0c3a66094aa06`
  的 `miuix-nav/.../gesture/PredictiveBackHandler.kt` 和 `NavPredictiveBackDriver.kt`。
  采用顶层弹层优先、手指跟随、取消不导航、提交只 pop 一次的语义，不复制源码。
  Android 13/14 等旧系统实际设备预览仍需另行验证。

## 本批实现

- 记录新增和明细编辑由 `RecordFormDialog.show` 统一 push 正常 MaterialPageRoute。
  不再用覆盖整个页面的 DialogRoute 假装页面。取消/保存仍是既有交互；
  PopScope 仅在保存、附件处理或内嵌分类详情打开时阻止 page-level pop。
  提交 Back 先关闭内嵌详情，保留控制器与媒体 lease；再次 Back 才退出编辑。
  重量编辑无独立内嵌遮罩时可直接预测返回。真正 pop 后清理 recordFormProvider，
  取消预测手势不清理，不重复退出，不冒充写入成功。
- 相册全屏不透明预览采用正常 MaterialPageRoute；底栏不随页面显示，
  黑色背景、透明状态/导航系统栏与浅色图标保持，底图身份与媒体操作不变。
  系统 pop 后异步媒体操作结束不能再次 pop 下一层页面。
- 年度故事为正常页面路由（不再 fullscreenDialog），允许前一页面参与返回。
- 真正临时弹层（透明附件查看、报告打印、日期/时间、轮盘/菜单、确认）
  仍用 DialogRoute/BottomSheetRoute；返回先处理当前弹层，避免误退出父页。
- 首页 IndexedStack 是主导航兄弟 Tab，不建立第二套路由。
  从非首页提交 Back 先回首页而保留 Tab 状态，首页再次 Back 遵循平台退出行为。
  不伪造 Tab 滑动预览，也不修改中间新增按钮的既有行为。

## 验收与边界

- 隔离候选：`output/qa-runtime/miuix-back-20261228/candidate/flutter`，
  独立源码副本、SQLite 内存数据库、无真实账号、主仓库构建锁不共享。
- 5/5 新增 `test/miuix_back_navigation_test.dart`：真实 Flutter 平台通道
  flutter/backgesture start/update/cancel/commit，保留未提交编辑与 lease、
  提交一次清理，内嵌详情/忙态优先、显式取消、主 Tab 返回、相册嵌套确认取消与
  手势退出。候选第一次组合 18 项既有记录编辑测试通过，新增测试夹具因 debug
  平台变量与故意持续旋转的 busy 进度导致 5 项失败；修正夹具后新 5 项全绿。
- 实际主树相关源与测试 7 个文件 Flutter analyze 无问题。最终全量回归由原
  `scripts/test-full.py` 执行，不能将隔离测试写成真机滑动已验证。
