# 持久媒体引用检查验收

日期：2026-11-06。基线：`bc6dfb2`，分支 `flutter-rebuild`。
本批是 P1 安全回收的只读前置，不是文件删除功能完成。

## 实现与边界

- 新增共享 `readNativeMediaReferences`，复用 v16 同账号 Drift 事务；支持嵌套
  事务，不另建数据库、同步队列或存储目录，也不触发偏好迁移。
- 核对所有宠物的头像/封面、体重/花费/事件附件、事件和相册 metadata、相册
  storage key、当前 outbox、账号设置及仍保留内容的删除/恢复快照。
  恢复快照中的原始行 `imagesJson`、`metadataJson`、`snapshotJson` 继续解码。
- 精确 local-media 引用与同源、同账号 canonical 地址映射为同一个媒体 ID；
  缩略图 storage key 同样参与。文件索引和上传回执自身不是业务引用。
  普通 metadata 中名为 receipt/uploads 的字段不能据名字跳过。
- 缺失 settings/outbox 迁移标记、未知账号、损坏/重名 JSON 字段、模糊地址、
  重复别名、过深/过大输入均使结果不完整。历史 `legacyQueueJson` 只在唯一
  账号迁移标记有效时不再视为当前队列；旧设置恢复副本仍保留引用保护。
- 全库上限为 100,000 行与遍历节点、64 层嵌套；单份 JSON 8 Mi 字符、累计
  32 Mi 字符。达到限制不宣称无引用，也不修改损坏行。
- 既有清理入口区分引用不完整与生命周期保护尚未完成；两者都拒绝删除。
  `complete` 只表示持久引用图检查完整，不证明草稿、上传或播放器已结束。

## 验证矩阵

| 路径 | 本批核对 | 证据级别 |
| --- | --- | --- |
| 全账号媒体引用 | 未打开宠物、所有来源、别名、嵌套快照、损坏、限额、只读事务 | 主机文件库与单元自动化 |
| 清理入口/设置消费者 | 不完整提示、受保护提示、保留原始行/文件、路径不授权删除 | 自动化组件/服务层 |
| 真实上传后的重复相册引用 | 两次登录同 user ID、两条元数据保护一个 input、文件库重开 | 隔离真实 HTTP + 主机 Drift |
| 离线音频/体重附件 | outbox、二进制及业务丢响应重试、local 到 canonical 后 ID 集合不变 | 隔离真实 HTTP + 主机 Drift |
| 实际回收、浏览器、原生设备 | 未执行 | 未验证，继续留在 PLAN |

## 执行结果

- 首轮 analyze 发现新增真实账号测试的 4 处 nullable 数据库类型错误，修正后
  通过。最初 refs/storage 定向 128 项通过，不把这轮当最终集成结果。
- 独立只读复核指出缩略图 storage key 与编码 uploads 前缀漏检。先添加 7 个
  用例，在未修复代码上全部失败；随后修正并纳入最终回归，没有删除或弱化断言。
- 最终 `scripts/run-flutter-test.sh --no-pub --concurrency=1 --reporter expanded`
  执行引用、存储、media store/sync、两类删宠恢复、恢复执行器、存储 Provider/UI
  和 Drift outbox 共 10 个文件，**493 项通过**。已有测试中的 Drift 多实例调试
  warning 未被隐藏；不是浏览器运行日志或原生设备警告验收。
- `flutter analyze --no-pub`：**无问题**。
- `PYTHONDONTWRITEBYTECODE=1 python3 -m unittest discover -s scripts/tests -v`：
  **26 项通过**；标准 smoke 已纳入新的引用测试。
- 真实账号首轮 **2 失败**，原因是新增 Widget 测试绑定把 HTTP 拦截为 400。
  删除这个错误绑定后，对同一测试入口重新执行，实际 HTTP 场景 **2 项通过**。
  未用 mock HTTP 替代真实后端，未把第一次失败改记为通过。

真实后端为本轮隔离的 `http://127.0.0.1:18097/api/v1`：

- `e008275b-1b53-45af-8185-b118747ee780`：16,044 字节 WAV；两次登录与两个
  photo 元数据核对同一 input，回执本身没有形成业务引用，关闭/重开后仍正确。
  另一登录下载相同字节，删宠保留计量与控制账号隔离同时复验通过。
- `c87a9683-9ab3-45cc-a357-353699719e8e`：待同步父宠物、32,044 字节音频和
  项目内 JPEG 附件。离线与 canonical 状态均保护相同的两个 input ID；媒体完成
  与业务回执丢失重试后，第二次登录的字段/字节一致，pending 为 0。

## 证据与收尾

证据：`output/playwright/20261106-media-references-r1/`。
保留最终定向/analyze/脚本/真实账号日志、7 个红测复现、两个真实账号 JSON、
`attempts.json`、`source-final-before.json`、`source-final-after.json` 和 cleanup。
最终运行前后 **365** 个源码/测试/脚本输入哈希一致；只在验收后更新文档。

未构建应用、未运行 codegen、未重启用户预览。全部 SDK 作业结束后，清理
**66,341,290 bytes（约 63 MiB）** 获准缓存及 **108,904 bytes** 重复中间证据。
只删除 `.dart_tool/flutter_build` 和 `build/test_cache`；无顶层 track dill 文件。
本轮两次隔离运行的数据库、上传文件、临时密钥和服务日志均删除，18097 释放；
测试创建的本机文件库由各自 tearDown 清理。两个子代理均已关闭。

保留正式测试、依赖、用户账号数据和旧 `build/web`；其 `main.dart.js` SHA-256
仍为 `62b29f9a0e906ddbc3b3aa0b9cc942d89451aa2563eb191d6b48ee721b6b97d6`。
旧构建不是本批 UI 证据。后续仍需草稿/播放生命周期、退役证明、可恢复文件回收、
真实浏览器和原生设备验收；整个 Goal 保持 active。
