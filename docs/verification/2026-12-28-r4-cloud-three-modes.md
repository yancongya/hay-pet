# R4 HeyPet 三模式对齐与验证记录

用户于 2026-12-27 23:56 确认按 BeeCount 4.3.0 三模式完整对齐，23:58 明确要求各种测试和真实界面截图。仅参考 BeeCount checkout `974b6e0` 云配置/备份控制器与 Cloud 设计，不复制其代码。R1 已验收的独立 Docker 协同、服务地址及账号隔离继续保留；R4 为新首发门禁，之前 APK 只作历史候选。

## 当前实现（00:31）
- 云服务三标签：离线模式 / 备份同步 / 云端协同。查看标签不会切换实际数据空间，显式启用，退出真实账号进入本机访客空间前提示且不清除旧账号或 outbox。旧版本保存的是浏览标签，真正有登录会话的用户保持云端协同。备份操作只允许已启用的本机访客模式。
- WebDAV、S3、Supabase 目录独立，旧共享路径按原值迁移；WebDAV 使用配置服务地址下的目录，首次上传按需创建指定目录，不追踪跨域返回地址；S3 使用签名、RFC3986 查询、分页；Supabase 使用用户邮箱/密码 Auth 登录返回用户 JWT、`users/<uid>/` 目录、私有 bucket 与路径 RLS，拒绝服务端密钥。旧 anon-only 配置须补登录；此前放到无用户前缀的旧快照由用户手动下载保存，不自动跨空间拷贝。WebDAV 历史错误的站点根路径不会自动扫描，用户可重新配置原有效目录。未向任何真实第三方存储上传用户数据。
- 备份账号密码、S3 访问密钥改为设备安全存储，旧 prefs 先安全写入并 read-back 再移除；秘密绑定各自服务地址/用户/桶，不可在配置变更时错误复用。Android 禁用系统自动备份以避免密钥跨设备还原错误，显式文件包备份仍正常。
- v2 完整本机快照捕获全部宠物、体重/花费/事件/相册/标签及允许的设置；真实本机附件读入 JSON base64（避免不可信 ZIP 解压）并验证 SHA，当前最大包 128 MiB，超限或缺失附件明确失败。恢复先解析验证、保留稳定 ID、跨本机媒体 namespace 改写、独占文件创建及事务合并，冲突不覆盖，回滚后只清理由本次创建且已确认无索引的附件。相同记录重复恢复无新增；保留现有本机设置。旧 v1 文件或不完整格式仅下载保存，绝不冒充完整恢复。
- iCloud 仅 iOS：Swift MethodChannel 使用 FileManager ubiquity container、串行 FileCoordinator 列表/读取/独占写入、验证路径和大小、实际下载中明示重试。添加现有 iOS 包名对应 iCloud Documents/Keychain entitlement；Apple provisioning 及真实 iCloud 账号仍须验证，Android 不显示此来源。Mac 当前只有 CommandLineTools、无完整 Xcode/Simulator；只读环境对 Swift parser 报 cache 警告，命令 exit0；entitlements plist lint OK，不能推断原生编译或 iCloud 通过。

