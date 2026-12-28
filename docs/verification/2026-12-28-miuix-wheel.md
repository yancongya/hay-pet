# Miuix 居中滚动选择器（2026-12-28）

用户要求短选择列表采用类似滚轮的居中选中，而不是较厚的锚定下拉框。

## 实现契约

- 已核对本地固定 Miuix upstream 提交 `11f6898ce364ff38a8b5f4bfb0e0c3a66094aa06` 的 `docs/zh_CN/components/basic/numberpicker.md` 及 `miuix-ui/.../basic/NumberPicker.kt`：奇数可见项目、垂直滚动、选中项居中高亮、周围项目淡出、滚动吸附。Flutter 独立实现，不移植 Kotlin，不新增依赖。
- `HayPetSelect` 短表单改为非循环、固定 extent 的 `ListWheelScrollView` + `FixedExtentScrollController` + `FixedExtentScrollPhysics` 模态底面板。原值或当前选择居中于主题 primaryContainer 色带；相邻项目轻淡，禁用项保留但不可确认。支持触摸滚动、点选可见项自动居中、键盘 ↑↓/Home/End、Enter 确认、Esc/系统 Back/取消；无障碍可读当前值，移动到相邻可用值，减弱动画/高对比度适配。确认前不调用 onChanged。返回 option 对象而非裸 value，从而 null 与取消不同。
- 长列表继续按原有规则出现可搜索选择面板。紧凑周期/一次性 action 的 child 触发器保留快捷 PopupMenu；主题/偏好 ListTile 可显式 `wheel: true`，长搜索列表和 action 语义仍优先。表单标题使用字段实际名称。
- 选项与确认/取消目标至少 48dp；双倍字号可容纳两行。非循环列表初始处于边缘选项时，空白行是自然边界，不复制假项目。

## 自动化

第一批（2026-12-28 Windows，实际 Flutter）：

```powershell
cd flutter
flutter test --no-pub test/miuix_select_test.dart test/photos_screen_test.dart test/remote_pet_recovery_screen_test.dart test/details_period_navigation_test.dart test/miuix_details_layout_test.dart test/miuix_insights_layout_test.dart test/insights_weight_formatting_test.dart --reporter expanded
```

63/63，涉及共享选择契约、明细和洞察周期、相册时间和标签、恢复目标。

最终产品表单扩展测试：

```powershell
flutter test --no-pub test/miuix_select_test.dart test/photos_screen_test.dart test/remote_pet_recovery_screen_test.dart --reporter expanded
```

41/41，覆盖实际 9 个表单入口：已有档案 inline 类型编辑、新建档案类型/品种/颜色/性别四项、AI 供应商类型、MCP PAT 有效期、恢复目标、相册标签。实际触摸/滚动 wheel、确认前后分别观察业务值、真实表单保存，不能通过直接调用 callback 代替。MCP 测试以 MockClient 捕获 nullable JSON，AI 测试以隔离 SharedPreferences 预设和拒绝网络的 MockClient，不使用真实账户/令牌。修正 AI 测试初始默认 provider ID 竞争后，复跑全组通过。

覆盖 320dp 明暗主题 1x/2x、当前禁用项、从禁用项滚动、键盘跳过禁用项、系统 Back/取消/Esc、可搜索长列表、child opt-in 与 compact action。真实表单编辑和相册标签确认前数据没有写入；选项语义不改。最终日志扫描无 hit-test 告警/overflow/Flutter exception。

## 视觉核看

实际 Flutter widget 渲染，不是设计稿。使用 `HAYPET_SELECT_QA_FONT=C:\Windows\Fonts\NotoSansSC-VF.ttf`、SDK MaterialIcons 及 QA 输出目录 `output/qa-runtime/miuix-wheel-20261228` 生成 14 张 PNG。核看浅/深档案、类型 wheel 初始选中鹦鹉、滚动点选猫但尚未提交、320dp 2x 的 nullable 有效期 wheel；中间色带始终对齐选中项目、按钮可见，无横向溢出。具体图：

- `profile-basic-light.png` / `profile-basic-dark.png`
- `profile-select-light.png` / `profile-select-dark.png`
- `profile-select-preview-light.png` / `profile-select-preview-dark.png`
- `wheel-*-320-*x.png`、`wheel-null-*-320-*x.png`

保留 `first-tests.log`、`product-tests-final.log` 及分析报告。canonical quick 的 `miuix_select_test.dart` 已涵盖新增选择器交互及主要产品表单测试；相册/恢复仍有各自专项回归。

## 未覆盖

未操作实体设备、未安装/推送/发版。真正 Android 系统 Back、实际屏幕阅读器输出和触摸滚轮在真实设备上的感受仍待同一源码的 DEV/真机确认；widget 几何、截图和键盘/路由测试不能代替实体设备验收。


## 集成回归与实体 DEV（2026-12-28 13:40）

- 后端全量 Linux 1485 通过、1 跳过；Web 708/708、类型检查和构建通过。见 `output/playwright/qa-profile-demo-miuix-20261228-1237/`；后端与 Web 测试期间及结束时的范围指纹一致。
- 首轮 Flutter 全量 4023 通过、15 跳过；四个 v17 迁移夹具未删除 v19 新列导致重复列，补齐真实旧 schema 的夹具后 4/4 专项通过，未修改生产迁移安全逻辑。最终门禁 `output/playwright/qa-miuix-final-flutter-20261228-1325/qa-report.json`：gate_passed=true、source_unchanged=true，Windows 4027 通过、15 跳过；六个精确 errno 1314 链接权限用例在 Linux 原样 6/6 通过。静态分析及仓库脚本门禁通过。
- 用户允许 DEV 热重启。旧调试连接断开，重新启动独立 DEV 进程恢复 Dart 调试服务，attach 完成并执行 fullRestart；实际响应 code=0，4,978ms。正式包与 DEV 的安装时间分别保持 09:14:58 和 11:32:03，无安装或覆盖。实际真机截图已人工查看新版宠物档案和编辑入口（样例小绿）。证据 `output/qa-runtime/physical-dev-hot-restart-20261228-1340/result.json` 及对应 PNG。尚未在该次真机中实际操作滚轮/主题/预测返回，避免打断用户体验；此前组件截图不是手机实拍。
