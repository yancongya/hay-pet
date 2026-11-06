# 原生媒体 Outbox 集成验收

日期：2026-11-06。基线：`1491479`，分支 `flutter-rebuild`。
范围：原生照片/网课音频/记录附件的真实文件生产、依赖上传、事务映射与重试。
本批不构建 App、不重启用户预览，不把文件库测试写成 Android/iOS 或完整界面通过。

## 实现与边界

- 复用 `NativeMediaStore`、账号 Drift 和已有 sync gate；先保存文件/index，再
  尝试网络上传。只有可读取的已索引文件可在可重试故障后返回本地引用。
  权限/认证/非法回执失败不伪装成功；没有第二套上传业务队列。
- 确认父宠物后上传媒体，确认音频照片后再推网课事件。HTTP 不持有数据库
  事务；上传后重验精确 row/outbox、账号、宠物及文件索引，再同库替换引用。
  用户元数据、ID、微秒版本和并发编辑保持不变；其他可推送记录不受单个媒体失败阻塞。
- 补齐三类记录更新的队列入口和共享附件 picker；pet avatar/cover 仍走原有
  server-first 路径，不宣称本批增加离线头像上传。
- 媒体延期保留本地数据、重试信息和 `deferred` 结果；同步页展示待同步/待上传/
  拒绝数量，不以请求周期成功代替全量上传成功。拉取可以继续。
- 带本地媒体的保留区恢复使用 v2 计划，绑定账号/backend namespace、原宠物
  和输入哈希；稳定键来自持久化计划，失败/并发改动不清除原始快照。
  旧 canonical-only v1 兼容，旧客户端不能执行 local-media v2 计划。
- 不增加后台上传调度、通用下载缓存、孤儿媒体清理或存储统计；恢复目标媒体
  的离线下载缓存仍待补齐。原生 picker、后台权限和实际设备验收仍未完成。

## 逐字段证据

| 路径与字段 | 后端/Web 来源 | Flutter 来源 | 本批验证 | 未验证 |
| --- | --- | --- | --- | --- |
| 文件 bytes、size、SHA、task key | 既有 upload sessions；Web `api/media.ts` 不变 | `NativeMediaStore`、照片 repository | 真实文件、账号隔离、首次 HTTP 前落盘、重开及分块回执恢复 | 原生文件选择/系统强杀 |
| photo URL/type/MIME/size/storage key/metadata | 既有 Photo/媒体 API | `NativeMediaSync` 与同库 row/outbox | 处理后字段映射、用户字段保留、事务失败和并发保护；真实账号第二次登录回读 | 双端表单/播放器视觉 |
| weight/expense/event images | 既有记录 API 与附件投影 | syncing repositories、共享附件 widget | 三类创建/更新、映射后拒绝保留 ID、重开精确重试；真实 HTTP 体重附件 | 三类完整页面旅程 |
| lesson audio_id/played_seconds | 既有 photo + event 表 | 网课生产者/依赖波次 | 音频确认先于事件；真实账号回读 ID 和播放秒数一致 | 真正播放/后台闹钟 |
| deferred、pending count、retry error | 本地状态，不伪造服务器拒绝 | engine/provider/同步页 | 375px widget 延期提示、pull 后保留、成功重试清除 | 浏览器/原生 UI 终态 |
| 恢复计划 owner/namespace/原宠物/回执 | 既有恢复上传及记录协议 | restoration plan/executor | 文件重开、输入损坏/跨账号拒绝、丢回执续传和并发目标保护 | 本地媒体恢复的真实后端/设备 UI |

## 实际执行

- 首轮媒体/恢复/组件定向 **463** 通过。
- 独立复核发现三类记录映射后被拒绝时仍抛普通创建错误。先增加 9 个回归并
  确认全部失败，再改为未回滚时返回持久记录的 `SavedRecordCreation`。
- 复核发现 deferred 仍可能出现“同步完成”；现使用已有 provider 结果和队列
  计数展示部分完成，补充真实 provider + 375px widget 的失败/pull/成功重试检查。
