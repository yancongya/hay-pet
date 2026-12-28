---
name: haypet-check
description: HeyPet 功能验收与回归。用户要求全线检查、确认完成、跨端互通或提交前验证时使用；覆盖逐字段来源、真实账号、最终 UI 与原生平台证据。
---

# HeyPet 验收门禁

开发数据规则以 `docs/development-standards.md` 为准。命令和平台入口见
`scripts/README.md`、`docs/flutter/TESTING_PLATFORMS.md`。
本 Skill 只维护验收方法，不复制组件像素尺寸、分类数量或历史实现清单。

## 统一自动化入口

在项目根目录执行：

```bash
python scripts/test-full.py --profile quick
python scripts/test-full.py --profile full --backend-image LOCAL_HEYPET_IMAGE --linux-image LOCAL_FLUTTER_LINUX_IMAGE
python scripts/test-full.py --profile acceptance --apk PATH_TO_SIGNED_APK --backend-image LOCAL_HEYPET_IMAGE --linux-image LOCAL_FLUTTER_LINUX_IMAGE
python scripts/test-full.py --profile release --plan
```

- quick：仓库、生成配置、原生声明、后端关键契约、Web 类型、Flutter 分析、入口自身测试。
- full：追加全部仓库脚本、后端、Web 单元/构建、Flutter 测试。Windows 的生产后端全量使用本地 Linux Docker；通过 `--backend-image` 提供已构建的 HeyPet 容器镜像，通过 `--linux-image` 提供 Flutter Linux 测试镜像。
- acceptance：追加真实隔离双实例 Docker + Web 浏览器、目录真实 HTTP/Dart、DAV/S3 传输与独立签名、可选已签名 Android 模拟器；`--cross-client` 启用 POSIX 真实跨端旅程。新环境 `--prepare-runtime` 一次性安装锁定的 QA 依赖，`--prepare-minio` 从固定官方源码构建或复用已验哈希的隔离 Linux 验证二进制。
- release：验收 + 实体设备及发版门禁。不自动提交、推送、上传或发布；没有物理证据就明确 blocked，不把模拟器当真机。
- `--plan` 只预览；重复 `--scope` 可针对模块。Windows 权限限制只能对精确的六条 Flutter 失败转 Linux 补验，Linux 后端需完整实际执行，不把其他错误豁免。
- 每轮保留 `qa-report.json`、日志、包身份、截图和数据隔离/清理状态。源码变更、缺少工具、超时、未验证的必要步骤均不得当作通过。自动通过不替代视觉查看。
- 只在 `scripts/` 保留可重复的入口和 `scripts/qa/` 内部实现，测试依赖由 `output/qa-runtime/` 管理。旧临时脚本在独有检查已整合、替代实际通过后清理，保留日志截图和签名产物。不接触用户数据库或已登录浏览器。

## 先明确范围

记录页面、动作、实体及客户端。检查生产端与消费端，不能只测试修改的文件。
全线检查至少包括首页、档案、明细、新增/编辑、洞察、相册、网课、设置子页、
AI 和报告。与业务不适用的项标记为不适用并说明原因。

## 逐字段矩阵

每个被验证实体都要写矩阵，引用实际 source/contract：

| 页面/组件 | 字段 | 后端/API | Web 来源 | Flutter 来源/缓存 | 新增 | 编辑 | 刷新 | 重登 | 跨端 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 档案/首页 | 头像、类型、品种、标签、陪伴状态 | 具体字段 | 具体组件/provider | 具体 repository/provider | 待测 | 待测 | 待测 | 待测 | 待测 |

必须核对：
- 原始值到本地化展示值，不直接显示英文枚举或猜测状态。
- 首页摘要与档案详情使用同一字段，不从备注、创建时间或 mock 推导。
- 共享头像/media resolver，预设资源与上传资源均可加载。
- 单位只显示一次、数值与单位布局合理；日期/时间选择器与时区一致。
- 分类、标签、图标、顺序、启用状态使用稳定 ID 和统一配置。
- null、空数组、删除、部分更新不会覆盖其他字段或使旧值复活。

## 真实账号与跨端

1. 确认相同 backend origin 和实际 authenticated user ID。
2. API 创建足量、可识别的场景数据；使用隔离账号，不直接编辑用户数据库。
3. Web 表单新增/编辑，Flutter 刷新或同步后核对字段。
4. Flutter 表单新增/编辑，Web 刷新或同步后核对字段。
5. 两端刷新、退出重登，再查询 API 作为第三方证据。
6. 删除、离线/重连、冲突、撤销设备、账号切换按范围验证。