## 证据
- `output/playwright/r4-three-modes-20261227/`：`r4-secure-regression-result.json` 116/116；`r4-icloud-focused-test-result.json` 24/24（含 iCloud 平台/通道 mock，不是 Apple 实机）；`r4-portable-package-test-result.json` 5/5 真正 Drift DB + 文件系统媒体，跨 namespace、重复、冲突清理；`r4-mode-test-r6-result.json` 15/15；`r4-sigv4-test.log` 4/4（含三项安全存储凭据、源绑定迁移）；`r4-sigv4-independent-r3-result.json` AWS botocore 独立复算中文及空格路径的 GET list / PUT / GET 三签名全匹配。首次发现 list 的空格编码 + 与 %20 不匹配，已修复并复测 3/3；如实保留失败记录。
- `r4-real-dav-test-result.json` 真实 WsgiDAV 4.3.3 连接/上传/列出/下载、拒绝重复上传、停止服务均成功。`r4-e2e-dav-result.json` 真实 WsgiDAV 新目录创建、完整 v2 包上传/list/下载位元一致、跨本机 DB/真实附件恢复通过；`r4-e2e-s3-result.json` 实际本机 S3rver 3.7.1 HTTP 文件后端同一完整链路通过，服务均已停止、QA 文件保留隔离。S3rver 不校验 v4 secret（首测错误密钥仍可下载），并非 MinIO/AWS 生产验证，不能拿它当凭据认证证据；MinIO DockerHub/quay 拉取失败，第三方真实 Supabase 私有账户尚未接入。S3 真正签名独立用 botocore 验证，生产 S3 授权仍待真实服务。
- `r4-full-analyze-r2-result.json` exit0 但随后追加真实 round-trip test 一处 const lint，已修复再进行全量 `r4-final-analyze-r2`、`r4-full-flutter`。历史 6 项 Windows symlink 权限失败须精确重测或比对，不得掩盖。
- Android 新签名候选、截图与实际设备验收正在推进。R4 新候选不上传不发布；实体 ARM64 手机 ADB 尚未连接。

## 00:32 用户纠正：彻底移除旧 Supabase（覆盖以上早期 Supabase 阶段）

最终功能矩阵：客户端离线模式；备份同步 WebDAV / S3 / iOS iCloud；云端协同自建 HeyPet Docker。服务端实例远端灾备仅 WebDAV/S3；不支持 Supabase。Flutter 已删除 provider 枚举、配置、认证及 HTTP 实现，旧配置启动时迁移到离线且删除退役连接字段及安全密码，远端文件不接触。Vue 入口/类型/提示与 Python provider 客户端全部删除，后台启动禁用旧远端及引用计划，保留既有加密配置用于管理员私有归档/显式删除，不保留活跃访问、不改旧数据和历史；API 拒绝创建/启用/测试/恢复旧提供商，上传查询限定有效启用的源且不会将无效选项静默切换到其他源。当前有效配置仅接受所选 provider 的必要字段和路径。用户要求不改实际远端数据；历史文档、迁移判断和回归测试可保留退役名称作为证据。00:37 Flutter 定向 22/22、后端契约8/8初验通过，Web 与最终全量、新 APK 正在进行。旧截图脚本因本次变更取消并清理专用 AVD（无安装），新 APK 截图脚本以最终矩阵验收。


### 01:12 follow-up: local V2 and executable QA

The final offline screen exposes full V2 export/restore and retains legacy file
management separately. The three modes have a visible selected state. Flutter
analysis was clean; 3,939 tests passed, 15 skipped, and six exact Windows
symlink permission cases failed (the same six previously passed on Linux).
The replacement signed candidate is
`output/release-candidates/android-2.0.0-1-20261228-010059/HeyPet-2.0.0-1.apk`,
87,428,707 bytes, SHA256
`cd72e0ce259c26048db31d3dfc5d95433e7aef48e1e6df3dc5d7ed8e3aa2903f`.
Package ID `io.github.yancongya.heypet`, 2.0.0+1, no upload.
Actual Android UI screenshots confirmed the offline V2 screen, WebDAV and
S3 configuration, cloud server endpoint, light and dark modes. Final test
receipt is required before claiming the whole native journey passed.
Canonical two-instance Docker browser run passed and cleaned up, evidence
`output/playwright/qa-docker-web-canonical-20261228/result.json`; narrow S3
dialog personally inspected, footer visible.

The project-local `haypet-check` now routes to `scripts/test-full.py`
(quick/full/acceptance/release), with internal isolated test helpers.
Six runner contract tests passed. The old unsafe legacy runner is replaced.
An explicit cleanup receipt records 29 applied source-patch scripts removed;
screenshots, APKs and test logs retained. Further regression and deduplication
remain in progress.


### 01:52 MinIO 严格权限补验

