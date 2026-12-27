# 2026-12-27 P6 更新准备验收

本轮目标为将真实安装版本/构建渠道贯通应用与设备 API，建立可本地测试的发布路由建议。不开外部账号、不给正式签名、不上传/发版/推送，不把测试标记为真正热更新。P6 数据库及账号系统保持既有契约。

## 16:53–16:58 第一批

- 实际 SDK Flutter 3.44.4，Android AGP8.11.1/Gradle8.14/JDK17；`package_info_plus` 8.3.1兼容现有工具链（[官方要求](https://pub.dev/packages/package_info_plus/versions/8.3.1)），pub-add exit0；仅新增插件与其平台接口，Flutter SDK锁定传递依赖meta/test_api随SDK调整到1.18.0/0.7.11。未变更应用ID、签名或正式版本。
- `AppBuildInfo`读取已安装版本、build、显式兼容渠道，未知不伪造；About实际显示版本/build、默认development或显式兼容渠道，并明确尚未接入签名补丁服务。注册/heartbeat使用相同信息，20字符字段不截断，旧版无body保持兼容，未知不覆盖。metadata异步后重新验证当前会话，跨账号/撤销过滤保持。`version-metadata` 26/26（含320px About、版本与旧账号隔离），`device-api` 6/6（真实隔离FastAPI TestClient契约及同步边界）。首轮analyze两处花括号lint，已修，`analyze-r2`0。
- `scripts/plan-release.py` dry-run 7/7，真实本地工作树对HEAD分类为 full-release/manual-review/web-deploy，`publish_authorized=false`。纯Dart只能patch候选，绝不自动发布；原生、资源、依赖、数据库及生成/本地化代码全包。业务数据仍走原API，不从Git变更推测data-sync。工具本身无网络、无签名、无发布写操作。
- 独立隔离QA staging build `2.0.0+42`（只覆盖构建参数，不更改pubspec正式版本），Release Web / Debug APK 串行编译中。真实隔离backend 18086 healthz 200，新专用 HayPet_P6_QA emulator-5566冷启动中。真实UI版本和设备回读结果待后续证据；About组件测试不是热更新或正式包验证。

## 16:59–17:09 第一批真实验证及设备UI补全

- `build-web` exit0，真实构建 `version.json` 2.0.0/42；Web实际关于界面 2.0.0+42、staging、未接签名补丁，实际登录同账号，原测试 Web 设备ID保留且服务端值从flutter-preview变2.0.0+42。`web-version` exit1（设备列表标题语义定位超时；实际截图显示两设备但未显示 app_version，后端独立回读证明更新）。不把该自动脚本称全过。
- `build-apk` exit0，aapt真实包 versionName=2.0.0/versionCode=42，独立HayPet_P6_QA模拟器安装；初次登录实际输入首字母丢失导致账号密码错误，保留失败截图；`native-login-retry` 清除/逐字段校验后exit0同账号及主页。`native-version` exit0，真实关于2.0.0+42/staging，设备API同ID更新通过，UI版本尚未显示，独立记录false。
- 针对真实遗漏新增设备行版本文本（旧flutter-preview/无值显示未知），320px `device-ui-red` 缺失断言如实失败；修复 `device-ui-green` 70/70（账号/通知器/设备/版本/窄屏），`analyze-r3` 0。构建 Web r2 和 APK r2 exit0，测试build=43保持源码pubspec 2.0.0+1。Web r2截图真实可见新版本但ARIA标题定位仍超时；r3脚本exit0时截图仍loading，未冒充最终UI。r4明确等待设备GET响应及界面稳定，实际 `web-version-r4-result.json` 全true含versionSemanticObserved、API原ID更新、sameUser和0 runtimeErrors，真实截图 `web-device-version-r4.png` 同一账号Web与Android均2.0.0+43。Android build43同签名Debug覆盖安装成功；`native-version-r2-result.json` accountPreserved/aboutActual/legacyDeviceUpdated/deviceVersionVisible均true。以上为真实普通Web/Debug APK，不是正式签名/OTA。

## 17:09 第二批 SDK 客户端

- 官方 `shorebird_code_push` 2.0.7 pub-add exit0；真实SDK adapter按明确渠道和原生平台决定唯一track，普通/不支持构建不调用服务。首帧后与resume非阻塞检查下载、5分钟自动限频、single-flight防并发。调用返回成功仍按current/next实际状态辨认待重启（包括回滚到基包）；离线/失败不声明最新，不清空数据或强制重启。About显示真实可用性、检查/后台下载/待重启/失败重试与可报告补丁号。单测使用明确fake adapter验证状态边界，不冒充真实补丁：`patch-state` 79/79，含渠道限制、无引擎不调用、下载无确认不宣称成功、重试、rollback、并发、节流及dispose。
- `analyze-patch` / staging Web/Debug APK build44 正在串行执行；真实普通构建必须显示不支持签名热补丁，真实 Shorebird signed base/账号/app_id/发布/下载及回滚尚未接入、需明确授权。初始化时必须配置auto_update:false（避免默认stable自动轮询污染staging）并启用签名校验，再由本地客户端发起受控检查。未对外注册或发布。

## 17:10–17:14 第二批普通构建实测与清理

- `analyze-patch` 7项花括号lint，修复后 `analyze-patch-r2` exit0，`build-web-r3` 与 `build-apk-r3` 均 exit0；实际 `version.json` 和 aapt包头 2.0.0+44，APK为Debug并保留原示例applicationId/非正式签名。
- Web `web-patch-result.json` / `web-patch-exit.json` exit0：真实About 2.0.0+44/staging/普通构建不支持签名热补丁，同账号身份、原设备ID、版本语义及最终界面、0浏览器运行错误、0发往Shorebird host的请求。Android `native-patch-result.json`/exit0：同签名覆盖安装build44（保留此前账号）、真实About同版本/渠道/不可用状态、原Android设备ID更新至44、设备UI版本可见；最终原生截图同时显示Web及Android真实报告44。不会假装普通包能OTA，真实Shorebird引擎/签名基包、补丁、轨道等仍需用户批准后实做，不能把SDK fake测试当真实OTA。
- 专属18086/15196端口仅核实本轮进程归属后停止，HayPet_P6_QA emulator-5566停止；`cleanup-result.json` 专属 runtime/pytest-temp/native runtime/avd/cache 清理全true，`jwt-redaction-result.json` 现存测试日志无JWT。真实截图与结果保留。正在跑最终Flutter全量回归，保留Windows既有失败。未提交、推送、注册外部服务、上传二进制或发版。

## 17:16–17:18 全量回归发现与修复（不能写作全绿）

- build44 的全量 `flutter-full-p6.log` 出现6项原Windows链接失败外的两项新增：`settings critical entries navigate to real subpages`（平台版本读取3秒Timer在widget tree dispose后仍存活）、`startup and transport reconnect catch up without another event`（首次实时连接被非关键版本读取等待延迟）。随后停在auto-sync off用例，日志95秒无进展，核对仅本轮 Flutter/tester/编译子进程后停止，`flutter-full-p6-aborted.json` 与runner exit -1；不将其当作完成全量或把新增失败当噪声。
- 修复 `AppBuildInfoReader` 将真实PackageInfo读取首帧后后台预读，未知非阻塞；显式可取消Timer，Provider dispose 即完成unknown，迟到结果不会写入已取消读取。同步注册与心跳默认仅取已缓存信息，不等待平台IO；真实版本可用后设备列表刷新报告新版本，缺失不覆盖。原账号切换门禁及注入的元数据加载安全测试保持。增设读取消与缓存测试，原两项测试、之前挂住的用例原断言未改。`metadata-recovery` 99/99（设置导航、sync_photo_refresh、build信息、设备作用域、补丁状态）。
- 最终 `analyze-final` 与 `flutter-full-p6-r2` 串行执行中；排队检查精确Windows六项及完整终态，只有无新增失败再构建普通staging build45候选，后端隔离端口18087。先前build44经实际测试的证据保留但不可写成最终修改版通过；最终重建与真实版本回读待验。用户已获报。

- 17:19 最终 `analyze-final` exit0、`flutter-full-p6-r2` 完整 exit1：3895通过/10跳过/6失败，`flutter-full-p6-r2-comparison.json` 与最终M5 3877通过/10跳过/6失败精确同名且双方 errno1314各6，newFailures=[]；本轮新增18项通过，两处回归修复及原卡住用例已在完整全量复验通过。保留旧Windows限制，不称全绿。已启动最终普通 QA build45及独立 real account 双端复验（18087/15198，HayPet_P6_Final_QA），结果待实际测试。

## 17:21–17:26 最终 build45 普通构建复验与本地收束

- `build-web-final.result.json` 与 `build-apk-final.result.json` exit0，版本2.0.0+45（QA-only）。新的完全隔离FastAPI 18087、Web15198、HayPet_P6_Final_QA emulator-5566；同临时账号原Web/Android设备先种入旧 `flutter-preview`。Web首轮 `final-qa/web-patch-exit.json` exit1，页面导航30秒超时，服务端仅收到version.json请求、未到产品交互阶段；保留截图，不归因未确认的产品故障。重试延长加载期限，`web-patch-retry-exit.json` exit0、实际About45/staging/普通构建不可用、真实同账号旧ID版本更新、语义可见、设备截图、0浏览器运行错误、0 Shorebird补丁请求。
- Android实际新安装Debug APK aapt versionCode45/versionName2.0.0并保存SHA。`final-qa/native/native-login-exit.json` exit0 验证实际输入与同用户主页，`native-patch-exit.json` exit0 About实际45、staging、不可用、旧设备同ID更新、真实设备卡版本可见；截图最终显示Android与Web均2.0.0+45。与此前build44区分，本次为最终元数据非阻塞修复版实测；仍非正式签名或真实OTA。
- 仅核本轮18087/15198监听与专用AVD归属后停止，final-qa `cleanup-result.json` 均true，runtime/native avd及凭据移除，JWT现存日志核验0。最终全量3895/10/6精确基线无新增、analyze 0，P6本地可执行项收束。原Windows安全存储/符号链接限制、物理Android/iOS和正式签名升级不冒称通过。
- **下一道门为真实Shorebird账户、测试项目/签名基包、稳定应用ID与分发渠道确认**。目前无真实`shorebird.yaml`/app ID，未登录或注册外部服务、未上传任何编译产物。用户确认后才创建测试项目/签名基包，配置auto_update:false及签名验证，在staging实际下载Dart-only补丁并冷启动、回滚、断网、账号数据保留；不自动购买、正式上传或发布。未提交/推送，现有pubspec 2.0.0+1不变。

## 17:29–17:42 用户批准 Android 私有 OTA 测试与工具准备

- 用户明确选择先 Android 直装并允许创建 Shorebird 测试项目、上传仅测试编译产物/补丁；不授权正式发布或购买，不上传业务数据/正式签名密钥。使用 `shorebird-staging/workspace/flutter` 从当前未提交工作树复制455个明确 tracked/untracked Flutter 文件，源码逐文件摘要 `source-snapshot.json`；未修改正式应用ID/签名、pubspec 或原有用户数据。独立测试包 `com.example.haypet_mobile.otaqa`、QA label、`2.0.0+9001`、明显基包A标记，专用本地测试RSA证书和DPAPI保护的临时口令，签名材料不上传。仅测试副本网络策略允许 Android 模拟器 loopback 10.0.2.2 的隔离本地API明文，其他IP/主机明文仍禁止，正式工程不动。
- 官方 [Quick Start](https://docs.shorebird.dev/getting-started/) / [Patch Signing](https://docs.shorebird.dev/code-push/guides/patch-signing/) 核对。官方下载installer留档并核内容/hash，未盲执行远程pipe；Git官方stable完整/浅克隆默认传输先后stall，核确进程后隔离部分下载，使用仅本命令HTTP1.1+低速timeout重试成功（官方stable 2c64123d2fabccd6e06185daac49bf19d3a2ef2d）。独立CLI `F:/dev/shorebird-sdk` 1.6.162 `--version` exit0、bootstrap Flutter3.50.4；正常开发 Flutter3.44.4不替换、PATH未永久修改。为维持既有验收引擎，`flutter precache --flutter-version=3.44.4` 已进入真实下载，待结果。
- `account whoami` exit67 明确未登录。官方控制台出现Google/Microsoft登录及条款，本人需确认。CLI `shorebird login` 已打开Edge最新CLI OAuth页，等待本人登录；尚未创建外部项目/上传/发版或提交，不能称真实OTA。账户完成后核免费Hobby与组织，再在独立副本 `shorebird init` 创建真实测试app_id，配置 auto_update:false，保持默认受管补丁签名，不使用 --no-patch-signing；固定相同版本/build/Flutter引擎/渠道/编译参数，先签名APK基包后仅Dart标记补丁在staging验证。不得公开或stable track推广。

- 17:46 `precache-3444-result.json` exit0：Shorebird 3.44.4 (9f9f19aaac8f092532e59f3447c501b4d4089efb) 已安装并完成官方 precache（含 patch/bundletool/aot-tools），正常 Flutter开发SDK不变。`cli-login-result.json` exit70 流程约5分钟过期；`whoami-after-timeout-result.json` exit67 仍未认证。本人登录为剩余唯一外部阻塞，用户已获报，待本人回复后重新启动新的CLI授权，而非复用过期OAuth页。测试项目尚未创建、未上传APK/补丁，没有任何付费或公开发布。两份失败的官方Git部分克隆专属目录经核验已清理，保留成功SDK及本地独立签名测试副本；未启动真实测试账号服务或模拟器。

## 17:51–18:04 本人授权完成、真实测试项目创建及首个基包构建

- 用户反馈旧认证卡在localhost callback；确认旧CLI监听已超时，重新启动CLI授权到新回调端口5593，本人点击Authorize并回复“好了”，`cli-login-r2-result.json` exit0。`whoami-authenticated-result.json` exit0 Free，`orgs-list.json`实际仅一个个人Owner组织（不公开账号邮箱/认证信息）。用户已批准的范围内创建独立测试项目。
- `init`首轮exit70缺少被Git忽略的Gradle wrapper，未创建项目；只复制原有wrapper及校验SHA，隔离副本常规Debug Gradle bootstrap exit0（含Windows旧Kotlin跨盘warnings，不是OTA包），然后 `init-r2-result.json` exit0 实际创建HayPet OTA QA及真实shorebird.yaml并添加asset。隔离副本非正式Git仓库，所以doctor存在lockfile未跟踪提示，源仓本身已跟踪且快照保存摘要；未为消除提示强行提交。明确设置 `auto_update:false` 与 `patch_verification:strict`。官方[签名说明](https://docs.shorebird.dev/code-push/guides/patch-signing/)明确Flutter3.44系列 install_only 会跳过签名检查，因此不使用install_only；CLI1.6.162默认受管签名，不禁用签名。测试project仅独立QA，正式repo无shorebird.yaml/正式签名/ID变化。
- 首个真实 `shorebird release android --artifact apk --flutter-version=3.44.4 --target-platform=android-x64 --dart-define=HAYPET_RELEASE_CHANNEL=staging --dart-define=HAYPET_API_BASE_URL=http://10.0.2.2:18088/api/v1` 基包2.0.0+9001 exit70，实际 `:android_alarm_manager_plus:compileReleaseKotlin` C盘系统Pub cache vs F盘checkout 不同roots导致缓存无法删除，未成功上传。隔离workspace独有gradle.properties添加 kotlin.incremental=false/进程内编译/关闭本次daemon并清其专用build缓存；`release-9001-r2` 重试中，正式repo/全局Gradle/安全软件不变。`qa`专用18088真实隔离API与HayPet_OTA_QA emulator-5566已建立，测试脚本仅核该AVD/证书/测试ID，release APK非debug所以不使用run-as读取私有偏好。计划先真实签名基包A、账户/设备ID/离线pending 51.7g与网络恢复未上传，再仅Dart marker B staging patch、下次冷启动签名验证、保留数据和回滚；未将失败构建当成上传/补丁成功。

## 18:09–18:17 Android 私有 OTA 实际基础包上传、安装、账号验证
- 官方 Android command-line tools 补齐，下载包 SHA256 90AE805D20434428BFFCB699C290860F19BB5F66A67E6B330067E3DE801FB04A 与官方一致；apkanalyzer 验证 AAB 符号库。未变动正式 Flutter SDK。
- release-9001-r3-result.json exit0 (18:12:52)，私有 HayPet OTA QA Android x64 2.0.0+9001 已实际上传；Flutter 3.44.4，Shorebird-managed patch signing，严格签名校验，不发布稳定轨道。
- qa/native/apk-evidence.json：应用 ID com.example.haypet_mobile.otaqa、专用签名匹配、36,507,624 bytes、SHA256 06A9DA36D5D70516940526FE90A28C8FB6D86C29DD79FAC7C99DF23C00F28E15；隔离模拟器 HayPet_OTA_QA 安装 Success。第一次登录受模拟器系统 UI 无响应影响，选择 Wait，18:16:27 native-login-exit.json exit0，实际登录同一测试账号并显示唯一测试宠物。不是产品崩溃证据。
- release-source-manifest.json 460 个实际基包源码/配置哈希，待基包离线数据测试通过后仅修改 QA About Dart 标记生成 staging 补丁。补丁下载、冷启动、回滚、数据保留仍在验证，禁止提前标记通过。正式应用 ID/签名/仓库推送均未变更。
- 18:20:06 接受基础包真实验收 6/6（ota-base-exit.json exit0）：实际更新器可用、真实基包 A、同 Android 设备 ID、关闭自动同步、飞行模式新建 51.7g、恢复网络后服务端仍无此记录；截图已留档。正式数据未访问。stage-patch-after-base.ps1 通过门禁，实际仅修改 QA About Dart 标记 A→B（patch-source-manifest.json），开始官方 staging 补丁构建，已获取实际 release 与 artifact，下载 AAB/补充产物中。未完成补丁上传、重启和回滚。
## 18:23–18:28 Android 私有 OTA 端到端验收完成
- 18:23:12 patch-9001-result.json exit0；patches-list-result.json exit0，实际 Android x86_64 patch #1，staging，21677 bytes（21.17 KiB），100% 仅测试轨道，不是公开 stable。严格 native/assets/build flag 检查未绕过；仅 Dart About 标记变化，3.44.4 引擎、基包版本 2.0.0+9001 不变。
- 18:24:32 ota-patch-exit.json exit0，6/6：实际 SDK 下载并提示待重启、重启前仍基包 A、同一 APK 冷启动后显示补丁 B（当前 1/下次 1）、实际同账号同 51.7g 待同步记录、服务器未收到该记录。隔离进程日志证明 [shorebird] Patch signature is valid；原 APK SHA256 不变，没有重装。
- 18:24:56 patch-rollback-result.json exit0；独立回读 patches-list-after-rollback-result.json exit0，真实 patch #1 is_rolled_back=true。18:26:52 ota-rollback-exit.json exit0，5/5：客户端检测回滚待重启、原 APP 冷启动 A、同账号和待同步记录保留、手动同步服务端 1 条、重复手动同步同 ID 无重复。基包6/6、实际补丁6/6、回滚5/5，全计17/17。证据 qa/native/ota-patch-downloaded-A.png、ota-patch-running-B.png、ota-rollback-base-A.png、ota-rollback-sync-complete.png 与各 JSON/签名日志。
- 18:27:51 cleanup-result.json：仅独立模拟器 HayPet_OTA_QA 与 18088 后端已停止；只清理测试 runtime/avd/cache，保留实际 APK、截图、签名证据、私有测试项目及签名材料。原 APK SHA256 06A9DA36D5D70516940526FE90A28C8FB6D86C29DD79FAC7C99DF23C00F28E15。
- 结论：Android x86_64 直装、真实 Shorebird 私有 OTA 基包/签名增量/重启/回滚/数据保留经过端到端实测。正式 ID、签名、生产渠道、ARM64 真机、iOS、正式 GitHub Actions 发布未验收或未获授权；老 Windows 安全存储/符号链接基线问题仍保留。不可将本实验结论扩展为正式发行已就绪。建议 GitHub Releases 负责签名整包，Shorebird 负责同基包内 Dart 小补丁（当前 Flutter 3.44.4 不支持新版 Flutter asset patching），CI 统一测试与 staging 审批，正式发布需要单独确认。
## 18:31–18:40 更新产品化第三批（本地）
- 用户确认优先 Shorebird，原 GitHub 整包弹窗仍作为原生/资源/依赖变更的兜底。GitHub CLI 只读确认 hay-pet 仓库 PRIVATE；禁止内置 PAT、私有 Release 凭据、公开源码或未经授权发布。
- PatchReadyNotice 接入已解锁应用子树，自动检查后的真实 current/next 差异才显示 8 秒非模态提示，每次进程每个 transition 只提示一次，用户可以稍后，绝不强制终止。回滚同样提示；首次冷启动待重启、无效状态、锁屏、重复提醒均有测试。
- FullReleaseNotifier 只在 Android direct、同时有编译期 HTTPS metadata URL/下载页/预期 SHA256 证书指纹时启用；无配置/其他渠道不访问。无重定向、无 token、限体积与超时、package ID/签名指纹/版本/build/摘要字段校验，严格拒绝低版本；打开固定编译期可信下载页须用户主动点击，不采纳 manifest 下发的 URL/命令、不静默安装。真实 APK 覆盖安装由 Android 系统验签，元数据指纹自身并不是下载包的签名证明。仅 Android direct About 显示整包入口；Shorebird 补丁优先。
- URL 打开使用官方 url_launcher 6.3.0（当前 SDK 3.44.4，原生插件新增，下一次必须完整基包）。现有 scripts/plan-release.py 增加 android-manifest 只读子命令，从实际 aapt/apksigner verify 输出检查包 ID、整数 build、稳定版本、单个预期签名证书，再计算 APK SHA256/字节数；不上传、不发布。实际旧 QA APK 生成 qa-apk-manifest.json 匹配原始签名/摘要和版本，9/9 Python 路由/签名清单测试通过。
- productize/patch-notice-tests-result.json exit0 17/17；dual-update-tests 初轮 25/25 但 analyze 4 项 lint（保留日志），r2 修正 flow braces/import、补强预期签名/摘要门禁，dual-update-tests-r2-result.json exit0 25/25，dual-update-analyze-r2-result.json exit0 无问题；git diff --check 0。实际发布源/原生链接仍需下一阶段授权验证；UI 测试注入受控响应，不代表私有 GitHub 下载实际可访问。
- 已启动同一私人 QA app 的新独立快照 464 文件，Flutter 3.44.4、Android x86_64、2.0.0+9002、strict、auto_update:false、原 dedicated QA 证书，编译/上传进行中（仅授权测试项目）。18088 backend 与隔离 AVD 新目录已启动，账号随机 QA；继续真实自动提示验收，不触碰原9001证据、正式 ID、签名、发布。
## 18:46–18:56 更新产品化真实 Android QA 验收
- 新隔离测试 2.0.0+9002 release-9002-result.json exit0 18:46:07；实际 APK 签名证书与专用 QA 匹配，SHA256 26dfa391db462f821901f7ab6c32cdb674f5e429880b2aa81b5a1b182ad4e2ac，36,600,879 bytes；相同私人 QA 项目、无正式渠道。product-base-exit.json 18:48:19 exit0：实际登录、基包 A、更新器可用、staging 整包下载路由正确隐藏 4/4。
- 18:50:22 patch-9002-result.json exit0，远端回读同版本 Android x86_64 staging #1，仅 Dart About 标记变化，33,187 bytes（约32.4 KiB）。18:51:45 product-patch-exit.json exit0，6/6：未点击检查，原 App 冷启动实际自动下载并显示非模态提醒；账号保留，重启前 A/待重启，重启后 B，实际 [shorebird] Patch signature is valid。
- 18:51:47 远端指定同一私人测试项目 9002 staging #1 回滚 exit0，并单独回读 is_rolled_back=true。18:53:03 product-rollback-exit.json exit0，5/5：实际自动回滚提示、仍显示 B、重新冷启动恢复 A，账号保留。新增真实 15/15（9001 旧独立 17/17 仍留证），不使用 mock 代替真实设备。9002 证据 product-patch-automatic-notice.png、product-rollback-automatic-notice.png 真实查看并已发用户。
- cleanup-result.json 18:55:58 确认本轮独立 backend 与模拟器停止，只有 QA runtime/avd/cache 清理；原 APK SHA256 保持一致、留档，正式数据/原 AVD/签名/生产项目不动。
- Flutter 全量回归已启动，productize/flutter-full-productize.log/result；完成后用比较脚本与既有 3895/10/6（Windows 符号链接 errno1314）精确比对，并在无新增失败时串行构建实际 Flutter Web，验证新增浏览器插件编译。不要把全量基线权限失败说成全部测试通过。真实 Github 整包下载源（私有仓库，未批准 HTTPS 元数据托管/正式签名）仍无配置，客户端入口通过定向测试，不声称正式远端发布已验证。
## 18:57–18:59 全量回归、Web 构建与只读 CI 准备
- Flutter 全量 3903 通过 / 10 跳过 / 6 失败，flutter-full-productize-result.json exit1。flutter-full-productize-comparison.json 精确比对前次 P6 基线 3895/10/6，sameFailures=true、newFailures=[]、六条 errno1314；均为既有 Windows 符号链接权限，未调整权限或安全断言。本轮新增 8 项全量通过。
- Flutter Web 实际 release build exit0 (18:58:23)，web-productize/version.json 2.0.0+1，未部署；独立 Web QA 18089/15200 运行真实登录/关于页/设备回读及无更新请求，待实际结果。
- 本地新增 .github/workflows/release-plan.yml，仅 workflow_dispatch，contents:read，checkout/upload-artifact 固定官方 commit SHA（GitHub 官方 tag 回读），不在 push 自动执行、不读取发布凭据、不签名、不上传发布包、不发布补丁；手动执行仅生成只读 release-plan.json 审阅报告，7 天保留。YAML 本地结构检查及 release routing/signature 9/9 通过；尚未推送/运行远端 Actions，正式发布和正式 P6 app ID/签名待确认。
## 19:00–19:01 第三批最终验收与正式发行门禁
- 实际 Flutter Web 2.0.0+1 staging 已通过真实隔离账号端到端：初轮仅 Playwright 依赖已随旧 QA 清理导致 MODULE_NOT_FOUND，未声称产品失败；r2 隔离安装官方 Playwright 1.66.1 后 web-productize-r2-exit.json exit0，关于页版本/manifest 相符、真实同账号登录、旧设备 ID 更新版本、界面显示版本、Android 直装整包入口隐藏、运行错误 0、Shorebird 请求 0。实际截图 web-qa/web-about-productize.png、web-device-productize.png；web-qa/cleanup-result.json 19:00:57 只停 18089/15200、清理自己 runtime，正式数据未触碰。
- 第三批验收：Flutter 定向25/25、Python 路由/签名清单9/9、Flutter analyze 0，新增真实 Android 产品化通知阶段15/15（另已验证 9001 OTA 17/17），全量3903/10/6 与旧权限失败精确一致、Web 真实 release 构建及账户 journey 通过。实际 QA 截图已发；没有提交、推送、正式 release 或稳定补丁。保留所有验证产物，QA 服务和模拟器已清。
- 正式 Android 仍是开发占位 com.example.haypet_mobile；确定稳定包名与正式签名所有权是首次发行的下一道门禁。有旧安装/本地数据时必须核对原包名和签名，不能擅改；若首次正式发行可考虑 io.github.yancongya.haypet。私有 GitHub 发行源不能内置凭据，正式 HTTPS manifest/固定下载页需批准。正式发布配置、ARM64 真机、iOS、真正 GitHub 整包下载、GitHub Actions 远端执行仍未验收。此阶段可独立完成的实现与验证已收束，等待用户决定下一段正式发行准备。
## 19:03–19:08 首次正式发行准备（品牌拼写确认门禁）
用户 19:03 确认首次正式发行，原计划候选 Android ID io.github.yancongya.haypet；未授权公开发布。生成与 QA 独立的本地候选 PKCS12 RSA4096 证书，真实私钥条目和 SHA256 回读一致，目录 ACL 限当前 Windows 用户与 SYSTEM、密码 DPAPI 保护，便携恢复备份未验证、不允许正式发行。项目已暂接候选包名及 release 独立签名环境变量门禁，debug/profile 独立后缀；formal-android/signing-negative-result.json 确认无密钥 fail closed，release-graph-result.json 与 debug-graph-result.json 证实 release 含门禁、debug 不依赖正式签名。未开始签名 APK 或真实正式 Shorebird 注册/上传。19:07 用户指出早期 HayPet 可能为 HeyPet 拼写错误，已暂停；核对当前源码普遍沿用旧拼写，正在确认展示名和包名，不擅自修改历史数据键、GitHub 仓库及真实目录。之前候选 ID/签名尚非最终正式配置。

#### 19:44 正名后实际本地签名 APK 与回归（进行中）
- `formal-heypet/signed-local-build-result.json` exit0（Gradle Kotlin 跨盘增量缓存出现告警，编译器回退后仍实际成功），`signed-apk-verified-result.json` exit0；真实 `aapt` 回读 label HeyPet、`io.github.yancongya.heypet`、2.0.0+1；`apksigner` 签名证书 87322b3f36c6a406616d6f2e2dfcc8f8ae0a21579068e9cbb3cc101a03eac844；APK SHA256 c4b37c025b7017b57a53ad70c4c0ca02ccdb64b070779f0e74500070a0b10225，80,116,337 bytes；arm64-v8a/armeabi-v7a/x86_64 均存在实际 libapp.so。本地签名验证候选使用 example.invalid，不是正式分发包、不能收正式 Shorebird patch。
- 新 `scripts/backup-android-signing.ps1` 只在用户交互输入独立恢复口令后生成外部加密备份，没有将正式密钥传输/复制。实际独立临时测试密钥恢复指纹一致、拒绝覆盖，`backup-helper-test-result.json` exit0；真实正式密钥恢复备份尚未验证。
- 后端定向首轮 71/72：Windows 原有安全目录 FD 不支持，库存故意告警且 fail-closed，不是媒体消失。保留 POSIX 精确库存断言，Windows 断言 `secure_inventory_unsupported` 与不完整；所有平台再次真实导出被恢复的媒体与头像逐字节比较。r2 72/72；未放宽生产路径安全。
- Vue 全量首轮 698/699，唯一失败未修改的 media.test.ts 默认 5 秒超时（实际并发启动 Gradle/分析时 6.9 秒），已在 Android 编译结束后启动 `--maxWorkers=2` 全量复测，然后 build；并未修改该测试的超时或断言。独立 AVD HeyPet_Signed_QA（emulator-5568）真实新包首装与启动检查在进行，未使用真实账号或正式 API。

- 19:46:31 `native-startup-result.json` exit0：隔离 Android 16 x86_64 新 AVD 首次安装 Success，冷启动 Status ok，topResumedActivity 为 `io.github.yancongya.heypet/.MainActivity`；UI XML 读回 HeyPet，实拍截图 `signed-app-startup.png` 已复核并发用户；AndroidRuntime 错误日志为空。仅启动，不连接正式服务器/账号，也不是生产 OTA。
- 19:47:28 `native-cleanup-result.json` exit0：仅控制的 HeyPet_Signed_QA/emulator-5568 停止且独立 AVD 删除，候选 APK SHA256 保持一致。旧用户 AVD、QA 证据以及正式业务数据未触碰。Vue 双 worker 复测仍在运行；后继 Flutter Web release 已排队，不并行 SDK 编译。
