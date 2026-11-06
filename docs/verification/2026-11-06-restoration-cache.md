# 恢复目标离线缓存验收

日期：2026-11-06。基线：`a1b709d`，分支 `flutter-rebuild`。
范围：P1 恢复目标离线媒体和 v18 迁移，以及 P2 明细事件分类回退。
本批不代表 P1-P7、Flutter 原生界面或全线验收完成。

## 实现与矩阵

| 消费路径 | 字段与来源 | 核对方式与边界 |
| --- | --- | --- |
| 恢复照片/记录附件 | 后端上传回执 `url`、`size_bytes`、可选 `stored_sha256`；Flutter `NativeMediaStore.cachedSource` | 实际下载字节、文件库重开、断网读取、播放器文件字节；不把下载缓存写成上传回执 |
| 相册缩略图 | 回执 `thumbnail_url` 到照片 metadata 及独立缓存 | 不同字节、断网、失败后相同 ID 重试；真实 JPEG 缩略图也已执行 |
| SVG 恢复 | 后端被动 SVG 验证、原生暂存、恢复、引用扫描 | 真实仓储包装器重传及断网读回；安全过滤仍在后端，未绕过验证 |
| v17 未完成回收 | 旧 `prepared`/`committed` 日志及文件 | 冻结迁移夹具加真实中断文件重开；仅允许缺失新增的 nullable 字段，修改过的旧字段仍拒绝 |
| Web 明细副标题 | API `record_type`/`event_category`，已有 taxonomy 与 i18n | 真实账号 API 插入、UI 登录/刷新/切换语言；不声称完成事件 CRUD 或双端表单验收 |

缓存复用既有同账号文件索引、草稿/播放使用保护、完整性检查与回收器。
下载/落盘失败保留来源快照和恢复进度；错误保留原始安全异常，不被取消异常覆盖。
v18 通过独立唯一索引约束 canonical cache source，不向 SQLite 旧表添加 UNIQUE 列。
Web 保留配置的名称、别名和停用历史项；已知旧值用既有字典回退，未知自定义值不猜译。

## 复现与测试

证据根目录：`output/playwright/20261106-restoration-cache-r1/`。

- 原目标离线读取：修复前两项失败，返回 null；修复后文件重开可读。
- 独立审查发现旧日志字符串比较、SVG 格式和缩略图遗漏；新增 8 项测试中
  6 项先失败，2 项原本就正确拒绝修改后的日志。审查代理未替代执行证据。
- `cache-focused-r1.log` 为 75 通过/1 失败，暴露原下载异常被取消错误覆盖；
  `cache-focused-r2.log` 为 297 通过。后续 r3 为 304 通过/1 失败，最后一项
  是已退役本机地址应明确报不存在，而非返回 null，已按原契约修正测试。
- `flutter-full-r1.log`：全量 **3788 通过、10 条件跳过**，退出 0。
  730 个源码/测试/脚本/依赖输入在这次全量前后哈希一致。它早于最后 SVG
  暂存/引用格式修正，不能写成最终快照又跑了一次全量。
- 全量之后，真实仓储 SVG 用例仍失败，定位到 `SyncingPhotoRepository`
  暂存格式白名单；保留 `native-http-svg-before.log`。补齐后五个 HTTP 文件
  **15 通过**，包含 8 个真实后端测试和 7 个测试 helper。
- 一次定向 SDK 任务被提前启动，与 HTTP 尾段短暂重叠；已立即中止，
  `cache-interrupted.log` 不计通过。最终统一到一个串行任务，结果见收尾段。
- Web 三文件定向测试 **67 通过**、typecheck 通过。新增 20 项组件测试覆盖
  中英文、配置优先级、未知值、切换语言与系统日志过滤。
- `analyze-r1.log` 的单项测试花括号 lint 已修正，`analyze-r2.log` 无问题。
  日志含已有 Drift 多实例警告，不能称为所有运行日志无警告。

## 真实账号与页面

隔离 FastAPI：`http://127.0.0.1:18180/api/v1`；Vue Vite：
`http://127.0.0.1:15378`。非 demo；账号由真实注册 API 创建。
HTTP 测试各用独立账号，两次登录核对 user ID，保存到各自文件库。
API 账号数据只存在本轮隔离运行目录，密码/令牌不进入最终证据或 Git。

