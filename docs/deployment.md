# 部署指南

本文是部署与发布方案的唯一工程入口，进度只记录在
[当前计划](PLAN.md)。下方 Docker 命令是现有本地入口，
不代表已通过 NAS、公网或正式签名安装包验收。

## Docker Compose

当前受支持的部署为 SQLite 单实例：

```bash
docker compose up -d --build
docker compose logs -f haypet
```

- Web/API 地址：`http://localhost:5180`
- FastAPI 容器端口：`8080`
- SQLite 数据目录：`./data`
- 数据库 schema：应用启动时由 SQLAlchemy `create_all` 与 SQLite 兼容性 helper 初始化

当前没有完整的 PostgreSQL 运行时支持或正式版本化迁移系统；旧 PostgreSQL Compose overlay 仅保留参考，缺少驱动和迁移验证，不能作为可用部署入口。项目没有 Alembic 配置，不能运行 `alembic upgrade`。生产部署前需评估数据库迁移方案和数据备份策略。

数据库为空时，应用会创建初始管理员。可以在 Compose 环境中设置 `BOOTSTRAP_ADMIN_EMAIL` 和 `BOOTSTRAP_ADMIN_PASSWORD`；未显式设置密码时，随机密码会输出到首次启动日志，并尝试保存至数据目录的 `.initial_admin_password`。请限制日志与该文件的访问权限，并首次登录后修改密码。

## 环境变量

| 变量 | 当前默认值 | 说明 |
| --- | --- | --- |
| `DATABASE_URL` | `sqlite:///./haypet.db`；容器为 `sqlite:////data/haypet.db` | 仅 SQLite 受支持 |
| `JWT_SECRET` | 开发占位值 | 部署时必须替换为强随机密钥 |
| `CORS_ORIGINS` | 配置类中的本地开发源 | 生产环境应限制为实际域名 |
| `REGISTRATION_ENABLED` | `true` | 生产环境按需关闭公开注册 |
| `DATA_DIR` | `./data`；容器为 `/data` | 上传、备份等持久化数据目录 |
| `WEB_STATIC_DIR` | `./static`；容器为 `/app/static` | Docker 镜像内的 Vite 构建产物 |
| `BOOTSTRAP_ADMIN_EMAIL` | `owner@haypet.com` | 仅空数据库首次启动使用 |
| `BOOTSTRAP_ADMIN_PASSWORD` | 自动生成 | 建议在受控部署环境显式提供一次性密码 |

配置字段的代码默认值以 `server/src/config.py` 为准；Docker Compose 会覆盖容器所需的数据库与运行目录。

## 更新与备份

发布更新前先备份 `./data`，然后重新构建并启动：

```bash
docker compose up -d --build
```

SQLite 在线备份示例：

```bash
mkdir -p data/backups
sqlite3 data/haypet.db ".backup data/backups/haypet-$(date +%Y%m%d).db"
```

恢复前停止服务，并确认备份文件与目标数据库属于同一实例：

```bash
docker compose down
cp data/backups/haypet-YYYYMMDD.db data/haypet.db
docker compose up -d
```

## 健康检查与反向代理

| 端点 | 用途 |
| --- | --- |
| `GET /healthz` | 存活探针 |
| `GET /ready` | 就绪探针 |

生产部署应通过 Nginx、Caddy 或等效代理启用 HTTPS，并限制管理端点、初始管理员凭证和数据卷访问。不要将开发用 `JWT_SECRET`、SQLite 文件或管理员密码提交到仓库。

## BeeCount 对齐与当前差距

参考的是仓库内只读快照，不宣称是上游最新版本：BeeCount `52f5920`、
BeeCount-Cloud `3a7088e`，两者提交日期均为 2026-06-23。

| 参考入口 | 借鉴内容 | HeyPet 适配边界 |
| --- | --- | --- |
| `reference/BeeCount/.github/workflows/release.yml` | 标签触发 Android APK/AAB、iOS 构建、发布产物 | 固定 SDK/依赖，正式发布缺签名必须失败，不能照搬备用签名或 unsigned 产物作为正式包 |
| `reference/BeeCount/lib/services/update/update_checker.dart`、`update_downloader.dart`、`update_installer.dart` | 检查版本、下载进度、重试、完整 APK 安装 | 这是整包更新，不是 Dart 热补丁；按实际 ABI/渠道选择产物，不照搬“第一个 APK”或默认 arm64 的假设 |
| `reference/BeeCount-Cloud/.github/workflows/release.yml` | 测试后构建带版本的 Web/API Docker 镜像 | 发布不可变版本和 digest，不依赖 `latest` 回滚，不在锁文件失败时放宽依赖安装 |
| `reference/BeeCount/lib/cloud/sync/` | 独立同步协调与错误恢复 | 保留 HeyPet 的账号、实体、游标和媒体契约，不换成账本模型 |

2026-11-03 源码检查：

- 尚无 HeyPet `.github/workflows/` 发布流水线，也未接入 Shorebird。
- Android 的 `flutter/android/app/build.gradle.kts` 仍为
  `com.example.haypet_mobile`，release 使用 debug 签名。
- iOS 当前标识为 `com.haypet.haypetMobile`；两平台应分别确认稳定标识，
  不要求标识文本相同。正式分发后不能随意更换应用 ID 或签名。
- Flutter 当前版本是 `2.0.0+1`，设备注册仍发送 `flutter-preview`。
  需要由真实构建元数据贯通设置页、设备记录、安装包和发布清单。
- Compose 仍有开发 JWT 占位值、公开注册和所有网卡端口绑定；不能直接用于公网。
- 原生 Drift 已有 schema version 8 的升级代码，服务端主要是 SQLite
  启动兼容 helper；均未完成已安装旧版本到新版本的全量数据保留验收。

## 四条独立更新路径

