# 私有媒体与保留数据恢复验收

日期：2026-11-05。基线：`404cfc6`。最终 canonical r3 退出 0，
私有媒体与保留数据恢复的下述范围已通过验收，纳入本批提交。
Flutter 主题审计存在取证缺口，不代表全页面视觉、整个 Goal 或 P1-P7 完成。
当前计划只在 `docs/PLAN.md` 维护。

## 范围

- FastAPI 关闭匿名 `/uploads` 静态旁路；按账号/文件签发短时读取授权，
  每次读取重新核对会话、归属和删除凭证；保留 HEAD/Range。
- Web/Flutter 头像、封面、相册、记录附件、视频、网课和报告共用媒体适配，
  业务数据保存原始 URL，不保存授权查询参数。
- 原生保留区恢复到存活宠物或新建档案；重建 ID 和依赖、重新上传媒体、
  回查真实附件编号、精确重试、继续/取消/更换目标和确认丢弃。
- Drift v14 在同库保存恢复进度。新记录核对完毕前保留原快照；失败不伪造成功。

## 逐字段证据

| 字段或行为 | 来源 | 当前证明范围 |
| --- | --- | --- |
| 新宠物/记录 ID、pet_id | restoration plan/job + 现有 sync push | planner、文件库及 executor 自动化；真实后端新 ID、重开/重试、第二文件客户端回读 |
| 体重数值、单位、日期、备注、附件 | 原快照与原 outbox；新记录 API 回读 | 文件库恢复与真实 API 回读；浏览器双向体重表单仅验证 g，不覆盖 kg/lb |
| 打卡父任务、网课音频引用 | planner 依赖图与新 ID 映射 | 纯计划器自动化，不是原生播放验收 |
| 照片编号、record_id/type、URL | 新记录生成的 canonical photo | 文件库自动化、真实 API 新编号、源/目标 17405 字节完全相等 |
| 照片名称、标签、收藏、说明 | 原照片快照；后端版本条件更新 | 自动化覆盖慢时钟、并发编辑；真实恢复丢响应重试及第二客户端回读 |
| 头像/封面、图片解码、音视频 | 共享 media resolver + 当前登录会话 | Web 上传/裁剪/替换/清空/刷新/重登，Flutter 像素核对；图片解码和音视频播放 |
| 恢复目标、进度、原始快照 | 同账号 Drift preservation row | 重开、事务回滚、超时、取消及账号切换自动化 |
| 更换目标、确认丢弃、错误文案 | Flutter 复用设置组件 | 375px 明暗组件测试；原生设备 UI 未验证 |

来源定位：后端 `api/media_access.py`、`services/photo_index.py`、
`services/photo_sync.py`；Web `api/mediaAccess.ts`、`composables/useMediaSource.ts`、
`components/common/MediaDisplay.vue`；Flutter `services/media_access_service.dart`、
`services/native_pet_restoration_{plan,job,executor}.dart`、
`screens/settings/remote_pet_recovery_screen.dart`。三端业务记录仍保存 canonical URL。

## 已执行

- Flutter 最终全量：3028 通过，6 个条件用例跳过。条件用例不能算真实账号通过。
- `flutter analyze`：无问题。
- 后续恢复/媒体专项：58 通过，包含请求 local ID 版本绑定。
- Web：CORS 修复后主线程复跑 39 文件、547 项通过；typecheck/build 通过。
  最后的网课 CORS 断言专项 8 项通过；构建仍有既有 large-chunk 提示。
- 后端全量：1221 通过、1 项 Windows 原生检查跳过，退出 0；5933 项既有
  deprecation 等 warning 保留在日志。媒体/SVG/Windows/pipeline 专项 174 通过、
  1 跳过，恢复版本/照片投影/pet receipt 专项 177 通过。
- 脚本/治理：24 通过。原生配置静态检查通过。
- `git diff --check` 通过。

全量日志在 `output/playwright/20261105-private-media-restoration-r1/`；
CORS 后 Web 日志在 `output/playwright/20261105-private-media-restoration-r2/`。

## 最终联合验收

冻结的 107 个源码/测试/脚本文件在 r3 结束后全部通过 SHA-256 校验。
运行命令：