官方镜像拉取不可用、官方社区二进制归档返回 410。使用 MinIO 官方 GitHub 已公开的 RELEASE.2025-04-22T22-12-26Z 注释 tag（对象 f19c534b9f457773dcd043d977433e1a71525c3b，peeled commit 0d7408fc9969caf07de6a8c3a84f9fbb10a6739e）交叉编译 Linux 测试二进制，SHA256 7dab57908e4e15dcd87131bb61e55882626e65c673752bc71d09b4932a881b41。仅在隔离 Docker 环回服务执行，使用合成账号，无真实 AWS/用户凭据。

`output/playwright/qa-minio-real-auth-20261228/result.json` 所有检查通过且容器已清理：正确凭证上传/list/下载，错误 access key 拒绝、正确 access key + 错误 secret 拒绝；V2 内容和媒体 SHA 一致，实际跨隔离数据库恢复成功。此前 S3rver 只是传输参考，真实 MinIO 验证才是权限门禁。未声称实测某个用户生产 AWS 账号。该流程已合入 canonical `scripts/qa/minio_live.py`，runner 包含 checksum、独立容器和真实回归。


## 2026-12-28 10:27 — Explicit logout to local mode

The authenticated Flutter Web journey previously reached a signed-out visitor
session while the Cloud collaboration tab remained active. The explicit logout
path already persisted local mode but waited on a full queue/secure-credential
reload. It now publishes local mode with auto-sync disabled immediately after
the visitor session is confirmed; the existing session listener owns the
asynchronous reload. The load path reads the mode after credential I/O, so it
cannot restore a stale pre-transition preference.

- Targeted regression: 117/117 tests, including a deliberately delayed visitor
  queue that must not delay offline UI or restore cloud mode when released,
  and a delayed credential reader that cannot overwrite a newer backup-mode
  preference.
- Targeted Flutter analyze: all three files passed without issues.
- Evidence: output/qa-runtime/logout-crossclient-20261228/targeted-result.json
  and targeted-widget.log. Physical-device acceptance/release not included.
- Isolated cross-client browser phase passed and cleaned up (result.json:
  success=true, cleanup=true, snapshot_files=1082, phase=browser).
  Flutter release web build, 28-item analyze, Native Drift/real local HTTP
  (15/15), browser helper tests (20/20), and the real Vue/Flutter Web journey
  succeeded with ephemeral accounts. The route/theme audit recorded 128
  cases with zero error rows; 11 theme checks and no runtime errors.
- Visually inspected evidence/settings-flutter-after-logout-offline.png:
  offline mode marked in use, full local backup visible. settings-journey.json
  confirms same-context logout/relogin, offline different-field merge,
  refreshed/relogged, UI auto-sync restoration, and fresh login; 11 non-default
  persistence fields. All credentials/test data stayed isolated.
- Browser source snapshot and current provider content match after only LF
  normalization; source-comparison.json records both SHA-256 fingerprints.
  The browser phase is not a fresh full protocol run or physical-device test.
  No push, release, device install, or real account changes were made.

### Full regression after the logout fix (10:56 CST)

`output/playwright/qa-flutter-post-logout-20261228/qa-report.json`: Flutter analyze passed; Windows suite 3944 passed, 15 skipped, six symlink privilege failures; exact six unchanged tests passed on Linux. Gate passed with source SHA-256 unchanged (`b954019aa0d9e107058d20d18e39cd52ce6170c6ac34522cb7ebd3367dd29644`). This is not a zero-failure Windows-only result. Latest signed local APK is being rebuilt using the existing no-upload command; no physical-device operation or release/push was initiated.
### Physical Android DEV hot development (11:32 CST)

User authorized one independent debug install. Actual phone package `io.github.yancongya.heypet.dev` started in debug mode; the production package retained its 09:14:58 install time. Flutter machine `app.restart` with `fullRestart=false` returned code 0, reloaded 3/2490 libraries in 2430 ms, and PID 18074 stayed unchanged. Visual review confirmed the offline-first home card, optional self-hosted server entry, centered five-tab navigation. Evidence: `output/qa-runtime/physical-dev-hot-reload-20261228/result.json`, `after-hot-reload.png`. Session remains attached. Debug startup emitted a Drift multiple-database warning requiring investigation; no data corruption observed. The formal APK is not installed or published; this is DEV validation, not formal candidate acceptance.