| 更新对象 | 推荐方案 | 不应混用 |
| --- | --- | --- |
| Web/API | 同一版本镜像部署，持久化数据留在镜像外；Web 提示刷新 | 不以 Vite 热重载作为发布，不在编辑/上传/播放中强制刷新 |
| Android/iOS App | Android 直装渠道为签名 APK；Play 为 AAB/商店更新；iOS 为 TestFlight/App Store | Play 版本不使用站外 APK 自更新，不能把 unsigned IPA 当可安装正式包 |
| 配置、标签、记录、图片/视频/音频 | 现有账号 API、增量同步、媒体上传下载和本地缓存 | 不需要重新发 App；不为这些内容引入代码补丁或另建同步中心 |
| Flutter Dart 修复 | 首个正式发布前准备 Shorebird 签名基包及测试轨道；支持兼容的 Dart-only OTA 补丁 | 原生代码、插件原生部分、权限、引擎、打包资源变化走整包；不能视为绕过商店审核 |

### P6 热更新实施与验收（2026-12-27）

用户明确要求发版时支持热更新。将其列为首次正式分发的准备项，而不是事后再更换安装包机制；当前仍未接入 Shorebird，也没有授权真实发布。Windows 实际 Flutter SDK 为 3.44.4，项目版本 `2.0.0+1`。先完成 M5 与签名/应用标识确认，再进行 P6：

1. **签名基包**：确定 Android/iOS 渠道、稳定应用 ID、签名所有权、正式版本及 build number。在隔离 staging 由 Shorebird 构建基包，核对 Flutter 版本和插件兼容性。普通 Flutter 包不能接收其补丁；首次基包升级必须验证本地未同步记录、媒体、账号会话及设置保留。Android 直装渠道可提供签名 APK 的完整升级，商店渠道走对应商店。
2. **统一发布入口**：同一提交的测试与候选产物通过后，根据变更范围生成 `patch` / `full-release` / `web-deploy` / `data-sync` 决策及原因。仅 Dart 兼容差异可走补丁；涉及原生插件/权限、引擎、签名、应用标识、不可兼容数据库变更则拒绝补丁、走整包。不得自动把每次 git push 推给正式用户，必须先 staging 实测后获得发布授权。
3. **应用内更新体验**：关于页显示真实版本/build/patch 和渠道；启动与回到前台非阻塞检查，使用可配置受信任轨道，显示下载进度/失败重试/已下载待重启。编辑、上传、同步队列、媒体播放中不强制重启；待安全时机经过确认重启生效。离线继续运行已信任版本，不清空用户数据。
4. **签名、回滚和灰度**：staging 轨道→真实账号/Android与iOS兼容验收→推广正式轨道，保存基包与补丁版本、对应 commit、构建工具版本、签名指纹、摘要与回滚记录。启用补丁签名验证；不允许未签名补丁、无匹配基包、错误渠道、故障时静默覆盖数据库。撤回仅针对对应版本/平台/轨道，离线设备无法保证立即撤回；修复补丁与数据库迁移单独处理。
5. **验收门禁**：实际安装同签名基包、测试轨道下载一次 Dart-only 补丁、更新前后冷启动观察界面版本与 patch 号、断网/下载失败保持原版本、恢复网络、签名失败拒绝、再回滚并验证同用户/待同步记录与媒体不丢；Android APK/AAB 与 iOS 版本各自验证，Web 更新提醒不打断编辑。无法实际安装的渠道标为待验收。