- 首次复核回归 **448 通过、3 失败**：旧创建恢复测试按读取次数注入故障，
  被新增的依赖读取提前触发。改为真正确认回执后注入，保留原断言；定向复跑
  **451 通过**。旧相册 fixture 迁移到真实临时文件/index，未删除用例或增加 skip。
- `dart format` 检查本批 35 个 Dart 文件；最终全量 `flutter analyze --no-pub`
  无问题。首轮 lint 已修复，没有忽略告警。
- 隔离真实 HTTP 最终 **5 项通过**：4 个真实账号场景 + 1 个故障注入器回归。
  首轮新增场景发现测试 helper 的 `null == null` 错拦截普通 HTTP；修正为只在
  明确注入阶段丢响应并补回归。初次失败不记为产品验收通过。
- Flutter 首次全量 **3455 通过、9 条件跳过、1 失败**：旧测试要求续期后保持
  wrapper 对象身份。改为校验同一数据库/队列不变、旧媒体 reader 失效、新会话
  及跨账号返回/重启后仍可读原文件，账号隔离专项 **10** 项通过。
- 最终 `bash scripts/run-flutter-test.sh --no-pub --reporter expanded`：
  **3456 通过、9 条件跳过**，退出 0。上述四个真实后端场景另外实际执行；
  不把其余条件跳过改称通过。35 个本批 Dart 文件格式化，最终全量 analyze 无问题。
- `python3 -m unittest discover -s scripts/tests -v`：**26** 项通过；
  `bash -n scripts/smoke-sync-e2e.sh` 与 `git diff --check` 通过。
  后端/Web 源码和依赖未改，本轮未重复执行它们的全量或构建。

真实后端 origin：`http://127.0.0.1:18096/api/v1`，全部为隔离一次性 API 账号。
每个场景分别核对两次登录的认证 user ID，不接触个人数据库：

- 本机 index：`d43616c9-deef-43b7-8218-85fdd65a54db`。
- 分块重试：`f344c5cf-037a-4b3c-9304-5ff0fb3b2a9d`。
- 离线生产/outbox：`34a3db46-5521-459a-ab80-fb4e0d20b5c6`。
- 相册双文件库：`f9d09ffc-c584-40d5-8f99-6e959bc1ca17`。

离线 outbox 场景先创建未上传宠物、音频照片、带图片体重及网课事件，关闭重开
真实文件库。媒体完成回执丢失时父宠物和独立体重先完成；音频的业务确认再丢失，
再次重开精确重试后队列为 0，没有重复传输音频。第二次登录字段和下载字节一致。
音频输入 SHA-256：`78f82cd49af869013e8ec414a15d71f5f4f2ec8d006b6a0c50527c91eaa7a85f`。

## 收尾

证据目录：`output/playwright/20261106-native-media-outbox-r1/`。
保留最终真实账号日志、四份 JSON、复核回归日志、全量/analyze/脚本结果和源码快照。
失败尝试记录原因后清理重复中间产物，不保留临时账号、上传文件或敏感服务日志。
两次隔离服务均已退出并清理，18096 端口已释放；全部本批子代理已关闭。
最终全量前后源码 SHA-256 清单完全相同；测试期间未编辑运行源码。
失败尝试和对应修正保留在 `attempts.json`，不把失败日志改写为通过。
所有 SDK 作业结束后清理 **98,571,538 bytes（约 94 MiB）** 获准缓存：
`.dart_tool/flutter_build` 和 `build/test_cache`；没有顶层
`*.cache.dill.track.dill`。另清理约 1.3 MiB 重复中间日志/初轮 JSON。
`cleanup.json` 记录逐路径结果，依赖、增量代码生成缓存、正式测试、账号数据和
`build/web` 均保留；未清理全局 SDK 或其他项目数据。

未构建或重启预览。`flutter/build/web/main.dart.js` 仍为旧构建，SHA-256：
`62b29f9a0e906ddbc3b3aa0b9cc942d89451aa2563eb191d6b48ee721b6b97d6`。
它不代表本批代码已进入预览，也不能作为本批视觉验收证据。

下一步继续 P1 的受保护媒体清理/真实空间统计和剩余数据安全检查；P2/P3 页面、
报告和 P5 原生设备验收仍在 `docs/PLAN.md` 保留，不把本批通过标为 Goal 完成。
