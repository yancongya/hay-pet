# HeyPet 当前计划

更新：2026-12-28。本文是唯一当前待办、执行顺序和进展摘要，不依赖 GSD 插件。
协作方式见 [开发规范](development-standards.md#planning-and-execution)，
逐字段契约与详细测试结果留在各自文档，不在这里复制。

## 当前状态

- 2026-12-28 16:45 DEV 交互批：外观默认平移、保留显式减少动效/跟随系统；明细和洞察子标签拖动及点击只移动内容，筛选栏、周期控制与主导航不动；首尾向外才切主 Tab。网课是真正的子路由，返回真实入口。洞察最新周期按钮与打印动画已补齐。67 项最后定向通过，Flutter analyze 无问题；真实 ARM64 DEV 单次 Dart 热重启 4.106s，同进程并保留自动监听，录屏实际确认洞察内容平移及主导航同宽平移。详见[验收记录](verification/2026-12-28-tab-content-motion.md)。隔离跨端本轮尚未全绿：已通过 Native Drift 15 项，浏览器后续 Settings 入口因网课子路由未返回而失败，已更新实际返回断言，等待新一轮真实账号复验。发行候选及 iOS/iCloud 仍待验收。

- 2026-12-28 午间产品迭代（进行中）：宠物档案身价/签订契约/可定制布局、
  模拟模式临时可写及首页最新体重、相册紧凑筛选。先完成隔离迁移与组件、
  业务数据回归，再统一 DEV 热重启及正式候选验收，不反复安装、不影响正式数据。
  详见[宠物档案契约](flutter/features/pet-profile.md)。

- 2026-12-26 内测收尾，基线 `f3c534a` 加未提交工作区。集中修复体重单位与编辑精度、
  档案年龄、Web 明细和设置入口。详见[验收记录](verification/2026-12-26-beta-review.md)。
  Web 695 项、后端 1475 项（另跳过 1 项）、Flutter 定向 53 项及真实 HTTP 同步套件通过。
  续批 Web 699 项、Flutter 定向 200 项通过。同账号 Web 与 Flutter Web 已验证分组标签、
  kg/lb 双向新增、g 双向编辑、重登、档案媒体、删除同步和权限跳转。下一步优先原生离线恢复、安装升级。P4 仍是公网前置条件，
  P5/P6 未获设备和安装升级证据，P3/P7 保留在待办。

- P1 恢复目标离线缓存已完成范围内验收，基线 `a1b709d`：Drift v18 复用
  本机索引/使用保护/回收器，支持目标原图、缩略图和 SVG；旧回收日志升级兼容。
  全量快照 **3788** 通过（10 条件跳过）；其后真实仓储 SVG 反例促成最后格式修正，
  最终串行定向与真实 HTTP 合验 **437** 项通过，analyze 无问题，730 个输入
  前后哈希一致。Web 旧打卡副标题回退修复，67 项测试/typecheck 及真实账号
  中英文、390px 明暗/1200px 浅色页面检查完成，不代表全部文案或全页面验收。
  已关闭三个子代理及临时服务，清理约 **160 MiB** 本轮隔离数据和获准缓存，
  保留正式测试、最终证据与旧 Web 构建；未构建应用或重启用户预览。
  原生工具链仍无 Android/iOS 可执行目标。详见[本批记录](verification/2026-11-06-restoration-cache.md)。
- P1 媒体生命周期/可恢复本机回收已通过范围内验收，基线 `d9d89e2`：
  Drift v17 按输入持久化草稿/播放使用保护，迁移保留旧文件，回收使用恢复日志与
  退役墓碑；编辑器、相册、视频、网课及闹钟共用该规则。可变 outbox 载荷绕过
  校验的问题已用 4 项失败复现并修复。Flutter 全量 **3755** 通过（10 项条件
  跳过）、analyze 无问题、脚本 **31** 项通过。canonical 后端 **781** 项通过，
  HTTP 段因夹具失败退出 1；仅修正夹具后，五文件 HTTP 复测 **15** 项通过
  （8 个真实后端场景），不把前次失败改记为全程通过。产品源码保持不变。
  已清理约 **349 MiB** 获准缓存和本轮临时产物，保留测试、证据与旧 Web 构建；
  三个子代理关闭。未构建/重启应用，浏览器及设备 UI 不在本批通过范围。
  只在需要时构建、测试后清理的规则继续以开发规范为准，新增 native-only
  canonical 模式复用现有后端和清理机制。详见[本批记录](verification/2026-11-06-media-lifecycle.md)。
- P1 持久媒体引用检查前置批次已通过范围内验收，基线 `bc6dfb2`：同账号事务
  核对所有宠物、记录/相册、设置、当前队列及删除恢复快照；损坏 JSON、缺失迁移
  标记、账号混用、重复键及有界遍历不足均保留文件。独立复核的缩略图存储键和
  编码地址漏检已复现并修正。Flutter 定向 **493**、真实 HTTP 场景 **2**、
  脚本 **26** 项通过，analyze 无问题；365 个输入文件前后哈希一致。
  未构建/重启预览；清理约 63 MiB 获准缓存、隔离账号数据与重复中间产物，
  两个子代理关闭。该检查不授权删除，草稿/播放租约与可恢复回收仍待实现。
  详见[本批验收](verification/2026-11-06-media-references.md)。
- P1 媒体保护/统计批次通过范围内验收，基线 `a86d8b0`：封禁旧路径误删，
  补齐账号隔离本机盘点、云端实际文件去重/分层统计、两端刷新与过期请求防护。
  Flutter 最终定向 **271**、Web 全量 **653**、后端专项 **32** 与关联 **37**、
  脚本 **26** 项通过；analyze/typecheck 通过。真实账号双登录验证 16,044 字节
  音频的去重、删宠保留计量与账号隔离。未构建或重启预览，已清理约 63 MiB
  获准缓存及隔离数据，三个子代理关闭。草稿租约、退役证明及可恢复回收仍未实现；
  禁用旧入口不等于清理完成，浏览器/设备视觉仍待验证。详见[本批验收](verification/2026-11-06-storage-protection.md)。
- P1 媒体 outbox 集成批次已通过范围内验收，基线 `1491479`：接通真实文件
  生产、父宠物/音频依赖、业务行/outbox 同库映射、保留区本地媒体恢复和待上传提示。
  独立复核补齐映射后拒绝的已保存 ID，以及延期上传不能显示全部同步完成。
  Flutter 最终全量 **3456**（9 条件跳过）、analyze、脚本 **26** 项通过；
  另有 **4** 个隔离真实后端场景和 1 个测试 helper 回归通过，包含重开/两类丢响应/
  同账号第二次登录字段与字节核对。三个子代理均已关闭，未构建或重启预览；
  已清理约 94 MiB 获准缓存、重复中间产物及隔离账号数据库/媒体/服务日志。
  不代表浏览器/设备 UI 或后台上传验收；引用保护/清理统计继续推进，详见
  [本批验收](verification/2026-11-06-native-media-outbox.md)。
- P1 本机媒体持久化前置批次已通过范围内验收：Drift v16 账号隔离文件/index、
  稳定任务键/回执、共享媒体读取和服务端本地引用守卫已实现。后端全量 **1445**
  （1 跳过）、Flutter 全量 **3281**（8 条件跳过）；随后独立复审修正回执字段
  顺序误判，定向 **143**、analyze 和两个真实账号用例重跑通过。
  本批仅运行必要代码生成/测试，未构建应用或重启预览；累计清理约 142 MiB
  获准缓存及隔离数据，保留正式测试和最终证据。详见[本批验收](verification/2026-11-06-native-media-index.md)。
  本前置批本身未启用生产者离线上传 fallback；后续 outbox 接线与恢复进展见上方集成批次。
- P1 离线二进制传输前置批次已通过范围内验收：稳定任务键、分块冲突校验与
  可重放完成回执。后端全量 **1316**（1 跳过）、Flutter 定向 **599**、脚本 **26**
  与两个真实账号条件用例通过；
  大文件三阶段丢响应重试、下载字节/哈希、相册 outbox 文件重开已核对。
  未构建或重启预览，已清理约 49 MiB 获准缓存及隔离数据，保留最终证据。
  该传输适配器默认任务键仍在内存；本机文件/index 已由上方后续批次补齐，
  业务 outbox 映射已由上方集成批次补齐，不能把本传输批单独记为完整离线重启恢复。
  详见[本批验收](verification/2026-11-06-media-upload-retry.md)。
  2026-11-05 只读核查仍无可用 Android/iOS 设备目标；没有下载或启动模拟器。
- 设置逐字段批次已通过范围内验收，基线 `4b5aa68`：复用 settings 日志/outbox，
  补齐 v2 快照、字段版本、精确重试、旧数据兼容及双端媒体限额消费。
  Flutter 全量 **3140**（6 条件跳过）、Web **621**、后端 **1272**（1 平台跳过）
  通过。canonical r3 下层检查通过、浏览器末段定位失败；修复后 focused r5
  复用已核对源码/参数的 r3 构建，完整浏览器旅程退出 0，不把 r3 改记为全程通过。
  同账号 11 项设置双向表单、非默认值刷新/真实重登、离线不同字段合并和主题像素
  通过。128 个 Web 状态与 30 个 Flutter Web tab 状态仍不是全页面视觉/原生验收。
  脚本 **26**、Node helper **20** 项通过；清理约 101 MiB 获准缓存、52 MiB
  重复截图及临时日志，保留最终证据与构建。详情见[设置逐字段验收](verification/2026-11-05-settings-fields.md)。
  按需构建与收尾规则已统一至[开发规范](development-standards.md#build-and-cleanup)。
- 2026-11-05 用户已通过宿主恢复原全线回归 Goal 为 active，并授权多对话协作、
  逐批验收后 commit。继续原任务，不创建替代 Goal，不包含 push、发版或部署授权。
- 原 Phase 22.1 尚未验收完成。暂停不是完成，迁移文档也不会消除已有缺口。
- 前一批次：P1 保留数据恢复/丢弃与 P4 私有媒体读取已通过范围内验收。
  Flutter 全量 **3028**、Web **547**、后端 **1221** 及 analyze/typecheck/build
  通过；最终 canonical r3 退出 0，六个条件用例实际执行，恢复媒体逐字节相等，
  同账号双端图片/音视频/头像和重登通过。四个代理已关闭、测试端口已释放。
  作业结束后已清理约 110 MiB 获准缓存及重复临时日志，保留测试、证据与 `build/web`。
  当时 Flutter 主题审计仍写旧全局 key，不能把那批 30 个 tab 状态计为明暗覆盖；
  当前设置批次已改为实际控制并验证像素，不能反向升级历史证据。
  原生恢复 UI 未验证。详见[本批记录](verification/2026-11-05-private-media-restoration.md)。
- P1 远端删宠后的原生待上传数据保留已通过本批验收：Flutter 全量 **2787**、
  analyze、脚本 **24** 项通过；最终 canonical r2 退出 0，后端 **507** 及六个
  真实账号条件用例均实际通过。整树/原始队列重开保留、其他宠物继续同步和
  Web 删除到 Flutter Web 实时切换有该批证据。该批未包含恢复/丢弃及媒体恢复，
  后续进展见上方当前批次；原生设备仍未验证，详见[保留区验收](verification/2026-11-05-remote-pet-preservation.md)。
- P1 远端删宠凭证前置批次已验收：后端全量 1021、canonical 契约 507 通过，
  同账号双登录真实 HTTP 取证、正常 pull/待同步队列不变、控制账号隔离均通过。
  canonical r1 完整退出 0，详见[删除凭证验收](verification/2026-11-05-pet-deletion-evidence.md)。
  原生持久化保留与恢复由后续批次验收，不代表整个冲突闭环或原生 UI 完成。
- P1 原生整树删除与持久化恢复已验收并提交 `53f5e13`；Flutter 全量 2350、
  canonical 后端 459、脚本 22 项通过，真实账号条件用例全部实际执行，详见
  [验收记录](verification/2026-11-05-native-pet-deletion.md)。父先子后推送依赖
  批次也已验收：Flutter 全量 2466、analyze、canonical r1 和六个实际真实账号
  条件用例通过，详见[依赖验收](verification/2026-11-05-pet-push-dependencies.md)。
  该批之后的远端未上传记录恢复进展见当前批次，不视为整个 P1 已完成。
- P1 服务端父子删除与客户端实时消费已验收：后端全量 **973**、Flutter 全量
  **2217**（6 条件跳过）、脚本 **22** 项通过；最终 canonical r4 完整退出 0，
  六个条件测试均实际执行。真实账号下 Web 取消/确认删除、Flutter 当前宠物
  无刷新移除及双文件库丢响应重开/精确重试通过。该批不含后续原生整树删除与恢复，
  详见[本批记录](verification/2026-11-05-pet-deletion.md)。
- P1 宠物/标签持久化批次已验收：稳定 ID、本地实体/outbox 事务、精确回执、
  REST 变更流和 Web 实时消费已集成。Flutter **2211 通过、6 条件跳过**，
  后端 **845**、Web **469**、脚本 **22** 项通过；analyze 和生产构建通过。
  最终 canonical r2 退出 0，六个条件测试均实际执行；96 个 Web 页面状态和
  30 个 Flutter Web 标签页状态无自动化错误。真实文件库重开/重试不等于
  原生设备或档案全字段验收，详见[本批记录](verification/2026-11-05-catalog-durability.md)。
- P1 原生设置持久化批次已验收：同库设置/outbox 事务、v11 保留式迁移、
  延迟拉取保护与服务器时钟回执校正。Flutter 全量 **1983 通过、5 条件跳过**，
  后端 **763 通过**，analyze 无问题；canonical 新构建完整退出 0，五个条件
  测试均实际通过，含双文件库重开及快 30 天时钟的真实账号往返同步。
  当时 Vue 设置仍是本地存储，不能据此宣称设置页面已跨端同步；后续结果见顶部当前批次。详见
  [本批验收](verification/2026-11-05-settings-durability.md)。
- P1 照片/网课音频元数据批次已验收：后端 **728**、Flutter **1945**（全量中
  4 条件跳过）、Web **455** 项通过；analyze、typecheck 和构建通过。
  最终 canonical r5 退出 0，四个条件测试均实际执行，真实 Flutter 文件选择、
  Web 实时回读/播放、Flutter 实时收到播放事件的同账号链路通过。
  原生文件库双会话重开/重试通过，不代表离线二进制或设备验收。详见
  [本批记录](verification/2026-11-05-photo-sync.md)。
- P1 历史日志有界只读审计器已验收：后端全量 **671 通过**，含 233 项历史
  夹具和 15 项真实 API 账号副本专项；脚本/治理 **22 通过**。不修改源库、
  不自动恢复记录，未检查个人历史数据库。详见
  [本批验收](verification/2026-11-05-record-history-audit.md)及
  [工具契约](record-history-audit.md)。
- P1 时间精度批次已验收：Drift v10 保留微秒，v2-v9 迁移专项 41 项通过，
  最终 Flutter 全量 **1843 通过、3 条件跳过**，analyze 无问题；canonical r2
  新构建真实账号旅程及三个条件测试均实际通过。历史 log-only 审计发现旧
  REST 删除无墓碑，禁止据日志自动恢复；详见
  [本批记录](verification/2026-11-05-timestamp-migration.md)。
- P1 创建恢复批次已验收：Flutter 全量 **1794 通过、3 条件跳过**，
  analyze 无问题，后端 **423**、Web **416** 通过；canonical 新构建同账号
  旅程及三个条件测试均实际通过。包括 15 个服务端提交后丢响应/文件重开场景，
  不代表原生设备或剩余 P1-P7 完成。详见
  [创建恢复验收](verification/2026-11-05-creation-recovery.md)。
- P1 outbox 批次：Flutter 全量 **1715 通过、3 条件跳过**，analyze 无问题；
  canonical `outbox-20261105-r2` 新构建/真实账号联合旅程完整通过。本批包含
  Drift v9 记录/队列事务、旧队列保留迁移、文件重启与写入中断回归，以及相册
  关闭/重开验收时序修正；不代表剩余 P1-P7 或原生设备全部通过。
- 2026-11-05 P1 集成快照复验：Flutter 全量 1550 通过、3 项环境条件跳过；
  随后修正 5 处样式 lint，analyze 无问题。后端全量 352 通过。
  此快照早于本批 P2/P3 的新修改，不能作为它们的验收结果。
- 后续 Flutter 基础提交的独立索引快照全量 1602 通过、3 条件跳过，analyze
  无问题，已提交 `7866e52`；包含损坏队列保留、照片 pending 编辑/删除、远端刷新顺序修复，
  不含 P3 新报告数据代码。它仍是自动化层，不是双端 UI 或设备验收。
- 此前 Vue 集成批次 416 项测试及构建通过；该批 canonical 同账号旅程 r4 完整通过，
  包含档案媒体上传/裁剪/清空/重登、Flutter 实际头像像素与账号切换。
  已修复窄屏控件遮挡；本轮 96 个 Web 状态和 30 个 Flutter tab 状态无自动化错误。
- 双端账号切换、体重表单互通、媒体上传/播放与相册实时同步已有对应证据；
  90 个 Vue 首屏状态和 30 个 Flutter tab 状态不代表全字段、内部滚动或报告验收。
- 详细记录：[回归报告及 11 月 4 日续验](verification/2026-11-03-regression.md)。
  新行为必须有新证据，不能沿用历史通过结论。

## Miuix 视觉改造（2026-12-27，新计划）

- [Miuix 设计体系改造 SPEC](flutter/features/miuix-design-spec.md)：保留 Flutter / Riverpod / Drift 和原业务架构，按 M0 基线、M1 组件设计样板、M2 首页与设置、M3 高频业务、M4 专项页面、M5 全量与设备验收推进。M0 部分取证、M1 组件候选 24/24 自动验证通过，独立视觉样板 r2 真实渲染已复核、明暗图已交用户确认；真实 release Web 同账号登录、首页/设置与暗色实际渲染通过；Vue 全量 699/699 通过；Flutter 首轮 3792 通过 / 29 失败 / 10 跳过，串行 r2 3814 通过 / 7 失败 / 10 跳过（6 项链接权限、1 项内存宠物 ID 碰撞，已复现并修复，相关 115/115 通过；r3 3816 通过 / 6 失败（均 Windows 链接权限）/ 10 跳过，analyze 通过）；后端首轮 1428 通过 / 48 失败 / 1 错误，均保留 Windows 平台缺口和真实缺陷。已新增 Windows Flutter runner（6/6 门禁测试通过）并开始定向修复与串行复测；Android 16 隔离模拟器原生入口 1/1、独立真实产品 APK、同账号 Android/Vue、明暗像素及离线记录关开回读已取得证据，恢复网络后自动认证/推送未恢复（90秒及重试认证后45秒仍0），人工恢复后手动同步、重复同步与 Vue 重载证实同一记录仅1条；缺口纳入 P1，完整业务及真实设备仍待验收。M0 可独立完成的基线已收束；2026-12-27 13:58 用户确认 M1 r2 样板，M2 正式设置、首页、导航开始实施。详见 [12/27 阶段记录](verification/2026-12-27-miuix-m0-m1.md)。M1 风格已确认，M2 按批次实际验收后进入 M3。 M2 第一批已接正式主题/设置/首页/导航，定向回归 67/67（含导航32组合、真实 shell 非重叠断言）；实际产品 Web r2 同账号和同步主题（服务器 dark、Vue 重载 dark）及 320/1280 滚动验证；实际 Web r4 独立进程同账号重新登录且暗色还原通过；Android 16 独立原生实际登录与主题切换、强制退出重开回读同账号和暗色通过，临时数据/进程清理验证。M2 核心批次已收束；全量、真实设备/iOS和所有键盘/语言组合仍留 M5。M3 明细、记录编辑、分类/附件及档案开始实施。第一批统一主题/空态/表单，定向120/120、analyze 0；第二批窄屏搜索/日历首轮及 r2 56过2失败，发现大字日历行高及日期标题，r3 58/58，analyze 0，真实 Web build 0；正在进行实账号记录双向验收，Vue→Flutter 真实44.5g及附件确认；发现预览全屏语义拦截，修复并加回归；最近记录单位和金额显示修复，第三批117/117，分析与release构建0；真实体重双向创建编辑/附件播放/取消删除及删除/API回读 r6 已验。花费与普通事件双向创建/修改/取消删除与确认删除/API回读 r3 已通过；第四批档案/打卡/分类/附件样式与档案编辑输入修复后153/153、analyze 0，实际档案备注双向连续输入与保留兄弟字段已验。打卡发现 Web 模态背景提醒抢点，修复焦点/语义/触控与返回分类，96/96、analyze 0；真实打卡 r4 重建后详情备注输入成功，Flutter实际标签选择稳定ID、Vue完成Flutter打卡及Flutter刷新记录已证；Vue创建的待办Flutter实际出现，反向 Vue建任务→Flutter实际完成→父子API及Vue读回通过；档案媒体 canonical scoped 实际上传/裁剪/替换/清除及Flutter重登头像渲染通过。M3 核心阶段收束，M4 洞察/年报/相册/网课/AI/认证/其余设置按批次新验收；洞察首批59/59及相册网课批84/84，analyze 0，真实带记录与媒体页面矩阵开始；跨端完整标签治理、原生全业务、真机/iOS、所有未解释失败仍留专项与M5。 15:25 M4 r1 真实 Web 10/30 自动通过（定位与弹层失败保留、runtime errors 0）；第三批修复按钮变体、个性化弹层关闭、AI触控与认证提示，98/98、审计脚本15/15，r2待真实验收。 r2 release/analyze 0；15:28真实Web30/30、主题9/9、年度报告打开、媒体选图/音频/实际播放双端实时与REST全通过，设置与报告导出仍测试。 15:30设置11字段25次真实双端写、离线合并、重登恢复等全通过。 15:38 报告真实两次1116×2460导出成功但320裁切；AI实际日志显示同时间戳ID碰撞，修复真实报告缩放/减动效、AI唯一ID与角色/操作按钮，第四批30/30；r3真实待测。M5独立Vue/后端全量开始，Flutter/Android/canonical待专项收束。 15:44 M4核心真实Web专项完成：r3报告实际下载1116×2460及320完整预览、AI3唯一角色与暗色持久、设置20+暗色档案独立复核通过，隔离清理完成。M5 Vue 699/699、check:full修正?raw解析后0，全量Flutter/后端/canonical进行中。 15:46 M5 Flutter全量3868通过/10跳过/6与M0精确同名Windows权限失败，无新增；原canonical Windows安全统计失败保留，scoped其余真实旅程、最新Android APK安装/实机模拟器重试和后端全量进行中。 16:04 Android新APK实际五页/主题/重启、离线48.7g保留及手动重试+同步/API唯一ID/Vue读回通过，P1自动重连仍失败；相册收藏/标签/删除、宠物删除及Vue128状态真实通过。原生测试环境清理，后端全量/成员重登/性能未完。用户新增P6正式分发前热更新需求，部署指南已同步。 16:05成员精确密码重置/旧会话失效/双端重登入/A→B→A隔离全通过；后端全量、性能最终对照待完成。 16:39 M5后端1430通过/46失败/1错误，较M0修复2项、无新增失败且原错误同名；最终Flutter3877通过/10跳过/6项errno1314同基线；真实Web可读首屏1.718→1.697秒、导航P95 172→155ms，10/10次截图匹配；JS堆内存+12.4%及带截图帧采样差异待独立复验，不写作性能全部通过。 16:50 M5 Windows可执行范围收束：统一本地CanvasKit可读首屏1.916→1.871秒，独立真实浏览器空闲/导航P95同7.4ms、传输+8975B；GC诊断保留heap+6.5%，无截图导航后暂存heap+13.7%作为明确观察例外，截图匹配延迟不稳定；不冒充原生/真实大数据滚动。所有专用测试服务/目录凭据已清，日志脱敏。canonical Windows安全库存不支持仍未全通过、真实物理/iOS/正式签名升级待P1–P7；P6热更新首次正式分发前单列准备。
- 不替代 P1–P7、不暂停或标记已有任务完成；不修改后端契约、正式数据库、发版或部署。真实账号、完整截图与原生证据边界见 SPEC。

## 剩余工作

当前优先推进 P1，再按 P2、P3 补齐用户可见流程。P4 是公网入口前置条件；
P5 根据可用平台推进，不把设备缺口误写成已通过，也不阻塞无关的本地工作。
以下为待办范围；继续本地开发验收不等于授权部署或发版。

| ID | 工作与当前缺口 | 完成所需证据 |
| --- | --- | --- |
| P1 | 原生离线数据安全：记录分区/outbox、创建恢复、微秒迁移、历史日志只读审计器、照片/音频元数据、设置事务/逐字段协议、宠物/标签持久化、本机整树删除补偿、父先子后推送、远端删宠保留/恢复/丢弃、本机媒体索引及二进制 outbox、受保护盘点/分层计量/持久引用检查、草稿/播放保护、可恢复媒体回收及目标离线缓存已有范围内证据；剩余原生恢复/回收 UI、崩溃后遗留使用保护的显式恢复策略；12/27 Android 离线重启后自动账号恢复与待同步队列自动推送（M5真实复现；P1新增red→green，52项定向、analyze 0、新APK构建0，16:22 Android严格自动恢复及Vue同ID回读通过；连续推送失败退避red→green，40/40、analyze 0；16:29 最终APK同签名Debug覆盖安装保留登录与48.7g，第二次49.2g断网重启自动恢复及Vue同ID无重复通过；最终Flutter全量3877通过/10跳过/6项与M0完全同名errno1314，无新增失败） | 旧库升级、崩溃重启、A/B 切换、断网重连、并发编辑和权限失败测试；repository 测试与原生 UI 验收分开；实际历史记录恢复另需逐 ID 确认 |
| P2 | Web/Flutter 剩余真实账号 UI：档案全字段、预设/上传头像与封面、日期/标签；花费/事件 CRUD 与循环打卡；kg/lb 编辑；配置/标签管理、权限与重登；全部日期/语言消费者与内部滚动内容。共享设置 11 项双向互通已在当前批次验收 | 同一 user ID 双向表单操作、API 回读、刷新/重登；逐字段矩阵和实际检查的窄屏明暗主题截图 |
| P3 | 年报及三份报告：年份选择、真实数据与分析、拖动翻页、打印进退场中间帧、长图滚动/收回、头像/二维码/条形码及导出尺寸 | 按 [洞察契约](flutter/features/insights.md) 验证完整操作和导出文件，不以路由可打开或首屏渲染代替 |
| P4 | 公网安全：私有媒体账号授权/匿名旁路已在本地三端验收；仍需上传限制、鉴权流、WebSocket token 日志脱敏、readiness 失败、环境密钥/CORS 及 HTTP/WebSocket/MCP 经代理的实际边界 | 本地反例测试及真实入口验证；本地 SDK/SSE 通过不等于 Tunnel/公网通过 |
| P5 | 原生平台：可用 Android/iOS 工具链与模拟器；离线媒体/权限、Drift 同步、后台音频/闹钟/倒计时、音频焦点、Doze/重启、生物识别和长时运行 | [平台测试入口](flutter/TESTING_PLATFORMS.md) 的实际设备结果；分别注明自动化、模拟器和仍需真机的场景 |
| P6 | 12/27 第一批：真实包版本/build及构建渠道、关于页/设备注册/兼容心跳、本地发布分类 dry-run 已实现，Flutter 26/26、后端6/6、分类7/7，实际隔离Web/Android build42→43同账号同设备ID读回与Debug覆盖安装均通过，设备卡片显示真实版本，70/70；第二批官方 Shorebird SDK adapter/状态UI/启动与resume后台检查、5分钟限频、无强制重启，79/79（fake adapter状态与回归，真实签名基包/OTA待授权），build44真实普通Web/Android模拟器均正确显示热补丁不可用、同账号同设备ID/版本升级通过，Web对Shorebird补丁请求0；所有QA服务与数据清理；全量发现包版本读取Timer/同步IO等待两项新增及阻塞，已改首帧后台预读、dispose取消、同步不等待未缓存版本，99/99定向通过，最终全量3895通过/10跳过/6项原errno1314精确同名无新增；analyze0，build45最终普通Web/Android模拟器同账号、旧设备ID及真实版本回读通过，普通包不可用、Web 0补丁请求；专用QA资源清理完毕，本地P6收束，17:29用户授权Android直装测试项目及测试包上传（非公开/非付费）；独立test app ID/9001/专用签名副本已建立，CLI1.6.162已安装，匹配Flutter3.44.4已预缓存exit0，CLI OAuth登录5分钟超时且whoami仍未认证，17:53本人重新授权成功，免费个人Owner组织、HayPet OTA QA真实测试项目init-r2创建成功；隔离配置auto_update:false/patch_verification:strict，首次基包因Windows Kotlin跨盘缓存锁构建失败未上传，隔离Gradle禁增量和进程内重试中；真实staging基包/补丁/回滚验收仍待；正式ID/签名仍未确认、未动；BeeCount 对齐发版：稳定 ID、版本/build、正式签名、候选包和 CI；NAS/Tunnel 隔离预发布；先于首个正式分发准备可验证 Shorebird 签名基包与 Dart-only OTA/灰度；应用内版本、下载、待重启/完整升级提示及 Web 更新 | staging 真实签名基包→补丁→冷启动→回滚、断网/失败不丢数据；Android/iOS 分渠道，原生及不兼容变化走完整发版；正式推广需授权；[部署指南](deployment.md) |
| P7 | 外部快照：WebDAV/S3 真实服务验证，快照执行改为可取消后台任务 | 管理凭据经 bwvault 使用；真实上传/下载/恢复、重试、取消、保留策略与管理员隔离，不以 fake HTTP 测试代替 |

P1-P3 继承原 Phase 22.1 的未完成项；P4-P7 继承原 Phase 22 的安全、
原生、发版、部署和外部备份门禁。配置/媒体/业务记录同步与 App 二进制更新
保持独立，更新客户端不能覆盖用户数据。

P2 原截图发现的 `record_type=checkin`、`event_category=normal` 英文原值
已在 2026-11-06 修复并通过真实账号页面检查。本轮已处理 Web 明细辅助文字色、设置页配置中心/日志中心及报告按钮提示的中英文文案，
已抽查 390px 深浅色明细页，整体对比度及其余页面仍待检查。

### P1 本次恢复

- 保留区恢复/丢弃与 P4 私有媒体批次已通过范围内验收：后端关闭原 `/uploads`
  匿名旁路，Web/Flutter 通过共享媒体适配读取短时单文件授权；原始数据地址
  不变。原生恢复以新 ID 重建待上传记录及必要依赖、重传媒体，并以 Drift v14
  持久化精确重试进度；版本条件防止覆盖目标新编辑。四个实现代理均已关闭，
  总控完成独立审查修复、文件库真实账号及新构建浏览器合验。r1 的原图/压缩图
  断言错误和 r2 的真实 CORS 403 均保留证据，最终 r3 退出 0。
  详见[验收](verification/2026-11-05-private-media-restoration.md)；下一批是设置合并，
  原生恢复 UI、离线二进制和全页面主题仍未验收。
- 服务端父子删除批次已通过最终 canonical r4：REST/sync 共用事务化关联删除，
  子墓碑逐个写入、父墓碑最后写入，文件留给孤儿媒体维护。记录与照片均补齐
  历史归属校验，拒绝无证据旧请求；Flutter 补齐宠物刷新、跨分页和最终宠物空态。
  后端全量 973、Flutter 全量 2217 通过；六个条件测试在真实后端实际通过。
  Web 取消/确认删除、Flutter 无刷新切回存活宠物、精确重试不复活记录均已验收。
  [本批记录](verification/2026-11-05-pet-deletion.md)保留早期中止、反例及两次
  浏览器定位失败；确认框截图仅捕获入场前帧，不算弹窗视觉终态验收。
- 原生本地删除批次已通过范围内验收：v12 同库事务协调父行、四类子行、
  可证归属 outbox 与持久化补偿。重开后明确拒绝/版本冲突恢复原树与队列，
  确认回执清理大快照，旧读写不能恢复孤儿；后台恢复刷新现有页面数据源。
  Flutter 全量 2350 通过，6 个条件用例在隔离真实后端实际执行；canonical
  r1 退出 0，包含真实版本冲突、离线子记录、文件重开及 Web/Flutter 删除联动。
  [本批验收记录](verification/2026-11-05-native-pet-deletion.md)保留反例与重跑。
  两个实现代理和独立审查代理已关闭，测试端口已释放；不包含原生设备 UI 验收。
- 本机主动删除的补偿机制与远端未上传记录恢复是不同路径；两者均不能推导
  所有跨设备冲突已解决。旧墓碑缺失 pet_id 且无可证归属时仍保留，不猜测清理。
- 父子推送批次已验收：现有 push gate 内分批确认父项后再发送子项，父 HTTP
  失败不撤销或改记未提交子项，token lookup 后再次校验队列/会话。审查发现的
  两个漏洞均已补测试并修复；最终 Flutter 全量 2466、analyze、canonical r1
  通过，六个条件用例均实际执行，三个文件库真实场景回读一致。失败和限定范围见
  [依赖验收记录](verification/2026-11-05-pet-push-dependencies.md)。本批三代理已关闭，
  七个临时测试端口已释放，用户预览未重启。
- 远端删宠只读审查曾确认：未上传子 outbox 会阻塞父墓碑，子墓碑跨分页时旧宠物
  的刷新 404 也可能阻塞游标。后续凭证、保留区及本批恢复按此修复；媒体路径与
  打卡/附件依赖必须重映射，原生 UI 仍需设备验证。
  不由 404 推断删除，不清空全局队列，不把请求曾被接受当作父宠物仍存在。
- 删除凭证前置批次已验收：只读显式查询至多 100 个宠物 ID，单 SELECT 核对
  现存行、最新同账号墓碑与外账号历史，复用精确回执的归属谓词；不推进游标。
  专项 48、后端全量 1021、canonical r1 与真实账号取证均通过，三代理已关闭，
  七个测试端口已释放；详见[删除凭证](verification/2026-11-05-pet-deletion-evidence.md)。
  原生同库保留和文件库恢复已由后续批次验收，不能代替原生设备 UI 验收。
- 原生保留区已通过范围内验收：v13 复用 push/cache gate，凭证、整树与原始
  outbox 先同库提交再移除活动数据；拉取页到达后先取证，同事务保护新到的
  待上传依赖，并以总超时避免推送锁被无限占用。独立审查发现的两项问题已修复。
  最终 Flutter 全量 2787、analyze、脚本 24、canonical r2 通过；首次 canonical
  的终止空页断言错误及修正保留在[验收记录](verification/2026-11-05-remote-pet-preservation.md)。
  六个真实账号条件用例实际执行，七个测试端口已释放，获准缓存与重复日志已清理。
  恢复到存活宠物/确认丢弃及媒体映射由当前批次实现，不能只修改 `pet_id`。
- 媒体只读审查已完成：跨宠恢复需要新实体 ID、重新上传、canonical 附件回查，
  并映射打卡父事件和网课音频引用；原件缺失须保留恢复项。审查时 `/uploads`
  仍为无鉴权静态挂载，本批已关闭该旁路并与 P4 媒体访问边界一起验收。
  详细边界在数据契约，不把本地授权测试当作公网/Tunnel 验收。
- 设置独立只读审查当时确认的边界：后端需定义空/null/删除与历史日志兼容；
  单字段修改不能用全量默认快照覆盖其他设备字段，版本粒度需与合并范围一致；
  Flutter Web 缺版本保护，Vue 设置仍全局本地存储且四个控件绕过持久化 setter。
  这些协议与同账号双向字段/重登已由顶部设置 v2 批次补齐；原生设备仍单独验收。

- 宠物/标签持久化批次已通过最终 canonical r2：原生 CRUD 改为稳定 ID、本地实体/outbox 事务和
  现有 push gate；保留两种实体各自的读取合并规则。后端补精确历史回执、
  REST 宠物墓碑和单调版本，Web 复用既有账号同步入口实时刷新宠物。
  验收实际发现并修复空品种发送 null 和未知标签墓碑问题；丢响应模拟只在
  收到 accepted 后触发，不再遮住业务拒绝。精确回执已在 `4af5a5b` 提交，
  其余集成变更纳入本批提交；[验收记录](verification/2026-11-05-catalog-durability.md)
  保留失败重跑和逐字段边界。下一批优先父子实体待同步删除协调与设置合并契约。

- 设置原子持久化批次已验收并在 `f88d427` 提交：原生设置与队列接入同库事务，
  v11 只迁移当前账号的旧设置且保留原文；延迟旧拉取不覆盖新修改。
  审查补齐精确重试回执和服务器实际时间版本，确认队列时原子校正快时钟，
  不覆盖回执等待期间的新修改。文件库、Provider、旧库和真实账号证据见
  [设置验收](verification/2026-11-05-settings-durability.md)。相关子代理均已关闭。
  当时 Vue `stores/settings.ts` 仅使用本地存储；Web/后端设置读写和同账号
  字段验收已由顶部后续批次补齐，不能由本段旧 settings 事务证据推导通过。
  当时定位的宠物/标签重复创建、写入交错、丢回执与同版本冲突，已由上述
  宠物/标签批次复现并修复，未另建同步队列或 REST 幂等接口。

- 照片原子持久化批次已通过最终 canonical r5，于 `abd20e2` 提交：修复 `photo`
  push 仅写日志不投影业务表，以及 PhotoNotifier 在业务提交后才入队的问题。
  后端业务行/回执与 Flutter 元数据/outbox 分别在各自事务中提交；丢响应后
  精确重试不能覆盖后续编辑/删除。Web 网课复用账号同步入口实时刷新，
  旧会话/乱序回执回归已补齐。真实文件库重开与图片/音频选择器、Web 播放、
  Flutter 播放事件回读均通过。r1-r4 的失败与中止仍保留在
  [验收记录](verification/2026-11-05-photo-sync.md)，不计为完整通过。
  原生 upload fallback 不再返回未落盘的 `local://` 假成功；完整离线二进制
  上传仍待后续批次；设置事务和宠物/标签持久化已由上述独立批次补齐。

- 宠物/标签 repository 及推送链的旧会话保护已补齐并通过本轮范围内自动化。
  推送使用创建请求时的 API 客户端；等待队列、HTTP 返回、持久化回执和发布
  UI 状态均复核会话。已发出的远端操作仍不能承诺撤回。
- 2026-11-05：九个 focused suites 共 351 项通过，覆盖 HTTP/解码/存储错误分类、
  旧会话响应、事务/队列回滚及现有拉取/相册回归；analyze 和 diff 检查通过。详见
  [本轮续验](verification/2026-11-03-regression.md#2026-11-05-session-boundary-continuation)。
  当时未重跑全量测试、真实账号双端、浏览器截图或原生设备；后续全量结果见下。
- 持久化隔离正在集成：Drift 文件、pending queue 和设备 ID 已接入
  backend + 服务端确认的 user ID 分区；Token 续期复用分区，未验证身份禁止
  本地读写。旧全局库/队列/设备 ID 保留且不自动迁给下一个登录账号。
  本轮 79 项账号/相册/实时同步测试通过；完整集成与真实账号验收尚未重跑。
- 2026-11-05 按用户要求扩展到四个有界子代理，主代理负责数据库和集成：
  设置分区与拉取白名单、相册旧会话保护、宠物/标签 pending-safe refresh、
  推送回执校验。各自独立文件范围，Flutter 测试串行执行，结果待主线合验。
- 宠物/标签和相册 pending-safe refresh、设置分区/白名单、原生 pull 与队列
  保护已集成。后续 focused 检查：相册/设置 385、配置 provider 28、标签状态/
  相册刷新 63 项通过。其证据仍是 repository/provider 自动化，不是双端 UI。
- 2026-11-05 全量首轮：后端 347 通过、5 失败（四个隔离启动子进程超时及一个
  旧宠物同步契约）；Flutter 1547 通过、3 条件跳过、3 失败（生产 pull 测试未绑定
  已验证身份）。修正测试前提后重跑，未将失败结果标为验收通过。
- 记录仓库测试前提修正后的定向复跑 183 项通过；新 Flutter 全量 1550 通过、
  3 条件跳过，analyze 风格提示修正后无问题。后端定向 61 项、全量 352 项通过，
  原四个隔离启动超时用例未调整阈值或删减断言。
- P1 原生 outbox 已接入同一 Drift v9 实例/事务，Web 保留偏好存储；已分区
  旧队列幂等迁移且保留原文，全局未知归属队列不接管。三类记录的 36 个
  文件提交/回滚边界、12 个体重写入 isolate 直接终止用例通过，448 项定向
  回归通过；最终全量 1715 通过，真实账号文件库重开后 push/pull 和 Web/Flutter
  Web 联合旅程通过。本批纳入提交，详细范围见
  [outbox 验收记录](verification/2026-11-03-regression.md#2026-11-05-durable-native-outbox)。
- 创建不确定结果恢复和微秒时间戳迁移已通过范围内验收，历史数据修复仍待后续批次。
  当时未覆盖相册、设置与宠物/标签事务（已由上述独立批次补齐），不能概括成
  “账号离线数据完整隔离”；isolate 终止也不是 OS 强杀或真机断电验收。
- 创建恢复批次已复现旧路径的重复 ID，改为创建前持久化 UUID 和 outbox，
  直接复用现有 sync push，不新增第二套幂等 REST 创建接口。后端完整原请求
  收据与记录/附件共事务，精确重试不覆盖后续编辑/删除，旧 NULL 日志不猜测补写。
- 后端全量 423 项、原生定向 350 项通过；隔离真实账号及 canonical 已通过
  三类记录共 15 个提交后丢响应/重开库/本端与远端编辑删除场景。复核还发现
  已提交后存储失败与后台首次提交竞争，已补入修复和回归；35 项 UI/Provider
  测试、最终 1794 项全量和新构建联合验收完成，纳入本次提交。
  [本批证据](verification/2026-11-05-creation-recovery.md)区分了原生文件路径、
  浏览器与设备验收，不按内容自动清理存量记录。
- 时间戳迁移已复现并修复旧业务行的亚秒丢失；冻结 v2-v9 真实秒编码 SQL
  夹具，增加事务失败、提交后重开、并发旧版本回调和 8 个隔离线程终止测试。
  41 项迁移专项通过；另补 8 项子记录一微秒变化保护，修复宠物刷新快照的
  毫秒序列化损失。最终全量 1843 通过，canonical r2 的新构建、真实账号
  逐微秒回读及联合 UI 旅程通过，不代表原生设备或全部 P1-P7 验收完成。
- 历史日志有界审计器已实现并通过范围内验收。使用独立真实 API 账号建立
  数据后经 SQLite backup 生成副本，只在副本模拟缺失业务行；233 项夹具和
  15 项账号专项纳入最终后端 671 项全量，脚本/治理 22 项通过。旧无墓碑
  REST 删除仍使自动恢复存在复活已删记录风险；完整快照也要独立来源证据
  或逐 ID 确认，不自动补写 fingerprint 或抬高 LWW 时间。未读取个人历史库，
  不宣称已有实际受损条数或恢复成果。详见[验收](verification/2026-11-05-record-history-audit.md)。

### 当前协作批次

规则复用 [并行与提交规范](development-standards.md#parallel-work-and-commit-batches)，
不新增独立路线图或流程 Skill。

| 负责人 | 本批范围 | 状态 |
| --- | --- | --- |
| 总控 | P1 集成、测试失败定位、规范归档检查、分批暂存与提交 | outbox `932689a`、创建恢复 `e8839bf`、微秒时间戳 `abe0058`、历史日志审计器 `8f93d24`、照片/音频元数据 `abd20e2`、设置 `f88d427`、宠物/标签精确回执 `4af5a5b`、宠物/标签事务 `5456342`、服务端父子删除 `9af6f6c`、原生整树删除 `53f5e13` 已提交；本批父子推送依赖已验收 |
| HayPet 页面功能与双端验收 | P2 首批 Web 档案媒体持久化与既有账号同步集成 | 已提交 `7b4e2be`；416 项 Web 测试、构建及 r4 同账号旅程通过，其余字段/单位/标签缺口仍保留 |
| HayPet 年报与报告体验验收 | P3 首批报告真实数据/年份与宠物快照 | 数据批次已提交 `50851e9`，20 项定向、analyze 和集成构建通过；二维码/分享/动画仍未闭环 |

上述两个专项对话已结束首批实现并释放 SDK，当前空闲；新写集由总控按批分配。
本批后端收据代理和客户端复核/提示代理均已完成并关闭，没有遗留 SDK 作业。
时间戳批次的历史审计/迁移复核代理也已完成并关闭；最终 canonical r2 退出 0，
临时测试端口已全部释放，用户预览未重启。
历史日志审计器的独立测试代理已完成并关闭；本批全量后端及脚本测试均退出 0。
照片/音频事务批次及 Web 网课乱序回执复核已完成，所有本批子代理已关闭。
最终 canonical r5 完整退出 0；没有遗留 SDK、浏览器或临时测试服务，用户
5177/5190 预览未重启。后续设置和宠物/标签批次已按上文验收。
本批宠物/标签实现、兼容回归与最小品种契约代理均已关闭；最终 canonical r2
退出 0，独立测试端口已释放，没有遗留 SDK 作业，用户预览未重启。
父子删除实现、历史归属复核、设置及原生删除只读预研代理均已关闭；最终
canonical r4 退出 0，独立测试端口已释放，用户 5177/5190 预览未重启。
共享模型、repository/provider、后端、依赖和计划仍归总控。
总控已关闭失败的提交边界审查代理并接管审查；不通过重复创建代理重试。
两条专项首批的档案媒体持久化和报告真实数据已按上表提交，剩余写集仍待分配。
源码审查发现临时头像 URL、kg/lb 契约、标签双数组、报告固定照片数/称号等
实际缺口，不能从当前自动化通过推导这些用户流程已验收。
规范归档提交不作为产品代码基线；其余工作区实现仍需对应测试与后续提交。
后端批次包括已审查的事务化记录/附件同步、宠物标签离线生命周期、账号会话
撤销和隔离测试。MCP 证据位于 `output/playwright/account-scope-20261105/mcp/`，
仅证明本地 SDK/SSE 真实账号，不证明双端 UI、原生设备或公网 Tunnel。

后续 P2/P3 审查已定位的具体修复边界（仍未完成）：
- 旧 `auditFlutterTabs` 写全局 key 的问题已在设置批次修复：改为实际设置操作、
  检查选择值和页面像素，并已复跑。剩余是全部内部滚动/弹层/动画的视觉验收，
  不能以首屏与导航主题检查替代。
- Flutter 选择 English 后，部分页面正文与设置子项仍为中文；语言值同步通过
  不代表全部消费者已完成本地化。
- kg/lb 新增、编辑及历史单位读取已修正，已验同账号双向新增，仍需 kg/lb 双向编辑和离线重连。
- 档案可选字段清空须按 API 契约处理：品种发送空字符串，可空字段发送 null；
  性格与习惯标签分组增删已双端验收。字段清空已有组件和仓储覆盖，全字段 UI 仍待验收。
- 已知事件类型的本地化 fallback 需双端一致；自定义分类保留原名。
- 本轮删除结果截图中，同一宠物 Web 年龄为“2岁6个月”、Flutter 为“2年7个月”；
  现已统一按已满月份计算，待同账号双端实测。确认弹窗截图仍只捕获入场前帧，
  功能取消/确认通过不代表弹窗视觉终态已验收。
- 媒体 r5 截图补充：Flutter 小音频不能显示为 `0.0 MB`；Web 已解码可播放的
  音频时长仍显示“未读取”；相册卡片 UTC/本地日期存在跨日显示疑点，需核对统一。
  图片预览截图只捕获进场，仍需稳定终态和内部滚动内容的明暗窄屏检查。
  宠物/标签 r2 中 Web 低分辨率视频仍以素材原始小尺寸居中，需补媒体预览缩放可用性检查；
  不把解码与标签持久化通过写成预览体验完整。
- 报告须复用头像解析器；真实 QR 路由、可解码条码、安全导出文件名、系统分享、
  PNG 实际尺寸及长图进退场仍需独立实现和验收。

## 候选升级：网课音频准备

- 2026-11-05 用户提出可行性讨论，尚未启动实现或排到当前 P1 之前。
- 建议先做仓库内部 Skill + 固定脚本：从用户提供的视频文件或可访问链接提取
  音频、选择片段、试听、命名，再经现有 media API 导入指定账号/宠物。
- 音频继续使用 `type=audio`、`category=course_audio` 的附件；实际播放才记录
  `online_lesson` 事件。提取/试听本身不生成打卡，不另建配置中心或同步协议。
- 后续可增加简易 WebUI，复用同一处理逻辑，仅提供波形裁剪、试听、音量和
  导入操作，不先做复杂音频编辑器。Skill 只约束步骤和检查，处理代码归脚本/服务。
- 只处理用户有权使用且可正常获取的素材；不绕过 DRM、付费或访问限制。
  链接失败回退为上传本地文件。外部原始文件和鉴权信息不写入项目或数据库。
- 契约复用 [网课](flutter/features/online-lessons.md)。后续验收需真实视频/音频、
  裁剪时长/格式检查、上传回读及同账号 Web/Flutter 下载播放；当前未验证。

## 头像样张

- 状态：2026-11-05 按用户要求暂缓，不阻塞全线回归。不再尝试生图模型或凭据。
- 范围：先制作虎皮、玄凤、牡丹、小太阳四种鸟的 2x2 卡通半身样张，
  统一视角、线条、视觉尺寸和留白；确认后再扩展，不替换现有头像。
- 本机已准备 `output/imagegen/bird-avatars-v1/prompt.txt`（未追踪的本地草稿），
  bundled imagegen CLI 的单图 1536x1536 参数预检查通过。
- 2026-11-04：已通过现有 bwvault 托管条目尝试一次 API 生图，返回
  `AuthenticationError / HTTP 401`。未生成图片，切分、抠图、小尺寸视觉检查
  及 Web/Flutter 接入均未执行；不把 dry-run 当作完成。
- 恢复条件：用户重新确认制作，且可用内置生图工具或现有保险库中的有效凭据就绪。
  已尝试的 `image2.5` 子代理模型不受当前工具支持，未创建生成代理。
  不记录密值、不自动换账号或降级模型，不部署尚未验收的 Image Splitter 服务。

## 流程迁移记录

- [x] 用本页接管待办、顺序和进展摘要，取消新 GSD phase/state 文件的要求。
- [x] 同步 AGENTS、兼容入口和仓库 Skills；保留真实账号及分级验收门禁。
- [x] 原 STATE、ROADMAP 和自动提交配置原样归档；旧文档路径仅保留跳转。
- [x] 验证文档链接、归档完整性、脚本治理和本轮 diff：
  `python3 -m unittest discover -s scripts/tests -v` 共 14 项通过；
  两个修改过的 Skill 校验通过；三个归档文件 SHA-256 与迁移前一致；
  `git diff --check` 通过。本轮未重跑产品功能、跨端或设备测试。

迁移时原回归与治理改动未提交。2026-11-05 后续用户已授权逐批验收后 commit，
提交范围和证据由总控核对；不 push、不创建发布标签，不修改 NAS/Tunnel/DNS，
不安装工具链，不修改全局 GSD/SkillDo。

## 维护方式

每个实际执行任务只记录范围、状态、下一步和证据链接。长任务中按完成的步骤
更新本页，不同时维护另一份 STATE/ROADMAP；小修复只需关联必要契约和测试。
详细执行历史保留在 [验收记录](verification/2026-11-03-regression.md) 或已有
功能文档。完成声明仍遵循 [haypet-check](../skills/haypet-check/SKILL.md)。

旧 GSD 原文及路径映射见 [迁移归档](../.planning/archive/2026-11-04-gsd-retirement/README.md)。
项目架构、需求 ID 和研究仍保留在原路径，按需查阅；本轮不做无关目录搬迁。

- 18:20:06 接受基础包真实验收 6/6（ota-base-exit.json exit0）：实际更新器可用、真实基包 A、同 Android 设备 ID、关闭自动同步、飞行模式新建 51.7g、恢复网络后服务端仍无此记录；截图已留档。正式数据未访问。stage-patch-after-base.ps1 通过门禁，实际仅修改 QA About Dart 标记 A→B（patch-source-manifest.json），开始官方 staging 补丁构建，已获取实际 release 与 artifact，下载 AAB/补充产物中。未完成补丁上传、重启和回滚。
## 18:23–18:28 Android 私有 OTA 端到端验收完成
- 18:23:12 patch-9001-result.json exit0；patches-list-result.json exit0，实际 Android x86_64 patch #1，staging，21677 bytes（21.17 KiB），100% 仅测试轨道，不是公开 stable。严格 native/assets/build flag 检查未绕过；仅 Dart About 标记变化，3.44.4 引擎、基包版本 2.0.0+9001 不变。
- 18:24:32 ota-patch-exit.json exit0，6/6：实际 SDK 下载并提示待重启、重启前仍基包 A、同一 APK 冷启动后显示补丁 B（当前 1/下次 1）、实际同账号同 51.7g 待同步记录、服务器未收到该记录。隔离进程日志证明 [shorebird] Patch signature is valid；原 APK SHA256 不变，没有重装。
- 18:24:56 patch-rollback-result.json exit0；独立回读 patches-list-after-rollback-result.json exit0，真实 patch #1 is_rolled_back=true。18:26:52 ota-rollback-exit.json exit0，5/5：客户端检测回滚待重启、原 APP 冷启动 A、同账号和待同步记录保留、手动同步服务端 1 条、重复手动同步同 ID 无重复。基包6/6、实际补丁6/6、回滚5/5，全计17/17。证据 qa/native/ota-patch-downloaded-A.png、ota-patch-running-B.png、ota-rollback-base-A.png、ota-rollback-sync-complete.png 与各 JSON/签名日志。
- 18:27:51 cleanup-result.json：仅独立模拟器 HayPet_OTA_QA 与 18088 后端已停止；只清理测试 runtime/avd/cache，保留实际 APK、截图、签名证据、私有测试项目及签名材料。原 APK SHA256 06A9DA36D5D70516940526FE90A28C8FB6D86C29DD79FAC7C99DF23C00F28E15。
- 结论：Android x86_64 直装、真实 Shorebird 私有 OTA 基包/签名增量/重启/回滚/数据保留经过端到端实测。正式 ID、签名、生产渠道、ARM64 真机、iOS、正式 GitHub Actions 发布未验收或未获授权；老 Windows 安全存储/符号链接基线问题仍保留。不可将本实验结论扩展为正式发行已就绪。建议 GitHub Releases 负责签名整包，Shorebird 负责同基包内 Dart 小补丁（当前 Flutter 3.44.4 不支持新版 Flutter asset patching），CI 统一测试与 staging 审批，正式发布需要单独确认。
## 18:31–18:40 更新产品化第三批（本地）
- 用户确认优先 Shorebird，原 GitHub 整包弹窗仍作为原生/资源/依赖变更的兜底。GitHub CLI 只读确认 hay-pet 仓库 PRIVATE；禁止内置 PAT、私有 Release 凭据、公开源码或未经授权发布。
- PatchReadyNotice 接入已解锁应用子树，自动检查后的真实 current/next 差异才显示 8 秒非模态提示，每次进程每个 transition 只提示一次，用户可以稍后，绝不强制终止。回滚同样提示；首次冷启动待重启、无效状态、锁屏、重复提醒均有测试。
- FullReleaseNotifier 只在 Android direct、同时有编译期 HTTPS metadata URL/下载页/预期 SHA256 证书指纹时启用；无配置/其他渠道不访问。无重定向、无 token、限体积与超时、package ID/签名指纹/版本/build/摘要字段校验，严格拒绝低版本；打开固定编译期可信下载页须用户主动点击，不采纳 manifest 下发的 URL/命令、不静默安装。真实 APK 覆盖安装由 Android 系统验签，元数据指纹自身并不是下载包的签名证明。仅 Android direct About 显示整包入口；Shorebird 补丁优先。
- URL 打开使用官方 url_launcher 6.3.0（当前 SDK 3.44.4，原生插件新增，下一次必须完整基包）。现有 scripts/plan-release.py 增加 android-manifest 只读子命令，从实际 aapt/apksigner verify 输出检查包 ID、整数 build、稳定版本、单个预期签名证书，再计算 APK SHA256/字节数；不上传、不发布。实际旧 QA APK 生成 qa-apk-manifest.json 匹配原始签名/摘要和版本，9/9 Python 路由/签名清单测试通过。
- productize/patch-notice-tests-result.json exit0 17/17；dual-update-tests 初轮 25/25 但 analyze 4 项 lint（保留日志），r2 修正 flow braces/import、补强预期签名/摘要门禁，dual-update-tests-r2-result.json exit0 25/25，dual-update-analyze-r2-result.json exit0 无问题；git diff --check 0。实际发布源/原生链接仍需下一阶段授权验证；UI 测试注入受控响应，不代表私有 GitHub 下载实际可访问。
- 已启动同一私人 QA app 的新独立快照 464 文件，Flutter 3.44.4、Android x86_64、2.0.0+9002、strict、auto_update:false、原 dedicated QA 证书，编译/上传进行中（仅授权测试项目）。18088 backend 与隔离 AVD 新目录已启动，账号随机 QA；继续真实自动提示验收，不触碰原9001证据、正式 ID、签名、发布。
## 18:46–18:56 更新产品化真实 Android QA 验收
- 新隔离测试 2.0.0+9002 release-9002-result.json exit0 18:46:07；实际 APK 签名证书与专用 QA 匹配，SHA256 26dfa391db462f821901f7ab6c32cdb674f5e429880b2aa81b5a1b182ad4e2ac，36,600,879 bytes；相同私人 QA 项目、无正式渠道。product-base-exit.json 18:48:19 exit0：实际登录、基包 A、更新器可用、staging 整包下载路由正确隐藏 4/4。
- 18:50:22 patch-9002-result.json exit0，远端回读同版本 Android x86_64 staging #1，仅 Dart About 标记变化，33,187 bytes（约32.4 KiB）。18:51:45 product-patch-exit.json exit0，6/6：未点击检查，原 App 冷启动实际自动下载并显示非模态提醒；账号保留，重启前 A/待重启，重启后 B，实际 [shorebird] Patch signature is valid。
- 18:51:47 远端指定同一私人测试项目 9002 staging #1 回滚 exit0，并单独回读 is_rolled_back=true。18:53:03 product-rollback-exit.json exit0，5/5：实际自动回滚提示、仍显示 B、重新冷启动恢复 A，账号保留。新增真实 15/15（9001 旧独立 17/17 仍留证），不使用 mock 代替真实设备。9002 证据 product-patch-automatic-notice.png、product-rollback-automatic-notice.png 真实查看并已发用户。
- cleanup-result.json 18:55:58 确认本轮独立 backend 与模拟器停止，只有 QA runtime/avd/cache 清理；原 APK SHA256 保持一致、留档，正式数据/原 AVD/签名/生产项目不动。
- Flutter 全量回归已启动，productize/flutter-full-productize.log/result；完成后用比较脚本与既有 3895/10/6（Windows 符号链接 errno1314）精确比对，并在无新增失败时串行构建实际 Flutter Web，验证新增浏览器插件编译。不要把全量基线权限失败说成全部测试通过。真实 Github 整包下载源（私有仓库，未批准 HTTPS 元数据托管/正式签名）仍无配置，客户端入口通过定向测试，不声称正式远端发布已验证。
## 18:57–18:59 全量回归、Web 构建与只读 CI 准备
- Flutter 全量 3903 通过 / 10 跳过 / 6 失败，flutter-full-productize-result.json exit1。flutter-full-productize-comparison.json 精确比对前次 P6 基线 3895/10/6，sameFailures=true、newFailures=[]、六条 errno1314；均为既有 Windows 符号链接权限，未调整权限或安全断言。本轮新增 8 项全量通过。
- Flutter Web 实际 release build exit0 (18:58:23)，web-productize/version.json 2.0.0+1，未部署；独立 Web QA 18089/15200 运行真实登录/关于页/设备回读及无更新请求，待实际结果。
- 本地新增 .github/workflows/release-plan.yml，仅 workflow_dispatch，contents:read，checkout/upload-artifact 固定官方 commit SHA（GitHub 官方 tag 回读），不在 push 自动执行、不读取发布凭据、不签名、不上传发布包、不发布补丁；手动执行仅生成只读 release-plan.json 审阅报告，7 天保留。YAML 本地结构检查及 release routing/signature 9/9 通过；尚未推送/运行远端 Actions，正式发布和正式 P6 app ID/签名待确认。
## 19:00–19:01 第三批最终验收与正式发行门禁
- 实际 Flutter Web 2.0.0+1 staging 已通过真实隔离账号端到端：初轮仅 Playwright 依赖已随旧 QA 清理导致 MODULE_NOT_FOUND，未声称产品失败；r2 隔离安装官方 Playwright 1.66.1 后 web-productize-r2-exit.json exit0，关于页版本/manifest 相符、真实同账号登录、旧设备 ID 更新版本、界面显示版本、Android 直装整包入口隐藏、运行错误 0、Shorebird 请求 0。实际截图 web-qa/web-about-productize.png、web-device-productize.png；web-qa/cleanup-result.json 19:00:57 只停 18089/15200、清理自己 runtime，正式数据未触碰。
- 第三批验收：Flutter 定向25/25、Python 路由/签名清单9/9、Flutter analyze 0，新增真实 Android 产品化通知阶段15/15（另已验证 9001 OTA 17/17），全量3903/10/6 与旧权限失败精确一致、Web 真实 release 构建及账户 journey 通过。实际 QA 截图已发；没有提交、推送、正式 release 或稳定补丁。保留所有验证产物，QA 服务和模拟器已清。
- 正式 Android 仍是开发占位 com.example.haypet_mobile；确定稳定包名与正式签名所有权是首次发行的下一道门禁。有旧安装/本地数据时必须核对原包名和签名，不能擅改；若首次正式发行可考虑 io.github.yancongya.haypet。私有 GitHub 发行源不能内置凭据，正式 HTTPS manifest/固定下载页需批准。正式发布配置、ARM64 真机、iOS、真正 GitHub 整包下载、GitHub Actions 远端执行仍未验收。此阶段可独立完成的实现与验证已收束，等待用户决定下一段正式发行准备。
## 19:03–19:08 首次正式发行准备（品牌拼写确认门禁）
用户 19:03 确认首次正式发行，原计划候选 Android ID io.github.yancongya.haypet；未授权公开发布。生成与 QA 独立的本地候选 PKCS12 RSA4096 证书，真实私钥条目和 SHA256 回读一致，目录 ACL 限当前 Windows 用户与 SYSTEM、密码 DPAPI 保护，便携恢复备份未验证、不允许正式发行。项目已暂接候选包名及 release 独立签名环境变量门禁，debug/profile 独立后缀；formal-android/signing-negative-result.json 确认无密钥 fail closed，release-graph-result.json 与 debug-graph-result.json 证实 release 含门禁、debug 不依赖正式签名。未开始签名 APK 或真实正式 Shorebird 注册/上传。19:07 用户指出早期 HayPet 可能为 HeyPet 拼写错误，已暂停；核对当前源码普遍沿用旧拼写，正在确认展示名和包名，不擅自修改历史数据键、GitHub 仓库及真实目录。之前候选 ID/签名尚非最终正式配置。

### 19:36–19:40 品牌纠正与正式 Android 发行准备（进行中）

- 用户要求继续、不要停，采用 HeyPet 及 `io.github.yancongya.heypet`；正式签名/包名已按正名重新准备，原 QA 身份及数据兼容键/路径、iOS bundle ID、私有仓库和工作目录不变。实际候选旧证书未发布，标记 superseded，保留。
- 正式候选 PKCS12 RSA4096 私钥条目与证书指纹 `87322b3f36c6a406616d6f2e2dfcc8f8ae0a21579068e9cbb3cc101a03eac844` 已读回；本地 DPAPI/限定 ACL，便携恢复备份仍待验证，不公开发行。
- 品牌资源、当前文档及原生配置检查已修正；Flutter gen-l10n exit0、analyze exit0、定向 57/57、Linux/Windows 可运行的本地发布路由单测 9/9，原生静态检查通过。Vue 全量/构建、后端定向及本地签名 APK 构建正在执行；证据 `output/playwright/p6-update-20261227/formal-heypet/`。完成后验证清单的真实包 ID、签名与 ABI。普通 Flutter 发布候选不代表 Shorebird 正式基包，正式 app 注册/上传/推送未授权。每半小时持续检查进度。


#### 19:44 正名后实际本地签名 APK 与回归（进行中）
- `formal-heypet/signed-local-build-result.json` exit0（Gradle Kotlin 跨盘增量缓存出现告警，编译器回退后仍实际成功），`signed-apk-verified-result.json` exit0；真实 `aapt` 回读 label HeyPet、`io.github.yancongya.heypet`、2.0.0+1；`apksigner` 签名证书 87322b3f36c6a406616d6f2e2dfcc8f8ae0a21579068e9cbb3cc101a03eac844；APK SHA256 c4b37c025b7017b57a53ad70c4c0ca02ccdb64b070779f0e74500070a0b10225，80,116,337 bytes；arm64-v8a/armeabi-v7a/x86_64 均存在实际 libapp.so。本地签名验证候选使用 example.invalid，不是正式分发包、不能收正式 Shorebird patch。
- 新 `scripts/backup-android-signing.ps1` 只在用户交互输入独立恢复口令后生成外部加密备份，没有将正式密钥传输/复制。实际独立临时测试密钥恢复指纹一致、拒绝覆盖，`backup-helper-test-result.json` exit0；真实正式密钥恢复备份尚未验证。
- 后端定向首轮 71/72：Windows 原有安全目录 FD 不支持，库存故意告警且 fail-closed，不是媒体消失。保留 POSIX 精确库存断言，Windows 断言 `secure_inventory_unsupported` 与不完整；所有平台再次真实导出被恢复的媒体与头像逐字节比较。r2 72/72；未放宽生产路径安全。
- Vue 全量首轮 698/699，唯一失败未修改的 media.test.ts 默认 5 秒超时（实际并发启动 Gradle/分析时 6.9 秒），已在 Android 编译结束后启动 `--maxWorkers=2` 全量复测，然后 build；并未修改该测试的超时或断言。独立 AVD HeyPet_Signed_QA（emulator-5568）真实新包首装与启动检查在进行，未使用真实账号或正式 API。

- 19:46:31 `native-startup-result.json` exit0：隔离 Android 16 x86_64 新 AVD 首次安装 Success，冷启动 Status ok，topResumedActivity 为 `io.github.yancongya.heypet/.MainActivity`；UI XML 读回 HeyPet，实拍截图 `signed-app-startup.png` 已复核并发用户；AndroidRuntime 错误日志为空。仅启动，不连接正式服务器/账号，也不是生产 OTA。
- 19:47:28 `native-cleanup-result.json` exit0：仅控制的 HeyPet_Signed_QA/emulator-5568 停止且独立 AVD 删除，候选 APK SHA256 保持一致。旧用户 AVD、QA 证据以及正式业务数据未触碰。Vue 双 worker 复测仍在运行；后继 Flutter Web release 已排队，不并行 SDK 编译。


### 19:51 首发预设与接口扩展性审计（只读代码/契约，未改变生产配置）

- 用户关注宠物类型、品种、资料和头像的后续升级。后端 `server/src/defaults/pet_config.py` 内置 7 类、4 年龄段、6 品种、10 颜色、7 头像条目（5 个唯一素材，均存在），记录分类 6/10/4。7 类为鹦鹉/猫/狗/兔/仓鼠/鱼/其他；6 品种虎皮/玄凤/小太阳/非洲灰/英短/金毛。现有 `server/data` 无可读取的配置 SQLite 文件，以上并非生产数据库中管理员另行更新后的实际数量。
- Web 静态 fallback 有 12 鹦鹉+33 其他类别品种，登录 `effective` 非空后只读后端；Flutter fallback 6 品种、5 头像、部分品种颜色与年龄段基准不同，`PetConfig` 未解析 age_stages、lifespan_years、account_override_version。后端 8 个品种颜色引用无定义（albino/cinnamon/normal/pearl/pineapple/silver/turquoise/whiteface）。
- 已有公开全局 GET、管理员 PUT 全量快照、历史/回滚、全局头像 POST、登录态 effective、账号头像 POST；现有隔离 `test_pet_config_contract.py` 2/2 通过，覆盖管理员权限、增量版本、普通账号读回、私有头像隔离和回滚。Web 配置中心结构化编辑/导入导出；Flutter 账号隔离缓存/刷新，只读系统配置。
- 待讨论/建议首发前补强：统一唯一预设源及生成离线 fallback，不凭空填医学基准；稳定 ID/别名、弃用保留历史、引用校验、schema 迁移、已有服务端快照的明确合并升级、并发版本冲突。实际 `_effective_config` 设置 account_override_version 但 `PetConfigResponse` 没声明，GET 响应会过滤该字段；全局初次 seed 后旧版本不会自动吸收新的默认配置。
- 头像池当前设计明示与品种解耦（用户共享素材选择），可选分类/标签/排序/启停，不强绑品种；补全私有头像更新删除、ID/素材位置及真实图片校验。全量写当前只验证部分字段，非数据格式化的上传字节也被现有测试接受；不能声称上传内容已验证。档案固定字段存在，真正新增字段需 DB/model/API/Drift/跨端同步和导入导出兼容，不是新增 taxonomy 即可。
- 同时 19:48 Vue 低并发 r2 47 文件/699测试全通过，19:49 Vue build exit0，19:51 Flutter Web release build/编译后 manifest/title HeyPet exit0。证据 formal-heypet/，没有发布。先保存审计结论，待用户确认是否扩大首发范围至完整预设升级；不直接改生产配置或用户真实资料。


### 19:52–19:54 双端职责及统一预设方向（新增推进项）

19:54 用户澄清：原方案对齐 BeeCount/BeeCount-Cloud，实际为 **Flutter 客户端 + Docker 部署的 Web 服务管理端**，Flutter Web 是同一客户端源码的浏览器预览/测试。保留 Vue 管理端及 FastAPI；不是要取消 Web 或把两套 UI 强行合并。当前 Dockerfile 实际构建 Vite 静态资源至 `/app/static`，FastAPI 运行于 8080，Compose 将 5180 映射至 8080，数据卷 `/data`；用户要统一的是服务端权威的配置、资料、头像与客户端缓存/同步契约。下一批优先：统一内置预设唯一来源/生成两端离线目录，补齐旧 Web 已有品种和缺失颜色，保留已有稳定 ID/历史别名/未知健康基准；版本化配置升级、账号头像和缓存契约、API 验收逐步补强。既有已签名候选取证保留，随后新变更应重新构建本地候选；不发布、不推送，不删除现有管理端。


### 19:57 最新 BeeCount 双仓库对比

已真实从官方 GitHub 独立浅克隆 BeeCount main `974b6e0c`（4.3.0 当日发布）、BeeCount-Cloud main `3576a9f6`（1.13.0 当日发布）；原固定参考 6/23 子模块未动。Git tree 完整对比（客户端 764→2508 文件，服务端 508→670），上游客户端/Cloud 配套升版、outbox、同步健康、操作幂等、分类迁移、可恢复备份、新年度回顾均列入 [独立开发对照规格](verification/2026-12-27-beecount-upstream-comparison.md)。顺序 S1 唯一预设源→S2 协议/版本门禁→S3 同步缺口→S4 Docker migration/隔离备份恢复→S5 体验→S6 发行；优先维护现有 HeyPet 业务与双端边界。只参考架构，不直接复用受限代码（最新 App 非商业协议、Cloud AGPL-3.0-only）。


### 20:15 S1 实施及分批验收（继续）

统一唯一服务端目录与生成快照（7/45/33/7，记录类别 8/16/4），保留旧中文品种别名、管理员选择和历史。新增只读升级预览/显式应用 API 和 Web 管理按钮；保留历史快照，不自动改真实服务器数据；已加入 stale version 前置条件、Flutter 前台30秒节流刷新与私有头像版本回读。Python 2/2、Flutter analyze0+86/86、Web typecheck0+83/83、后端15/15；独立真实 HTTP 普通账号读取新增全局配置和隔离私有头像，版本与本人1/他人0正确，Flutter repository 1/1，临时服务清理验证。详见 [S1 实际证据](verification/2026-12-27-s1-unified-pet-catalog.md)。全量 Flutter→Vue→Web/签名候选已排队；后续继续 S2 兼容协议与 S1 剩余头像安全/CRUD，不重复开发两套 UI。

### 20:20 头像上传安全补强（服务端单独推进）
- 复用既有 `media_image_safety.passive_svg` 和 raster 解码校验，为头像上传添加真实内容/格式一致性、被动 SVG、5MB+1 有界读取；读取端继续使用同一校验规则，避免重复实现。合法 MIME 为 generic octet-stream 时仍需实际内容校验；拒绝伪装图片、不安全 SVG 后不产生文件。旧外部损坏数据的读取/签名拒绝门槛不放宽。
- r4 后端67通过、6失败均为 `test_supported_namespaces_still_reject_symlink_aliases` 在 Windows 创建测试符号链接阶段的 WinError 1314 权限基线，不是业务失败；保留日志并记录环境限制。补充伪造 raster/后缀不匹配前置拒绝、合法 generic MIME 测试，r5 排除仅6个已证实权限失败用例复验中。修改测试输入从假的字节换成实际 PNG/WebP，导入/导出仍逐字节断言原始媒体和头像，真实生产安全未放宽。客户端/管理端全量测试过程中没有改客户端源码。


### 后续专项 D1：客户端 / Cloud 逻辑解耦（用户 20:30 确认加入清单，延后实施）

目标：借鉴 BeeCount App / BeeCount-Cloud 的职责及独立发布边界，不盲目复制仓库结构；减少两端重复业务开发、跨端版本协调和不必要的双份测试。当前先保持单仓库并继续 S1/S2 与当前发行验证，不立即拆仓、移动目录或迁移线上服务。

- [ ] 建立依赖/职责矩阵，标记 `client-only`、`server/admin-only`、`shared contract`、`both`；明确 Flutter 客户端、Vue/FastAPI Cloud、共享契约三个边界。
- [ ] 抽出稳定共享契约入口：版本化 API Schema、预设源及生成物、同步协议、字段与媒体权限约束；以现有真实 API 为准，避免另建平行数据库/服务。
- [ ] 客户端与 Cloud 独立构建/测试命令、产物清单和变更路由，保留联合兼容测试；只构建/发布实际变化的端。
- [ ] 实测客户端 N/N−1 与 Cloud N/N−1、服务端先升级、失败降级/数据保护、签名 APK 与 Docker 独立回滚；准备一次可追溯的配套发布候选。
- [ ] 比较单仓内部清晰分层与物理拆仓成本；只有共享契约可版本化、独立 CI/回滚已验证以后，才另行确定是否拆为 App 与 Cloud 私有仓库。若不拆也达到减少重复工作的目标，保持单仓。

参考 [BeeCount 最新架构对照](verification/2026-12-27-beecount-upstream-comparison.md)。D1 为后续专项，不阻塞现阶段候选包/兼容门禁验收。


### 20:36 S1/S2 当前验收与最后一轮回归

[S2 兼容发现与头像治理证据](verification/2026-12-27-s2-capabilities-and-avatar.md)：S1 全量 Flutter3905/10/6精确原权限失败无新增，Web703/703，双浏览器构建和实际本地 S1 签名APK校验通过；S2 共享后端能力接口、头像上传真实内容校验、私有改名/排序/停用/恢复、SQLite共享writer预留及版本冲突测试，后端适用118/118+独立并发1/1。S2 Flutter analyze0、定向49/49，Web typecheck0/53/53，隔离真 HTTP Flutter/头像四版本/服务构建查询、账号隔离、清理均通过。新一次全量及最终候选构建已排队，Web 管理实际浏览器检查待编译结束；不要继续引入新的大功能，D1 保持延后。正式备份和发布渠道依旧等待单独确认。

### 20:56 最终候选与 Linux 安全补验

- S2 Flutter 全量 3909通过/10跳过/6同名 Windows errno1314（无新增）；Vue 48文件704/704，Vue build0，Flutter Web build0。最终本地签名候选 `HeyPet-2.0.0-S2-signing-check.apk`，80,183,153 B，SHA256 `3fd1fd20283cc0736ed1a21a91b25462c9e5e66bd4696a0ef0c87b56731298b8`，实际证书 `87322b3f36c6a406616d6f2e2dfcc8f8ae0a21579068e9cbb3cc101a03eac844`，包名 `io.github.yancongya.heypet` 2.0.0+1。20:52隔离Android x86_64 AVD `HeyPet_S2_QA` 首装/启动实际通过；20:54 实际 About 页面截图和 XML 读回 HeyPet 2.0.0+1、android-direct、当前普通构建不支持签名热补丁、整包渠道未配置、服务能力未知，AndroidRuntime 两份错误日志空。只清理自建 AVD，APK 摘要仍匹配（native-cleanup-result.json exit0）。用户已收截图。
- Web 浏览器首轮密码字段歧义、第二轮确认按钮定位歧义（记录首两轮原始日志，临时凭据已脱敏），r3真实Chrome headless 登录实际 FastAPI，私有头像改名/停用/恢复/排序4次PATCH 200，最终API回读名称/排序5/启用/账号覆盖v5一致，page error 0，临时后端/浏览器runtime清理，截图已交用户。没有重写应用代码来迁就定位误判。
- Docker 首次 `npm ci` 网络 ECONNRESET，r2同一Dockerfile无放宽依赖/安全校验实际完成。镜像 `heypet-local-qa:20261227-s2`，ID `sha256:cbe42458f473179ebab287ecee68724a3267ffca498bee6fa0eaf5527dd34f05`，隔离本地 Docker `/ready` 成功、`APP_VERSION` 回读2.0.0-qa.2、目录r2/45品种/33配色、Web入口HeyPet；20:53容器及专用数据卷清理，候选镜像保留。非生产部署。
- 用户询问 Windows errno1314 影响后要求继续补验。在实际上述 Linux Docker 镜像用只读测试源、网络隔离、pytest临时Linux数据目录运行后端原6个符号链接用例，20:55 `linux-backend-symlink-result.json` exit0，6/6通过、53 deselected（仅运行此前权限阻塞范围），容器已删除；未改 Windows 权限。Flutter 对应6项暂未实测Linux；cirruslabs 3.44.4 image tag无 manifest，官方Flutter Linux发布清单确认3.44.4 stable hash ad70ec4617166f1c38e5d2bfd388af71fda14f06。正在构建自用独立 Linux Flutter测试镜像（官方Git固定tag及hash）；仅只读挂载 Flutter目录，将测试需要的源码复制进容器Linux工作区，执行原6项安全断言。未经实际结果不宣称已通过，不影响Android候选。

### 21:01 客户端 Linux 符号链接安全补验完成

官方 Linux stable 3.44.4 发布清单 hash `ad70ec4617166f1c38e5d2bfd388af71fda14f06`，官方 Git tag 实际克隆并比对完整 revision；本地隔离 Docker `heypet-flutter-linux-qa:3.44.4` 构建0，实际 Flutter 3.44.4/Dart3.12.2。真实当前 Flutter 源码只读挂载，复制至 Linux 容器内部工作区，执行此前 Windows errno1314 阻塞的四个测试文件内六条原测试，真实 `linux-flutter-symlink-result.json` exit0、6/6、容器已自动释放。没有提高 Windows 权限或改变断言。与后端 Linux 同类6/6合计12/12；这证明对应 Linux 分支真实安全用例通过，不能因此声称 Windows 原权限失败变为 Windows 全绿。保留 Linux QA 镜像便于以后低成本补验；不部署、不发布。额外 Linux backend storage/accounting/media/catalog/version 范围正在验证。

### 21:02 最后一轮 Linux 后端回归完成

同一隔离镜像 `heypet-local-qa:20261227-s2` 的真实 Linux 后端存储计量、存储统计、媒体命名空间、数据传输契约及宠物目录/版本范围 pytest **104 passed**（70.20s），exit 0；`linux-backend-storage-result.json` 确认临时容器已清理，600 条为依赖弃用警告，不计为失败。此为重叠的定向补验，不与之前统计简单相加。Windows 原权限不变。S2 当前约定的本地开发与候选验收完成；未提交/推送/部署/发布。正式 Android 发行尚需真实签名恢复备份、正式 Shorebird 项目与下载/服务地址确认；D1 解耦留在后续清单。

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

### 公开候选最终复核

用户确认将当前源码整理提交并清理三个分支的历史后公开，暂不发布 APK 或补丁。最终隔离复制保留317个既有提交、去除64条参考/生成/未引用示例媒体及旧临时路径，精确替换旧项目标识和历史匿名密钥，并将已验证属同一账号的个人提交邮箱转为 GitHub noreply，保留作者名称。清理镜像对象扫描零命中、fsck通过，源工程已独立备份。当前源码预览895个产品文件一致；仅三份新增 Dart 文本由 CRLF 统一为 LF（内容不变），原生静态检查及11项Python测试通过，隔离候选Flutter四文件49项测试全部通过。GitHub公开后仍需正式版本、生产 API、实际 GitHub Release 与 ARM64 验收，不发布离线候选。

### 22:16 源码公开完成（未发行安装包）

用户明确批准公开当前源码。原仓库重写后旧提交仍可直接访问，故按用户再次确认的方案保留旧仓库为私有归档，以原仓库名称创建独立干净仓库。已复核匿名访问 [HeyPet 源码](https://github.com/yancongya/hay-pet) 与 main、README 均为 HTTP 200；此前旧提交及私有归档匿名 HTTP 404。清理后的完整历史和当前源码已推送，原三分支旧 tip 独立保存在私有归档与受保护本地备份。Windows 正式工作树已同步，保留本地未公开参考资料，不再跟踪这些资料。GitHub 公开的是源码，并未发布 APK、Shorebird 补丁或 Docker 服务；Release 数仍为0。正式发布所需实际服务端、ARM64 实机与首发审核留待后续。仓库当前未指定新的开源许可证。

### 2026-12-27 22:58 R1–R3 首发推进

用户选择按 R1→R2→R3：独立 Docker 服务端（每个部署提供自己的 Web 管理端），客户端记住多个服务地址、一次选一个；默认离线。切换地址退出旧账号，不修改旧账号/旧服务器的数据库和同步队列；重新连接需登录。访客本地数据保持原命名空间；热更新/整包发布仍独立。R2 实体 ARM64 手机安全实测，R3 正式 2.0.0 签名发布前单独确认；D1 物理解耦延期。
R1 首个垂直切片：运行时地址列表/选择持久化、严格 URL 校验、未配置默认离线、后端绑定凭据（兼容旧 prefs，仅未配置旧地址时迁移）、过期异步登录失效、旧账号数据与本地媒体保持隔离。当前正式安装仅接受 HTTPS 自建地址，调试可使用明确本地 HTTP；不关闭系统 TLS 校验。连接测试仅匿名请求 capabilities，旧版 404 明示兼容未知。现有同步、媒体、背景闹钟及认证 provider 全部核对。

### 23:21 R1 实现双实例联调与阶段回归

自建 Docker 每个实例包含独立 Web 客户端；Flutter 记忆多地址，一次连接一个，旧会话/数据按后端隔离，访客命名空间不变。两真实本地 Docker 实例 Web/API 与 A→B→A 同名账号宠物记录隔离通过，已清理；UI/账号/同步相关146项通过，Flutter analyze0。Compose 已改独立端口/数据目录与 bootstrap 自动生成持久密钥，验证在途。正式构建不再要求写死服务地址，仍暂不公开发行。全量 Flutter、实际 Android UI、ARM64 设备与正式候选验收仍在计划；见 deployment R1。

### 23:37 R1 完成与 R3 本地候选

R1 两真实 Compose 实例 Web200/APIv1、独立密钥且重启保留；账号/数据隔离通过。Windows 全量 3921 pass/11 skip/6 已知权限失败，同样六项在 Linux 6/6 通过；最新 AI/端点 23/23 与静态分析通过。正式 2.0.0+1 签名 APK 构建、验签及 x86_64 模拟器地址切换/重启持久化通过，候选未发布。R2 等待 ARM64 实体手机（不能用模拟器替代）；R3 发布需另行确认。详见 [R1 验证记录](verification/2026-12-27-r1-selfhost-multi-instance.md)。
### R4 三模式完整对齐 BeeCount（用户 23:56 确认，首发候选需重新验收）

以 BeeCount 4.3.0 本地 checkout `974b6e0` 的 `cloud_configuration_controls.dart`、`CloudBackendType/CloudServiceStore/provider_factory` 和官方 cloud-setup.md 为行为参考，独立实现 HeyPet。三个可浏览的模式页与已激活模式区分：离线模式（本地持久化、文件包）；备份同步（WebDAV/S3、iOS iCloud；连接验证、上传、列表、下载、预检恢复、冲突/重复、明确切设备先上传后下载、非实时协同）；云端协同（现有独立 Docker Web 与账号、增量 push/pull、实时同步、服务地址选择）。一次激活一种；旧账号数据和 outbox 不清除，切换须清楚提示数据空间与同步边界；现存账号历史模式迁移不得更改实际数据源。备份源凭据按源隔离，不能泄露/跟随跨站重定向，默认 HTTPS；用户实际备份数据未经批准不上传/覆盖。旧 JSON/ZIP 不能冒充完整快照，须覆盖全部宠物与记录/相册/媒体/配置、稳定 ID、事务与幂等、校验和与预检；冲突默认保留本地或明确选择，不静默覆盖。iCloud 平台能力只在可用 iOS 显示，真机不可用时明确未验收。

实施顺序：R4.1 复用现有入口与备份 transport（安全 URL、只读列表/下载、上传验证；真实隔离 WebDAV/MinIO/Supabase 兼容验证）；R4.2 便携数据包、事务恢复、重复/冲突和媒体；R4.3 三模式 UI/活动状态、登录与备份隔离、设备切换提醒；R4.4 iCloud 原生适配和 iOS 条件验收；R4.5 全量回归、真实 UI、全新签名候选（R2 ARM64 门禁仍保留，旧 2.0.0+1 APK 不等于本次最终版本）。无发布/推送；D1 继续延期。
R4 实现与测试以 [三模式验证记录](verification/2026-12-28-r4-cloud-three-modes.md) 为准；全量及最终真实 APK/截图仍在进行。

### 00:32 最新用户决策（覆盖 R4 早期 Supabase 配置）
取消 Supabase 所有当前产品支持，客户端保留 WebDAV、S3、iOS iCloud，Docker 云端协同；服务端实例灾备仅 WebDAV、S3。历史归档及旧配置安全迁移记录保留，不重写历史、不删除远端备份。Flutter/服务端/Web 已修改，重新运行回归及最终原生截图。


### QA consolidation (2026-12-28)

- [x] Replace legacy `scripts/test-full.py` with unified profile runner and explicit blocked/failed results.
- [x] Consolidate Docker Web and Android UI regression under `scripts/qa/`; actual Docker dual-instance test passed.
- [x] Preserve evidence and remove 29 applied one-off patch scripts; standardize runtime dependency location.
- [ ] Run complete canonical regression, validate local DAV/S3 fixture and independent signature verification, inspect remaining native screenshots.
- [ ] Consolidate remaining unique historical regression probes; remove superseded temporary copies only after verification.
- [ ] Physical ARM64 / iOS remain separate release blockers; no publication.


### 01:19 R5 宠物专属功能收纳（用户确认继续）

- [x] App 与 Web 移动底栏固定五格：首页、明细、新建记录、洞察、相册。桌面 Web 移除常驻网课项，保留既有宠物档案导航。
- [x] 语音训练 / 网课由首页档案卡下入口与宠物档案进入；鹦鹉默认展示，其他宠物可按需在当前设备开启。本地 UI 偏好按账号/服务端（Flutter）或站点源/账号（Web）及宠物隔离，不改变云端业务数据。
- [x] Flutter 维持 IndexedStack 中原 OnlineLessonsScreen 的身份、播放器和定时状态；隐藏第 3 页导航按钮但保留原索引，系统返回或页面返回至首页，切换正常 tab 不重新创建播放器。当前 Web 保留原路由及播放生命周期。
- [x] Flutter 32 组五格居中/宽度/深浅/语言/大文字矩阵及既有媒体测试初验通过；新增完整首页切换测试补验 3/3 通过。
- [x] Web 新入口组件测试 2/2、真实隔离 Docker 手机/桌面截图验收通过：五格居中，鹦鹉默认、猫默认隐藏及手动启用后刷新保留（qa-docker-pet-tools-r3-20261228）。
- [ ] 全量回归与新签名 APK 实机模拟器五格/宠物切换、R1/R4 复验；ARM64、iOS 等待设备。Flutter 一轮 3940 通过、15 跳过、六项 Windows 权限限制在 Linux 精确补验 6/6。Windows 后端全量 1437 通过，45 个唯一失败/错误节点以隔离 Linux Docker 45/45 补验，全量 Linux 正运行。Web 旧全量两个超时、704 通过，降低并发后复跑中。上述旧轮次源码有后续改动，不能当作最终门禁。
- [ ] 发行前人工复核结果；不推送或公开发布。


- [x] 真实 MinIO 鉴权与完整 V2 Roundtrip，官方源码固定复现并在 Linux 容器隔离实测；S3rver 只作为传输测试。
- [x] 目录真实HTTP/Dart、Web 706/706、R5 新签名 APK 构建及静态验签。新候选为 013919；旧 010059 不包含 R5 导航。
- [ ] 最新实际 Android 完整导航、R1/R4、发版信息自动化重试，继续 Linux 后端全量。

### 02:23 继续本地验收（2026-12-28）

- [x] Linux 后端 1481 通过、1 跳过；Web 706/706、构建和类型检查；快速 QA 门禁 8/8、源码摘要前后一致。Linux 项目脚本契约 52/52。
- [x] Android 2.0.0+1 签名候选实际鹦鹉入口、五格居中、网课打开和返回；真实第二只宠物创建成功。
- [ ] r7 复验实际猫咪选择、隐藏/开启、关于/更新渠道、三模式与多服务端切换持久化；r2 跨端真实 Linux 容器旅程仍运行。
- [ ] 完整稳定回归、最新版跨端更新身份探针及其历史脚本整合、实体手机安装/升级与交互验收。
- [ ] 公开仓库保持不变，历史凭据清理方案仅本地准备；发行前安全门禁仍阻塞，等待用户另行授权，禁止推送与发布。

### 02:53 继续验收

- [x] R5 Android 实际模拟器完整通过：鹦鹉、猫咪默认隐藏/开启、五格与网课、三模式及双服务端配置重启持久化、关于信息与更新渠道（尚未实际下载远端更新）。
- [x] R1 历史一次性原生探针已整合且实证通过，精确删除旧脚本，保留证据。
- [ ] 跨端 r2 前置真实契约/宠物配置通过，但标签临时后端启动超时，已修复 QA Python 解释器传递，r3 开跑；完成最新跨端 P6 身份验证、最终完整门禁与剩余临时脚本清理。
- [ ] 真机及远端发版仍独立阻塞，公开仓库不变。

### 03:25 最终本地全量门禁

- [x] `qa-full-stable-20261228/qa-report.json` 16 项检查最终门禁 true、source_unchanged true；Linux 后端 1481 passed/1 skipped、Web 49 文件 706/706、构建通过，Flutter Windows 3940 passed/15 skipped/6 项明确 1314 权限限制，六项 Linux 原样补验 6/6 通过。该稳定快照是 03:25 完成时的源码；之后仅跨端 QA 入口和文档有后续修改。
- [x] 跨端 r3 前置真实 MCP、后端 782 个契约、Flutter 三组 405/2486/626、真实宠物配置及用户标签双向流与账号隔离均通过；后续分析启动时 login shell 重置 PATH，尚未浏览器。修复保持容器 PATH，增加明确 browser-only 重试阶段，仍执行分析、真实 Native HTTP、双浏览器预览、认证旅程，不能作为整套或真机证据。
- [ ] 完成 r4 focused 实际浏览器及最新 P6 身份/版本检查，审阅截图、整合剩余临时 P6 脚本。实体手机及公开发行门禁仍独立。

### 03:53 真实跨端 HTTP 通过

- [x] r4 浏览器定向阶段实际完成 Flutter 分析、双 Web 预览、Native Drift 真账号 HTTP 15/15（记录、照片/视频/音频、设置、目录、离线恢复与回复丢失、媒体索引/容量）。修复 PATH 后的快速门禁 8/8、source_unchanged true。
- [ ] 认证浏览器中 Flutter 登录 POST 成功且 UI 显示账号已连接，但旧测试读已废弃的 `flutter.access_token`，误将空 token 发给 auth/me，得到 401。r5 将该测试的全部 7 个读点统一读取严格匹配 backend 的真实 v2 凭据，两个 Flutter 客户端都通过真实 UI 登录，不再注入模拟 token。重新运行实际浏览器旅程；截图证据仍待。

### 04:23 浏览器版本验收

- [x] r5 双 Web 预览与 Native Drift 15/15 再次通过；真实 Flutter 登录及 backend 绑定凭据 API 回读通过。实际浏览器关于页展示 2.0.0+1 / development / 当前构建不支持签名热补丁，真实截图已审阅。
- [ ] 种入旧版本设备 ID 后，关于页不触发注册/心跳，原 P6 canonical 验收直接轮询超时。r6 补充打开真实设备管理并等待列表请求、同 ID 真实版本回读与界面截图；后续认证旅程继续。
- [ ] 物理 Android ADB 尚无连接。用户连接后先只读核对 ABI、目标设备、已安装包身份和签名/版本；如已有用户数据，不擅自清除或覆盖，先明确可安全升级的签名和范围。正式发行其他门禁不变。

### 04:53 浏览器版本与记录双向操作

- [x] r6 P6 版本子探针真实通过：`qa-cross-client-browser-r6-20261228/evidence/flutter-web-build-identity.json` 显示 2.0.0+1、existingDeviceUpdated=true、unsupportedPatchNoNetwork=true。设备管理实际页面显示旧 ID 回读为当前版本，关于/设备两张截图已人工检查并交付用户。
- [x] r6 真实跨端 Vue↔Flutter 创建与修改记录、图片/视频解码、视频预览关闭、相册收藏持久化已走通（实际截图保留）。整条旅程仍失败在下一个播放控制，不能算整体通过。
- [ ] Flutter 相册视频播放语义目标被上层语义元素拦截，r7 改用与已验证播放断言一致的实际键盘操作及可见控件中心的点击回退，继续验证真实 video.paused 与滑动释放；Linux Chromium 新增 Noto CJK 字体以消除实际 Vue 截图缺字。r7 运行中。

### 05:23 浏览器相册与媒体交互补验

- [x] r7 真实相册视频播放、触摸横滑释放原 video 元素并暂停、关闭预览后重新打开同一视频、Web 取消收藏及 Flutter 实时反映、Web 添加私有标签 ID 与 Flutter 真实回读均已走通。实际两端截图人工查看，Linux Chromium CJK 字体显示正常。
- [ ] r7 整体仍在后续关闭预览语义层点击拦截处超时，保留失败截图；容器清理成功。r8 将全部预览关闭统一为真实键盘激活/可见控件中心鼠标点击并严格确认预览消失；P6 增加 pageerror 监听及零运行时错误回执。定向真实旅程已启动，不能宣称整条通过。
- [ ] ADB 05:23 无设备连接。公开仓库保持不变，未推送或发布。

### 05:53 浏览器相册选择与网课补验

- [x] r8 当前真实 P6 版本/同 ID 设备/不支持签名补丁时零外部 OTA 请求及 pageerror=0 全通过；两次关闭预览已成功。实际相册删除确认/取消及图片选择器真实上传、另一端解码完成。
- [x] 网课音频 Flutter 实际文件选择上传、Web 读取其真实音频且播放事件 POST 成功，Flutter 顶部统计随同步更新。r8 整体在可见区域外的最近播放文本超时，真实截图显示待核对记录在列表下方，未算整体通过。r9 对实际滚动视图进行有界滚动、要求记录位于导航上方且同 ID/描述 API 回读，继续真实认证旅程。
- [x] P6 四个临时 helper 和旧 private GitHub 9102 测试脚本经替代证据/历史退役核对，精确清理并保存 SHA256 回执 `retired-p6-private-github-probes-20261228.json`；历史测试 APK/截图/日志留存。累计此前 60 + 本次 5 = 65 个已清理。旧 Miuix 历史专项脚本另行盘点，保留尚待确认等效覆盖的独有测试，不误删除。
- [ ] ADB 05:53 无设备；不动公开仓库、不推送、不发版。

### 06:23 网课真实记录截图确认

- [x] r9 实际滚动到网课「最近播放」，截图和 failure.json 真实语义树均显示 `播放《picker-course.wav》1 分钟` 与日期组成的同一条记录、三条播放历史；Web 同样显示该条。人工确认实际双端同步，r9 整体仍未通过（原自动化要求整条语义文本严格等于不含日期的标题）。
- [ ] r10 将匹配限定为最近播放 group 下的真实事件行（允许 ListTile 日期副标题），继续有界实际滚动、可见几何及后端同 ID/描述回读。JS syntax/diff 校验均通过，真实旅程重新启动。
- [ ] 实体 ADB 检查仍为空，公开仓库及正式发版不动。

### 06:53 完整记录与网课验收阶段通过

- [x] r10 的 `form-journey.json` 实际成功生成：双向表单、图片/视频真实解码播放、横滑释放重开、收藏/私有标签、删除确认与取消、远端删除关闭预览、恢复自动同步，实际照片/音频选择器、Web 播放事件 Flutter 实时同 ID 回读、REST 上传回读全部通过。最近播放问题已由真实语义组内匹配闭环。
- [x] 设置阶段 11 个 Web 非默认字段真实写入（`settings-failure.json` writes），Flutter 视频禁用后实际相册选择菜单仅有照片选项，截图人工确认。
- [ ] r10 全程仍在设置读取媒体子弹窗退出时超时。真实截图/语义树确认 Escape 被焦点控制吃掉，媒体页仍打开，且存在 Dismiss 按钮；r11 统一使用个性化显式关闭或真实 modal barrier，确保弹窗隐藏后再返回，保留所有字段 UI/后端断言，重新运行实际旅程。JS syntax/diff 通过。
- [ ] ADB 未连接；公开仓库、发布、真实账号不动。

### 07:23 设置跨端刷新与退出补验

- [x] r11 真实设置弹窗退出通过，11 个非默认设置值在 Web 与 Flutter 两端刷新后逐字段一致；Web 同上下文退出及真实重登同一账号通过。此前媒体/记录回执继续通过；设置失败回执无运行时错误。
- [x] Flutter 真实点击退出和确认后回到离线模式，实际截图确认三模式及完整本机备份入口，符合新版三模式契约。
- [ ] 旧测试期待退出后仍停在协同登录入口而超时。r12 明确核对离线入口及注销后的凭据已清除，通过已有生产界面启用云端协同再真实登录，同账号、原自动同步开关恢复与反向同步等断言不变。Node syntax/diff 通过，实际旅程正在跑。
- [ ] 07:23 ADB 无设备；签名候选 SHA256 未变。暂不改公开仓库、不推送或发布。

### 07:53 完整认证双端旅程通过

- [x] `qa-cross-client-browser-r12-20261228/result.json` success=true、cleanup=true；`evidence/journey-summary.json` ok=true。结合 r3 已成功的 full 前置范围，本次实际 browser phase 完成分析、双 Flutter Web 预览、15 项 Native Drift 真实 HTTP、完整认证浏览器旅程（隔离实际账号与数据库）。
- [x] 11 个设置字段、25 次单字段写入、双向实时同步、两端同上下文退出重登、全新客户端重登、离线不同字段合并、重启/刷新保留、原自动同步开关恢复均通过。档案真实头像/封面上传、裁剪替换与清除、持久再裁剪、实际头像解码像素；宠物删除确认/取消与隔离；成员密码更改、新旧会话校验、同文档 A/B/A 切换与账号隔离；报告、网课与本地 AI 皆通过实际既定范围。
- [x] Web 128 个状态（120 渲染、8 权限跳转）、Flutter Web 30 状态（明暗/系统主题及宽度矩阵）通过首视口渲染/布局审计；抽样人工检查实际明暗首页、设置、档案与头像，五格居中。英文设置状态截图可见主页部分仍为中文；现有语言设置持久/导航已验，不等同全应用英文化。首视口审计不等同下方所有内容/全部动画行为。
- [x] 73 个旧 Miuix 一次性脚本已归档为单一 `legacy-one-off-qa-probes-20261228.zip`（逐件 SHA256 验证、压缩包 CRC/哈希通过），从原散落目录精确移除，历史日志截图与 APK 保留。累计清理 138 份散落旧脚本（其中 73 份可从归档恢复，65 份已退役）。独有旧原生/性能脚本仅历史参考，不冒充当前真机覆盖。统一入口仍为 haypet-check。
- [ ] 最终 quick 门禁重跑；物理 ARM64 尚未连接，物理 iOS/iCloud、对外 AI、实际公开 Release 下载/补丁发行仍未验收。公开仓库保持不动。

### 07:56 本地自动化收尾

- [x] `qa-quick-final-browser-20261228/qa-report.json` 8/8 全部通过，gate_passed=true、source_unchanged=true（本条末尾文档记录之前的最终快照）。产品全量稳定快照仍为 03:25 的 16/16；之后仅 QA/说明改进，07:53 完整真实浏览器验收已通过。
- [x] 旧 Miuix 73 项归档 SHA256 复核一致、散落原脚本 0 份，旧临时脚本规范化合计 138 项；证据、签名候选、引用资料不动。
- [ ] 实体 Android ARM64 手机可连接后进行设备安全预检及真实验收（未连接）；iOS/iCloud、远端实际分发、真实外部 AI 不在本轮通过范围。仓库保持公开，历史清理方案已备妥，未修改远程或发布。

### 09:23–09:27 实体 ARM64 与离线优先调整

- [x] Android 16 ARM64 安装签名候选 2.0.0+1，精确核对原 SHA256。实际五栏中位、鹦鹉网课及返回、关于页 android-direct、明细/洞察/相册。
- [x] 原 APK 中游客体验实际是 demo mock，记录提交会触发 unverified 错误；全新测试安装数据重置后，真正离线 visitor 创建 QAP、录入 45.2g，强制停止重启后首页及明细保留；无用户原有数据被读取或清除。
- [x] 按用户新要求实现离线优先、未配置不显示登录/注册、认证前能力探测、演示标识与退出。专项 25/25、Flutter analyze 无问题。旧完整回归证据仅证明修改前的产品；新版待签名包和实体升级复验。
- [ ] 新签名候选本地无上传构建中；使用统一 haypet-check 入口执行明确授权的非破坏性实机升级，核对原/新 APK SHA、测试档案体重保留、三个云模式、引导与登录门禁；不操作真实账号数据，不发布。

### 09:32–09:36 明细页面与 DEV 热重载

- [x] 按 ARM64 实拍观察移除明细顶部大卡片、横滑堆叠控件及重复标题；两行工具栏：周期前/后、日期范围下拉、搜索/更多（列表/日历、系统日志）、四种类别等宽；保留原筛选与时间线逻辑。320dp 亮暗/1×2×字号专项 4/4。
- [x] 统一 Flutter 开发入口新增 Android 明确设备预检、debug run、attach 与 machine 模式；确认已有独立 HeyPet DEV application ID，正式版不被覆盖；不需要为 Dart UI 每次发布构建。
- [ ] 设备 DEV 安装与实际 Hot Reload 验收等待用户允许前台切换。正式旧 APK 确认未覆盖；本次新版最终签名构建待 UI 修改稳定后执行。
