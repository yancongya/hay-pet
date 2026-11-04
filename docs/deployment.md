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

| 参考入口 | 借鉴内容 | Hay!Pet 适配边界 |
| --- | --- | --- |
| `reference/BeeCount/.github/workflows/release.yml` | 标签触发 Android APK/AAB、iOS 构建、发布产物 | 固定 SDK/依赖，正式发布缺签名必须失败，不能照搬备用签名或 unsigned 产物作为正式包 |
| `reference/BeeCount/lib/services/update/update_checker.dart`、`update_downloader.dart`、`update_installer.dart` | 检查版本、下载进度、重试、完整 APK 安装 | 这是整包更新，不是 Dart 热补丁；按实际 ABI/渠道选择产物，不照搬“第一个 APK”或默认 arm64 的假设 |
| `reference/BeeCount-Cloud/.github/workflows/release.yml` | 测试后构建带版本的 Web/API Docker 镜像 | 发布不可变版本和 digest，不依赖 `latest` 回滚，不在锁文件失败时放宽依赖安装 |
| `reference/BeeCount/lib/cloud/sync/` | 独立同步协调与错误恢复 | 保留 Hay!Pet 的账号、实体、游标和媒体契约，不换成账本模型 |

2026-11-03 源码检查：

- 尚无 Hay!Pet `.github/workflows/` 发布流水线，也未接入 Shorebird。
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
| Flutter Dart 修复 | 完整发布稳定后，再评估 Shorebird 的兼容修复、测试轨道和回滚 | 原生代码、插件原生部分、权限、引擎、打包资源变化走整包；不能视为绕过商店审核 |

热补丁是可选能力，不是第一版上线的前置依赖。先做 Dart-only 的可回滚修复试验，
验证补丁下载失败、离线启动、冷启动生效和退回基线。不能假设服务端撤回补丁会
立即修改所有离线客户端，也不能用代码回滚代替数据库回滚。
官方 patch 文档明确列出 Flutter assets 和原生代码的限制；
`--allow-asset-diffs` 只是允许继续构建，不会把变更资源加入补丁，不能作为
头像、字体或插件升级的发布捷径。远端账号媒体仍走现有上传/同步接口。
接入时先分发由 Shorebird 构建的基包；已安装的普通 Flutter 包不能直接接收补丁。
正式补丁保留签名验证，明确选择 Shorebird 托管或自管签名；自管密钥沿用
凭据规范，不能关闭签名或只依赖传输层 HTTPS。
Shorebird 的补丁分发依赖应单独评估，不能假设部署 Hay!Pet Tunnel 就能自托管它。
SDK 能力及商店规则会变化，真正接入时必须重新核对官方政策。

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

推荐拓扑：`Web/Flutter -> HTTPS 公网域名 -> 既有飞牛 Tunnel -> NAS Hay!Pet Web/API -> 持久化数据`。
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
