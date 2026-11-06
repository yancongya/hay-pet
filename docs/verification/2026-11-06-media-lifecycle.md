# 媒体生命周期与本机回收验收

日期：2026-11-06。基线：`d9d89e2`，分支 `flutter-rebuild`。
当前状态：范围内自动化、隔离真实 HTTP 复测和本轮清理已完成。
本批不代表整个 P1、双端视觉或 Android/iOS 设备验收完成。

## 实现边界

- `MediaUse` 统一草稿、播放器、短时读取和上传的使用保护；每个输入记录生产者，
  引用保存在同账号 Drift 数据库。关闭等待已进入的异步工作；释放失败保留保护。
  不使用 TTL 推测播放器已结束，崩溃保护只影响有关文件，不封锁整个账号。
- v16 到 v17 增加可空生产者与使用/引用/退役表，旧输入不伪造结束证明。
  缺失索引、部分文件、旧文件、字节改变、符号链接和不完整引用图不参与回收。
- 编辑器持有草稿，附件面板借用它；相册和网课覆盖选择、上传、元数据保存。
  视频在 decoder dispose 后释放；网课序列化 stop/setUrl/seek；闹钟 dispose
  失败时不释放文件保护。切换账号或宠物后拒绝旧的编辑/上传结果。
- 用户确认后先提交 `prepared` 日志，再在 SQLite 写事务中复核并隔离文件，
  提交 `committed`。恢复会还原 prepared 文件，对 committed 再查引用后 unlink。
  删除索引晚于 unlink，最小 `done` 墓碑阻止旧本机地址重新进入 outbox。
  扫描/打开媒体可继续先前已授权的回收日志，不是严格只读操作。
- 每批上限 500；先复核整个选择，再逐项执行。中断只报告确认完成数，要求重扫。
  清理弹窗复用现有组件，执行期间禁用重复提交/返回，结束后刷新扫描与本机统计。
  云端媒体和业务行不由本机回收删除。
- outbox enqueue/replaceAll 在首次 await 前深复制 JSON，校验与写入使用同一份
  数据。它不是任意 SQL 写入的守卫。私有媒体目录由本存储独占管理；绕过 SQLite
  锁的外部进程路径替换，不在并发保护保证范围，不能配置为外部可写共享目录。

