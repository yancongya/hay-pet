# 原生媒体索引前置批次

日期：2026-11-06。基线：`57d1da8`，分支 `flutter-rebuild`。
范围：P1 本机媒体文件、持久化任务键/回执、共享读取和服务端引用边界。
**不是完整离线同步交付**：生产上传 fallback、业务 outbox 前置上传及引用事务
映射未在本批启用；原生恢复计划仍拒绝 `local-media:`。

## 实现

- Drift v16 在同一账号数据库增加媒体索引和账号标记；不改旧业务行、outbox、
  删除保留区或微秒时间戳。v15 夹具独立冻结，迁移失败回滚 DDL 与版本。
- `NativeMediaStore` 先写入/flush/rename 文件，再提交索引；未确认提交失败
  不删除可能已持久化的文件。引用不含 OS 路径，按账号/backend namespace 隔离。
- 每次 stage 都有独立文件 ID 和任务键；相同内容的新上传意图不复用旧身份。
  上传复用现有分块协议，持久化 canonical 回执；每次 upload 都向后端重验，
  防止远端删除/清理被旧回执隐藏。回执标量字段比较不依赖 JSON 字段顺序，
  真正变更仍拒绝。原始文件与处理后大小/哈希保持区分。
- 文件读取校验引用、namespace、普通文件、长度和 SHA-256；拒绝符号链接、
  缺失/损坏文件和迟到账号结果。保留宠物的旧媒体可以读取，但不能继续写入。
- 图片、视频、网课及闹钟共用 `MediaAccessService` 本地回调；canonical 未命中
  才走原私有授权读取。Web 拒绝 managed-local 引用，不把它当作网络地址。
- 后端 REST/sync 拒绝新写入 `local-media:`、`local:`、`file:`；保留历史坏值的
  读取、删除和不涉及媒体字段的部分编辑。失败项不影响同批合法记录。

## 证据分层

| 路径/字段 | 来源与写入 | 自动化 | 本批真实账号 | UI/设备 |
| --- | --- | --- | --- | --- |
| 原始文件、size/hash、task key | `NativeMediaStore` / Drift v16 | stage、重开、同名隔离、损坏与提交异常通过 | 9 MiB WAV，三阶段丢响应/重开通过 | 未验证 |
| canonical URL、处理后 size/hash | 既有 upload-session API / 索引回执 | 复用键、损坏回执、远端丢文件、账号/宠物边界通过 | 两次登录身份一致，下载字节/哈希相同 | 未验证 |
| 图片/视频/音频引用 | `MediaAccessService` / 各现有 widget | 本地回调、失败、账号切换与播放器参数通过 | 上述实际文件存取；非播放器运行 | 仅 widget，非浏览器/原生设备 |
| REST/sync 媒体字段 | 输入模型、projection、photo index | backend focused 295 通过，含 129 项新守卫场景 | TestClient 隔离账号，不冒充真实 HTTP UI | 未验证 |
| 业务 row/outbox URL | 现有 sync queue | 本批只回归已有路径 | **未接通本地引用自动补传** | 未验证 |
| 删除保留区与清理/统计 | 既有恢复计划/维护入口 | 旧路径回归通过 | 新本地引用恢复/清理未验收 | 未验证 |

真实 HTTP 使用临时 FastAPI，origin `http://127.0.0.1:18096/api/v1`：

- 复审修正后本机文件/index 用例 user ID：`0af1eafa-4c6b-4887-8d9b-d5bcea6bd30f`。
- 复审修正后既有传输重试用例 user ID：`70bc280a-e94a-4a6c-aad5-8673dadc6c26`。
- 修正前两次登录场景的账号分别为 `83c64b5c-7a28-453c-828c-3202e6e2d4c8`、
  `fc9dc74f-b1bd-403a-9317-bbd5aeda5b31`；原证据保留，不覆盖为新的通过结果。
- 均为一次性隔离后端账号，两次独立登录核对同一 user ID；不修改个人账号。
  创建会话、分块、完成三阶段均在服务器提交后丢响应，重开后只补缺失分块。
