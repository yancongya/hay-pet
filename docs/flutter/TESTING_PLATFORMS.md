# Web 与原生测试入口

## 工具分工

- 项目规范：`haypet-development` 路由到 `skills/haypet-check/SKILL.md`，以真实后端账号验收。
- Web / Flutter Web：复用 `scripts/smoke-sync-e2e.sh`，创建隔离数据库和临时账号。页面截图和 JSON 证据由 `scripts/audit-web-pages.mjs` 生成。
- Flutter 原生：SDK 自带 `integration_test`；入口 `flutter/integration_test/app_navigation_test.dart`。目前只覆盖真实启动、插件初始化、访客登录与注册入口，不代表原生登录持久化、同步或后台播放通过。
- Dart/Flutter MCP：`dart mcp-server`，辅助代码分析和运行测试；它不提供手机模拟器，也不能替代原生验收。当前 SDK 已支持此命令。
- 官方技能可按需参考 `flutter-add-integration-test`、`flutter-add-widget-test`、`flutter-fix-layout-issues`。保持项目技能为入口，不批量安装重复规范。
- 系统弹窗、权限、通知自动化可进一步评估 Patrol；当前尚未接入或验证，不引入第二套测试框架作为前置条件。

## 固定命令

```bash
# 仓库根目录；不启动模拟器即可检查原生配置
python3 scripts/check-native-config.py

# 完整已有回归 + 真实账号浏览器旅程 + 明暗主题布局巡检
HAYPET_RUN_WEB_SMOKE=1 HAYPET_RUN_AUTH_JOURNEY=1 \
  HAYPET_UI_AUDIT_DIR="output/playwright/$(date +%Y%m%d-%H%M%S)" \
  bash scripts/smoke-sync-e2e.sh

# 先用 flutter devices 获取已启动的原生设备 ID；只使用专用测试模拟器
bash scripts/test-native.sh emulator-5554
# iOS 同一命令，参数替换成 Simulator UUID
```

端口已占用时通过 `HAYPET_WEB_PORT_A/B`、`HAYPET_API_PORT`、`HAYPET_VUE_PORT` 指定独立端口。

## 当前机器前置条件（2026-11-03 复查）

`flutter doctor -v`：Flutter 3.41.5 / Dart 3.11.3。

- iOS：完整 Xcode 未安装，`simctl` 不可用，CocoaPods 缺失；需要安装 Xcode、iOS Simulator runtime 并完成 Xcode 初始化。
- Android：已有 SDK 36、JDK 17，但没有 emulator/system image/AVD，部分 SDK licenses 未接受。需安装与 Apple Silicon 对应的 ARM64 系统镜像并创建 AVD。
- `flutter emulators` 无可用模拟器，未连接手机。不能将 Flutter Web 的截图记作 iOS/Android 通过。
- 连接本机后端：Android Emulator 通常使用 `10.0.2.2`，iOS Simulator 通常可用 `127.0.0.1`。HTTP 调试配置应限定在调试构建，发布环境使用 HTTPS。

## 必须保留的验收边界

页面遍历只验证首屏进入、渲染、布局及运行时异常。普通账号被拒绝进入成员管理时，单独记为权限跳转检查，不算成员页渲染通过。内部滚动容器下方的内容还需滚动检查；仍需分别验证创建、编辑、删除、刷新、退出重登和两端同一字段。截图需人工检查文本与视觉语义，不因页面尺寸断言通过就标记视觉完整。

相机、真实麦克风、蓝牙/音频焦点、锁屏、Doze、进程被杀、重启后的定时任务、精确闹钟权限需原生验证；部分项目最终仍需真机。iOS 不应被描述为支持 Android AlarmManager 的同等后台定时唤醒行为。

现有同步旅程保留协议测试用的浏览器 API 写入，同时新增 Flutter 登录 UI、双端记录表单及文件选择器旅程。必须逐段说明证据，不能将 API 播种等同于 Flutter 表单操作。以 [当前验收记录](../verification/2026-11-03-regression.md) 和当轮 `journey-summary.json` 为准；脚本中新增步骤不代表已经执行通过。记录 AI 的 `real_local` 模式，不能称为外部 AI 服务验证。

## 官方资料

- https://docs.flutter.dev/testing/integration-tests
- https://docs.flutter.dev/ai/mcp-server
- https://github.com/flutter/agent-plugins/tree/main/skills
- https://patrol.leancode.co/
- https://docs.flutter.dev/platform-integration/ios/setup
- https://docs.flutter.dev/platform-integration/android/setup

## 2026-12-28 Windows 实际验收与实体设备接续

- 当前 Windows Flutter 3.44.4；已在隔离 Linux 容器执行真实 API/双 Web 旅程和 Windows 权限限制的原样补验，最新稳定全量回执见 `output/playwright/qa-full-stable-20261228/qa-report.json`。浏览器完整长旅程单独记录，不能混算物理验收。
- 已签名 Android 2.0.0+1 候选实际 x86 模拟器验收成功，`qa-android-pet-tools-r7-20261228/result.json`；包名 `io.github.yancongya.heypet`，候选 SHA256 `06e5f6f542bf00c3f710b3067857cf91a419c4f8fa5ed0df28ea665f314b056a`。验证了三种模式、宠物专属工具入口、导航、多个服务器地址和重启持久化；没有发布/远程热更新证明。
- 实体手机连接后先运行 `adb devices -l`，只读核对实际设备 ABI、SDK、目标包安装/版本及签名。必须排除模拟器；签名候选与 manifest 哈希一致。已有数据或旧签名时，不卸载、不清数据、不盲目覆盖。确认可安全测试的正式包/访客数据范围后才安装和启动。
- 实体验收先验证首次/升级启动、首页及五格导航、实际系统文件选择/权限、离线记录及重启保留、三种模式界面和自托管地址切换。通过隔离测试数据验证，不复制真实凭据；日志只针对 HeyPet 进程，截图避免真实个人资料。后台音频/定时、网络切换和 iCloud 若缺前置权限或服务仍标记未验证。
- `scripts/qa/android_ui.py` 仅用于全新专用模拟器，不得直接拿现有实体机替代其目标。真机凭证及实际截图独立保存，未取得前发行门禁仍 blocked。