```bash
HAYPET_RUN_WEB_SMOKE=1 HAYPET_RUN_AUTH_JOURNEY=1 \
HAYPET_WEB_PORT_A=15390 HAYPET_WEB_PORT_B=15391 \
HAYPET_API_PORT=19080 HAYPET_MCP_API_PORT=19085 \
HAYPET_PET_CONFIG_API_PORT=19082 HAYPET_USER_TAG_API_PORT=19083 \
HAYPET_VUE_PORT=15377 \
HAYPET_UI_AUDIT_DIR=output/playwright/20261105-private-media-restoration-r3 \
bash scripts/smoke-sync-e2e.sh
```

- r3 后端契约 686 通过；Flutter 同步/AI 393、账号/保留区 2181、媒体 109 通过。
  全量中的六个条件用例在隔离真实后端实际执行，不沿用 skip 结果。
- MCP SDK/SSE、配置、标签真实账号往返、新 release Web 构建及双预览通过。
- 浏览器使用同一 backend `http://127.0.0.1:19080` 和 user ID
  `43e9ed91-8d33-4be0-b001-79d5050515b9`，不是 demo。双向体重表单、附件上传、
  图片/视频解码、相册标签/收藏、网课选择器上传/播放事件、头像/封面编辑、
  账号切换与重登、Web 删宠到 Flutter Web 实时移除均有 JSON 回读证据。
- 原生文件库恢复使用另一个隔离真实账号 `bb76f5aa-b990-4145-9e89-1f161aa17930`。
  `native-catalog-sync.json` 的 `remote_delete_media_restore_exact_retry` 确认新记录/
  附件编号、名称/标签/收藏/说明、丢响应后重开精确重试、源/目标二进制相等、
  匿名读取拒绝和第二文件客户端验证。这不是手机上的恢复 UI 操作。
- `journey-summary.json` 的 `ok=true`，96 个 Web 首屏状态和 30 个 Flutter tab
  状态未捕获运行时错误。它们不是全字段/全视觉验收；Flutter 明暗主题计数无效，
  限制见下节。`reportUiVerified` 仅沿用现有报告 smoke，不等于完整导出/动画通过。
- 所有本批 SDK/服务作业已结束，七个测试端口释放；四个子代理均已关闭。
  没有重启用户的 5177/5190 预览，没有 push、部署或修改个人账号数据。

最终证据：`output/playwright/20261105-private-media-restoration-r3/`。
重点 JSON：`form-journey.json`、`profile-media-journey.json`、`native-catalog-sync.json`、
`native-photo-sync.json`、`member-password-journey.json` 和 `journey-summary.json`。

收尾：脚本/治理 24 项复跑通过。SDK 作业结束后，按用户授权删除本轮再生成的
`flutter/.dart_tool/flutter_build` 和 `flutter/build/test_cache`，共 115665445 字节
（约 110 MiB）；没有根目录独立 dill 缓存需要删除。另清理 13 份本轮重复临时日志。
三轮成功/失败证据、永久回归测试、依赖和 `build/web` 保留；API 诊断先脱敏保存为
r3 的 `api-diagnostics.log`，再删除含原始 WebSocket 测试 token 的临时服务日志。

## 截图复核

实际查看了 Web 附件解码、相册明暗 375px、Web/Flutter 上传头像、Flutter
375px 相册、网课播放及视频重新打开截图。蓝色图片、绿色头像和测试色条视频
是通过真实上传链写入的可识别文件夹具，不是应用私有 mock 数据。

- `flutter-attachment-web-decoded.png`、`light-375-photos.png`、`dark-375-photos.png`
  确认私有缩略图正常加载；`profile-web-uploaded-avatar.png` 和
  `profile-flutter-uploaded-avatar.png` 确认同账号头像显示。
- `album-video-reopened.png` 可见解码视频和播放控件；不能由此推导所有手势/
  动画中间帧均已验收。`album-picker-flutter.png` 仍处于入场遮罩，不算预览终态。
- `flutter-light-375-4.png` 实际是深色。`auditFlutterTabs` 只写旧全局
  `flutter.theme` 并模拟系统颜色，没有核对账号设置下的实际主题。
  因此 30 个状态只能作为 tab 运行时 smoke，不能证明明暗两套覆盖；P2 必须
  改为实际设置操作及颜色/主题断言，再重跑。