SDK 能力需按实际基包版本验证。官方 [Code Push](https://docs.shorebird.dev/code-push/) 和 [Asset support](https://docs.shorebird.dev/code-push/assets/)（2026-12-27 核对）说明，Android/iOS 的 Flutter assets 补丁要求由 Flutter 3.50.2 或更新版本构建的基包；当前 3.44.4 必须只按 Dart-only 试验，资源变化走整包，不以 `--allow-asset-diffs` 作为资源更新捷径。若主动升级 SDK，应独立回归后再改变路由规则。官方 [How devices get patches](https://docs.shorebird.dev/code-push/how-devices-get-patches/) 及 [Patch signing](https://docs.shorebird.dev/code-push/guides/patch-signing/) 明确区分下载、冷启动生效与签名检查；正式实现前再次核对 SDK 和渠道政策。Shorebird 服务、账号、签名密钥和额度需单独确认，不能假定已有 HeyPet Tunnel 自托管该服务。业务配置与媒体仍通过既有同步接口。

### 本地发布门禁与版本信息（P6 第一批）

- 使用 `package_info_plus` 8.3.1 读取**已安装包**版本与 build（Web 为实际构建生成的 `version.json`），其 [依赖要求](https://pub.dev/packages/package_info_plus/versions/8.3.1) 与本仓 AGP 8.11.1、Gradle 8.14、Java 17 相容，不为版本读取升级整个 Android 工具链。Flutter 关于页和设备注册/心跳共享同一读取器；读取失败显示未知，不用虚构版本覆盖后端。现有设备 heartbeat 可选 `app_version` 字段（20 字符上限），不传保持旧值；账号及撤销过滤不变。旧版无 body 心跳继续支持。
- `--dart-define=HAYPET_RELEASE_CHANNEL=staging` 显式描述构建渠道，默认 development；web/Android direct/Play/iOS TestFlight/App Store 必须与目标平台相符。这里是构建声明，不等于商店安装来源或 OTA 权限，关于页明确当前尚未接入签名补丁服务。正式版本与 build 仍由用户批准，不把 QA 的 `2.0.0+42` 作为正式发版版本。
- `python scripts/plan-release.py --base <签名基包对应提交> --target <候选提交>` 只读 Git 差异，输出建议 `patch-candidate` / `full-release` / `web-deploy` / `manual-review`；`--worktree` 可审计尚未提交的本地候选。纯 Dart 路径只是热补丁候选（实际还须审查协议/数据兼容、SDK、签名基包及 staging）；native、资源、依赖、数据库及生成代码强制完整发版，混合后端和 Dart 不自动热补丁。未知范围人工核对，输出永远 `publish_authorized=false`，不触发构建/上传/发布，也不从 Git diff 猜测业务数据同步。当前此入口仅负责分类审计，正式 release 执行器待签名/渠道确认。

### 更新客户端（P6 第二批本地接入）

采用官方 [`shorebird_code_push` 2.0.7](https://pub.dev/packages/shorebird_code_push/versions/2.0.7) 适配器，不自行下载/执行 Dart 文件。普通 `flutter build`、Web、未配置或不兼容渠道不会访问补丁服务，关于页显示“当前构建不支持签名热补丁”。未来真实 `shorebird init/release` 经用户批准后，由生成的真实 `shorebird.yaml` 配置 `auto_update: false`，且发布基包固定启用签名验证；不得伪造 app_id 或自行签名配置。自动检查由应用首帧后和 resume 触发、至少5分钟间隔，手动检查可绕过间隔但不会并发下载。staging/TestFlight 请求 staging track，Android 直装/Play 和正式 iOS 请求 stable track。仅在 updater 实际可用的目标构建中请求；启动不用等待网络，后台下载不会强制关闭应用。

补丁下载返回成功本身不等于已安装或下次可用：读取 current/next patch，不同才显示待重启；rollback 到基包同样提示安全冷启动。SDK 的 `checkForUpdate` 对网络失败可能返回 `upToDate`，因此显示“未检测到待重启补丁、可检查更新”，而不是无条件声称最新。检查/下载显示不定进度（SDK未提供百分比），失败保留已运行补丁，支持稍后重试；待重启仅提示保存操作并手动关闭重开，不清理数据、不强制重启。官方 [设备获取补丁接口](https://docs.shorebird.dev/code-push/how-devices-get-patches/) 为状态行为依据；真实签名基包、轨道补丁、冷启动与回滚仍须独立实测。

## 发布工作流

1. 先完成 Phase 22.1 真实账号回归和对外暴露的安全门禁。
2. 确认发布仓库、应用标识、签名所有权、渠道、正式域名和版本规则。
   不替用户猜测首个版本号，不自动建立商店账号或上传签名。
3. 在一个发布入口中执行现有测试脚本、类型检查、构建；固定依赖和工具链。
   标签关联源 commit、版本、递增 build number、更新说明和各平台产物。
4. 先生成候选产物：签名 APK/AAB、按已授权渠道签名的 iOS 包、Web/API 镜像。
   检查摘要、签名和安装结果；无 Apple 工具链/签名时该平台标记待验收。
5. 更新信息先复用 Release 元数据，不建设额外后台配置中心。必要时由 CI 生成
   小型静态清单，包含平台、渠道、ABI、版本/build、URL、大小、SHA-256、说明。
   原始 GitHub 用户令牌和云端服务凭据不得嵌入客户端；摘要不替代平台签名校验。
6. 在 NAS 独立 staging 数据目录部署候选镜像并接入既有 Tunnel，完成公网同账号验收。
7. 人工批准后发布正式渠道并推广相同镜像 digest；记录回滚点。提交、推送、
   打标签、上传安装包和切换正式路由各自需要明确授权。

Android 首次签名分发前应备份签名并固定证书。当前示例包名/debug 签名安装的
数据不能假定能被新应用 ID/正式签名直接继承；应先使用现有账号同步或完整导出
迁移，且保留尚未同步的本地数据，不能要求卸载来完成升级验收。

## 既有 NAS Tunnel 方案

推荐拓扑：`Web/Flutter -> HTTPS 公网域名 -> 既有飞牛 Tunnel -> NAS HeyPet Web/API -> 持久化数据`。
Web 同域使用 `/api/v1`，Flutter 指向同一 HTTPS 后端。Tunnel 只提供入口，不存储
业务数据，也不实现多端同步；当前同步职责仍在 FastAPI、WebSocket 和客户端。

- 复用现有飞牛内置 named Tunnel，不新增 `cloudflared` 容器，不开公网路由器端口。
- NAS 服务注册、状态、升级/回滚归 `agent-ops` 与项目 adapter；入口和 DNS 归
  `fnos-tunnel-docker`。先只读检查已注册服务/路由，再复用已有能力。
- 主机、端口和路径以 Agent Ops 当前配置为准，不从旧文档猜测；实际部署前
  确认 staging 域名及源站地址。宿主机连接器优先 loopback 绑定；若连接器在容器内，
  必须验证其网络可达性，不能误把连接器自身的 `127.0.0.1` 当作 NAS 服务。
- 数据根独立于源码与镜像，staging/prod 分离；SQLite 保持单应用写入实例，
  不通过扩大副本数解决并发。数据库、媒体和加密备份所需密钥一起规划恢复。
- JWT、签名、NAS/CF 和备份密钥来自全局 NAS-backed `bwvault`，文档只保存稳定别名。
  Token 验证通过不代表具有 DNS/Tunnel 管理权限，需分别核对。
- 公开注册、CORS、跨域媒体、上传限额和后台访问按环境显式配置。CORS 列表应使用
  JSON 字符串格式，例如 `'["https://<confirmed-host>"]'`，不是逗号拼接字符串。
- 不要把 Tunnel 当作无限制的音视频 CDN。公开 hostname 的视频、大文件与上传
  边界应按实际套餐和最新条款单独复核；必要时使用专用服务或独立媒体源。
  Web/API 入口和媒体分发分开验收，使用受控媒体域名及鉴权 URL。
  当前 S3/WebDAV/Supabase 能力是快照备份，不等于已实现对象存储媒体源，需单独适配。
- 如用 Cloudflare Access 保护整个 staging，先验证 Flutter 原生登录可用；不能把
  Access service token 编进 App。正式账号 API 保持应用层鉴权，管理员边界单独控制。

公网前的必需检查：

1. `/healthz` 返回 200；数据库失败时 `/ready` 必须真实返回 503，且不泄露连接细节。
2. 默认 JWT/管理员凭据不得使用；修改密码、禁用、删除后旧 JWT/PAT/实时连接不能继续访问。
   客户端已获知 HTTP 401/403 后也应停止该会话的自动重连，明确提示重新认证，
   不能仅拒绝后端访问却在界面继续显示“连接中”。客户端联动已实现并通过
   自动化和真实账号浏览器复验；失效启动为零连接尝试，证据记录在 Phase 22.1。
   访问日志需对 WebSocket query token 等凭据脱敏，禁止记录原始令牌。
3. 审核当前 `server/src/main.py` 的 `/uploads` 静态挂载，明确私有媒体的鉴权或
   限时签名访问方案；不可猜测的文件名不等于账号访问控制。备份文件不能落在公开路径。
4. HTTPS 登录、媒体下载/Range、分块上传、WebSocket 重连、AI SSE 和启用时的 MCP SSE
   均通过真实域名测试。认证 API/用户媒体不放共享缓存；不要仅凭 `/healthz` 宣布部署成功。
5. 根据实际 Cloudflare 套餐验证上传上限与超时，沿用现有分块上传，长任务用进度/任务查询。
6. Web 与 Flutter 登录同一真实账号，核对 user ID，双向修改配置消费/标签/记录、上传音视频，
   断线重连后核对后端及另一端；受测普通账号不能访问其他账号或管理员数据。

本地 Range 回归已定位旧 Starlette 0.38.6 会忽略 Range 请求，导致视频进度条
变化但实际画面回到开头。服务端现固定 FastAPI 0.135.1 / Starlette 0.52.1，
复用官方静态文件响应；`server/tests/test_media_ranges.py` 覆盖区间、后缀、
开放结束区间、越界和 HEAD。此项不代表公网 Range、私有媒体授权或完整依赖
安全审计已通过；这些仍是发布门禁。

## 升级数据保留与回滚验收

- 发版前先闭合记录写入与同步变更流：Web/Flutter 通过普通 REST 新增、修改、删除
  与 `/sync/push` 必须产生一致的变更语义，业务写入和变更日志在同一事务内完成，
  提交成功后才通知其他设备。验收需覆盖增量游标、删除 tombstone、幂等及失败回滚；
  刷新页面能读到数据不能替代这项验证。三类普通记录 REST 路径现已实现并
  通过事务/游标/回滚测试；三类 record `/sync/push` 现也写入业务表和附件索引，
  并验证字段、所有权和失败回滚。2026-11-03 的统一脚本还通过了真实账号的
  Dart 待提交队列、普通 REST 与第二份 Drift 数据库之间的三类记录往返及真实
  附件上传；此测试未经过原生 UI 或 `Syncing*Repository` 包装层。原生账号队列隔离、断网重连、历史日志未落库
  数据修复和 Drift 秒级时间精度仍需独立验收，不能由接口测试推导完成。
- 账号专属配置、默认头像覆盖和客户端缓存必须跟随认证会话隔离，切换账号后
  旧请求不能写回新会话。Web 有效配置状态和 Flutter 持久缓存已完成账号隔离
  修复及自动化，实际 A -> B -> A 切换也已通过，证据在 Phase 22.1 中单独记录，不能仅凭
  同账号配置拉取通过认定完整。
- 保留服务端数据库、媒体、Flutter Drift、待提交队列和账号归属，升级不得重置数据库。
- 测试旧 App + 新服务端、新 App + 新服务端以及约定的回滚组合。优先兼容性新增，
  不删除旧客户端依赖字段；协议/schema 不兼容时明确提示升级，而非静默丢字段。
- 用真实账号在旧安装包中制造未同步记录，覆盖安装升级，恢复网络后核对两端数据、
  标签删除状态、配置版本和附件字节；不能用干净安装替代这一测试。
- 迁移先对 staging 数据副本验证，保存执行版本及恢复点。SQLite 数据库备份需要与
  媒体清单一致，必要时维护窗口停写或使用一致性快照，不只复制一个在线 DB 文件。
- 回滚旧镜像不等于回滚 schema。仅在旧版本兼容现有 schema 时直接回退，否则使用
  已演练的修复发布或一致性恢复方案，并说明恢复点之后数据的保护/重放方式。

## 官方核对入口

调研日期：2026-11-03。实现或上架前重新核对，不把本节当成永久政策许可。
本轮发布方案以本地源码对比为依据。官方检索已核对 Shorebird patch/rollback
说明和 Cloudflare WebSockets 文档：assets/原生变化仍有补丁限制，回滚需要
客户端连接并在下次启动生效，Cloudflare 网络更新也可能断开已有 WebSocket。
因此必须保留离线基包、明确补丁版本，并独立验证重连后的增量追赶。
Apple/Google 审核原文、实际 CF 套餐和媒体分发条款仍需在正式接入前复核，
不宣称完整政策审查或已取得上架许可。

- Shorebird FAQ / patch / rollback：`https://docs.shorebird.dev/code-push/faq/`
- Shorebird 补丁限制：`https://docs.shorebird.dev/code-push/patch/`
- Shorebird 补丁回滚：`https://docs.shorebird.dev/code-push/rollback/`
- Shorebird 补丁签名：`https://docs.shorebird.dev/code-push/guides/patch-signing/`
- Apple App Review Guidelines 2.5.2：`https://developer.apple.com/app-store/review/guidelines/`
- Google Play Device and Network Abuse：`https://support.google.com/googleplay/android-developer/answer/9888379`
- Cloudflare published applications：`https://developers.cloudflare.com/tunnel/concepts/routing/`
- Cloudflare WebSockets：`https://developers.cloudflare.com/network/websockets/`
- Cloudflare 视频/大文件策略：`https://developers.cloudflare.com/fundamentals/reference/policies-compliances/delivering-videos-with-cloudflare/`

### P6 第三批：Shorebird 主更新 + Android 直装整包兜底（2026-12-27）
此前准备段落如与本项冲突以最新实测为准：私人测试 app 2.0.0+9001 在 Android x86_64 模拟器完成真实 signed OTA 下载、冷启动、回滚与待同步数据保留 17/17。生产 app ID 与签名未授权。Shorebird 用于匹配基包的 Dart 小补丁；当前 Flutter 3.44.4 仍将资产、插件、权限、引擎变更路由到完整版本。
- Android direct 整包更新可选编译参数 HAYPET_ANDROID_RELEASE_MANIFEST_URL（受批准 HTTPS JSON）、HAYPET_ANDROID_RELEASE_PAGE_URL（固定受批准 HTTPS 下载页，例如 GitHub Releases 浏览器页面）、HAYPET_ANDROID_RELEASE_CERT_SHA256（正式签名证书 SHA256）；三者缺失即禁用整包检查。当前 GitHub 仓库私有，不可在客户端内置 PAT；不得把源码或安装包公开作为绕过手段。真实下载入口和 manifest 托管位置待用户明确批准。Android Play、iOS、Web、staging、development 不走此检查。
- 生成候选元数据：python scripts/plan-release.py android-manifest --apk <signed.apk> --package-id <approved-id> --cert-sha256 <approved-certificate-fingerprint> --aapt <sdk-aapt> --apksigner <sdk-apksigner>。命令只在本地读取 APK 验证实际包名、稳定版本、build number、签名及摘要，输出 JSON，不签名、不上传、不发布；CI 仅在正式批准并验证完整 APK 后将真实 manifest 放到已批准的 HTTPS 位置。实际系统覆盖安装仍由 Android 验签。客户端不会使用 JSON 指定任意下载网址，也不会自动安装。
- 应用启动/前台自动检查，已下载热补丁提示保存操作并手动重启；整包发现更高版本才出现非模态通知，主动点击后打开固定页。关于页保留独立入口。先验证 staging/签名/数据，再人工批准正式 stable 或 GitHub Release，不能按每次 push 自动推广。
- 原生浏览器入口复用官方 url_launcher 6.3.0（https://pub.dev/packages/url_launcher/versions/6.3.0），引入原生插件，必须随下一个基包发布而非旧基包 OTA。实际测试记录见 verification/2026-12-27-p6-update-preparation.md。
正式发布前置只读工作流：.github/workflows/release-plan.yml 手动输入已验证的基包 Git ref，比较所选 revision，执行发布路由单测并保存审阅用 release-plan.json。只读权限，不含发布令牌或自动正式推送。当前文件仅本地准备，尚未推送、未真实运行 GitHub Actions。正式 CI 的真实签名、Shorebird app ID 与发布审批需用户后续确认。

### P6 第四批：HeyPet 首次 Android 发行准备（2026-12-27）

19:36 品牌确定为 **HeyPet**，正式 Android 标识 `io.github.yancongya.heypet`；这是首次正式发行前的更名，未注册正式 Shorebird 应用，未发布安装包。此前 `Hay!Pet`、`com.example.haypet_mobile` 与未发布的 `io.github.yancongya.haypet` 均不是正式身份。旧测试包和独立 Shorebird QA 应用继续保留，不在原设备上覆盖安装。Flutter 内部包名 `haypet_mobile`、历史 `haypet.*` 数据键、API/数据库/导出 schema、`/HayPet` WebDAV 默认远端目录及 iOS 原 bundle ID 保持不变；Git 私有仓库和本地工作目录未改名。旧开发安装的本地数据需通过已验证同步或导出/导入迁移，不假定跨包 ID 自动转移。

Android release 签名使用独立 PKCS12 RSA4096 证书；已验证私钥条目、证书 SHA256 与独立 RSA 证书一致。证书 SHA256：`87322b3f36c6a406616d6f2e2dfcc8f8ae0a21579068e9cbb3cc101a03eac844`。密钥在仓库外的受限 Windows 目录保存，密码受当前用户 DPAPI 保护，不写入 Git 或报告。历史未发行的候选密钥已标记 superseded，原测试签名保持原样。正式发布前必须完成独立加密可恢复备份与指纹验证；实际 release 构建必须提供既有 `HAYPET_ANDROID_*` 变量，缺签名拒绝运行，不再降级 debug 签名。

品牌修正覆盖 Android/iOS 显示名称、Flutter 两语种资源及生成文件、双 Web/PWA、报告/AI/MCP 展示文本与当前项目说明。原生配置检查包含包名/类路径/应用标题及 Web/iOS 标签。当前本地验证 APK 使用不可访问示例 API `https://example.invalid/api/v1`，不作为发布包、不绑定正式 OTA 或真实下载源。正式 Shorebird app ID、下载入口、备份恢复及正式发布需另行验收。

独立恢复工具：在原 Windows 用户环境运行 `pwsh -File scripts/backup-android-signing.ps1 -DestinationDirectory <现有独立备份目录>`；本地交互输入两次至少 16 字符的备份口令，工具从 DPAPI 解密源密钥并重新加密 PKCS12，验私钥条目和证书指纹，拒绝覆盖、拒绝仓库及源目录内的目的地。另行保管备份与口令；工具已用临时测试密钥验证，正式密钥尚未完成便携备份。不要在聊天中提供口令。


### 首个正式版本放行清单（本地候选 ≠ 发布）

- [x] 确定 HeyPet 品牌与 Android 稳定标识 `io.github.yancongya.heypet`；真实候选签名证书固定，旧测试签名不作正式签名。
- [x] 私人验证渠道的签名 OTA、自动提示、手动重启、回滚、同账号待同步数据保留已真测；普通 APK 不冒充 OTA 基包。
- [ ] 最终源代码审阅、候选对应可追溯 Git revision 与正式版本/build number 确认，独立客户端/Cloud 构建证据及兼容矩阵。最后一轮本地验收进行中；不自动提交、推送或发版。
- [x] 正式签名密钥已生成实际加密 PKCS12 恢复副本并通过实际私钥挑战签名/验签，原证书和密钥未变；用户要求自动进行，恢复口令隔离以 Windows 当前账户 DPAPI 加密保管。
- [ ] 完成异地/独立介质备份及恢复口令脱离 Windows 账户保管：当前 F 盘副本和源密钥共享物理盘；系统重装前将恢复口令纳入个人独立密码管理器。
- [x] 用户批准并注册独立正式 Shorebird app：21:09 实际回读正式 HeyPet 无 release/patch，QA 项目保留，正式工程配置独立 ID、严格签名。
- [ ] 正式基包/补丁签名渠道的候选实测与审批：当前只构建不上传的隔离候选；需真实 endpoint、可恢复签名备份和用户另行批准后执行正式基包/更新回滚，不误用测试 app_id。
- [ ] 用户确认实际 Cloud HTTPS endpoint、整包 manifest 和固定下载入口。私有 GitHub 不能内置 PAT，可选授权浏览器下载页面+独立可读签名元数据或用户明确批准的其他分发入口；不擅自公开源代码或上线。
- [ ] ARM64 目标真机安装/升级与旧数据同步或导出迁移验收；iOS 作为独立签名/发布后续任务。模拟器及本地 candidate 不是已发行。
- [ ] 用户批准正式发布/生产 Cloud 迁移与备份恢复检查，记录镜像 digest、APK/补丁摘要、release 记录、已部署版本，并与旧版本兼容验证。D1 项目物理拆仓为后续专项，不阻塞现有单仓首发。


截至 20:56：本地 S2 签名候选、Android x86_64 模拟器首次安装/关于页、Flutter Web release、Vue release、Web 真实管理端及本地 Cloud Docker `heypet-local-qa:20261227-s2` 均实测通过；候选仅 `example.invalid`，Docker仅隔离本地，未上线。后端此前 Windows 无符号链接权限阻塞的6项已在实际 Linux Docker 补验6/6通过；Flutter 对应六项正在独立官方3.44.4 Linux工具链补验。实际生产 release、签名便携恢复、正式后台URL/OTA、真实ARM64/iOS及跨版本生产兼容仍不声称完成。

## 21:09 正式发行准备（仅本地，不公开）

- 用户 21:06 选择继续正式发行准备，暂不公开发版。通过已登录的 Shorebird CLI，实际确认唯一拥有管理权限的组织，先检查所有现存/归档应用，使用 `shorebird init --display-name HeyPet --org-id ...` 注册正式项目；退出码 0，独立 app ID `2d74b198-4a87-4859-a701-2cc6b203b4c3`。二次实际 `shorebird apps list` 回读正式项目 `HeyPet - -`（无发行或补丁），原 `HayPet OTA QA` 仍是 2.0.0+9002、patch 1，未变动。
- 正式 `flutter/shorebird.yaml` 与 pubspec asset 已落在本地正式工程；auto_update: false（仅现有业务逻辑控制检查及 track），patch_verification: strict。CLI 默认 Shorebird 管理签名公钥，与此前 QA 实测模式相同；Android 安装包仍使用独立正式 RSA PKCS12 证书，不降级 debug。无上传或发布。证据见 `output/playwright/formal-release-prep-20261227`。
- 正在进行仅本地的 Shorebird `release android --no-upload` 2.0.0+9101：隔离测试编号、example.invalid API、不可发布的候选，后续正式 2.0.0+1 必须以经用户确认的真实 HTTPS endpoint 与下载/manifest 配置重新构建。不得上传该离线候选或使用 upload-from。
- 当前生产配置文件、部署示例和 Flutter 默认只发现占位域名/localhost；仍需要用户确定实际部署及下载来源。正式 Android 签名密钥的便携恢复副本仍需用户在本地安全输入恢复口令，独立保存；不经聊天传递任何私钥或口令。D1 继续延后。

- 21:11：准备独立物理 C 盘受保护签名恢复目录（C/D/E/F 映射检查：C 磁盘1，F 磁盘0），仅当前账户和 SYSTEM 可访问。未复制正式私钥；等待用户本地安全输入口令，之后验证恢复证书/私钥条目。建议最终再保留一份离线异地备份。

### 21:16 自动正式签名恢复备份

用户要求 F 盘其他目录并自动执行，不再等待手动输入。新增现有 `scripts/backup-android-signing.ps1 -Automatic -RecoverySecretDirectory ...` 路径，原交互路径保留；32 字节系统密码学 RNG、PKCS12 加密副本、DPAPI 当前用户口令独立保管、目录 ACL 校验、拒绝覆盖、恢复证书匹配、失败仅清理本次暂存文件。实际一次性 QA 独立密钥测试：恢复、拒绝覆盖、清理全部通过（automatic-recovery-qa-result.json）。

真实正式恢复副本：F:\HeyPet-Backups\heypet-android-release-recovery.p12（4360 字节）；口令独立在当前 Windows 用户 C 盘受限目录 heypet-android-recovery-password.dpapi（仅当前用户/SYSTEM），无明文、无 Git、无上传。实际用 DPAPI 口令加载便携 PKCS12、临时内存私钥执行挑战签名并公钥验签，证书 SHA256 `87322b3f36c6a406616d6f2e2dfcc8f8ae0a21579068e9cbb3cc101a03eac844` 一致；源正式 P12 SHA256 不变（automatic-recovery-actual-result.json）。当前副本位于和源相同物理盘，所以仍需独立介质备份。系统重装前需要用户在本地可信会话迁移 DPAPI 恢复口令至独立密码管理器，不能依赖重装后解密 DPAPI。不得在聊天/日志中输出口令。此处是实际备份恢复验证，不是已完成异地灾备。

正式 Shorebird 只本地构建 2.0.0+9101 于 21:16 退出码 0：CLI manifest app ID 匹配正式项目、Flutter 3.44.4、patch_signing managed；明确 no-upload、example.invalid API。AAB 在 offline-only-9101；另外实际 APK 三 ABI / 9101 / HeyPet 名称回读匹配。仅限内部离线验收，不可公开或使用 upload-from；正式 2.0.0+1 要用真实地址重新构建。

### 21:22 正式热更新候选实机模拟器验收、下一次一键构建

实际 APK 86,557,219 bytes，SHA256 `e0d4d99bab14690ef6b32f18a8e04e5c043099cc64266153e61a261c786c3afd`，aapt/apksigner 证书名称/包 ID/版本 2.0.0+9101/三 ABI 通过。实际 formal Shorebird app list 再次回读 HeyPet - -，QA 未改变。x86_64 独立 Android 16 模拟器安装、启动、首页、设置、关于页实测通过：android-direct，热更新状态为「未检测到待重启补丁，可检查更新」，整包渠道未配置，服务端能力未知（有意使用 example.invalid），检查按钮交互后界面正常，AndroidRuntime 无崩溃。该正式 app 当前没有上传任何基包或补丁，不宣称此 app 已真实热补丁上线；原 QA 真实热补丁/回滚证据不变。截图 about.png，原始 XML、about-result.json；21:21 清理自建 AVD，APK SHA 未改变（native-cleanup-result.json）。
为了以后无需重复手工签名流程，新增本地候选入口 `scripts/build-android-release.ps1`：从 pubspec 获取版本，严格正式 app ID 和签名身份，要求三项真实 HTTPS URL，自动解锁 DPAPI 签名、调用 no-upload Shorebird、生成实际验签后的 APK manifest。静态解析与计划测试通过（1 个有效模拟配置 + 5 个非法 URL 拒绝；release-wrapper-plan-result.json），没有真实服务器地址，尚未以此新封装执行最终网络配置构建；已有同等实际构建命令的验收证据，绝不将计划测试描述为完整封装实机通过。
后续只需确定实际 Cloud API 地址、整包更新 manifest 和固定下载页；不公开源码、不公开发版。真实正式包需重新构建 2.0.0+1，9101 仅离线验收。

### 21:25 GitHub Releases 分发方向确认

用户明确整包 APK 发布依托 GitHub Releases，而非另建文件下载服务器。Shorebird 管理 Dart 小补丁；GitHub Releases 承载完整签名 APK 与版本 manifest；Docker/FastAPI/Vue 仅是独立宠物数据后端，暂不部署。现有源码仓库为 PRIVATE，App 不得嵌入 PAT 或绕过私有仓库鉴权。自动检查可使用独立公开分发仓库（仅 APK/公开版本元数据，源码不公开），或保留私有仓库登录浏览器下载（自动检查需要独立可读版本元数据，否则不配置自动轮询）；待用户决定。当前不创建公开仓库、不公开源码、不上传发行包，已有离线候选仍不得发布。

### 21:33 GitHub Releases 分发准备推进

用户选择未来公开原仓库，不改变当前 PRIVATE。已固定 GitHub 最新版本页面和 manifest asset，真实公开官方资产链验证两次跳转，客户端窄范围修复 16/16 回归、analyze0；原 9101 候选不含 GitHub 变更，新的正式签名离线 9102 正在构建。公开前审查（317 commits/4079 blobs，旧 Supabase anon 标识与第三方参考图、root LICENSE 缺失）记录于 [GitHub 发版准备](verification/2026-12-27-github-release-preparation.md)，不修改历史/可见性、不提交/推送/发布。

### 21:39 9102 GitHub 分发候选真实验收完成

- Shorebird no-upload 构建 exit0、正式 app ID、Flutter 3.44.4、managed 签名；实际 APK `HeyPet-2.0.0-9102-GITHUB-OFFLINE-DO-NOT-PUBLISH.apk`，86,557,219 B，SHA256 `803eebadeadb6d69f17f0f4e53ab53235199f7cfdc7266235991346bd8fd4e8d`，正式包名/2.0.0+9102/原正式证书验签通过，证据 github-native-9102/verified-apk-manifest.json。
- 独立 Android 16 x86_64 模拟器实际安装、启动、进入设置/关于、点击整包更新；热更新可检查、整包更新已从「未配置」变为「未能确认版本，请稍后重试」：当前私有仓库无 release，已独立实测匿名 HTTP 404，符合预期；不声称正式 GitHub release 下载通过。AndroidRuntime 无崩溃，about-checked.png/XML；自建 AVD 完整清理，APK SHA 未变（result.json 全 true）。
- 21:39 真实 Shorebird app list HeyPet 仍 - -，原 QA 保留；GitHub 仍 PRIVATE、releases 数 0。用户当前源码没有旧 Supabase 项目标识，对应值仅在6个历史路径中；公开前清理方案见上，不实际修改历史。
- 本轮已完成可独立执行的 GitHub Release 技术准备（固定地址、窄范围跳转和原始证书/版本门禁、一键本地构建、受控模拟器、公开前审查与草稿）。仍待以后公开前独立历史清理演练、第三方参考许可/根 LICENSE 确认、真实服务端及 ARM64 接入、用户另行批准公开/发布。D1 解耦延后。未提交、推送、打标签、发布或更改可见性。

### 21:52 公开前隔离历史清理演练（全部成功，正式仓库不动）

用户 21:48 要求继续；在正式工程被 Git 忽略且 ACL 受当前 Windows 用户/SYSTEM 保护的目录 `output/playwright/formal-release-prep-20261227/public-cleanup-rehearsal` 内，使用官方 PyPI git-filter-repo 2.47.0，校验 wheel SHA256，独立 fresh mirror --no-local（不共享对象/无 alternates、未传 --force）。工具只重写隔离镜像 `sanitized-mirror.git`，主动移除本地 origin，无任何远程。旧 Supabase anon JWT 与项目标识只在受限临时映射文件内精确替换（值不输出），映射文件执行后删除；所有历史剔除 reference/ui-design、reference/1.0_view、.playwright-cli、旧 Supabase .temp 及两份历史测试 CSV。不要把隔离副本当成正式源码或直接推送。

实际验证（rehearsal-result.json）：
- 317 → 317 commits；原 5 refs 全部映射到可达新 commit，所有分支 tip 除明确排除路径与精确替换外无其他变化；61 个唯一历史路径清理，现存匹配路径 0。
- 全部对象（含 blob/commit/tag）扫描 4378 个，无旧标识/JWT 匹配，无超过扫描上限对象；git fsck exit0，镜像 remote 为空。原 HEAD、所有 refs、Git status 和 1086 个当前非忽略文件 SHA256 基线前后完全一致；仅本记录在验证完成后追加。
- 对未提交的当前工作树创建独立 `public-worktree-preview`（1045 个普通文件，41 个参考文件按范围排除；898 个 flutter/frontend/server 文件逐字节相同，gitlinks 本身保留在镜像，预览不递归复制子模块）。源代码路径扫描无被移除目录的引用，只有 3 个文档路径提及；离线 catalog 生成一致、catalog 测试2/2、release plan 9/9、native config 静态检查0（snapshot-checks-result.json）。未重新做完整真实设备/后端运行，已有原始 9102 证据保持独立。
- 真实 GitHub CLI 仍 PRIVATE，0 releases，远端未修改。原工程本地全部参考资源保留。隔离演练只证明针对当前历史/工作树的方法有效；正式公开时必须先备份和审核当时最新 refs 与工作树，合法许可、剩余资源/隐私、生产配置检查，并由用户明确批准远端历史替换与可见性；不擅自删除历史、分支或提交。未公开、未发版、未推送。

后续必要步骤：明确许可和公开范围（剩余图像/第三方来源审查），将正式发布的最新提交纳入独立清理演练，用户批准迁移方案后才替换远端历史并公开/发布。既有一键构建、签名恢复、9102 GitHub/Shorebird 本地验收不需重复初始化。

### 22:16 源码公开完成（未发行安装包）

用户明确批准公开当前源码。原仓库重写后旧提交仍可直接访问，故按用户再次确认的方案保留旧仓库为私有归档，以原仓库名称创建独立干净仓库。已复核匿名访问 [HeyPet 源码](https://github.com/yancongya/hay-pet) 与 main、README 均为 HTTP 200；此前旧提交及私有归档匿名 HTTP 404。清理后的完整历史和当前源码已推送，原三分支旧 tip 独立保存在私有归档与受保护本地备份。Windows 正式工作树已同步，保留本地未公开参考资料，不再跟踪这些资料。GitHub 公开的是源码，并未发布 APK、Shorebird 补丁或 Docker 服务；Release 数仍为0。正式发布所需实际服务端、ARM64 实机与首发审核留待后续。仓库当前未指定新的开源许可证。

## R1 自建服务端地址和多个独立 Web 实例（2026-12-27）

客户端不绑定特定服务器。正式构建默认离线，本地访客数据仍使用既有命名空间。进入云服务或登录页的“自建服务端”，输入 HTTPS 服务根地址（自动补 `/api/v1`）或完整 API 地址，测试连接（匿名 capabilities，旧版本 404 标记兼容性未知，不自动提交登录凭据），保存多条地址并选择当前实例。可切换/移除地址；切换活动地址先退出旧登录，原账号数据库、待同步队列、媒体保留，新实例重新登录，同名账号按服务地址和服务端返回的 user ID 隔离；访客本地记录不随服务器切换。返回旧实例重新登录即可访问旧空间。不同服务端之间不自动迁移或混合同步记录。

新绑定会话凭据使用单条后端绑定记录、序列化写入、启动时迁移旧未配置会话；旧异步登录不能写入新会话。API 请求禁止重定向，旧默认全局 client 的实际业务调用迁到当前会话 client。后台课程闹钟也检查当前服务端身份，AI 聊天缓存以账号/服务端命名空间隔离；未绑定的旧聊天保留原 key，不自动归入另一个账号。正式构建用户输入只允许 HTTPS，调试支持可信局域网 HTTP，不放宽平台 TLS 或信任自签证书。反向代理应将 /api/v1 与 /ws 对应转发，当前不支持任意 URL 子路径。

Docker 同一套服务端镜像包含 FastAPI API 与 Vue Web，实例可独立运行。例如在同一宿主机（Linux/NAS shell），设置不同 compose 项目名、宿主机端口和数据目录：

```sh
HAYPET_PORT=5180 HAYPET_DATA_DIR=./data-a docker compose -p haypet-a up -d --build
HAYPET_PORT=5181 HAYPET_DATA_DIR=./data-b docker compose -p haypet-b up -d --build
```

HAYPET_BIND_ADDRESS 可配置宿主监听地址，HAYPET_IMAGE 可选择已有镜像。JWT_SECRET 默认留空，由服务端现有 BeeCount 风格 bootstrap 机制自动生成并保存在各实例数据目录的 .jwt_secret；不要公开/复制该密钥。既有已部署实例若明确配置了 JWT_SECRET 必须保留其有效密钥（直接轮换可能使登录和加密备份失效）；新实例不共用密钥及数据目录。真实 HTTPS 域名由部署者反向代理，两个 Web 各自使用自己的同源 API。此为部署配置与隔离验证，不代表任何用户生产服务器已部署。

Android 一键构建脚本 `scripts/build-android-release.ps1` 的 ApiBaseUrl 可选；不传则不在正式 APK 写死某台服务器，GitHub Releases 整包地址和 Shorebird 热更新路径保持已有正式配置。目前尚未正式发版。

本阶段验收截至 23:21：两个独立实际本地 Docker 实例各自 Web 200/APIv1；真实客户端在 A 与 B 注册同名账号、创建不同宠物，A→B→A 回读原数据/命名空间一致，无凭据跨地址，退出/切换重启和 UI 关键测试；146 项相关回归通过，Flutter analyze 无问题。首次联调假 HTTP 拦截失败已定位为测试 binding 而非真实服务器故障，真实复验成功，均清理专用容器。全量 Flutter 与双 Compose 自动密钥/重启、实际 Android UI/ARM64 仍在推进；当前 ADB 未发现真实手机，不称 ARM64 已验收。

23:23 实际两套 Compose 部署也已验证：Web 双入口 HTTP200，API v1，两套自动生成密钥不同，重启保留密钥；隔离容器和数据目录清理完成。见 [R1 验收](verification/2026-12-27-r1-selfhost-multi-instance.md)。