详细规则以 [数据契约](../flutter/DATA_CONTRACT.md#native-media-lifetime-and-collection-schema-v17)
为准，不另建同步层或缓存清理框架。

## 验证矩阵

| 路径 | 本批核对 | 层级 |
| --- | --- | --- |
| 草稿、上传、播放器 | 异步关闭、失败、切换、取消、复用与 native dispose 次序 | 单元/组件 |
| 可恢复回收 | 真文件字节、引用变更、并发连接、恢复日志提交/回滚/重开 | 主机文件库自动化 |
| v16 到 v17 | 固定旧库，逐字段保留，写失败/提交边界/强制终止后重开 | 主机迁移自动化 |
| 旧载荷复用 | 事务回滚、退役墓碑、嵌套 JSON 在校验后被修改 | 主机 Drift 自动化 |
| 确认弹窗 | 数量/体积、取消、禁止重复提交、成功/失败、账号切换 | 组件，非设备截图 |
| 真实账号上传与回收 | 隔离 FastAPI、两次登录 user ID、云端字节保留 | 真实账号/主机文件库通过，非双端 UI |
| 浏览器与 Android/iOS | 未构建、未重启预览、未运行设备 | 未验证 |

## 已执行

- 全量首轮：3735 通过、16 失败、10 条件跳过。失败为旧 schema 断言和表单
  测试未隔离新增媒体/数据库依赖。先修夹具，保存成功/拒绝/不重复创建断言保留。
- 独立复核的可变载荷问题：4 个用例在修复前全部失败；修复后全部通过。
  未用浅复制或弱化断言处理。播放器释放失败保护也已补齐。
- 最终 `bash scripts/run-flutter-test.sh --no-pub --concurrency=1 -r expanded`：
  **3755 通过、10 条件跳过**，退出 0。条件用例交给隔离后端入口执行。
- `flutter analyze --no-pub`：无问题。37 个本批手写 Dart 文件格式检查无改动。
- `PYTHONDONTWRITEBYTECODE=1 python3 -m unittest discover -s scripts/tests -v`：
  **31 通过**；含 native-only 不构建、不安装 npm、不启浏览器、双模式去重及
  正常/失败/信号退出清理。`bash -n` 和 `git diff --check` 通过。
- 新入口：`HAYPET_RUN_NATIVE_RECORD_SMOKE=1 bash scripts/smoke-sync-e2e.sh`。
  复用 canonical 契约、MCP、Flutter、隔离账号后端和清理机制；并非新测试框架。
- canonical 实际运行：MCP SDK/SSE、后端 **781** 项、Flutter 三组
  **402 / 2480 / 610** 项及宠物配置/标签各 **1** 项通过。末段 Native HTTP
  **14 通过、1 失败**，整条命令退出 **1**，不能记录为全程通过。
  失败是恢复测试的 `SyncingPhotoRepository` 未注入同库 `NativeMediaStore`；
  修正夹具并在 reopen 时重建绑定，未放松生产代码的同账号/同库守卫。
- 使用新的隔离后端重跑原有五个 Native HTTP 测试文件：**15 通过**，退出 0，
  包含 **8 个真实后端场景与 7 个 helper 用例**。覆盖记录/相册/设置/目录同步、
  离线媒体 outbox、丢响应重试、文件重开、删除恢复及账号隔离。
  复用 `scripts/run-flutter-test.sh`，未重跑无变化的后端/全量 Flutter 组。
- 后端地址 `http://127.0.0.1:18170/api/v1`，使用本轮一次性真实 API 账号。
  存储用例 user ID 为 `99491186-3be5-4a95-bcdd-393ed5af2f64`：两次独立登录，
  WAV 为 **16,044 字节**，SHA256 为
  `56d4af65701c26df20bd4021eda95b6e830348ce3a746086079fe89285548dc9`。
  草稿/播放期间不可回收；关闭并去掉本地引用后实际释放文件，云端两条媒体元数据
  和下载字节保持不变。该证据不是浏览器操作或手机端测试。
- 最后修正的夹具定向 analyze 无问题；文档治理 **10** 项通过。

## 证据与收尾

证据目录：`output/playwright/20261106-media-lifecycle-r1/`。
源码/测试/脚本输入在最终测试前冻结，记录 546 个文件哈希和 SDK 版本。
全量 Flutter/analyze 使用 `source-final-before.sha256` 快照；之后仅修正
`catalog_sync_real_account_smoke_test.dart` 夹具，产品源码没有变化。五文件
HTTP 复测前后 `source-recheck-before.sha256` / `source-recheck-after.sha256`
完全一致，不能把复测解释成又跑了一次完整 canonical。
应用未构建；仅为数据库结构更新执行了一次必要的 Drift codegen。
保留 `flutter-full-final.log`、`analyze-final.log`、`canonical-final.log`、
`native-http-recheck.log`、`recheck/`、失败复现日志、`attempts.json` 和最终清理记录。

已按 `cleanup-review.json` 逐项复核指纹和打开句柄，删除 **365,724,738 字节**
（约 **349 MiB**）：获准 Flutter 缓存、本轮隔离数据库/媒体/运行文件及 13 个
被最终结果替代的日志。227 个测试内符号链接只删除链接本身，不跟随目标。
`cleanup.json` 记录精确路径、字节和结果；测试服务已停止，18170/18172/18173/
18175 端口已释放，三个子代理已关闭。保留正式测试、依赖、用户数据与最终证据。
`flutter/build/web/main.dart.js` 前后 SHA256 均为
`62b29f9a0e906ddbc3b3aa0b9cc942d89451aa2563eb191d6b48ee721b6b97d6`；
此旧构建未用于本批 UI 验收。没有启动或重启应用预览。

后续继续按 PLAN 推进恢复目标离线缓存、原生恢复/回收界面、设备后台媒体及
P2/P3。崩溃遗留使用保护不自动过期，需要后续显式恢复设计。