API seed 只用于准备数据。浏览器内调用 API 不能冒充表单操作；
协议测试不能冒充双端 UI。明确记录每一步是 UI、API、组件还是原生路径。

新增媒体插件必须使用真实文件验证解码和交互，不能仅凭新构建或插件依赖存在
认定已注册。生成入口缓存的处理由统一 smoke 脚本负责，见 `scripts/README.md`。

## 交互和视觉

- 检查正常、加载、空、失败和无权限状态。
- Web 与 Flutter 分别检查明暗主题、窄屏、常见桌面宽度；确认主题实际生效，
  不能只设置一个 localStorage key 就认为切换成功。
- 点击、滑动、长按、返回、弹窗、日期时间、上传、删除确认按页面契约操作。
- 检查 overflow、遮挡、裁切、错位、固定黑色文字、不可点击区域和错误路由。
- 检查长文本、空标签、缺失头像、数字单位及动画中间帧。
- 截图需实际查看。页面有文字或无横向 overflow 仅是渲染 smoke，不是视觉完整。
- 捕获运行时错误、控制台断言和请求失败；失败不得忽略后继续宣布通过。

## 记录专项

详情见 `docs/flutter/features/record-entry.md`；按实际配置而非固定分类数量验收：
- 体重、花费、事件切换；编辑预填，编辑时类型锁定。
- 数字精度、范围、单位来源；分类图标选择、自定义分类/标签持久化。
- 日期与时间组件可使用且本地化，备注保存。
- 图片/视频选择、预览、限额提示、删除确认、相册关联。
- 打卡任务循环、提醒、执行、补卡、统计和下次到期计算。
- 连续明细列表、周期跳转、搜索筛选、日历和编辑/删除操作。
- 保存失败可恢复输入；保存成功后列表、API、另一客户端一致。
- 年份选择、年报翻页和拖动、三份报告真实数据、二维码/条形码、打印进退场，
  长图滚动/收回和最终导出尺寸分别检查。

## 自动化与脚本