Web 页面账号 ID：`67480fd0-ed71-4526-85d9-3d3d0d9d295f`。
真实事件包括 `checkin`/`normal`、配置分类 `vaccination`、未知 `feeding` 和
`custom-value`。UI 登录后旧打卡副标题从中文“打卡记录”切换为英文 `Check-in`；
配置名称“疫苗”保持配置原文，未知值保持原文，不视为内建翻译通过。
刷新后数据保持一致。截图已实际检查，控制台捕获的 error/warn 为零。

- `details-zh-dark-390.png`：实际 CSS 390x843，跟随系统得到暗色。
- `details-en-light-390.png`：实际 CSS 390x843，设置面板点击浅色与 English。
- `details-en-light-desktop.png`：实际 CSS 1200x900。
- 浏览器原有缩放导致最初请求尺寸与 CSS 尺寸不同，已按实际尺寸校准；
  `web-ui-evidence.json` 记录真实宽高和无横向 overflow，临时 override 已重置。
- 单选 input 的自动 check 超时，点击可见 label 后选中态及实际主题均改变；
  这不是产品主题切换失败，未使用强制点击或注入设置状态。

这些截图仍显示浅色副标题/弱文字对比度偏低；设置页配置中心/日志中心及
报告按钮禁用提示的英文环境文案也未全部本地化。已留在 P2，不称完整视觉验收。
Flutter 本批未新建浏览器包，旧预览不用于证明新的原生缓存行为。

## 原生环境

本次只读审查：Flutter 3.41.5 / Dart 3.11.3；Android SDK 有 API 34/35/36，
但无 emulator、system image 或 AVD，已有 ADB 的设备列表为空。
Java 17 存在，未配置 JAVA_HOME。`xcode-select` 指向 CommandLineTools，
没有可用 `simctl`、完整 Xcode、iOS runtime 或 CocoaPods；没有发现连接的
iPhone/iPad。未验证无线配对和当前许可证状态，未下载、安装或启动模拟器。
后台音频、闹钟、Doze、真实权限、原生恢复 UI 仍未验证。

## 收尾

- 最终 `scripts/run-flutter-test.sh --no-pub --concurrency=1`：10 个媒体/恢复
  定向文件与 5 个真实 HTTP 文件合并运行，**437 通过**，退出 0，保留
  `serial-final.log` 和 `serial-final/`。所有 HTTP 条件用例实际执行。
- 最终 SVG 暂存/引用修正后只重跑关联范围，没有重复构建或宣称再次全量通过。
  `analyze-final.log` 无问题，文档治理 **10** 项通过，`git diff --check` 通过。
  `source-final-before.json` 与 `source-final-after.json` 的 730 个输入一致。
- 恢复最终账号 ID `e0762522-46da-4850-94f6-c069a68cf21f`：JPEG 原图
  **17,405 字节**、独立缩略图、SVG **116 字节**；精确重试、两次登录、
  文件重开、断网读字节及播放器文件字节一致。SVG 无后端缩略图，不能误报该项已测。
- 测试服务 18180/15378 均已退出，端口复核无监听；三个子代理已关闭。
  只在 schema 变更时运行两次必要的 Drift codegen，未构建应用/重启用户预览。
- 清理前核对具体路径、大小和打开句柄；删除 **167,873,662 字节**
  （约 **160 MiB**）获准 Flutter 缓存、本轮隔离账号数据库/媒体/凭据及被替代的
  中间证据。`cleanup-review.json` / `cleanup.json` 记录范围与实际结果。
  首次强制删除命令被工具拒绝，未执行；改为无 force 的精确路径删除后验证完成。
- 保留正式测试、依赖、用户数据、失败复现与最终证据。旧 `build/web/main.dart.js`
  清理前后 SHA256 均为 `62b29f9a0e906ddbc3b3aa0b9cc942d89451aa2563eb191d6b48ee721b6b97d6`。
  它未用于本批 Flutter UI 验收。

保持 Goal active；下一步仍由 `docs/PLAN.md` 决定，不再生成 GSD phase 文档。