- 上传输入 9,437,184 bytes；SHA-256：
  `62341b8636cd841bd43c77a73fe123ae19ef3c8c0b2930f49bdd1d7ada81efb7`。
  处理后的 JPEG 另验 input/stored hash，不能用原始大小代替服务器处理后大小。

## 执行

- 必要代码生成：`dart run build_runner build --build-filter=lib/database/app_database.g.dart`。
- Flutter 定向：458 通过；复审修正前 `bash scripts/run-flutter-test.sh --no-pub --reporter expanded`：
  **3281 通过、8 条件跳过**。媒体两个条件用例通过同一固定测试入口另外实际执行，
  其余条件用例没有本轮真实环境证据；不把全量中的跳过改记为通过。
- `flutter analyze` 全量：无问题。脚本 `python3 -m unittest discover -s scripts/tests -v`：26 通过。
- 后端 full pytest：**1445 通过、1 跳过**，退出 0；6708 条既有依赖/弃用警告
  保留在原日志，不能写成零警告。后端在复审期间未修改，无需重复跑同一全量。
- 独立复审补充 7 个回执重开用例：修正前相同字段不同顺序失败，6 个真实变更
  反例通过。修正后媒体索引、迁移、resolver 和上传适配 5 个测试文件共 **143**
  通过，定向 analyze 无问题；上述两个真实 HTTP 用例在修正后快照再次通过。
  本次窄修正没有重跑 Flutter 全量，不能把前一次 3281 项改称修正后全量证据。
- 未构建 App/Flutter Web、未重启预览、未运行浏览器视觉旅程或 Android/iOS 设备。

初轮发现和修正：拒绝 `file:relative` 的 URI 规范化旁路；迁移故障注入复用既有
beforeOpen executor 包装；确认 Drift 包装的 post-COMMIT 失败不导致已提交字节
被清理；真实 HTTP 测试去除不必要的 widget binding，避免网络被测试框架拦截为400。
这些初轮问题修正后完整重跑，不削弱字节/持久化/账号断言。之后的独立复审发现
回执 JSON 顺序误判，使用已有 Flutter `mapEquals` 比较当前标量字段，并补充
存储身份、大小、哈希、媒体类型、MIME 和名称变更的拒绝测试；定向重验见上。

## 收尾与下一步

本轮输出：`output/playwright/20261106-native-media-index-r1/`。
保留 `flutter-full.log`、`analyze-full.log`、`server-full.log`、`scripts.log`、
`real-account-final.log`、两份媒体 JSON、`source-snapshot.json`、`attempts.json`
及 cleanup JSON。复审后的 `receipt-review-regression.log`、`receipt-review-analyze.log`、
`receipt-review/` 真实账号证据、`post-review-source-snapshot.json`、`final-cleanup.json`
单独保留。两个快照之间仅媒体存储和其测试改变，各次执行期间源码哈希未改变。

先清理约 94 MiB，复审重验后再清理约 48 MiB，累计约 142 MiB 获准缓存：
`.dart_tool/flutter_build`、`build/test_cache`；
本轮没有顶层 `*.cache.dill.track.dill`。重复中间日志已汇总后删除。正式测试、
`build/web`、增量代码生成缓存和最终证据保留。隔离 API 已停止、临时账号数据库/
媒体/服务日志已删除、18096 端口释放；复审重验的独立 API 同样清理完成，
两个代理均已关闭。

Web 主文件仍为原构建，SHA-256：
`62b29f9a0e906ddbc3b3aa0b9cc942d89451aa2563eb191d6b48ee721b6b97d6`。
不能用旧预览证明本批 UI 已上线或完成视觉验收。

下一批继续既有 outbox 的上传前置与事务映射，包含生产者、并发编辑/删除、
父宠物依赖、保留数据恢复、本地文件引用保护、pending UI 和真实账号闭环。
通用下载缓存、清理/存储统计和 Android/iOS 背景执行仍分别验收，不另建同步系统。