构建复用与验收收尾见 [开发规范](../../docs/development-standards.md#build-and-cleanup)。

范围匹配测试：backend schema/auth/ownership/sync，Web component/store，
Flutter JSON/repository/provider/widget，原生 integration_test。
人工发现的 bug 要增加防复发测试，不能只改 UI。

固定入口：
- `scripts/smoke-sync-e2e.sh`：隔离真实账号契约与可选浏览器旅程。
- `scripts/run-flutter-test.sh`：检测 native asset 假成功；不能跳过失败测试。
- `scripts/check-native-config.py`：静态权限/插件配置，不是原生执行。
- `scripts/test-native.sh`：已可用原生目标的集成测试。
- `scripts/tests/`：开发脚本自身回归。
- `git diff --check`：变更格式检查。

脚本不覆盖的动作必须补测或明确列为未验证。不要修改验收阈值来掩盖真实产品错误。

## 证据与结论

截图和 JSON 保存在 `output/playwright/<run-id>/`，记录日期、命令、
backend origin、账号类别/user ID、数据模式、viewport/device、动作与结果。
禁止记录密码、JWT、PAT。`docs/PLAN.md` 引用本轮结果；历史截图不算本轮通过。

| 级别 | 可证明范围 |
| --- | --- |
| 已实现 | 代码路径已审查 |
| 自动化通过 | 执行的测试覆盖范围 |
| 真实账号通过 | 后端账号鉴权与持久化 |
| 跨端通过 | 同一 user ID 的双端操作与核对 |
| 视觉通过 | 实际检查过的主题、viewport、状态与截图 |
| 模拟器通过 | 声明的平台与设备镜像上实际运行 |
| 真机通过 | 物理设备上的行为 |
| 未验证/阻塞 | 没有本轮证据或执行失败，必须说明 |

`flutter analyze`、API 200、单元测试不能推导 UI 完整；
Flutter Web 不能推导 iOS/Android 通过；配置声明不能推导后台闹钟或媒体通过。

报告范围、命令结果、真实账号/UI路径、截图与逐字段矩阵、失败及未验证项。
只对当前证据能够证明的层级声明通过，不合并为“全部功能完整”。

### 跨端中断后的定向补验

默认 `python scripts/qa/cross_client.py --output <新证据目录> --flutter-image <本地Linux镜像>` 执行完整契约/真实账号/浏览器旅程。前置环节已留完整通过证据、仅后续浏览器阶段中断时，可追加 `--phase browser` 定向复验。该阶段仍需要 Flutter 分析、双 Web 预览、真实 Native HTTP 和认证浏览器旅程，结果 JSON 单独记录 phase；不能视作整套通过，也不是物理设备验收。子 shell 应保留已验证的解释器和 Flutter PATH；不可使用 login shell 重置工具链。

## Android 实体升级回归（明确授权）

先使用列表确认 USB 调试已授权且为 ARM64 真机；真实用户已安装的 App 不得擅自覆盖、清空、卸载。仅对本轮创建的 QA 专用宠物及记录执行签名原位升级。候选产物由现有 `scripts/build-android-release.ps1` 生成，`--no-upload`，保留前一 APK 和 manifest。运行统一入口：

```bash
python scripts/test-full.py --profile acceptance --scope physical --apk NEW.apk --physical-serial DEVICE --physical-previous-apk OLD.apk --physical-fixture-name QATEST --physical-fixture-weight 45.2
```

必须精确核对已安装 base APK 的 SHA256、两个候选的 manifest、设备 ABI、可见 QA 标记，再执行 `adb install -r`。升级后核对新 SHA、实际首页和明细、三种模式和未配置服务端登录门禁；任何不匹配立即停。真实账号、系统目录和其他应用不读取；不清理手机原有数据。报告仅证明覆盖的实机路径，仍需截图审阅。没有实体设备不能以模拟器冒充。Quick profile 现在包含离线引导、鉴权门禁、模式与演示回归。

### 交互开发与正式验收分离

Dart UI 迭代优先 `scripts/flutter-dev.ps1 -Mode android -DeviceId DEVICE`；项目原有 debug applicationIdSuffix=.dev，允许同一实体手机并存 DEV 和正式版。保留 Flutter 进程，使用 r/R 或 `-Machine` 的 app.restart 进行实际热重载，不重复安装。验收截图应来自 DEV 对应当前源码；正式签名包只在需求稳定后构建并安装验收，不把 DEV 一次截图当成正式签名版通过。明细工具栏测试纳入 quick：320dp、正常/2倍字号、亮暗主题、范围选择、搜索、日历和触控区域；默认两行且不隐藏任何过滤能力。

### Logout baseline

Cloud account logout must persist local mode, display the offline view before slow visitor queue/credential reads complete, and preserve the original account outbox. Regression: test/sync_backup_screen_test.dart intentionally delays the next visitor queue read; verify local mode and the screen before and after completing it. Delay credential reads during a visitor mode change, and verify the older load cannot overwrite the new preference. Cross-client browser acceptance must additionally exercise actual logout, without using a real account.
### Opt-in foreground DEV navigation (no APK install)

Use `python scripts/test-full.py --profile quick --scope dev --dev-serial DEVICE --dev-empty --plan` to inspect the plan. Replace `--dev-empty` with `--dev-fixture-name QAName` for a synthetic, populated, offline QA pet. Only omit `--plan` after explicit device approval and with the existing DEV app `io.github.yancongya.heypet.dev` already foreground on Home. This scope is excluded from routine and release gates. Do not use it against a formal app, actual account or ordinary pet. The smoke verifies package, unchanged PID, app-only XML, offline mode and a matching fixture before writing evidence; each navigation action rechecks route and coordinates. It never launches, restarts, installs, clears or enters data, and restores Home on success. Empty mode verifies eight states; populated mode additionally requires previous and restored month labels plus actual visible date grouping or an explicit empty-period marker. No UI label-only period pass, no device claim from fixture replay. Review captured screenshots separately. A failure is not permission to switch or restart the app; stop and report.


### Profile acquisition / custom layout regression

Schema additions require isolated v18-to-v19 and historical database migration tests, never a physical user database as a migration fixture. Check `test/pet_acquisition_profile_test.dart`: omitted update fields survive, explicit price clear works, stable custom ID/order/visibility survive native backup, old snapshots default to empty fields, and lifetime/period totals include the paid amount once without creating expense rows or inflating transaction count. Server REST invalid values, duplicate IDs and partial updates must reject/preserve correctly; verify transfer and sync regressions before any signed candidate. A Dart-only hot patch is not sufficient for a DB schema change.
