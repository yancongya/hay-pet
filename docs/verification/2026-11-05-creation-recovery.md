# 2026-11-05 原生记录创建恢复验收

状态：本批验收通过。原全线回归 Goal 仍为 active，P1 及 P2-P7 未全部完成。
基线为 `932689a`，分支为 `flutter-rebuild`；没有 push、发版或部署。

## 本批边界

- 原生体重、花费、事件先以 UUID 保存记录和 outbox，再通过既有 sync push
  提交同一身份；Web 的普通 REST 创建方式保持不变。
- 本地准备、首次提交及结果处理共同占用既有 push 锁。后台同步不能抢先提交
  新记录后丢响应，再由前台把后续鉴权失败误当作从未保存而删除它。
- 服务端在既有 `SyncChange` 中保存完整原请求的指纹。精确重试返回
  `skipped/idempotent`，不覆盖后续 REST 编辑/删除，不重复记录、相册关联或日志。
- 新指纹记录的同版本不同请求拒绝为 `version_conflict`。NULL 历史日志仍保留
  旧的时间戳兼容语义，不伪造历史收据；已删除 ID 不由新请求复活。
- 已确认本地事务提交后，回执存储等故障使用 `SavedRecordCreation` 携带原记录。
  五个 Provider 创建入口恢复原 ID，显示中文提示；新增表单关闭并禁止重复保存。
  真正未提交、校验失败和旧会话仍失败，表单保留输入。