- `lesson-playback-flutter.png` 的小音频仍显示 `0.0 MB`；
  `lesson-picker-web.png` 已解码音频的描述仍为“未读取”。明细旧 `checkin`
  副标题仍为英文。它们继续列在 P2，不能被本批媒体访问通过掩盖。

## 失败与重跑

首轮 canonical：后端 686 项、Flutter 同步专项、配置/标签真实账号、新 Web
构建均通过；真实文件恢复在最终二进制断言失败，浏览器账号旅程尚未启动。
断言错误地比较上传前 24195 字节原图与已压缩的 17405 字节对象。
使用生产 `process_image` 检查：首次上传为 17405 字节，重传仍为完全相同的
17405 字节。测试现先授权读取实际存储的源对象，再与恢复后的对象逐字节比较，
保留强相等断言，并记录上传前/实际存储体积。完整重跑证据目录为
`output/playwright/20261105-private-media-restoration-r2/`，结果如下。

r2：六个真实后端条件用例全部实际通过，包含恢复记录/附件、文件库重开、
精确重试及 17405 字节源/目标相等。浏览器双向体重表单及 Flutter 视频播放已执行，
但 Web 明细附件收到 403，旅程中止。截图实际确认是错误图标，不是定位器错误。
根因是私有 `<img>` 使用 no-referrer，却未启用 CORS，跨端口请求无 Origin/Referer。
共享媒体组件及网课音频现仅对私有来源设置 `crossorigin=anonymous`，让浏览器
发送 Origin；保留后端来源校验和外域公共媒体原行为。Web 全量 547 通过，
typecheck/build 通过；修复已由 r3 的真实浏览器解码/播放验证，r2 不算整轮通过。

## 发现与修复

- 初次媒体回归 80 通过/9 失败：异步图片状态与网课事件绑定已修复。
  后续 109 通过/1 失败是中文错误 fixture 未指定 UTF-8，编码先行失败；
  修正 fixture 并加强状态码和安全中文文案断言，专项通过。
- 恢复面板首轮摘要测试把不可点击的标题与可点击条目混为一谈，已分别断言。
  新取消测试的泛型 PopScope 查找也已更正；没有删除业务断言。
- 独立审查发现附件恢复使用本机时间、可能覆盖新编辑；增加实际服务器版本、
  初始投影条件与精确重试。宠物媒体更新复用同一次已验证响应，避免二次读取窗口。
- 独立审查发现等待锁不能取消、取消后无界刷新保持 busy；增加总期限，
  不提前释放前序锁，并允许刷新期间返回。相关反例纳入自动化。
- 最后审查发现 CAS 拒绝后本地缓存仍会先写旧值。受保护的更新现仅在确认和
  回读后、缓存及队列均未被后续编辑改变时落库；明确拒绝只移除对应原请求，
  不把网络未知结果或后续编辑当作可清理项。补齐 Drift、队列及重开断言。

## 原生环境

本轮 `flutter devices --machine` 仅有 macOS/Chrome，没有 Android/iOS 设备。
`flutter doctor -v`：Flutter 3.41.5、Dart 3.11.3；Android SDK 36 位于
`/opt/homebrew/share/android-commandlinetools`，无 emulator/system-images/AVD，
部分 licenses 未接受。Xcode 只有 CommandLineTools，`simctl` 不存在，CocoaPods 缺失。

因此未执行 Android/iOS 原生集成测试，也未宣称后台音频、AlarmManager、Doze、
锁屏/重启、原生媒体权限和手机恢复 UI 通过。Windows 媒体适配的契约测试
与真实 Windows 执行也须分开记录。

## 未完成边界

- P1 完整离线二进制、设置合并协议以及原生 UI 仍属后续工作。
- P2 实际主题验收、音频大小/时长/文案及全页面双向字段、P3 报告完整交互导出
  仍不能由此次媒体组件测试或 canonical 退出 0 推导通过。
- 既有 WebSocket 访问日志仍可能记录测试 token，属于 P4 日志脱敏缺口；
  私有媒体 access grant 已脱敏，不代表所有鉴权日志均已治理。
- 公网 Tunnel、部署/发版、外部备份服务未经本批验证或操作。