实现契约：[Flutter 数据契约](../flutter/DATA_CONTRACT.md#durable-creation-recovery)。
共享核心为
[record_sync_coordinator.dart](../../flutter/lib/repositories/record_sync_coordinator.dart)、
[record_creation_sync.dart](../../flutter/lib/services/record_creation_sync.dart)、
[sync_engine.dart](../../flutter/lib/services/sync_engine.dart)，
后端收据落在 [record_sync.py](../../server/src/services/record_sync.py)，
不是另一套创建/同步队列。

## 字段与操作矩阵

后端入口为 `server/src/routers/sync/push.py`、`services/record_sync.py` 及
`api/{weights,expenses,events}.py`。Web 来源为 `frontend/src/stores/`、`api/`
中对应的三类记录模块。Flutter 来源为对应的 `Syncing*Repository`、
`Drift*Repository`、Provider 和共享记录表单。

| 字段/结果 | 新增与重开 | 编辑/删除与刷新 | 重登/跨端 | 证据层级 |
| --- | --- | --- | --- | --- |
| 三类 `id`、`pet_id`、原始 outbox 快照 | HTTP 前持久化；文件重开同一 ID | 丢响应后本端/另一端编辑删除不重复 | 第二 Drift 客户端和 REST 回读一致 | 原生 Dart 文件库 + 真实账号 API |
| 体重/单位、花费/分类、事件说明、日期/备注 | 三类创建和完整字段持久化 | 原有 null/空值清除、CRUD 保持通过 | 浏览器双向表单覆盖 g 体重；kg/lb 和其余完整表单仍属 P2 | 字段 API/Drift + 范围内双端 UI |
| 图片、事件 metadata/打卡字段 | 实际上传 17,405 字节文件 | 精确重试不重复照片/日志；后续删除清空 | 第二 Drift 字段回读；浏览器媒体旅程另验 | 真实文件/账号；非手机权限验收 |
| 完整请求收据/时间版本 | 新旧 schema、未来时间截断 | 同版本不同请求拒绝；精确旧请求不回写 | 鉴权、归属和撤销设备反例 | 真实鉴权 SQLite pytest |
| 已保存但确认失败提示 | 原 ID 发布，不重复列表项 | 连续点击不再次创建；普通失败保留草稿 | 未在原生设备注入存储故障 | 35 项 Provider/widget 测试 |

## 自动化

| 检查 | 结果 | 日志 |
| --- | --- | --- |
| 后端定向/全量 | 269 / 423 通过 | `/tmp/haypet-backend-receipts-focused-final.log`、`/tmp/haypet-backend-receipts-full.log` |
| Flutter 最终全量 | 1794 通过，3 项环境条件跳过 | `/tmp/haypet-create-recovery-full-r3-20261105.log` |
| Flutter 最终 analyze | 无问题 | `/tmp/haypet-create-recovery-analyze-r3-20261105.log` |
| 原生创建/既有记录仓库/推送回执定向 | 350 通过 | `/tmp/haypet-create-recovery-integration-r3-20261105.log` |
| Web 测试/类型检查/构建 | 416 通过，类型和构建通过 | `/tmp/haypet-create-recovery-web-{tests,types,build}-20261105.log` |
| 仓库脚本 | 14 通过 | `/tmp/haypet-create-recovery-scripts-20261105.log` |

Flutter 使用 `bash scripts/run-flutter-test.sh --no-pub --concurrency=1
--reporter expanded`；后端使用 `server/.venv/bin/python -m pytest tests -q`
（cwd 为 `server`）。不同定向集合有重叠，不能把它们相加成覆盖总数。
后端已有依赖弃用警告和 Web bundle 大小提示仍保留，没有隐藏失败或调低阈值。

初始创建恢复复现确实失败；旧测试的 15 处 REST-first 预期随后按新的已提交
语义更新，未放宽编辑/删除/权限断言。静态复核另外发现回执存储失败和后台
抢先提交两个缺口，补入修复及测试后才进行最终验收。早期失败/告警日志仍在。

## 真实账号与浏览器

固定入口（2026-11-05，Asia/Shanghai）完整 exit 0：

```bash
HAYPET_RUN_WEB_SMOKE=1 HAYPET_RUN_AUTH_JOURNEY=1 \
HAYPET_WEB_PORT_A=15190 HAYPET_WEB_PORT_B=15191 HAYPET_VUE_PORT=15177 \
HAYPET_API_PORT=18080 HAYPET_PET_CONFIG_API_PORT=18082 \
HAYPET_USER_TAG_API_PORT=18083 HAYPET_MCP_API_PORT=18085 \
HAYPET_UI_AUDIT_DIR=output/playwright/create-recovery-20261105-r1 \
bash scripts/smoke-sync-e2e.sh
```

日志：`/tmp/haypet-canonical-create-recovery-r1-20261105.log`。
证据：`output/playwright/create-recovery-20261105-r1/`。

- `native-record-sync.json`：账号 `29ea54ee-7928-4378-a8d8-2bb21cfe46a7`，
  后端 `http://127.0.0.1:18080`，两份真实账号文件库，最终 cursor 81。
  15 个场景覆盖三类记录各自的原样重试、本端编辑/删除、远端编辑/删除。
  传输层先读到实际成功回执再丢弃，随后重开库、重试并核对 REST/第二 Drift。
- `journey-summary.json` / `form-journey.json`：Web/Flutter Web 同账号
  `0668f8ec-4216-49d5-9a31-6a029053cc51`，真实登录、双向 g 体重表单、附件、
  视频解码/播放/重开、相册收藏标签实时变化与删除确认通过。
- `profile-media-journey.json`：头像/封面上传裁剪、替换清空、刷新重登通过；
  Flutter 检出 4,389 个预期上传头像像素，相关控件无重叠、无横向溢出。
- `member-password-journey.json`：精确账号重置、旧会话撤销、已有两端重新登录，
  A -> B -> A 不重载文档的宠物/头像隔离通过，捕获运行时错误为 0。
- `results.json` / `flutter-results.json`：96 个 Web 状态（90 渲染、6 权限跳转）
  和 30 个 Flutter Web tab 状态错误列表为空；只证明相应首屏，不代表所有内滚动内容。
- `mcp-session.json`：本地 SDK/SSE 真实账号的改密码、管理员重置、禁用、撤销
  场景通过；不是 Cloudflare Tunnel 或公网入口验收。

本次重新构建 Flutter release Web；脚本的 157 个后端契约、391/476 两组
Flutter 测试，以及三个平时条件跳过的真实账号测试均实际执行通过。
浏览器结束后仅去掉测试代码的一个多余 `!`，产品源码未变；随后再次执行
完整 1794 项 Flutter 测试和 analyze，通过后才进入提交。

实际查看了窄屏暗色 Web 档案、Flutter 上传头像、重开视频、档案媒体控件及
暗色 Flutter 洞察截图。头像为测试中真实上传的可辨识色块，不冒充真实宠物照片。
运行后逐个检查 15177/15190/15191/18080/18082/18083/18085，均无监听者；
先前独立诊断使用的 18089 也已释放。未重启用户的 5177/5190 预览。
两个本批子代理均已关闭，无剩余 SDK 作业。

## 未覆盖

- 本次是 SQLite 后端与原生 Dart/Drift 文件路径，不是 iOS/Android 真机或模拟器。
- 手机进程强杀、断电、后台限制和存储故障提示的设备体验尚未验收。
- 业务行亚秒时间戳迁移、历史仅日志数据修复、旧日志精确身份恢复仍未完成。
- 照片/设置跨事务业务写入、宠物/标签持久化专项、剩余 P2-P7 不因本批通过而完成。
- 精确重试依赖保留既有不可变同步日志；不按相同内容自动删除历史重复记录。
