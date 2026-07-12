# Hay!Pet 2.0 项目状态

## 当前阶段

**Phase 20: Flutter 移动端 (对齐 BeeCount)** — 🔄 进行中

下一步: Phase 20 前四个收尾阶段已完成；继续图片压缩、原生 Android/iOS 发布与真机 AlarmManager/background audio 验收。

### 路线决策
- **选定路线:** 路线 B — 独立 Flutter 原生 App
- **对齐目标:** BeeCount Flutter (reference/BeeCount/)
- **共享层:** 同一 FastAPI 后端 API
- **技术栈:** Flutter + Riverpod + Drift (SQLite) + fl_chart

### 已注册 Skills
- haypet-dev, haypet-mobile, haypet-flutter, haypet-design, haypet-check, beecount-align, haypet-config-taxonomy

### Phase 20 进度
| Sub-phase | 内容 | 状态 |
|-----------|------|------|
| 20.1 | 项目脚手架 + 导航 | ✅ 已完成 |
| 20.2 | 宠物档案 + 联调 | ✅ 已完成 |
| 20.3 | 首页仪表盘 | ✅ 已完成 |
| 20.4 | 花费追踪 | ✅ CRUD/分类/趋势/报告已完成 |
| 20.5 | 事件系统 + 打卡 | ✅ CRUD/打卡/统计/分类已完成 |
| 20.6 | 相册 | 🔄 移动端首版已对齐 |
| 20.7 | 洞察 + 分享 | 🔄 移动端首版已对齐 |
| 20.8 | 设置 + 同步 | 🔄 设置页核心层级已对齐 |
| 20.9 | 认证 + 发布 | 🔄 真实 JWT 认证已接入，原生发布待后续 |

#### Phase 20 前四个收尾阶段（2026-07-13）

- 质量门禁：Web 严格 TypeScript/构建、Flutter 全量 analyze/test、后端全量 pytest 均通过。
- 点击级真实账号旅程：双 Flutter Web + Vue + FastAPI 共用临时真实账号，已验证设置/云同步导航、Web 设备管理、WebSocket、跨端宠物刷新、媒体、网课和存储统计。
- 数据管理：全账号多宠物 JSON/ZIP 导入导出、媒体二进制、统一日志、配置版本历史/回滚、默认头像上传和全局/账号覆盖已闭环。
- AI：Web/Flutter 使用 `/ai-chat/chat/stream` SSE 增量渲染，工具调用显示参数、结果、状态和耗时；无外部模型时仍从真实账号数据生成 `real_local` 回答。
- 报告：年报与体重/花费/事件链接和二维码改为真实 Hay!Pet 路由；Web standalone 报告会主动加载宠物及记录，体重/花费 API 已统一为 pet-scoped 后端契约。
- 真实账号自动验收输出：`reportUiVerified=true`、`vueUiVerified=true`、`aiStreamMode=real_local`，体重 3 条、花费 2 条、事件/网课/媒体均从真实 API 写入。

#### 20.8.1 账号云同步设计决策

目标：对齐 BeeCount “登录账号后可在各设备云同步”的体验，但后端使用 Hay!Pet FastAPI `/api/v1/*` 作为唯一真实数据源。

- BeeCount 参考：
  - `reference/BeeCount/lib/pages/main/mine_page.dart`
  - `reference/BeeCount/lib/pages/cloud/cloud_service_page.dart`
  - `reference/BeeCount/lib/pages/cloud/beecount_cloud_sync_page.dart`
  - `reference/BeeCount/lib/cloud/sync/change_tracker.dart`
  - `reference/BeeCount/lib/cloud/sync/sync_engine.dart`
  - `reference/BeeCount/lib/cloud/sync/sync_engine_pull.dart`
  - `reference/BeeCount/lib/cloud/sync/sync_engine_realtime.dart`
  - `reference/BeeCount/lib/cloud/sync/sync_conflict_resolver.dart`
- Hay!Pet Web/后端契约：
  - 设备：`/api/v1/devices`、`/api/v1/devices/{id}/heartbeat`、`/api/v1/devices/{id}/revoke`
  - 成员：`/api/v1/auth/members`
  - 同步：`/api/v1/sync/push`、`/api/v1/sync/pull`
  - 实时通知：`/ws?token=...`
  - AI：当前 Web 为本地 provider 配置和直连测试；Flutter 需要真实 AI 设置页，长期应补后端测试代理与持久化
- Flutter 目标层：
  - `SyncIdentityService`：登录后注册当前设备，保存 `device_id`，定时 heartbeat
  - `SyncChangeTracker`：记录 pet/weight/expense/event/photo/settings 的本地变更
  - `SyncEngine`：push pending changes、pull remote changes、apply 到 repository、保存 cursor 和状态
  - `SyncRealtimeClient`：连接 WebSocket，收到 `sync_change` 后 debounce pull
  - `SyncBackupProvider`/设置页：显示连接状态、当前设备、待推送变更、最近 push/pull 结果
- 边界：
  - WebDAV/S3/Supabase 是 JSON/ZIP 快照备份目标，不等同账号云同步
  - 设备管理、成员管理是设置二级页，不归入同步备份三级页
  - 后端 LWW 冲突策略已存在，Flutter UI 仍需显示 accepted/rejected/skipped 结果

#### 20.8.2 Subagent 执行拆分

该功能适合使用 subagents 分批实现，原因是后端契约、Flutter 同步引擎、设置 UI、各设置面板和验证可以拆成互不冲突的写入范围。设置页所有二级/三级面板必须落到真实功能，不允许只保留入口或 snackbar 占位。

设置面板完成清单：

- AI 设置
  - 服务商管理：OpenAI、Claude、DeepSeek、Qwen、自定义
  - 字段：名称、Base URL、API Key、文本模型、视觉模型
  - 测试：文本模型测试、视觉模型测试、测试结果与错误信息
  - 能力绑定：文本、视觉，后续可扩展语音
  - 高级设置：启用开关、策略、提示词入口
  - 对齐 Web 当前 provider 行为，UI 对齐 BeeCount 手机端 `AISettingsPage`
- 云服务 / 同步备份
  - 离线包：JSON/ZIP 导出导入入口
  - 备份同步：WebDAV、S3、Supabase 三种自定义配置、连接测试、上传当前快照
  - 账号云同步：登录账号后设备注册、heartbeat、pending changes、push/pull、WebSocket 实时刷新
  - 明确区分“快照备份”和“账号多设备实时同步”
- 数据管理
  - 导出：完整 JSON；有媒体引用时 ZIP 包含 JSON 与媒体 manifest
  - 导入：JSON/ZIP 预检，当前宠物记录安全写入；全账号多宠物批量 upsert 后续需要 repository 级导入接口
  - 配置迁移：导出/导入设置 JSON 并实际应用
  - 存储管理：记录/附件/媒体引用统计，data URI 与 IO 本地文件真实体积索引
  - 数据清理：空附件引用清理、应用文档目录孤儿媒体扫描/删除、当前宠物记录清空执行
- 设备管理
  - deduped/sessions 切换
  - 当前设备标识、在线状态、最后活跃、平台/版本/型号/IP
  - 撤销设备，并处理当前设备被撤销后的状态
- 成员管理
  - 管理员可创建成员、设置管理员、启用/禁用、删除
  - 非管理员只读/无权限说明
  - 禁止修改/删除当前用户
  - 后端支持后再补管理员重置成员密码
- 开发者设置
  - 对齐 Web PAT 管理：创建、查看、撤销、作用域、过期时间
  - MCP/API 调用日志入口
  - 不再只是 “后续接入”
- 日志中心
  - 系统日志：档案/设置/同步审计
  - 同步日志：push/pull/realtime/冲突错误
  - AI/MCP 调用日志
  - 支持筛选和清理策略
- 个性化设置
  - 主题、语言、体重单位、日期格式、媒体限制、系统日志开关
  - 设置变更必须写 `settings_change` 审计记录
- 关于 / 帮助
  - 版本信息、数据模式、后端地址、帮助入口
  - 不做空白页

第一批 explorer（只读）：
- 后端/Web 契约 explorer：确认 sync/devices/members/AI 现状与缺口
- Flutter 接入点 explorer：确认 settings/provider/repository 写入范围
- BeeCount 参考 explorer：提炼 cloud service、sync health、AI settings 的可复刻交互

第一批 worker（代码实现，待 explorer 结果确认后启动）：
- Worker A — Flutter AI 设置：✅ 已完成首批
  - 新增 AI provider model/provider/screen
  - 将设置页 “AI 设置” 从 todo 改为真实页面
  - 先对齐 Web local provider 行为和 BeeCount 手机端层级
- Worker A2 — Flutter AI 对话：✅ 已完成首批
  - 顶栏 AI 入口进入真实对话页，不再是 snackbar 占位
  - 优先复用 Web 后端 `/api/v1/ai-chat/chat` 和 MCP `tool_calls`
  - 后端不可用时降级为 Flutter AI provider 直连；无模型时使用本地宠物/体重/花费/事件/相册摘要
  - 剩余缺口：工具调用详情展开、流式响应、真实后端 E2E
- Worker B — Flutter 设备身份与设备页：✅ 已完成首批
  - 新增当前设备注册/heartbeat service
  - 设备页增加 deduped/sessions 切换、当前设备状态
  - 保持 `/devices` API 调用一致
- Worker C — Flutter 同步引擎基础：🔄 第二批执行
  - ✅ 已开始 sync-health 层：手动同步按 push + pull 执行，显示 pending/push/pull 状态
  - ✅ pull applier 已覆盖 IO pet/weight/expense/event/photo Drift 缓存、settings 快照、system audit event
  - ✅ 新增 `scripts/smoke-sync-e2e.sh` 自动化：server sync contract、Flutter sync/AI tests、targeted analyze、diff check；`HAYPET_RUN_WEB_SMOKE=1` 追加 Flutter Web build + 双端 render smoke
  - ✅ `HAYPET_RUN_AUTH_JOURNEY=1` 已覆盖临时 FastAPI 后端、双浏览器会话、真实注册/登录、WebSocket sync_change、A/B 增量 pull、冲突拒绝、settings/photo payload
  - ✅ 冲突详情 UI 首版已完成：push 返回的 accepted/rejected/skipped 明细、reason 和失败队列会显示在同步详情页
  - ✅ Flutter 设置/同步/设备/成员入口已补稳定 Semantics/ValueKey；widget test 会真实点击入口并断言子页导航
  - ✅ 点击级测试发现并修复 `syncBackupProvider` 重复 dispose 生命周期错误
  - ✅ 真实账号 UI click-level journey 已覆盖：Vue 登录表单 → 设置 → 设备管理；Flutter 顶部设置 → 同步 → 云同步
  - ✅ 跨端 UI 刷新断言已覆盖：A 创建宠物后，B Flutter 与 Vue Web 刷新均显示同一宠物；同时保留 WebSocket/push/pull/冲突/媒体/存储统计断言
  - 显示 pending/pushed/pulled/rejected/skipped 状态，不先做破坏性自动覆盖
- Worker D — 后端/Web 同步契约：✅ 已完成首批
  - `/api/v1/sync/*` 与旧 `/sync/*` 兼容
  - Web 设备撤销改为 `POST /devices/{id}/revoke`
  - 增加 sync/devices contract tests
  - Web 与 Flutter 已共享账号/成员、设备、同步协议：`/auth/*`、`/auth/members`、`/devices`、`/sync/push`、`/sync/pull`、`/ws?token=...`
  - 当前验证深度：协议层、后端合约、Flutter client engine、双浏览器 origin/API/WebSocket journey 已通过
  - ✅ Web/Flutter UI 点击与同账号刷新已进入 `scripts/smoke-authenticated-sync-journey.mjs`；临时后端、Vue、双 Flutter Web 均由 `scripts/smoke-sync-e2e.sh` 编排
- Worker E — 集成验证：
  - ✅ Flutter analyze/test 已纳入 `scripts/smoke-sync-e2e.sh`
  - ✅ server pytest sync contract 已纳入 `scripts/smoke-sync-e2e.sh`
  - ✅ Flutter web 双端 render smoke 可通过 `HAYPET_RUN_WEB_SMOKE=1 scripts/smoke-sync-e2e.sh` 执行
  - ✅ 真实账号浏览器级同步 journey 可通过 `HAYPET_RUN_AUTH_JOURNEY=1 HAYPET_RUN_WEB_SMOKE=1 scripts/smoke-sync-e2e.sh` 执行
  - ✅ Web MCP 真实客户端 smoke 已恢复：`mcp==1.6.0` + `sse-starlette==2.1.3`，`/api/v1/mcp/sse` 与 `/api/v1/mcp/messages/` 可完成 PAT 鉴权、15 个工具列表、读写工具和错误处理。
  - ✅ Flutter 独立 smoke 已验证：在 8080 后端关闭时执行 `scripts/smoke-sync-e2e.sh`，server sync contract、Flutter sync/AI tests、targeted analyze、diff check 全部通过；避免 AI fallback 测试误连真实后端。
  - 剩余：demo/visitor Flutter UI click journey 可作为非真实数据视觉回归继续扩展，不再阻塞真实账号跨端同步验收

第二批 worker（设置面板补全）：
- Worker F — Flutter 开发者设置：✅ 已完成首批
  - 对齐 Web PAT 管理和调用日志入口
  - 写入范围：Flutter settings developer screen/provider；必要时补 API client models
- Worker G — Flutter 日志中心：✅ 已完成首批
  - 系统日志、同步日志、AI/MCP 日志的列表、筛选、空状态
  - 写入范围：Flutter settings log center screen/provider
- Worker H — Flutter 数据管理深水区：
  - 文件保存/选择、记录写入式导入、冲突预览
  - 写入范围：data management detail screens、backup import/export utils
- Worker I — Settings IA/UX integration：
  - 统一设置页二级/三级面板壳、标题、摘要、权限态、demo/visitor/real 状态
  - 写入范围：settings screen/subpage widgets，不改业务 provider

执行顺序：
1. 先完成 explorer 输出，冻结第一批接口契约。
2. 并行启动 Worker A/B/C；D 仅在需要后端补口时启动。
3. 第二批启动 F/G/H/I，避免和第一批改同一文件。
4. 主线程负责合并、冲突处理和最终验证。
5. 每批结束后更新 `.planning/PHASE20_FLUTTER_STATUS.md` 与 `docs/flutter/features/settings.md`。

#### 20.10 年度报告与报告图片设计方向

用户目标：Flutter 需要补“年度报告”查看入口；明细 tab 的体重、花费、事件三个分组需要能输出报告图片。Web 旧版年度报告和三份报告样式不够跳出框架，因此先以 Web 建立新的视觉基准，再复刻到 Flutter。

设计决策：

- Flutter 年度报告已从“直接生成海报”升级为“选择年份 -> 多页年度小传 story -> 最终打印海报”的完整层级。
- 年度报告不再做通用 Wrapped 克隆，改成“Hay!Pet 年度小传 / 宠物年鉴”。
- 视觉语言使用手绘线稿、纸张手账、贴纸、盖章、票据、检查单、胶片和生活簿。
- 装饰资产优先使用透明背景 SVG/PNG，可跨 Web `public/report-doodles/*` 与 Flutter `assets/report_doodles/*` 复用。
- 报告数据结构继续沿用现有 `AnnualReportData`，避免为了视觉重做数据契约。
- Flutter story 当前页面包括封面、总览、月份节奏、体重脉搏、照顾账本、事件地图、相册接触印样、年度称号，支持纵向拖动切页、按钮跳转和进度点跳转。
- 年份选择必须是显式流程：点击年度报告后选择年份，再生成；报告页内也能切换年份重新生成。
- 年份选择需要提示数据质量：完整年鉴、轻量年鉴、空白年鉴。
- Web 年度报告作为母版；Flutter 复刻时使用 Flutter 原生 MD3/Canvas/CustomPaint 或 SVG asset，不直接复制 Vue 组件。

年度报告分镜：

- 封面：宠物头像、年度称号、年份章、手绘贴纸。
- 年度总览：总记录、记录天数、体重/花费/事件/照片四类统计。
- 照护节奏：月份轨迹，可突出峰值月份。
- 体重脉搏：体重记录次数、连续记录、健康观察结论。
- 照护账本：年度花费、分类占比、最大单笔。
- 事件地图：高频事件、标签、打卡/提醒状态。
- 相册接触印样：照片/视频素材、记录附件来源。
- 年度称号：基于记录行为生成称号与结尾海报。

三份明细报告图片：

- 体重：`体重质检单`，强调趋势、最新体重、变化值、健康提醒。
- 花费：`照护账本`，强调总支出、分类排行、月度高峰、最大单笔。
- 事件：`生活事件簿`，强调高频事件、打卡完成、逾期/补卡、系统日志排除。
- 三份报告要能导出图片；Web 可继续用 DOM to image，Flutter 使用 RepaintBoundary 导出。

当前 Web 基准完成状态：

- 年度报告页已切到“手绘年鉴/年度小传”视觉体系，支持显式年份选择、年内故事分页、底部进度与最终海报。
- 年度海报生成已接入统一打印组件外壳：打印机从顶部外位移进入，纸张从打印口下方按两端慢中间快的曲线输出，按钮在打印完成后出现。
- 洞察页体重/花费/事件三份报告图已独立设计，不再复用年度海报：
  - 体重：健康报告风格，包含头像、最新/最高/最低/平均、折线趋势、样本/变化/区间、趋势判断与二维码。
  - 花费：收据风格，包含头像、分类金额、总额、真实条形码样式、编码数字与二维码。
  - 事件：手账笔记风格，包含头像、高频事件、最多 4 条排行、其他事件合并、打卡完成率、二维码。
- 三份洞察报告和年度海报共用打印动效语言，但纸张内容与视觉语义保持独立。
- Web 验证：
  - `npm run typecheck` passed.
  - `git diff --check` passed.
  - Playwright/Chrome 已验证年度海报、体重报告、花费报告、事件报告均能渲染；体重有折线，花费有 78 段条形码，三份洞察报告均有头像和二维码。

#### 20.11 宠物配置中心与客户端同步

目标：Web 作为配置管理后台，Flutter 作为只读客户端；宠物类型、品种、颜色、成年体重/年龄阶段/月均花费/健康指标、默认头像预设统一由后端 `/api/v1/pet-config` 提供。客户端登录后读取配置并缓存，避免 Web 与 Flutter 各维护一份静态配置。

已完成：
- 后端新增宠物配置 API 与契约测试，默认配置包含类型、品种、颜色、年龄阶段、单位与默认头像预设。
- Web 新增设置页配置管理面板，可编辑配置并保存到后端。
- Web 档案新增/编辑页、档案详情页已改为读取 `usePetConfig()`，不再直接使用旧 `PET_TYPES/PARROT_BREEDS/OTHER_PET_BREEDS` 作为主数据源。
- Web `breedLookup` 支持运行时注入 `/pet-config`，旧 `parrot-standards.json` 仅作为 fallback；组件层审计未发现继续直接引用旧品种标准。
- Web 洞察页和三份报告详情页会主动加载配置中心，保证直接进入报告路径时，后续健康基准查询也能命中后端配置。
- Flutter 新增 `PetConfigRepository`、API repository、Riverpod provider、默认 fallback、媒体路径 resolver。
- Flutter 宠物档案新增/编辑、内联编辑、默认头像选择已改为读取登录账号配置；Flutter 只读配置，不提供编辑后台。
- 真实账号 smoke 已覆盖：临时 FastAPI 后端启动、admin 登录、保存配置、Flutter VM 测试读取后端配置与 `/defaults/*` 头像解析。

后续：
- 把健康分析中需要“品种基准”的结论逐步接入 `breedLookup`/配置中心；自身历史统计算法继续保留，不强行替换为固定品种标准。
- Web/Flutter 设置页增加配置同步状态展示：版本号、更新时间、失败 fallback 状态。
- 管理后台后续扩展默认头像上传/管理、配置版本历史、按账号/管理员权限区分全局默认与用户覆盖。

#### 20.12 健康分析 / 报告基准接入

目标：报告不只显示自身记录统计，还要能读取宠物档案 `species`、`birth_date` 与配置中心基准，输出“相对品种/年龄阶段”的结论。

已完成 Web 首批：
- 洞察页进入时主动加载宠物配置中心。
- `WeightSafetyRange` 同时显示自身历史安全区间与配置中心品种基准区间。
- `WeightTrendCard` 显示当前体重相对配置中心品种均值的偏差。
- 独立体重报告页使用配置中心年龄阶段品种范围参与质检等级：超出基准时降为 C 并输出复核建议。
- 洞察花费收据报告与独立花费报告页显示配置中心月均花费参考范围。
- 独立事件报告页使用配置中心常见事件列表，提示本期是否命中常见护理项。
- `breedLookup` 增加零均值保护，避免配置数据未填完整时偏差计算异常。

后续：
- Flutter 洞察与报告页复刻同一套结论：体重基准、花费参考、常见事件提示。✅ 首批已完成
- 年报 story 中补“基于品种配置”的成长/照护解读卡片。✅ 首批通过 summary 文案进入 story flow
- 管理后台需要为健康指标补更可视化字段说明，避免管理员不知道 `weight_loss_alert` 等阈值如何影响客户端。

Flutter 首批完成：
- `buildInsightMetrics` 支持传入当前宠物和 `PetConfig`，输出 `WeightBaseline`、`ExpenseBenchmark`、`commonEventHits`。
- 洞察页构建 metrics 时读取 `petConfigProvider`，摘要卡与体重判断卡会显示品种基准、月均参考、常见事件命中。
- 报告 summary 层接入配置基准，因此年度 story、体重/花费/事件打印报告共用同一套基准结论。
- 新增 `insights_metrics_baseline_test.dart` 验证 Flutter 能从配置中心默认数据算出体重范围、花费参考和常见事件命中。

#### 20.13 统一分类 / 标签 / 图标配置治理

用户目标：Web 作为统一配置管理后台，事件类型、花费分类、相册标签、图标、颜色、排序都在配置中心维护；其他 Web 页面和 Flutter 客户端读取并同步，不再各自硬编码。

已固化 workflow：
- 新增项目 skill：`skills/haypet-config-taxonomy/SKILL.md`。
- 触发场景：配置中心、标签管理、分类管理、事件类型、花费分类、相册标签、图标排序、Flutter 同步配置、taxonomy。
- 固定顺序：后端配置契约 -> Web 类型/API/resolver -> Web 管理面板 -> Web 页面替换硬编码 -> Flutter 只读同步 -> 固定验证脚本。

设计方向：
- 在 `/api/v1/pet-config` 中扩展 `record_categories`：
  - `expense`: 花费分类，字段包含 `id/label/icon/color/sort/enabled/aliases`。
  - `event`: 事件类型，字段包含 `id/label/icon/color/sort/enabled/system/aliases`。
  - `photo_tags`: 相册标签，区分固定来源标签和用户自定义标签，字段包含 `id/label/icon/color/sort/enabled/fixed`。
- Web 配置中心新增子面板：
  - 记录分类配置：花费分类、事件类型、系统日志类型。
  - 相册标签配置：固定来源标签、自定义标签。
  - 图标颜色配置：统一图标名、颜色、排序、启用状态。
- Flutter 继续保持只读配置客户端，不提供配置编辑入口。

约束：
- 记录值必须使用稳定 `id`，不能用中文 label 作为存储值。
- 旧 id 不直接删除；迁移旧值用 `aliases` 或迁移脚本。
- Web/Flutter 的 `displayEventType()`、`displayExpenseCategory()`、tag color map 只能作为 fallback。
- 新增图标必须同时检查 Web lucide 名称和 Flutter icon resolver。

后续执行建议：
1. ✅ 先扩展后端默认配置和 schema，补 `record_categories` contract test。
2. ✅ Web 新增 `taxonomyLookup` 和配置中心子面板。
3. ✅ 替换记录入口、明细筛选、相册标签、洞察/报告中的分类硬编码。
4. ✅ Flutter 扩展 `PetConfig` model/default config/resolver，并替换记录入口、相册、洞察/报告展示。

当前实现状态：
- 后端 `/api/v1/pet-config` 默认配置已包含 `record_categories.expense/event/photo_tags`，保存校验覆盖 id/label/icon/color/sort/enabled/aliases/system/fixed，固定相册标签不可禁用。
- Web `PetConfig` 类型与 `taxonomyLookup` resolver 已支持配置优先、alias 迁移、禁用过滤、fallback。
- Web 配置中心新增“记录分类”子面板，可管理花费分类、事件类型、相册标签的 id、名称、图标、颜色、排序、启用和别名；固定相册标签受保护。
- Web 明细页、洞察页、独立报告页的分类/事件显示已切到配置中心 resolver，旧 mock 常量只作为 resolver fallback。
- Web 记录新增/编辑页已从配置中心读取花费分类和事件类型；旧 `bird_food/vaccine` 等历史值通过 aliases 归一到稳定 id。
- Web 相册自动来源 tag 已改为稳定 id：`weight/expense/event`；筛选、搜索、颜色、Lightbox 展示读取 `photo_tags` resolver，并兼容历史中文 tag。
- Web 相册管理面板对配置中心固定来源 tag 做只读保护，不能在相册本地面板重命名、改色或删除。
- Flutter `PetConfig` 已加入只读 `recordCategories`、taxonomy 排序、alias 查找和 label resolver；默认配置补齐花费/事件/相册标签。
- Flutter 记录入口、相册固定 tag、洞察指标、报告摘要、统一记录投射、AI 摘要已接入 taxonomy resolver；demo/visitor 使用内置默认配置，真实账号读取后端配置。

剩余缺口：
- 历史照片里已经持久化的中文来源 tag 暂时做运行时兼容解析，尚未做数据库/后端层批量迁移；如需要清洗数据，可单独做迁移脚本。
- `scripts/smoke-pet-config-sync.sh` 已覆盖 Web/后端保存配置版本递增与 Flutter 真实账号拉取；后续还可补浏览器级 UI journey，检查 Web 配置中心改名后 Flutter Web 页面视觉同步。

#### 20.13.1 账号私有标签双端同步

新决策：系统 taxonomy 继续由 Web 配置中心统一管理、Flutter 只读；相册、事件和网课的账号私有标签从 `pet-config` 拆出，成为 Web 与 Flutter 都可编辑的真实账号同步实体。

目标闭环：

- 新增账号级 `user_tags`，首批 scope 为 `photo/event/online_lesson`。
- 相册和网课媒体继续复用 `photos.tags`，新写入值改为稳定 tag id；事件新增 tag ids，但不替代 `record_type`。
- REST 标签 CRUD 与 sync push 复用同一后端事务服务，同时更新业务表和 `SyncChange(entity_type=user_tag)`。
- Flutter Drift 新增标签表、离线 pending change、pull apply 与 tombstone；Web 使用账号标签 store/API。
- 双端复用结构化标签管理器、选择器和 chips，固定 taxonomy 只读，账号标签可编辑。
- 兼容旧中文 label，按 resolver 惰性迁移，不在客户端启动时批量改写远端记录。
- 使用同一真实账号自动验证 Web -> Flutter、Flutter -> Web、离线重连、删除防复活和账号隔离。

实施波次：

1. 冻结后端实体、权限、同步投影与兼容契约。
2. 后端完成后，并行接入 Web 与 Flutter，写入范围保持分离。
3. 主线程完成两端组件集成、真实账号 journey 和回归验证。

当前审计发现：现有 `/sync/push` 只追加 change log，不会投影写入业务表；REST 写入也不会自动追加 sync change。该缺口必须先在 `user_tag` 路径通过统一事务服务解决，不能把仅能 pull 日志视为跨端同步完成。

完成状态（2026-07-12）：

- ✅ 后端新增账号级 `user_tags` 模型、REST CRUD、scope/重名校验、账号隔离、版本与 tombstone。
- ✅ 标签 REST 写入会在同一业务流程追加 `SyncChange(entity_type=user_tag)` 并广播 WebSocket；`sync/push` 的 `user_tag` 分支会真正投影写入业务表。
- ✅ 事件模型/API 新增 `tag_ids`，保留 `record_type` 系统 taxonomy 语义。
- ✅ Web 新增 `userTags` API/store/composable/resolver 和通用 `TagManager/TagSelector/TagChips`；相册、事件、网课均已接入结构化账号标签。
- ✅ Web 相册真实账号路径使用媒体 upload/create/update API；旧内存 `customTags` 主路径已移除。
- ✅ Flutter Drift schema v6 新增 `UserTagRows` 和事件 tag IDs；API/Drift/syncing repository、Riverpod provider、pending queue 与 pull tombstone 已接入。
- ✅ Flutter 相册、事件记录表单和网课使用统一账号标签 provider；固定 taxonomy 保持只读。
- ✅ realtime pull 应用 `user_tag` 后会刷新 Riverpod provider；Flutter 离线标签使用后端可接受的 UUID v4。
- ✅ 新增 `scripts/smoke-user-tags-sync.sh` 并纳入 `scripts/smoke-sync-e2e.sh`。

真实账号自动化验收：

- 临时 FastAPI 数据库创建两个一次性真实账号。
- Web 等价 REST 路径创建相册标签，Flutter API repository 读取、改名、改色并新增事件标签，后端读取确认一致。
- Flutter 离线等价 `sync/push` 创建网课标签，后端业务表可查询。
- 第二账号标签列表为空，证明账号隔离。

验证结果：

- `server/.venv/bin/python -m pytest -q`：30 passed。
- `frontend npm run typecheck`：passed。
- `frontend npm run test:run`：6 files / 14 tests passed。
- `flutter test test/user_tag_sync_test.dart test/sync_engine_test.dart`：10 tests passed。
- focused Flutter analyze：passed。
- `scripts/smoke-sync-e2e.sh`：passed，包含用户标签真实账号 cross-client smoke。
- `git diff --check`：passed。

已知非本目标基线：`frontend npm run build` 仍有仓库既有严格 TypeScript/unused 错误；Flutter 全量测试中的年度报告入口测试仍会因 `/defaults/*.svg` 被作为 NetworkImage 请求而失败。标签 focused tests、全量后端和真实账号同步 smoke 均通过。

当前 Flutter 复刻完成状态：

- 首页顶部年度报告入口已从 coming-soon 改为打开原生 Flutter 年度报告打印弹层。
- 洞察页分享按钮已按当前 tab 打开三份原生 Flutter 报告：
  - 体重：健康报告样式，包含头像、健康结论、最新体重、变化、样本、均值、区间、趋势曲线、健康区间条、分析文案和真实二维码。
  - 花费：收据样式，包含头像、收据编号、日均、笔均、最高分类占比、分类明细、总额、趋势条、条形码、真实二维码；当前已收紧纸张长度和底部布局，避免过长留白。
  - 事件：手帐笔记样式，包含头像、高频事件、事件/打卡/完成率统计、排行进度线、其他事件合并、分析便签和真实二维码。
- 四类 Flutter 报告共用 `ReportPrintDialog`：打印机进入、纸张裁切输出、两端慢中间快打印曲线、完成后显示下载/分享操作。
- Flutter 报告打印层已修复 debug overflow 根因：外层 `ClipRect` 只负责可见纸张裁切，内部海报通过 `OverflowBox` 始终按完整纸张高度布局，避免进场/退场时被几像素高度压扁产生黄黑警告条。
- Flutter 导出使用 `RepaintBoundary` 生成 PNG，不复用 Web DOM/CSS；二维码使用 `qr_flutter` 生成真实 QR，不再使用假矩阵绘制。
- 新增 Flutter 报告摘要层 `lib/utils/report_summaries.dart`，把体重/花费/事件报告结论、派生指标和分析文案从 UI 中抽离，后续可继续与 Web 报告规则对齐。
- Flutter 验证：
  - `dart format lib/utils/report_summaries.dart lib/screens/reports/report_print_dialog.dart test/report_print_dialog_test.dart` passed.
  - `flutter analyze lib/utils/report_summaries.dart lib/screens/reports/report_print_dialog.dart test/report_print_dialog_test.dart` passed.
  - `flutter test test/report_print_dialog_test.dart test/annual_report_entry_test.dart` passed.
  - `git diff --check` passed.

后续已确认升级方向：

- 当前执行项：Flutter 年度报告需要补完整多页 story flow（封面、总览、月份节奏、体重脉搏、照护账本、事件地图、相册接触印样、年度称号、最终海报），入口从年份选择进入 story，最后一页衔接现有 `ReportPrintDialog(annual)`。
- Flutter 三份洞察报告已具备可导出的分析型海报能力，后续需要在真实 Flutter Web/移动预览中继续做视觉 QA：纸张比例、打印机遮挡关系、头像真实图片、二维码深链、花费收据材质、事件手帐涂鸦资产。
- 配置中心需要纳入 roadmap：后端统一管理宠物类型、品种、体重均值/范围、默认头像列表和配置版本；Web 提供可视化管理后台；Flutter/Web 登录后通过账号读取配置并缓存到本地。
  - ✅ 已启动第一版：后端新增 `/api/v1/pet-config` 配置版本契约，内置默认 JSON；管理员可保存新版本，普通账号可读取；Web 设置页新增“宠物配置中心”，支持读取、导入、导出、JSON 校验、默认头像素材列表管理和保存。
  - 头像配置契约：默认头像只是头像素材池，只包含头像变量名/展示名和头像文件路径，不绑定宠物类型、品种或颜色；类型/品种选择头像时只从素材池引用。
  - 默认头像资源统一放在 `/defaults/`，报告涂鸦素材继续留在 `/report-doodles/`；配置中心不应引用报告装饰目录。
  - 联调策略已固化到 `.planning/research/CONFIG_SYNC_TEST_STRATEGY.md`：配置中心、账号同步、设备/成员、存储统计等数据功能优先使用真实账号测试 Web + Flutter 的读写同步；demo/游客模式只用于视觉、空态、mock 数据和无后端降级验证，避免 demo mock 与真实后端契约来回打架。
  - 当前主源是后端 `/api/v1/pet-config`；`frontend/src/config/pet-types.ts`、`frontend/src/config/parrot-standards.json` 只能作为迁移参考或 fallback，不再作为长期主源。
  - 下一步执行顺序：先做 Flutter 配置模型/API client/repository/cache，再把 Flutter 档案页接入配置中心；随后把 Web 档案页从本地配置切到配置中心 store；最后补真实账号 smoke 验证 Web 保存配置 → 后端版本增加 → Flutter 拉取最新版本。
  - Flutter 配置同步目标：登录真实账号后读取 `/api/v1/pet-config`，缓存最新 `version/schema_version/updated_at/config` 到本地；档案页类型、品种、成年体重基准、颜色和默认头像列表全部从同一配置读取；离线或接口失败时使用本地缓存，无缓存时使用内置默认配置兜底。
  - ✅ Flutter 配置读取层已启动：新增 `PetConfig` 模型、默认内置配置、`ApiPetConfigRepository`、`petConfigProvider` 和 SharedPreferences 缓存；真实账号优先拉 `/pet-config`，visitor/demo 使用内置默认配置。
  - ✅ Flutter 档案页首批接入配置中心：添加/编辑/inline 编辑中的类型、品种、颜色选项来自 `petConfigProvider`；类型变化会清空不匹配的品种/颜色，避免保存跨配置脏值。
  - ✅ Flutter 默认头像素材列表已接入档案页头像面板：头像选择来自 `config.avatar_presets`，`/defaults/` 资源映射为 Flutter bundled assets，移动端不依赖 Web public 路径。
  - ✅ Web 档案页首批切到配置中心：`PetEditDialog` 和 `PetProfileView` 的类型、品种、颜色展示/编辑来自 `/pet-config` composable；本地 `pet-types.ts`、`parrot-colors.ts` 仅作为 fallback。
  - ✅ 真实账号配置同步 smoke 已完成：`scripts/smoke-pet-config-sync.sh` 会启动临时后端、登录 bootstrap admin、保存新配置版本，再运行 Flutter VM 测试用真实 token 拉取最新 `/pet-config` version 和新增配置项。
  - ✅ Web 品种基准查询已支持配置中心优先：`breedLookup` 可注入 `/pet-config` 运行时数据，健康分析/报告调用这些工具时会优先使用后端配置，本地 `parrot-standards.json` 仅作为 fallback。
  - 下一步：逐个检查健康分析和报告组件是否都通过 `breedLookup`/配置中心读取基准；把配置 smoke 纳入常规 CI/本地一键验证策略。
- ✅ 真实存储统计后端契约已接入：`/api/v1/storage/me`、`/api/v1/storage/pets/{pet_id}` 按账号/宠物权限聚合档案、记录和媒体；媒体优先读取服务器文件真实大小，文件不可达时回退 `size_bytes`。
- ✅ Web 宠物档案的存储组件已从 mock/固定均值切换到真实后端统计；Flutter 数据管理页已显示账号总占用、逐宠物占用、记录数和媒体占用，并将本机缓存/附件扫描作为独立口径。
- ✅ 管理员分页统计闭环已接入：`/api/v1/admin/storage/accounts` 对普通账号返回 403，Web/Flutter 成员管理列表显示各账号宠物数、记录数、媒体/总占用和最近同步时间；最近同步取 `SyncChange.updated_at` 与设备 `last_seen_at` 的最大值。
- ✅ 存储 UI 组件已收敛：Web 共用 `AccountStorageMeta`/`formatBytes`，Flutter 共用 `AccountStorageStats`/`PetStorageStats`/`formatStorageBytes`；网课计划提示抽成 `LessonScheduleCountdown`，不再在页面内重复格式化逻辑。
- ✅ 2026-07-12 完整验证已执行：server 32 tests、Flutter 47 tests、Web 14 Vitest、Web `typecheck/check-imports/check-api`、Vite production bundle、Flutter Web 双会话零控制台错误 render smoke、Android debug APK 构建均通过。
- ✅ 真实账号 journey 已扩展：覆盖双会话登录、WebSocket、push/pull/LWW 冲突、pet config、账号标签、真实音频二进制上传、网课事件跨客户端读取、宠物/账号/管理员三层存储字节断言。
- ✅ 验证中修复：临时 smoke 端口残留会明确失败，不再复用已删除数据库的旧进程；Flutter `/defaults/*.svg` 统一使用 bundled `flutter_svg`；Web `StatsCard` 非法 `$1` CSS token 已清理。
- ⚠️ Web 严格 `vue-tsc -b` 仍有历史类型债务，集中在旧 record/photo store、mock profile 与 report fetch API；常规 `vue-tsc --noEmit` 通过，Vite 生产 bundle 通过。该项需单独类型收敛阶段，不得在发布验收时忽略。

#### 20.14 网课 / 音频训练 tab

用户目标：Web 和 Flutter 都新增“网课”tab，用于给鹦鹉播放学唱音频。用户可上传音频文件，客户端手动设置循环次数、播放时长、定时关闭；播放结束后写入事件记录，并在网课页显示播放次数、总时长、打卡天数、常播音频等统计。Web 与 Flutter 必须能同步看到同一批音频文件和播放事件。

- ✅ Android 后台定时播放已接入：补齐 Android 平台工程，通过 `android_alarm_manager_plus` 注册精确唤醒闹钟，后台 isolate 按设备本地的音频 URL、循环次数和定时关闭参数播放。
- ✅ Flutter 网课计划卡已增加秒级 `HH:mm:ss` 倒计时；Android 显示后台唤醒能力，Web/其他平台保留应用存活时的前台降级。
- ✅ Android 原生构建已验证：JDK 17 + Android SDK 36 下 `flutter build apk --debug` 通过，产物为 `flutter/build/app/outputs/flutter-apk/app-debug.apk`；待连接真机验证精确闹钟权限、锁屏/后台/界面进程结束后播放。

边界决策：
- 音频不是配置中心数据，不放 `pet-config`；它是用户/宠物级媒体资产，参考相册附件体系进行上传、读取、下载、删除和同步。
- 配置中心只补事件 taxonomy：`record_type = online_lesson`，显示为“网课”，用于事件 tab、洞察、报告、AI 摘要识别。
- MVP 不合并现有打卡任务；播放 session 与 checkin task 解耦。后续如要每日定时练歌，再复用 `checkin_task/checkin_record`。
- 播放设置（循环次数、定时关闭、本次目标时长）属于客户端临时操作，不作为配置中心同步。
- 播放统计来自事件记录，不另建统计表。
- Web/Flutter 前端必须复用现有页面壳、媒体列表、上传、空态、统计卡和事件写入组件模式；如果现有组件只绑定图片/视频语义，先抽通用 `library/media` 组件，再由相册和网课分别套业务字段，避免复制一套样式和交互。

推荐数据结构：
- 媒体资产：
  - `kind/type = audio`
  - `pet_id/user_id/name/mime_type/size_bytes/duration_seconds/storage_key/url/created_at`
  - 后端当前 `photos` 表/API 是媒体索引但命名偏相册；短期可扩展 `type=audio`、`category=course_audio`、`source=course` 并补真实上传 endpoint，长期如课程音频字段继续膨胀再抽 `media_assets`。
  - 不允许用 `blob:` URL 或 Flutter 本地 `file.path` 作为跨设备同步地址；必须上传到后端可访问存储后再写入记录/媒体索引。
- 播放事件：
  - `record_type = online_lesson`
  - `event_category = normal`
  - `description = 播放《音频名》N 分钟`
  - metadata 建议字段：`audio_id/audio_name/played_seconds/loop_count/completed/stopped_reason`
  - 后端事件表需要补 `metadata`/`extra` JSON 字段；不要把音频播放信息塞进 `images`。

Web 实现要求：
- 新增主 tab “网课”，复用现有 `AppShell`、`MobileBottomNav`、手绘风格 tokens 和相册上传/列表/空态组件模式。
- 页面包含：音频库、上传/重命名/删除/下载、播放器、循环次数、定时关闭、今日/累计统计、最近播放记录。
- 不重复造上传组件；优先改造或抽取 `ImageUpload`/相册上传能力为通用媒体上传组件。
- 建议抽取：
  - `components/library/LibraryHero.vue`：统计、视图切换、tag chips、主操作按钮。
  - `components/library/LibraryGrid.vue` / `LibraryTimeline.vue`：列表和按月分组。
  - `components/library/MediaUpload.vue`：统一 `accept`、大小限制、真实上传、预览类型。
  - `components/online-lessons/AudioLessonCard.vue`、`AudioPreviewDialog.vue`、`AudioPlayerPanel.vue`。
- 新 tab 导航接入 `router/index.ts` 与 `MobileBottomNav.vue`；底栏从 5 项变 6 项后必须做窄屏布局检查。
- 事件展示层需要把 `eventsStore` 的硬编码事件类型逐步切到 `usePetConfig().getEventTypeLabel/Color/Icon`，否则 `online_lesson` 会显示原始 id。

Flutter 实现要求：
- 新增主 tab “网课”，页面壳层对齐现有首页/明细/洞察/相册的主 tab 规范。
- 播放建议使用 `just_audio`；文件选择建议使用 `file_picker`。后台播放/锁屏播放不进入 MVP。
- 复用现有 repository/provider/sync 模式；音频列表和播放事件都走真实账号 API，demo/visitor 走本地/mock fallback。
- 不复制 Web UI；按 BeeCount 移动端层级和 Hay!Pet MD3 组件实现。
- 当前 Flutter 主入口不是 `go_router` shell，而是 `HomeScreen` 的 `IndexedStack` + `HayPetBottomBar`；新增 tab 应改这两处，不进行路由重构。
- Flutter 播放记录复用 `EventRepository`，派生 `online_lesson` 列表和统计；不新增“网课事件仓库”。
- `file_picker` 已存在；如果实现真实播放再新增 `just_audio`。后台播放、锁屏控制、系统媒体通知暂不纳入 MVP。
- Flutter taxonomy 只能只读后端配置；本地 `default_pet_config.dart` 只做 fallback。

实施顺序：
1. 代码调查：✅ 已完成只读调查，确认当前最大缺口是真实音频上传/跨设备 URL、事件 metadata、Web/Flutter 新 tab 接入点。
2. 后端：新增/扩展 audio media API、事件 metadata、`online_lesson` 默认 taxonomy、契约测试。
3. Web：新增网课 tab，先抽通用媒体/库组件，复用上传/列表/播放器，播放完成写事件并显示统计。
4. Flutter：新增网课 tab，接入音频列表、上传、播放、定时关闭、播放事件写入和统计。
5. 集成验证：Web 上传音频 Flutter 可见；Flutter 上传音频 Web 可见；Web 播放写事件 Flutter 明细可见；Flutter 播放写事件 Web 明细可见。

需要使用/遵守的 skills：
- `haypet-flutter`：Flutter 数据源、tab 页面、repository/provider、预览与 analyze/test。
- `haypet-design`：Web 手绘风格、暗色模式、组件复用、统一样式。
- `haypet-check`：记录/事件/附件保存流程回归。
- `beecount-align`：移动端页面层级、密度、同步与媒体思路。
- `haypet-config-taxonomy`：仅用于新增 `online_lesson` 事件类型，禁止把音频文件放进配置中心。

补全状态（2026-07-12）：

- Web 与 Flutter 网课页均具备真实音频上传、音频库、播放/停止、循环次数、定时关闭、累计播放/时长/打卡天数统计和 `online_lesson` 事件写入。
- Web 与 Flutter 均读取账号私有 `online_lesson` scope 标签；Flutter 网课页已补标签新增、编辑、删除管理入口，不再只能选择已有标签。
- Web/Flutter 创建宠物表单均直接读取 `pet-config.avatar_presets` 并提供可视化预设头像选择，保存时写入 `avatar_url`；不再要求创建后再进入档案页设置。
- focused Web typecheck/Vitest 与 Flutter analyze/tests 通过。
- 剩余真实设备验收：Android/iOS 音频焦点、系统静音/来电打断和长时间定时播放；Web/Flutter Web 自动化不能替代该项。
- ✅ Web/Flutter 已新增设备本地“定时开始播放”：计划分别持久化到 localStorage/SharedPreferences，保存音频、开始时间、循环次数和定时关闭；页面/应用存活时到点自动播放，不写后端、不跨设备同步。
- 后续原生阶段：若要求应用被系统回收或强制关闭后仍像系统闹钟一样拉起播放，需要 Android AlarmManager + background audio 及 iOS 通知/后台能力；当前普通 Timer 不冒充系统闹钟。

#### 20.1 已完成内容
- [x] 创建 Flutter 项目结构 (`flutter/`)
- [x] 创建 `pubspec.yaml` 配置（依赖：flutter_riverpod, go_router, http, fl_chart, lucide_icons）
- [x] 创建核心文件：
  - `lib/main.dart` — 入口
  - `lib/app.dart` — App 配置
  - `lib/theme/theme.dart` — 主题配置（亮色/暗色）
- [x] 创建 API 客户端 (`lib/api/client.dart`)
- [x] 创建数据模型 (`lib/models/pet.dart`)
- [x] 创建主屏幕 (`lib/screens/home/home_screen.dart`)
- [x] 创建 README.md
- [x] 迁移项目到纯英文路径：`F:\dev\haypet`
- [x] 安装 Flutter SDK 3.44.4 / Dart 3.12.2 (`F:\dev\flutter-sdk\flutter`)
- [x] 清理旧临时 Flutter SDK/Junction：`F:\tmp\flutter-sdk`、`F:\tmp\haypet_flutter`
- [x] 修正 `lucide_icons` 版本为 `^0.257.0`
- [x] 补齐 Flutter assets 目录 (`assets/images`, `assets/icons`)
- [x] 移除缺失字体声明，避免 `pub get`/构建失败
- [x] 适配 Flutter 3.44 Theme API (`CardThemeData`, 移除弃用字段)
- [x] 新增 Flutter smoke test (`test/widget_test.dart`)

#### 20.1 验证结果
- [x] `flutter pub get` 通过
- [x] `flutter analyze` 通过（从 `F:\dev\haypet\flutter` 执行）
- [x] `flutter test` 通过
- [x] `frontend: npm run check` 通过
- [x] `server: python -m pytest` 通过（14 passed）

#### 20.1 环境注意事项
- 当前项目标准路径：`F:\dev\haypet`。后续不要再使用旧路径 `F:\插件脚本开发\hay!pet`。
- Flutter SDK 路径：`F:\dev\flutter-sdk\flutter`。脚本会自动把 `bin` 加入本次进程 PATH。
- Flutter dev server 使用端口 `5190`；`flutter run` 运行时会持有 Flutter 全局锁，不要并行跑 `flutter analyze/test`。
- 一键脚本：
  - 启动/复用：`powershell -ExecutionPolicy Bypass -File scripts\flutter-dev.ps1`
  - 强制重启：`powershell -ExecutionPolicy Bypass -File scripts\flutter-dev.ps1 -Restart`
  - 停止：`powershell -ExecutionPolicy Bypass -File scripts\flutter-stop.ps1`
  - 检查：`powershell -ExecutionPolicy Bypass -File scripts\flutter-dev.ps1 -Check`
- Android toolchain 仍缺 cmdline-tools/license，Visual Studio 缺 C++ 桌面组件；不阻塞当前 Phase 20.2 的代码开发、analyze 和 test。

#### 20.2 下一步任务
- [x] 阅读 BeeCount Flutter 对应实现：`reference/BeeCount/lib/pages/account/`、`data/repositories/`、`providers/`
- [x] 阅读 Hay!Pet Web 宠物实现：`frontend/src/api/pets.ts`、`stores/pet.ts`、`views/PetProfileView.vue`
- [x] 建立宠物档案数据层：`PetRepository` 抽象 + `InMemoryPetRepository`
- [x] 建立 Riverpod provider：宠物列表、当前宠物、CRUD actions
- [x] 实现宠物档案最小 UI：宠物切换、档案 Hero、统计卡片、基础字段、添加/编辑表单
- [x] 首页底部导航接入“档案”
- [x] 添加 Flutter widget smoke test 覆盖首页和档案入口
- [x] 接入 Drift 本地数据库：`AppDatabase` + `PetRows`
- [x] 实现 `DriftPetRepository` 并作为默认 `petRepositoryProvider`
- [x] 添加 Drift repository 单元测试，覆盖 create/update/delete
- [x] `flutter analyze` 通过
- [x] `flutter test` 通过（3 passed）
- [x] FastAPI `/api/v1/pets` 联调完成
  - [x] 后端 `PetCreate` schema 添加 `avatar_url`/`cover_url` 字段
  - [x] 后端 `PetResponse` schema 添加 `updated_at` 字段
  - [x] Flutter `ApiPetRepository` 对齐后端 PUT `/pets/{id}` 端点
  - [x] Flutter `SyncingPetRepository` 本地+远端同步逻辑验证
  - [x] `flutter analyze` 通过
  - [x] `flutter test` 通过 (12/12)
  - [x] 后端 schema import 验证通过

#### 20.3 已完成内容
- [x] 创建 `StatCard` 可复用组件（`lib/widgets/stat_card.dart`）
- [x] 创建 `RecentRecordTile` 可复用组件（`lib/widgets/recent_record_tile.dart`）
- [x] 重写 `HomeScreen` 为完整仪表盘（宠物Hero + 4统计卡片 + 最近动态）
- [x] 导航栏改为 Material 3 `NavigationBar`（中文标签：首页/档案/体重/洞察/相册）
- [x] 更新 widget_test.dart 匹配新 UI
- [x] `flutter analyze` 通过
- [x] `flutter test` 通过（12/12）
- [x] 继续对齐 Web 手机端壳子：顶部宠物头像/切换、header actions、浮动底部导航、dashboard hero
- [x] `weight_screen.dart` 补充趋势分析卡与 `g/kg/lb` 单位换算

#### 20.3.1 明细 tab BeeCount 对齐
- [x] 顶部统一使用 Flutter 主壳 `ShellHeader`
- [x] 明细控制区固定为周期导航、类型过滤、列表/日历切换的一层结构
- [x] 列表模式保留全量混合 timeline，不按月/季/年硬过滤
- [x] 顶部月/季/年标签随可见日期分组同步，并作为跳转目标
- [x] 日历模式按月显示记录点位，并展示选中日期记录
- [x] 保留 Web 侧记录语义：体重、花费、事件、待办/系统记录统一来自 `unifiedRecordsProvider`
- [x] 验证：`dart format`、`flutter analyze lib/screens/details_screen.dart`、`git diff --check`、Flutter web 5190 预览

#### 20.7 洞察 tab BeeCount/Web 对齐
- [x] 新增 `docs/flutter/features/insights.md` 功能契约
- [x] 使用 Hay!Pet 体重、花费、事件业务指标，不复制 BeeCount 收支语义
- [x] 采用 BeeCount AnalyticsPage 的移动端层级：紧凑控制区、摘要、主趋势、排行/拆分
- [x] 保持 Web 的体重/花费/事件与月/季/年/全部口径
- [x] 验证：`dart format`、`flutter analyze lib/screens/insights lib/widgets/insights lib/utils/insights_metrics.dart`、`git diff --check`、Flutter web build

#### 20.6 相册 tab BeeCount/Web 对齐
- [x] 新增 `docs/flutter/features/photos.md` 功能契约
- [x] 新增 Flutter Photo 模型、Repository 抽象、API 仓库与 demo/visitor 内存仓库
- [x] 新增 `photoStateProvider`，保留 Web 相册语义：来源筛选、标签筛选、搜索、时间范围、分页、收藏、删除、标签管理
- [x] 使用 `unifiedRecordsProvider` 将体重、花费、事件记录附件投影为相册图片，固定展示“体重记录 / 花费记录 / 事件记录”标签
- [x] 相册 UI 改为 MD3 移动端结构：统计 Hero、搜索/筛选、月/季/年/全部、网格/时间线/瀑布视图、全屏 lightbox
- [x] demo mock 相册按当前 Flutter petId 生成，避免 Web mock id 与 Flutter mock id 不一致导致空相册
- [x] 暗色主题修复：全局 ChipTheme 亮暗前景色、相册 lightbox 标签/输入框显式白色前景
- [x] 验证：`dart format`、`flutter analyze`、`git diff --check`、Flutter web build/preview

#### 20.6.1 四个主 tab 壳层统一
- [x] 首页、明细、洞察、相册继续共用 `HomeScreen` 的 `ShellHeader + IndexedStack + HayPetBottomBar`
- [x] 新增 `HayPetTabLayout`，统一主 tab 横向边距、顶部间距、底部安全距离
- [x] 首页、洞察、相册使用统一 `HayPetTabLayout.scrollPadding`
- [x] 明细列表使用同一底部安全距离，明细顶部控制区包入 `SectionCard`
- [x] `SectionCard` 统一增加边框，暗色/亮色壳边界一致
- [x] 明细、洞察、相册控制行均使用横向滚动，避免窄屏挤压/重叠
- [x] 验证：`dart format`、`git diff --check`、`flutter analyze`、Flutter web build/preview

#### 20.8 设置页 BeeCount/Web 对齐
- [x] 新增 Flutter settings provider，持久化 Web `settingsStore` 对应字段
- [x] Header 设置按钮进入 Flutter Settings 页面，不再显示 coming soon
- [x] 设置页采用 BeeCount 手机端列表分组密度，不照搬 Web 卡片表单布局
- [x] 体重单位、日期格式、主题、语言、媒体限制、视频开关、系统日志显示开关对齐 Web 功能
- [x] 设置变更写入系统日志：`recordType: settings_change` + `eventCategory: system`
- [x] 明细页系统日志开关读取持久化设置
- [x] 数据管理二级页首版：导入/导出入口、本地数据摘要、同步备份入口、配置迁移、存储管理、清理入口
- [x] 同步与备份页首版：BeeCount 式三段同步方式（离线/备份/云同步）、手动 `/sync/pull`、自动同步意图、备份记录
- [x] 数据管理三级页首版：导出、导入、配置迁移、存储管理、数据清理均可进入独立页面，并展示当前本地摘要
- [x] 数据管理可执行能力：完整 JSON 文件导出、含媒体清单 ZIP 导出、JSON/ZIP 导入预检、配置导出/导入写入、媒体索引复制、清理报告复制、空附件引用清理
- [x] 设置二级页：设备管理接 `/devices` 列表/撤销，成员管理接 `/auth/members` 列表/创建/角色/启用/删除
- [x] 日志中心二级页：系统日志、同步错误、AI/MCP 调用日志
- [x] 数据管理文件保存/文件选择、记录写入式导入、真实媒体文件体积索引、孤儿媒体删除与清空数据执行逻辑
- [x] 全账号多宠物 JSON/ZIP v2：后端事务导入导出覆盖宠物、体重、花费、事件、媒体二进制、用户标签和账号配置覆盖；Web/Flutter 真实账号共用 `/data/export` 与 `/data/import`
- [ ] 完整 BeeCount 风格同步引擎：当前设备注册/心跳、本地变更跟踪、`/sync/push`、pull 落库、WebSocket 变更刷新已进入自动化可测状态；剩余冲突详情 UI 与 Flutter UI click-level journey
- [x] AI 设置 Flutter 真实页：服务商管理、文本/视觉模型、连接测试、能力绑定、与 Web provider 行为对齐
- [x] 账号云同步设置面板：显示实时连接、pending changes、last push/pull、accepted/rejected/skipped、pull cursor 和应用范围
- [x] 开发者设置 Flutter 真实页：PAT 管理、作用域、过期时间、撤销、调用日志入口
- [x] 日志中心 Flutter 真实页：系统日志、同步日志、AI/MCP 调用日志、筛选和清理策略
- [x] 统一日志契约：后端 `/logs` 聚合账号范围系统审计、同步变更和 AI/MCP；Web 新增日志中心，Flutter 真实账号优先读取统一日志并保留本地降级
- [x] 配置版本闭环：全局配置历史/指定版本/回滚生成新版本；管理员上传全局默认头像，账号上传个人头像覆盖；Web 管理面板可操作，Flutter 只读 `/pet-config/effective`
- [ ] 设置 IA 集成：所有设置二级/三级页有真实内容、权限态、demo/visitor/real 状态，不保留空入口
- [ ] Web ↔ Flutter UI 互操作自动化：Web 账号/设备/同步页面点击流、Flutter 设置同步页面点击流、跨端 UI 数据刷新断言
- [x] 验证：新增并通过 `scripts/smoke-sync-e2e.sh`，同时通过 `HAYPET_RUN_WEB_SMOKE=1 scripts/smoke-sync-e2e.sh`

## 路线图

| 阶段 | 内容 | 状态 | 备注 |
|---|---|---|---|
| Phase 1 | Skills & Plugins | ✅ 已完成 | .claude-plugin + skills/haypet-dev |
| Phase 2 | 前端骨架 | ✅ 已完成 | Vue 3 + Ant Design Vue + 演示模式 |
| Phase 2.5 | 宠物档案功能 | ✅ 已完成 | 档案 + 概览摘要 + 设置管理 |
| Phase 3 | 前端重构 (Tab + 共享组件) | ✅ 已完成 | 新 Tab 结构 + 共享组件库 + 图表 |
| Phase 3.5 | UI/UX 可爱风格重构 | ✅ 已完成 | 可爱手绘宠物主题 + Lucide 图标 + 手机端适配 |
| Phase 3.6 | 手绘风格 UI 改造 + 导航重构 | ✅ 已完成 | 手绘字体/不规则圆角/手机端浮动底栏/Header重写 |
| Phase 3.7 | 头像/封面系统 + 档案完善 | ✅ 已完成 | AvatarUpload裁剪+封面模糊+宠物管理头像+饲养时间 |
| Phase 3.8 | 设计系统 + 明细页优化 | ✅ 已完成 | haypet-design技能+rules.md+月份筛选+无限滚动+RecordRow瘦身 |
| Phase 4 | 核心页面升级 | ✅ 已完成 | 洞察/相册/统计卡片跳转 |
| Phase 4.4 | UI 修复 + 功能增强 | ✅ 已完成 | 按钮拉伸修复+内联编辑+媒体设置+搜索 |
| Phase 5.1 | 数据架构升级 | ✅ 已完成 | 数据库统计面板+设置事件审计+宠物级配置 |
| Phase 5 | 设置功能完善 | ✅ 已完成 | AI多服务商+数据导出(选择宠物) |
| Phase 6 | 暗色主题 + 国际化 | ✅ 已完成 | Dark mode + i18n (vue-i18n) |
| Phase 7 | 事件系统升级 + 打卡功能 | ✅ 已完成 | 事件分类扩展+待办任务+打卡统计+i18n审计+暗色模式 |
| Phase 7.5 | 洞察页增强 | ✅ 已完成 | 体重评估+花费趋势+事件分析+BeeCount对齐 |
| Phase 7.6 | 相册升级 | ✅ 已完成 | 标签体系+筛选搜索+多视图+Lightbox+记录同步增强 |
| Phase 7.8 | 相册优化 | ✅ 已完成 | 懒加载+日期筛选+分页+统一TimeScopeSelector(月/年/全部+定位最新)+布局重构 |
| Phase 8 | 后端骨架 | ✅ 已完成 | FastAPI + SQLite + Auth + User/Pet API |
| Phase 9 | 后端 API | ✅ 已完成 | Weight/Expense/Event/Photo CRUD |
| Phase 10 | 前后端联调 | ✅ 已完成 | Demo/Guest/Real 混合模式+i18n/主题审计 |
| Phase 11 | 同步与备份 | ✅ 已完成 | WebSocket+rclone+CSV导出+备份管理 |
| Phase 12 | AI 集成 | ✅ 已完成 | 宠物健康分析(LLM+规则兜底) |
| Phase 12.5 | MCP Server | ✅ 已完成 | 15工具+PAT认证+SSE传输+审计日志+全量测试18/18 |
| Phase 12.6 | 报告系统增强 | ✅ 已完成 | 品种标准+成就系统+异常检测+UI组件 |
| Phase 13 | 开发者设置 (PAT 管理) | ✅ 已完成 | PAT CRUD + 审计日志 + 调用历史 |
| Phase 14 | 设备管理 | ✅ 已完成 | 设备列表 + 在线状态 + 撤销 |
| Phase 14.5 | Auth 系统重构 + 设置页优化 | ✅ 已完成 | 注册登录修复+管理员角色+密码修改+成员管理+设置页UI重构+子页面导航+真实数据加载+空状态页面 |
| Phase 15 | AI 助手页面 | ✅ 已完成 | MCP工具调用+演示模式+全屏覆盖+Bot图标 |
| Phase 16 | 年度报告 | ✅ 已完成 | 12页沉浸式轮播+YoY对比+海报生成+i18n |
| Phase 17 | 鹦鹉宠物管理升级 | ✅ 已完成 | 品种标准+新增字段+配置文件+Mock数据升级 |
| Phase 18 | Insights 增强 + 分享功能 | ✅ 已完成 | 趋势分析+分享海报+二维码+i18n |
| Phase 19 | 测试与部署 | ✅ 已完成 | Docker+健康检查+Bootstrap+测试+文档 |
| Phase 20 | Flutter 移动端 | 🔄 进行中 | 20.1-20.2 完成 |

## 已完成

### Phase 1: Skills & Plugins ✅
- [x] 创建 .claude-plugin/marketplace.json
- [x] 创建 skills/haypet-dev/SKILL.md
- [x] 创建 CLAUDE.md
- [x] 创建 skills/haypet-mobile/SKILL.md (手机端适配规范)
- [x] 更新 marketplace.json 包含 haypet-mobile 插件

### Phase 2: 前端骨架 ✅
- [x] Vue 3 + TypeScript 项目初始化
- [x] 安装 Ant Design Vue 4.x + 相关依赖
- [x] 配置 Vite (别名 + API 代理)
- [x] Design Token 系统 (tokens.css)
- [x] 全局样式 (global.css)
- [x] AppShell 布局 (参照 BeeCount)
- [x] AppHeader (顶部导航 + 宠物选择器)
- [x] MobileBottomNav (底部 Tab 栏)
- [x] Pinia 状态管理 (auth/pet/settings)
- [x] API 客户端封装 (Axios)
- [x] 宠物切换改为 Context 模式 (参照 BeeCount LedgersContext)
- [x] 演示模式 (Demo Mode) 完整实现
- [x] Mock 数据文件 (mock/data.ts)
- [x] 所有功能页面 UI + Mock 数据

### Phase 2.5: 宠物档案功能 ✅
- [x] PetProfileView - 面板内直接编辑
- [x] 宠物基本信息 (头像/昵称/类型/品种/性别/生日)
- [x] 健康信息 (绝育状态/过敏信息/病史)
- [x] 标签管理 (合并性格/习惯，支持添加/删除)
- [x] 成长数据统计 (年龄/陪伴时长/星座)
- [x] HomeView 宠物档案摘要卡片
- [x] SettingsView 宠物管理 (创建后跳转档案页)

### Phase 3: 前端重构 ✅
- [x] 共享组件库
  - [x] StatsCard - 统计卡片
  - [x] StatsGrid - 统计卡片网格
  - [x] DateNavigator - 日期导航
  - [x] RecordList - 通用记录列表
  - [x] RecordRow - 通用记录行
  - [x] ChartCard - 图表卡片容器
  - [x] FilterTags - 筛选标签
  - [x] ViewToggle - 视图切换
  - [x] EmptyState - 空状态
- [x] 图表组件
  - [x] LineChart - 折线图 (ECharts)
  - [x] PieChart - 饼图 (ECharts)
  - [x] BarChart - 柱状图 (ECharts)
- [x] 新 Tab 结构
  - [x] 更新路由配置
  - [x] 更新导航菜单
- [x] 新页面
  - [x] DetailsView - 明细页面 (统一记录列表)
  - [x] InsightsView - 洞察页面 (数据分析图表)

### Phase 3.5: 手机端适配 ✅
- [x] 创建 haypet-mobile skill (响应式设计规范)
- [x] 更新 tokens.css 添加移动端断点和安全区域变量
- [x] 更新 global.css 添加移动端全局样式
- [x] 更新 AppShell.vue 添加移动端检测和动态布局
- [x] 更新 MobileBottomNav.vue 使用 emoji 图标 + 可爱主题
- [x] 更新 AGENTS.md 添加 Skills/Plugins 说明

### Phase 3.5: UI/UX 可爱风格重构 ✅
- [x] tokens.css 可爱宠物主题设计系统 (圆角/阴影/渐变/手绘风格)
- [x] global.css 手绘风格全局样式 + Ant Design 覆盖
- [x] AppShell 重构为 flex 布局，main-content 独立滚动容器
- [x] 所有组件 emoji → Lucide 图标迁移 (lucide-vue-next)
  - [x] AppHeader, MobileBottomNav, HomeView, DetailsView
  - [x] PetProfileView, SettingsView, StatsCard, RecordRow, EmptyState
- [x] 图标 hover 动画 (自定义 CSS，轻量级)
  - [x] icon-hover 类：hover 图标本身 → 缩放+旋转动画
  - [x] icon-hover-parent 类：hover 父容器时图标动画
  - [x] 快捷操作/最近事件/待办提醒：hover 图标才动画
- [x] 端口改为 5180 避免 WXWork (5173) 冲突
- [x] DetailsView 明细页过滤功能重写
- [x] 删除冲突副本文件

### Phase 3.6: 手绘风格 UI 改造 + 导航重构 ✅
- [x] tokens.css 手绘字体/不规则圆角/手绘阴影变量
- [x] global.css 手绘风格 Ant Design 组件覆盖
- [x] StatsCard/RecordRow/EmptyState/DateNavigator 手绘风格改造
- [x] AppHeader 完全重写 - 手机端/桌面端分离模板
  - [x] 手机端：左侧宠物头像圆形 + 标题 + 右侧设置圆形
  - [x] 桌面端：Logo + 导航栏 + 宠物选择器 + 设置按钮
- [x] MobileBottomNav 浮动胶囊横条 (iOS 风格)
  - [x] 导航顺序: 概览 档案 明细 记录 洞察 相册 提醒
  - [x] 中间「记录」凸起圆形按钮
- [x] useRecordForm composable 全局共享表单状态
- [x] DetailsView 去掉添加按钮，改用全局 RecordForm
- [x] 移除手机端冗余汉堡菜单按钮
- [x] 所有手机端图标 fixed 36px 圆形，无拉伸

### Phase 3.7: 头像/封面系统 + 档案完善 ✅
- [x] AvatarUpload 组件 - 文件选择/预览/验证/裁剪面板
- [x] 裁剪面板：拖动图片定位 + 鼠标滚轮缩放 + 滑块控制
- [x] 点击头像直接打开裁剪面板调整，「重新选择」切换图片
- [x] 封面背景：头像区域 blur 模糊背景 + hover 显示调节面板（模糊/透明度）
- [x] 默认头像/封面：public/defaults/ 下载真实猫狗照片
- [x] 头像同步到 pet store（avatar_url/cover_url），全局联动
- [x] AppHeader 手机端/桌面端/下拉菜单 显示真实头像照片
- [x] HomeView 概览宠物档案卡片 显示真实头像照片
- [x] SettingsView 宠物管理列表 显示真实头像照片
- [x] Pet Profile 编辑添加「开始饲养日期」字段（contract_date）
- [x] Pet Profile 标签随机颜色 + hover 效果
- [x] StatsCard 手机端 2x2 布局 + 图标水印纹理
- [x] HomeView 移除快捷操作面板，统计卡片可点击跳转
- [x] 全局 Modal 边框统一为实线

### Phase 3.8: 设计系统 + 明细页优化 ✅

- [x] 创建 skills/haypet-design/ 设计系统技能
  - [x] SKILL.md - 完整设计规范（边框/悬停/动画/Token/组件模板）
  - [x] .claude-plugin/plugin.json
- [x] 创建 .agents/rules.md 设计一致性强制规则
- [x] 更新 haypet-dev/SKILL.md 添加设计系统引用
- [x] 更新 haypet-mobile/SKILL.md 添加设计一致性要求
- [x] 清理 tokens.css - 删除虚线边框变量
- [x] 清理 global.css - 删除重复虚线边框CSS块
- [x] 全局扫描修复所有 dashed 边框为 solid（4处组件）
- [x] ImageUpload.vue - 按钮样式优化（Lucide图标+sketch风格+悬停缩放）
- [x] RecordForm.vue - Tab 图标从 emoji 改为 Lucide 图标（Scale/DollarSign/ClipboardList）
- [x] RecordRow.vue - 紧凑设计升级
  - [x] 固定高度 52px，图片不改变行高
  - [x] 图片缩略图改为行内显示（右侧，最多2张）
  - [x] 图标缩小到 36px / 18px
  - [x] 操作按钮改为原生 button + sketch 风格
- [x] DateNavigator.vue - Lucide 图标 + sketch 风格按钮
- [x] DetailsView.vue - 明细页全面升级
  - [x] 月份导航（参考 BeeCount selectedMonthProvider）
  - [x] 统计卡片按当前月份计算（非全量总数）
  - [x] 当月没数据自动跳到最近有数据的月份
  - [x] 无限滚动加载（useInfiniteScroll composable）
- [x] useInfiniteScroll composable - IntersectionObserver 无限滚动
- [x] Mock 数据日期更新到 2026 年（4-6月分布）
- [x] RecordList.vue - sketch 风格更新

---

### Phase 4.1: 洞察页全面升级 ✅

- [x] InsightsHero.vue - 核心指标卡片（体重/花费/事件）+ sparkline 趋势图
- [x] HabitStats.vue - 习惯统计3卡片（体重变化率/日均花费/记录频率）+ 进度条
- [x] CategoryRanking.vue - 花费分类排行（排序+进度条+百分比）
- [x] YearHeatmap.vue - 年度记录热力图（12月网格+颜色深浅）
- [x] MonthlyTrend.vue - 月度趋势组合图（体重折线+花费柱状+事件柱状，双Y轴）
- [x] TopRankings.vue - 花费/事件排行榜（Top 5 + 横向条形图）
- [x] InsightsView.vue 完全重写
  - [x] 月/年/全部 三档时间范围切换（BeeCount capsule switcher）
  - [x] 手机端响应式适配（单列布局）

### Phase 4.2: RecordForm 全局化 + BeeCount 风格重构 ✅

- [x] AppShell.vue - RecordForm 全局挂载，所有页面 + 按钮可用
- [x] DetailsView.vue - 移除 RecordForm（已移到 AppShell）
- [x] RecordForm.vue 完全重构
  - [x] 分类选择器：从下拉框改为圆形图标网格（BeeCount CategorySelector 风格）
  - [x] 花费分类6个：食品/医疗/洗护/玩具/用品/其他（Lucide 图标）
  - [x] 事件类型6个：疫苗/体检/驱虫/疾病/手术/其他（Lucide 图标）
  - [x] 体重类型：无分类选择器
  - [x] 表单布局：桌面端2列网格，手机端单列
  - [x] 金额输入：大号突出显示 + ¥前缀
  - [x] 对话框：自定义 header + 可滚动 body + footer

### Phase 4.3: InsightsView BeeCount 布局重构 ✅

- [x] InsightsView.vue 完全重写
  - [x] 顶部类型筛选：[全部] [体重] [花费] [事件]
  - [x] 体重视图：变化趋势 sparkline + 4统计卡片
  - [x] 花费视图：完整 BeeCount 布局（Hero+HabitStats+饼图+热力图+趋势+排行）
  - [x] 事件视图：比例分布 + 月度数量 + 类型排行
  - [x] BeeCount 网格模式 + Section Divider
- [x] InsightsHero.vue 更新 - viewMode 按类型显示不同指标

### Phase 4.4: UI 修复 + 功能增强 ✅ 已完成

#### 4.4a 按钮拉伸彻底修复 ✅
- [x] global.css: 精确匹配主要 CTA 按钮，排除所有小型按钮
- [x] 添加 Ant Design 内置组件排除规则（picker-clear, modal-close, tabs-tab 等）
- [x] RecordRow.vue: action-btn 添加 min-height: auto
- [x] ImageUpload.vue: action-btn 添加 min-height: auto
- [x] RecordForm.vue: 已有局部修复，保持不变

#### 4.4b 宠物档案 + 健康信息内联编辑 ✅
- [x] PetProfileView.vue 完全重写
  - [x] 基本信息：每个字段旁有编辑圆点，点击原位编辑
  - [x] 健康信息：每个字段独立编辑
  - [x] 移除整块编辑模式（isEditing/showHealthEdit v-if 切换）
  - [x] 编辑时显示 check + cancel 按钮
  - [x] 保存时自动创建事件记录（audit trail）
  - [x] 事件类型：新增 profile_change「档案修改」

#### 4.4c 设置页媒体阈值 + 图片预览简化 ✅
- [x] settingsStore: 新增 MediaSettings 接口 + localStorage 持久化
- [x] settingsStore: getMaxFileSize() 按 context 返回阈值
- [x] SettingsView: 新增「媒体设置」卡片（头像/封面/照片/相册/视频大小阈值 + 视频开关）
- [x] RecordRow: 图片预览替换为轻量 Teleport overlay（去掉 Ant Design Modal）
- [x] ImageUpload: 图片预览替换为轻量 Teleport overlay

#### 4.4d 视频上传 + 搜索 + 事件审计 ✅
- [x] ImageUpload: accept 扩展为 image/*,video/*（受 allowVideo 设置控制）
- [x] ImageUpload: 视频文件大小检查（maxVideoSize）
- [x] ImageUpload: 视频缩略图显示 Film 图标
- [x] RecordRow: 视频缩略图显示播放图标
- [x] DetailsView: 添加搜索栏（Search 图标 + input + 清除按钮）
- [x] DetailsView: 300ms debounce 搜索
- [x] DetailsView: 搜索结果为空时显示"未找到匹配记录"
- [x] PetProfileView: 保存字段时自动创建 profile_change 事件记录

#### 4.4e Mock 数据增强 ✅
- [x] EVENT_TYPES: 新增 profile_change「档案修改」类型
- [x] MOCK_EVENTS: pet-001 添加 grooming/training/profile_change 事件
- [x] MOCK_EVENTS: pet-002 添加 training/profile_change 事件
- [x] MOCK_PHOTOS: pet-001 添加视频类型照片
- [x] MOCK_EXPENSES: pet-001 补充更多记录（猫砂/猫碗/罐头）

### Phase 5.1: 数据架构升级 ✅ 已完成

#### 5.1.1 useRecordStore 单例共享 ✅
- [x] runtimeRecords 改为 Map<type, ref> 共享模式
- [x] 所有组件（PetProfileView/SettingsView/DetailsView/EventsView）共享同一份运行时数据
- [x] mock 数据 + 运行时新增记录合并去重（以 id 为准）
- [x] 修复 demo 模式 CRUD 断开问题

#### 5.1.2 数据库占用统计 ✅
- [x] composables/useDatabaseStats.ts — 直接读取 mock 数据 + localStorage
- [x] components/common/DatabaseStatsPanel.vue — 堆叠横条 + hover 联动 + 分类明细
- [x] 横条 min-width: 8px，小分类也能显示
- [x] hover 横条/明细行联动高亮（非 hover 项变淡）
- [x] 按大小降序排列
- [x] 图片按真实文件大小估算（~200KB/张），视频按 ~3MB/个
- [x] 9 个分类：体重/花费/事件/照片视频/提醒/宠物档案/档案详情/系统设置/宠物配置
- [x] PetProfileView 底部显示数据库面板

#### 5.1.3 事件审计 ✅
- [x] EVENT_TYPES: 新增 profile_change + settings_change 类型
- [x] PetProfileView: 档案修改 → record_type: profile_change
- [x] SettingsView: 设置变更 → record_type: settings_change
- [x] SettingsView: watch 体重单位/日期格式/媒体设置 → 自动记录事件
- [x] Mock 数据: pet-001/002/003 全部补充 profile_change + settings_change 事件

#### 5.1.4 宠物级配置 ✅
- [x] stores/perPetSettings.ts — 每只宠物独立的自定义分类/标签/提醒设置
- [x] localStorage 按 pet_id 隔离存储

#### 5.1.5 设置媒体阈值 ✅
- [x] stores/settings.ts: MediaSettings 接口 + localStorage 持久化
- [x] SettingsView: 媒体设置卡片（头像/封面/照片/相册/视频大小阈值 + 视频开关）
- [x] ImageUpload: 读取 settingsStore 阈值 + 支持视频上传

### Phase 6: 暗色主题 + 国际化 ✅ 已完成

#### 6.1 暗色模式 ✅
- [x] tokens.css: `.dark` 类定义完整暗色变量集（主色/文字/背景/边框/阴影）
- [x] global.css: Ant Design 暗色模式覆盖（Card/Modal/Input/Table 等）
- [x] App.vue: watchEffect 监听 settingsStore.theme，切换 `<html>` 的 `.dark`/`.light` 类
- [x] settingsStore: ThemeMode 支持 `light|dark|system`，新增 `language` ref + setter
- [x] SettingsView: 主题选择器（segmented: 浅色/深色/跟随系统）+ 语言选择器

#### 6.2 国际化 (i18n) ✅
- [x] vue-i18n@10 安装 + `i18n.ts` 配置（legacy: false 模式）
- [x] `zh-CN.ts` 中文语言包（380+ 字符串，16 命名空间）
- [x] `en.ts` 英文语言包
- [x] 32+ 组件硬编码中文替换为 `t()` 调用
- [x] App.vue watchEffect 监听 settingsStore.language 切换 locale

#### 6.3 暗色模式颜色修复 ✅
- [x] 16 个文件 ~90+ 硬编码颜色替换为 CSS 变量
- [x] WeightView/ExpensesView/RemindersView/InsightsView/PhotosView
- [x] LoginView/EventsView/HomeView/PetProfileView
- [x] AvatarUpload/RecordRow/StatsCard/AppHeader/MobileBottomNav/TopRankings
- [x] MonthlyTrend.vue: ECharts 运行时 CSS 变量解析（getCSSVar + watchEffect）
- [x] tokens.css: 新增 `--color-accent-purple`/`--color-header-bg`/`--color-nav-bg`

#### 6.4 外观设置整合 + 导航栏快捷切换 ✅
- [x] SettingsView: 主题 + 语言合并为「外观设置」卡片
- [x] AppHeader: 桌面端新增主题切换按钮（Sun/Moon/Monitor 图标循环）
- [x] AppHeader: 桌面端新增语言切换按钮（中/En 文字按钮）
- [x] AppHeader: 移除手机端多余的 "+" 添加按钮（底部导航已有）
- [x] settingsStore: 首次访问自动检测系统主题（prefers-color-scheme）
- [x] settingsStore: 首次访问自动检测浏览器语言（navigator.language）

#### 6.5 概览页统计卡片跳转过滤 ✅
- [x] StatsCard: 改用 Vue Router 替代 window.location.hash，支持 query 参数
- [x] HomeView: 四张统计卡片携带 type 查询参数跳转
  - 体重卡片 → /details?type=weight
  - 事件卡片 → /details?type=event
  - 花费卡片 → /details?type=expense
  - 提醒卡片 → /reminders
- [x] DetailsView: 从 route.query.type 读取初始筛选类型

### Phase 4: 核心页面升级 🔄 (大部分已完成，部分待实施)

**目标**: 统一记录表单 + 图片同步相册 + 通用 Store 接口

#### ✅ 已完成:
- [x] mock/data.ts - 扩展 images/source 字段
- [x] composables/useRecordStore.ts - 通用 CRUD composable
- [x] stores/weight.ts - 重构使用 useRecordStore
- [x] stores/expenses.ts - 重构使用 useRecordStore
- [x] stores/events.ts - 重构使用 useRecordStore
- [x] stores/reminders.ts - 重构使用 useRecordStore
- [x] stores/photos.ts - 添加 syncFromRecord
- [x] components/record/ImageUpload.vue - 图片上传组件
- [x] components/record/RecordForm.vue - 统一记录表单
- [x] views/DetailsView.vue - 接入 RecordForm
- [x] **Bug fix**: BaseRecord import 改为 `import type`

#### 4.1 统一记录表单 (RecordForm)

**参照 BeeCount TxForm + TabBar 模式**：

- 顶部 TabBar 切换类型：[⚖️ 体重] [💰 花费] [📋 事件]
- 统一表单结构，三种类型只是字段不同
- 公共字段：日期时间、备注、图片（最多3张）
- 体重专有：体重值 + 单位(kg/g)
- 花费专有：金额 + 分类
- 事件专有：事件类型 + 下次日期(可选)

#### 4.2 图片同步到相册

- 记录附件图片自动创建 Photo 记录
- Photo 增加 source 字段：'manual'（手动上传）/ 'record'（记录附件）
- Photo 增加 record_id + record_type 字段追踪来源
- 相册合并展示两种来源的图片

#### 4.3 通用 Store 接口 (useRecordStore)

- 创建 composables/useRecordStore.ts 通用 CRUD composable
- 体重/花费/事件 store 各自调用通用函数
- 统一接口：addRecord / updateRecord / deleteRecord / currentRecords
- 为后续数据库对接做准备

#### 4.4 待实施文件

| 文件 | 操作 | 说明 |
|---|---|---|
| mock/data.ts | 修改 | 各记录增加 images；Photo 增加 source/record_id |
| composables/useRecordStore.ts | **新建** | 通用 CRUD store composable |
| components/record/RecordForm.vue | **新建** | 统一记录表单 (TabBar + 动态字段 + 图片上传) |
| components/record/ImageUpload.vue | **新建** | 图片选择/预览组件 (最多3张) |
| stores/photos.ts | 修改 | 支持从记录同步图片 |
| stores/weight.ts | 修改 | 使用通用 store 模式 |
| stores/expenses.ts | 修改 | 使用通用 store 模式 |
| stores/events.ts | 修改 | 使用通用 store 模式 |
| views/DetailsView.vue | 修改 | 接入 RecordForm，支持添加/编辑 |

---

## 新 Tab 结构设计

### 导航结构 (参照 BeeCount)

**旧结构 (7 个 Tab - 臃肿):**
```
概览 | 档案 | 体重 | 事件 | 花费 | 提醒 | 相册
```

**新结构 (6 个 Tab - 简洁):**
```
概览 | 档案 | 明细 | 洞察 | 相册 | 提醒
```

### Tab 说明

| Tab | 功能 | 类比 BeeCount | 说明 |
|---|---|---|---|
| **概览** | 仪表盘 | Overview | 宠物档案摘要 + 快速操作 + 最近动态 |
| **档案** | 宠物信息 | - (特有) | 宠物资料编辑 |
| **明细** | 统一记录 | Transactions | 体重/花费/事件统一列表 |
| **洞察** | 数据分析 | Analytics | 图表/统计/趋势 |
| **相册** | 照片管理 | - (特有) | 照片/视频管理 |
| **提醒** | 提醒事项 | - (特有) | 提醒任务管理 |

### 明细 Tab 设计

**参照 BeeCount Transactions 页面：**

```
┌─────────────────────────────────────────┐
│ 明细                    [+ 记录] [筛选] │
├─────────────────────────────────────────┤
│ 类型: [全部] [体重] [花费] [事件]       │
├─────────────────────────────────────────┤
│ 2024-01-15                              │
│ ┌─────────────────────────────────────┐ │
│ │ ⚖️ 体重记录      4.2 kg            │ │
│ │ 小白 · 比上次 +0.2                  │ │
│ └─────────────────────────────────────┘ │
│ ┌─────────────────────────────────────┐ │
│ │ 💰 花费          ¥280              │ │
│ │ 小白 · 医疗 · 疫苗接种              │ │
│ └─────────────────────────────────────┘ │
│ ┌─────────────────────────────────────┐ │
│ │ 📋 健康事件      疫苗接种           │ │
│ │ 小白 · 狂犬疫苗 · 下次 2025-01-10  │ │
│ └─────────────────────────────────────┘ │
└─────────────────────────────────────────┘
```

**功能：**
- 类型筛选 (全部/体重/花费/事件)
- 日期分组显示
- 统一记录行样式
- 点击记录可编辑
- 右上角"记录"按钮 → 选择类型后打开对应表单

### 洞察 Tab 设计

**参照 BeeCount Overview 的分析部分：**

```
┌─────────────────────────────────────────┐
│ 洞察          [体重] [花费] [事件]      │
├─────────────────────────────────────────┤
│ [时间维度: 月 ▼] [← 2024年1月 →]       │
├─────────────────────────────────────────┤
│ ┌─────────────────────────────────────┐ │
│ │ 趋势图 (ECharts 折线图/柱状图)      │ │
│ └─────────────────────────────────────┘ │
│ ┌────────────────────┐ ┌──────────────┐ │
│ │ 统计卡片           │ │ 统计卡片     │ │
│ └────────────────────┘ └──────────────┘ │
│ ┌─────────────────────────────────────┐ │
│ │ 数据表格 (可排序/分页)               │ │
│ └─────────────────────────────────────┘ │
└─────────────────────────────────────────┘
```

**功能：**
- 顶部切换数据类型 (体重/花费/事件)
- 日期导航 (时间维度切换 + 前后导航)
- 图表展示 (根据类型显示不同图表)
- 统计卡片 (根据类型显示不同统计)
- 数据表格 (可排序/分页)

### 提醒 Tab 设计

**结合 BeeCount 预算提醒 + 旧版 Hay!Pet 提醒：**

```
┌─────────────────────────────────────────┐
│ 提醒事项              [+ 添加] [筛选]   │
├─────────────────────────────────────────┤
│ 统计卡片                                │
│ ┌──────────┐ ┌──────────┐ ┌──────────┐ │
│ │ 总数: 12 │ │ 待办: 5  │ │ 完成率:  │ │
│ │          │ │          │ │ 58%      │ │
│ └──────────┘ └──────────┘ └──────────┘ │
├─────────────────────────────────────────┤
│ 紧急 (24小时内)                         │
│ ┌─────────────────────────────────────┐ │
│ │ 🔴 打疫苗    今天 14:00  [完成]     │ │
│ └─────────────────────────────────────┘ │
│ 待办                                    │
│ ┌─────────────────────────────────────┐ │
│ │ 🟡 驱虫      2024-01-20  [完成]     │ │
│ └─────────────────────────────────────┘ │
│ 已完成                                  │
│ ┌─────────────────────────────────────┐ │
│ │ ✅ 体检      2024-01-10             │ │
│ └─────────────────────────────────────┘ │
└─────────────────────────────────────────┘
```

**数据模型：**
```typescript
interface Reminder {
  id: string
  pet_id: string
  title: string
  notes?: string
  due_date: string
  priority: 'low' | 'medium' | 'high'
  category: string           // medical/grooming/feeding/other
  is_completed: boolean
  
  // 循环设置 (参照旧版)
  repeat_type: 'none' | 'daily' | 'weekly' | 'monthly' | 'yearly' | 'custom'
  repeat_interval?: number
  repeat_unit?: 'days' | 'weeks' | 'months'
  repeat_end_type?: 'never' | 'count' | 'date'
  repeat_count?: number
  repeat_end_date?: string
  
  // 通知设置
  advance_notice?: number    // 提前多少分钟通知
}
```

### 相册 Tab 设计

**参照旧版 PhotoAlbumView (8842行)：**

```
┌─────────────────────────────────────────┐
│ 相册           [视图切换] [上传] [筛选] │
├─────────────────────────────────────────┤
│ 统计卡片                                │
│ ┌──────────┐ ┌──────────┐ ┌──────────┐ │
│ │ 总数: 24 │ │ 本月: 5  │ │ 收藏: 8  │ │
│ └──────────┘ └──────────┘ └──────────┘ │
├─────────────────────────────────────────┤
│ 分类: [全部] [日常] [医疗] [旅行]       │
├─────────────────────────────────────────┤
│ ┌─────┐ ┌─────┐ ┌─────┐ ┌─────┐       │
│ │ 📷  │ │ 📷  │ │ 📷  │ │ 📷  │       │
│ │     │ │     │ │     │ │     │       │
│ └─────┘ └─────┘ └─────┘ └─────┘       │
│ ┌─────┐ ┌─────┐ ┌─────┐ ┌─────┐       │
│ │ 📷  │ │ 📷  │ │ 📷  │ │ 📷  │       │
│ │     │ │     │ │     │ │     │       │
│ └─────┘ └─────┘ └─────┘ └─────┘       │
└─────────────────────────────────────────┘
```

**3 种视图模式：**
- 网格视图 (默认)
- 时间线视图
- 瀑布流视图

---

## 共享组件设计

### 组件结构 (参照 BeeCount 3层架构)

```
components/
├── common/                    # Tier 1: 通用组件
│   ├── StatsGrid.vue         # 统计卡片网格
│   ├── StatsCard.vue         # 单个统计卡片
│   ├── RecordList.vue        # 通用记录列表 (参照 TransactionList)
│   ├── RecordRow.vue         # 通用记录行 (参照 TransactionRow)
│   ├── ChartCard.vue         # 图表卡片容器
│   ├── DateNavigator.vue     # 日期导航
│   ├── FilterTags.vue        # 筛选标签
│   ├── ViewToggle.vue        # 视图切换
│   └── EmptyState.vue        # 空状态
│
├── charts/                    # Tier 2: 图表组件
│   ├── LineChart.vue         # 折线图 (ECharts)
│   ├── PieChart.vue          # 饼图 (ECharts)
│   ├── BarChart.vue          # 柱状图 (ECharts)
│   └── DonutChart.vue        # 环形图 (纯 CSS)
│
├── record/                    # Tier 2: 记录组件
│   ├── WeightRow.vue         # 体重记录行
│   ├── ExpenseRow.vue        # 花费记录行
│   └── EventRow.vue          # 事件记录行
│
├── expense/                   # Tier 3: 花费特定组件
│   ├── ExpenseStatsGrid.vue
│   └── ExpenseQuickAdd.vue
│
├── weight/                    # Tier 3: 体重特定组件
│   └── WeightStatsGrid.vue
│
├── photo/                     # Tier 3: 相册特定组件
│   ├── PhotoGrid.vue
│   ├── PhotoTimeline.vue
│   ├── PhotoWaterfall.vue
│   └── PhotoUpload.vue
│
├── reminder/                  # Tier 3: 提醒特定组件
│   ├── ReminderStatsGrid.vue
│   ├── ReminderRow.vue
│   └── ReminderForm.vue
│
├── pet/                       # 宠物组件
│   └── PetEditDialog.vue
│
└── layout/                    # 布局组件
    ├── AppShell.vue
    ├── AppHeader.vue
    └── MobileBottomNav.vue
```

---

## 设置功能设计

### 设置页分区

```
┌─────────────────────────────────────────┐
│ 设置                                    │
├─────────────────────────────────────────┤
│ 通用设置                                │
│ ├── 体重单位 (kg/g/lb)                 │
│ ├── 日期格式                            │
│ └── 语言设置 (未来)                     │
├─────────────────────────────────────────┤
│ 主题外观                                │
│ ├── 亮色/暗色模式                       │
│ ├── 主题色选择 (未来)                   │
│ └── 字体大小 (未来)                     │
├─────────────────────────────────────────┤
│ AI 设置                                 │
│ ├── AI 服务商配置                       │
│ │   ├── OpenAI                          │
│ │   ├── Claude                          │
│ │   ├── DeepSeek                        │
│ │   └── 通义千问                        │
│ ├── API Key 管理                        │
│ ├── 模型选择                            │
│ └── 本地模型 (WebLLM - 未来)            │
├─────────────────────────────────────────┤
│ 数据管理                                │
│ ├── 导出全部数据 (JSON/ZIP)             │
│ ├── 导入数据 (CSV/JSON)                 │
│ ├── 清除数据                            │
│ └── 数据迁移工具 (未来)                 │
├─────────────────────────────────────────┤
│ 存储设置 (未来)                         │
│ ├── 存储提供商                          │
│ ├── 凭证管理                            │
│ └── 存储路径                            │
├─────────────────────────────────────────┤
│ 同步设置 (未来)                         │
│ ├── 多端同步                            │
│ ├── 云备份                              │
│ └── 加密设置                            │
├─────────────────────────────────────────┤
│ 宠物管理                                │
│ ├── 宠物列表 (点击跳转档案页)           │
│ ├── 添加宠物                            │
│ └── 删除宠物                            │
├─────────────────────────────────────────┤
│ 账号管理                                │
│ └── 退出登录                            │
└─────────────────────────────────────────┘
```

### AI 设置功能

**参照旧版 AiAnalysisConfigPanel (3600行)：**

| 功能 | 说明 | 优先级 |
|---|---|---|
| 服务商选择 | OpenAI/Claude/DeepSeek/通义千问 | 重要 |
| API Key 管理 | 安全存储 (localStorage 加密) | 重要 |
| 模型选择 | 按服务商显示可用模型 | 重要 |
| 连接测试 | 测试 API 连接是否正常 | 重要 |
| 本地模型 | WebLLM 浏览器端 AI (未来) | 可选 |

### 主题设置功能

| 功能 | 说明 | 优先级 |
|---|---|---|
| 亮色/暗色模式 | 切换主题 | 重要 |
| 跟随系统 | 自动跟随系统主题 | 重要 |
| 主题色选择 | 自定义主色调 (未来) | 可选 |
| 字体大小 | 小/中/大 (未来) | 可选 |

### 数据管理功能

| 功能 | 说明 | 优先级 |
|---|---|---|
| 导出全部数据 | JSON/ZIP 格式 | 重要 |
| 导入数据 | CSV/JSON 格式 | 重要 |
| 清除数据 | 确认后清除 | 重要 |
| 数据迁移 | 从旧版迁移 (未来) | 可选 |

---

## 演示模式设计 (Mock 数据)

### Mock 数据结构

```
frontend/src/mock/
├── data.ts                  # 所有 Mock 数据
│   ├── MOCK_PETS           # 宠物数据
│   ├── MOCK_USER           # 用户数据
│   ├── MOCK_WEIGHTS        # 体重记录 (按宠物 ID)
│   ├── MOCK_EVENTS         # 健康事件 (按宠物 ID)
│   ├── MOCK_EXPENSES       # 花费记录 (按宠物 ID)
│   ├── MOCK_REMINDERS      # 提醒事项 (按宠物 ID)
│   ├── MOCK_PHOTOS         # 照片数据 (按宠物 ID)
│   ├── MOCK_PET_PROFILES   # 宠物档案详情
│   ├── PERSONALITY_TAGS    # 性格标签选项
│   └── HABIT_TAGS          # 习惯标签选项
```

### 演示模式判断

```typescript
// stores/auth.ts
function isDemoMode(): boolean {
  return !localStorage.getItem('access_token') || 
         localStorage.getItem('access_token') === 'demo-token'
}
```

### 模式说明

| 模式 | 触发条件 | 数据来源 | 用途 |
|---|---|---|---|
| **演示模式** | 未登录 | Mock 数据 | 分享给他人看效果 |
| **开发模式** | 本地开发 | Mock 数据 | 开发测试 |
| **生产模式** | 已登录 | 真实 API | 正式使用 |

---

## 页面结构 (更新后)

```
/login     → LoginView (独立页面)
/          → AppShell (持久化布局)
  /home    → HomeView (概览 + 宠物档案摘要)
  /profile → PetProfileView (宠物档案 + 面板内编辑)
  /details → DetailsView (明细 - 统一记录列表)
  /insights → InsightsView (洞察 - 数据分析)
  /photos  → PhotosView (相册 - 照片管理)
  /reminders → RemindersView (提醒 - 提醒事项)
  /settings → SettingsView (设置 + 宠物管理 + AI设置 + 主题 + 数据管理)
```

---

### Phase 7: 事件系统升级 + 打卡功能 ✅ 已完成

**目标**: 合并提醒系统到事件，支持循环打卡任务

#### 事件分类体系

| 分类 | event_category | 显示位置 | 可编辑 |
|------|---------------|---------|--------|
| 普通事件 | `normal` | 明细列表 | ✅ |
| 系统日志 | `system` | 明细列表（默认隐藏） | ❌ |
| 打卡任务 | `checkin_task` | 待办区域 | ✅ |
| 打卡记录 | `checkin_record` | 明细列表 | ❌ |

#### 数据模型扩展

```typescript
// EventRecord 新增字段
event_category: 'normal' | 'system' | 'checkin_task' | 'checkin_record'

// 打卡任务字段（仅 checkin_task）
recurrence_type?: 'none' | 'daily' | 'weekly' | 'monthly' | 'yearly'
recurrence_interval?: number
reminder_time?: string
total_checkins?: number
missed_count?: number
streak?: number
last_checkin_date?: string

// 打卡记录字段（仅 checkin_record）
parent_task_id?: string
checkin_date?: string
```

#### 核心逻辑

- 打卡完成 → 创建记录 + 更新统计 + 自动排期下次
- 漏打卡判断：today > next_due_date 且未打卡
- 补卡后 missed_count 减 1（修正）
- 删除任务时保留打卡记录

#### UI 改造

- RecordForm: 新增任务/事件切换开关 + 循环设置
- DetailsView: 新增待办任务区域（倒计时+打卡按钮）+ 打卡确认弹窗 + 日志开关
- HomeView: "待办提醒" → "待办事项"
- InsightsView: 新增任务统计
- 底部导航: 移除提醒 Tab（7→6个）

#### 任务清单

- [x] 7.1 数据模型扩展 (EventRecord + mock) ✅
- [x] 7.2 Store 层改造 (events.ts 打卡方法) ✅
- [x] 7.3 RecordForm 表单改造 (任务开关 + 循环设置) ✅
- [x] 7.4 明细页改造 (待办区域 + 打卡确认 + 日志开关) ✅
- [x] 7.5 概览页改造 (待办事项) ✅
- [x] 7.6 洞察页改造 (任务统计) ✅
- [x] 7.7 导航清理 (移除提醒 Tab + 路由 + 翻译) ✅
- [x] 7.8 全局 i18n 审计 (消除所有硬编码中文) ✅
- [x] 7.9 Hover/动画一致性审计 + 暗色模式修复 ✅

### Phase 7.5: 洞察页增强 ✅ 已完成

**目标**: 对齐 BeeCount 洞察页深度，每个 tab 增加分析卡片

#### 设计原则

- **体重评估不用 BMI** — 不同宠物品种差异大，用"自身历史基线 + 趋势分析"
- **核心信号是稳定性** — 突然增减比绝对值更重要
- **纯数据驱动** — 不依赖品种数据库，越用越准

#### 花费 Tab 增强

| 卡片 | 数据来源 | 价值 |
|------|---------|------|
| 月度趋势柱状图 | 按月聚合 expense | 看花费走势 |
| 年度热力图 | 按月花费着色 | 一眼看出哪个月花得多 |
| Top5 花费明细 | 单笔金额排序 | 看最贵的几笔花在哪 |
| 环比变化 | 本月 vs 上月 | 花费是否在增长 |

#### 事件 Tab 增强

| 卡片 | 数据来源 | 价值 |
|------|---------|------|
| 事件类型饼图 | 按 record_type 聚合 | 看哪类事件最多 |
| 事件类型排行 | 按类型计数排序 | Top5 事件类型 |
| 月度事件趋势 | 按月聚合 event count | 事件频率走势 |
| 年度热力图 | 按月事件数量着色 | 哪个月事件密集 |

#### 体重 Tab 增强（自身历史基线方案）

| 卡片 | 数据来源 | 价值 |
|------|---------|------|
| 体重趋势卡片 | 线性回归趋势方向+速率+稳定性 | 核心评估：稳不稳 |
| 月度对比卡片 | 本月均值 vs 上月均值+环比 | 短期变化 |
| 安全区间卡片 | 近30天均值±标准差，超出标红 | 预警能力 |
| 年度体重曲线 | 12个月折线+标注极值+均值 | 长期趋势 |

**体重评估指标说明：**
- **趋势方向**：线性回归斜率，↑增长/↓下降/→稳定
- **变化速率**：kg/月，如 +0.3 kg/月
- **稳定性评分**：变异系数 CV = 标准差/均值，CV<5% 稳定，5-10% 一般，>10% 波动大
- **安全区间**：近30天均值 ± 1.5倍标准差，超出触发预警

#### 任务清单

- [x] 7.5.1 花费 Tab: 月度趋势柱状图 ✅
- [x] 7.5.2 花费 Tab: 年度热力图 ✅
- [x] 7.5.3 花费 Tab: Top5 花费明细卡片 ✅
- [x] 7.5.4 花费 Tab: 环比变化卡片 ✅
- [x] 7.5.5 事件 Tab: 事件类型饼图 + 排行 ✅
- [x] 7.5.6 事件 Tab: 月度事件趋势柱状图 ✅
- [x] 7.5.7 事件 Tab: 年度热力图 ✅
- [x] 7.5.8 体重 Tab: 体重趋势卡片 (线性回归+稳定性评分) ✅
- [x] 7.5.9 体重 Tab: 月度对比卡片 ✅
- [x] 7.5.10 体重 Tab: 安全区间卡片 (均值±标准差+预警) ✅
- [x] 7.5.11 体重 Tab: 年度体重曲线 ✅
- [x] 7.5.12 设计规范统一 (hover/动画/token) ✅

### Phase 7.6: 相册升级 ✅ 已完成

**目标**: 升级相册 Tab，支持标签体系、筛选搜索、多视图、Lightbox 预览、记录同步增强

#### 核心需求

1. **记录→相册同步增强** — 记录保存时自动打标签（体重记录/花费记录/事件记录 + 分类标签）
2. **标签体系** — 自动标签 + 系统预设标签 + 用户自定义标签
3. **筛选搜索** — 按来源/标签筛选 + 名称/标签搜索
4. **多视图** — 网格/时间线/瀑布流 3种视图
5. **Lightbox** — 全屏预览 + 收藏 + 操作

#### Photo 数据模型扩展

```typescript
interface Photo {
  // 现有字段保留
  tags: string[]             // 新增：标签数组
  is_favorite: boolean       // 新增：收藏
  taken_at?: string          // 新增：拍摄时间
}
```

#### 自动标签规则

| 记录类型 | 自动标签 |
|---------|---------|
| 体重记录 | "体重记录" |
| 花费记录 | "花费记录" + 分类名 |
| 事件记录 | "事件记录" + 分类名 |
| 分类含"疫苗/体检" | 额外加 "医疗" |
| 手动上传 | 默认 "日常" |

#### 组件结构

```
components/photo/
├── PhotoHero.vue              # 统计卡片（总数/本月/视频/收藏）
├── PhotoFilterBar.vue         # 搜索 + 来源筛选 + 标签筛选 + 视图切换
├── PhotoGrid.vue              # 网格视图
├── PhotoTimeline.vue          # 时间线视图（按月分组）
├── PhotoWaterfall.vue         # 瀑布流视图
├── PhotoLightbox.vue          # 全屏预览（缩放+滑动）
├── PhotoCard.vue              # 单张照片卡片（标签+收藏+来源标记）
├── PhotoTagManager.vue        # 标签管理（增删自定义标签）
└── PhotoBatchActions.vue      # 批量操作栏
```

#### 任务清单

- [x] 7.6.1 Photo 模型扩展 + Store 标签/筛选/搜索逻辑 ✅
- [x] 7.6.2 RecordForm syncFromRecord 自动标签增强 ✅
- [x] 7.6.3 Mock 数据更新（照片带标签 + is_favorite） ✅
- [x] 7.6.4 PhotoHero 统计卡片 ✅
- [x] 7.6.5 PhotoFilterBar（搜索+来源+标签+视图切换） ✅
- [x] 7.6.6 PhotoGrid 网格视图升级 ✅
- [x] 7.6.7 PhotoCard 单张卡片（标签+收藏+来源标记） ✅
- [x] 7.6.8 PhotoLightbox 全屏预览 ✅
- [x] 7.6.9 PhotoTimeline 时间线视图 ✅
- [x] 7.6.10 PhotoWaterfall 瀑布流视图 ✅
- [x] 7.6.11 PhotoTagManager 标签管理 ✅
- [x] 7.6.12 PhotosView 集成 ✅

### Phase 7.8: 相册优化 🔄 执行中

**目标**: 优化相册性能，支持大数据量、懒加载、日期筛选、分页加载

#### 优化内容

| 优先级 | 优化项 | 说明 |
|--------|--------|------|
| P0 | 虚拟滚动 | vue-virtual-scroller，只渲染可见区域 |
| P0 | 分页加载 | 首次 20 张，滚动触发加载更多 |
| P1 | 日期筛选 | 月份快速选择 + 日期范围 |
| P1 | 图片懒加载 | native loading="lazy" + IntersectionObserver |
| P2 | Store 优化 | 合并重复计算，缓存映射结果 |
| P2 | 内存管理 | 不可见时卸载图片 |

#### 任务清单

- [x] 7.8.1 安装 vue-virtual-scroller ✅
- [x] 7.8.2 Store 优化（合并计算+缓存+索引Map） ✅
- [x] 7.8.3 LazyImage 组件（IntersectionObserver） ✅
- [x] 7.8.4 DateFilter 组件（月份选择+日期范围） ✅
- [x] 7.8.5 PhotoCard 集成 LazyImage ✅
- [x] 7.8.6 修复收藏不生效（shallowRef → ref） ✅
- [x] 7.8.7 分页加载（displayedPhotos + loadMore） ✅
- [x] 7.8.8 i18n 新增日期筛选翻译 ✅
- [x] 7.8.9 统一 TimeScopeSelector 组件 ✅
- [x] 7.8.10 PhotoHero 简化（去掉头像名字） ✅
- [x] 7.8.11 DetailsView 顶部布局对齐 InsightsView ✅
- [x] 7.8.12 待办事项按类型筛选条件显示 ✅
- [x] 7.8.13 类型检查 + 验证 ✅

---

## 参考资源

| 路径 | 用途 |
|---|---|
| reference/BeeCount-Cloud/ | 后端架构 + Web 前端参考 |
| reference/BeeCount/ | Flutter 移动端参考 |
| reference/hay-pet-v1/ | 旧版代码参考 |
| reference/honeycomb/ | Skills/Plugins 参考 |
| reference/ui-design/ | UI 设计素材 |

---

### Phase 12.5: MCP Server (AI 工具协议) ✅ 已完成

**目标**: 实现 MCP (Model Context Protocol) 服务器，让 AI 可以接管宠物数据管理

**参考**: BeeCount MCP 实现（18 个工具 + PAT 认证 + 审计日志）

#### 已完成

- [x] FastMCP 服务器 (`server/src/mcp/server.py`) — 15 个工具
- [x] PAT 认证中间件 (`server/src/mcp/auth.py`) — `hpmcp_` 前缀 + scope 检查
- [x] 读取工具 8 个 (`server/src/mcp/tools/read_tools.py`)
- [x] 写入工具 7 个 (`server/src/mcp/tools/write_tools.py`)
- [x] SSE 传输 + DNS rebinding protection 关闭
- [x] 审计日志 (`server/src/models/mcp_log.py`)
- [x] MCP 调用历史 API (`server/src/api/mcp_calls.py`)
- [x] 全量测试通过 (18/18)

#### 修复记录

| 问题 | 修复 |
|------|------|
| DNS rebinding protection | `transport_security=TransportSecuritySettings(enable_dns_rebinding_protection=False)` |
| `create_event` 参数顺序 | 调整为 `(pet_id, description, event_type, date)` 匹配 write_tools 签名 |
| `parse_and_create` 缺 pet_id | 补上 `pet_id` 参数 |
| 读工具参数顺序 | `list_weights/list_expenses/list_events/list_photos` 从 `(user.id, pet_id)` 改为 `(pet_id, user.id)` |
| `search` 缺 pet_id | 补上 `pet_id` 参数，修正参数顺序 |

#### MCP 工具规划

**读取工具 (mcp:read)**

| 工具 | 说明 |
|------|------|
| `list_pets` | 列出所有宠物 |
| `get_pet` | 获取宠物详情 |
| `list_weights` | 查询体重记录（支持日期范围筛选） |
| `list_expenses` | 查询花费记录（支持分类/日期筛选） |
| `list_events` | 查询事件记录（支持类型筛选） |
| `list_photos` | 查询照片（支持标签筛选） |
| `get_pet_stats` | 宠物统计摘要 |
| `search` | 全文搜索 |

**写入工具 (mcp:write)**

| 工具 | 说明 |
|------|------|
| `create_weight` | 记录体重 |
| `create_expense` | 记录花费 |
| `create_event` | 记录事件 |
| `create_photo` | 上传照片 |
| `update_record` | 更新记录 |
| `delete_record` | 删除记录（两步确认） |
| `parse_and_create` | 自然语言 → 记录 |

#### 技术实现

| 组件 | 说明 |
|------|------|
| `server/src/mcp/server.py` | FastMCP 服务器 |
| `server/src/mcp/auth.py` | PAT 认证中间件 |
| `server/src/mcp/tools/read_tools.py` | 读取工具 |
| `server/src/mcp/tools/write_tools.py` | 写入工具 |
| `server/src/models/pat.py` | PAT 模型 |
| `server/src/models/mcp_log.py` | MCP 调用日志 |

#### 认证方案

- **PAT (Personal Access Token)**: 独立于 JWT，仅用于 MCP
- **前缀**: `hpmcp_...`
- **作用域**: `mcp:read` / `mcp:write`
- **过期**: 30/90/180/365 天或永不过期

#### 客户端配置示例

```json
{
  "mcpServers": {
    "haypet": {
      "command": "npx",
      "args": [
        "-y", "mcp-remote",
        "https://your-domain.com/api/v1/mcp/sse",
        "--header", "Authorization:Bearer hpmcp_xxx..."
      ]
    }
  }
}
```

#### AI 交互示例

- "Luna 最近体重趋势怎么样？"
- "帮我记录今天给 Luna 买了猫粮花了 120 元"
- "查看上个月的医疗花费"
- "Luna 最近有什么待办事项？"

### Phase 13: 开发者设置（PAT 管理）✅ 已完成

**目标**: 对齐 BeeCount 的开发者设置页面

**参考**: `reference/BeeCount-Cloud/src/routers/pats.py`, `reference/BeeCount-Cloud/src/models.py`

#### 已完成

- [x] PAT 模型完善 (`server/src/models/pat.py`)
- [x] PAT CRUD API (`server/src/api/pats.py`) — POST/GET/PATCH/DELETE /api/v1/pats
- [x] 审计日志增强 (`server/src/models/mcp_log.py`) — pat_prefix, pat_name, error_message, args_summary, called_at
- [x] 调用历史 API (`server/src/api/mcp_calls.py`) — GET /api/v1/mcp-calls (分页+筛选+统计)
- [x] 开发者设置页面 (`frontend/src/views/DeveloperSettingsView.vue`)
- [x] PAT 列表组件 (`frontend/src/components/developer/PatList.vue`)
- [x] PAT 创建对话框 (`frontend/src/components/developer/PatCreateDialog.vue`)
- [x] 调用历史表格 (`frontend/src/components/developer/CallHistoryTable.vue`)
- [x] 路由配置 (`frontend/src/router/index.ts`) — /settings/developer
- [x] i18n 翻译 (zh-CN + en)
- [x] Demo 模式处理（警告 + 跳过 API 调用）

#### 后端任务

| 任务 | 文件 | 说明 |
|------|------|------|
| PAT 模型完善 | `models/pat.py` | name, token_hash, prefix, scopes, expires_at, last_used_at, last_used_ip, revoked_at |
| PAT CRUD API | `api/pats.py` | POST/GET/PATCH/DELETE /api/v1/pats |
| 审计日志 | `models/mcp_log.py` | MCPCallLog: tool_name, status, args_summary, duration_ms, client_ip, called_at |
| 调用历史 API | `api/mcp_calls.py` | GET /api/v1/mcp-calls (分页+筛选) |
| 定时清理 | `services/scheduler.py` | 30天自动清理审计日志 |

#### 前端任务

| 任务 | 文件 | 说明 |
|------|------|------|
| 开发者设置页面 | `views/DeveloperSettingsView.vue` | PAT 管理 + 调用历史 |
| PAT 列表组件 | `components/developer/PatList.vue` | 显示 prefix + 名称 + 权限 + 状态 |
| PAT 创建对话框 | `components/developer/PatCreateDialog.vue` | 名称 + 权限范围 + 过期时间 |
| 调用历史表格 | `components/developer/CallHistoryTable.vue` | 工具名 + 状态 + 耗时 + 时间 + 分页 |
| 路由配置 | `router/index.ts` | /settings/developer 路由 |
| i18n | `i18n/zh-CN.ts`, `i18n/en.ts` | 新增开发者设置翻译 |

#### 数据模型

```typescript
interface PersonalAccessToken {
  id: string
  user_id: string
  name: string
  token_hash: string
  prefix: string           // 前14字符，用于UI显示
  scopes: string[]         // ['mcp:read'] | ['mcp:write'] | ['mcp:read', 'mcp:write']
  expires_at?: string
  last_used_at?: string
  last_used_ip?: string
  revoked_at?: string
  created_at: string
}

interface MCPCallLog {
  id: string
  user_id: string
  pat_id: string
  pat_prefix: string
  pat_name: string         // 冗余存储，避免JOIN
  tool_name: string
  status: 'ok' | 'error'
  error_message?: string
  args_summary?: string    // 截断到200字符
  duration_ms?: number
  client_ip?: string
  called_at: string
}
```

---

### Phase 14: 设备管理 ✅ 已完成

**目标**: 对齐 BeeCount 的设备管理功能

**参考**: `reference/BeeCount-Cloud/src/routers/devices.py`, `reference/BeeCount-Cloud/src/routers/admin.py`

#### 已完成

- [x] 设备模型 (`server/src/models/device.py`) — platform, os_version, device_model, last_ip, last_seen_at
- [x] 设备 CRUD API (`server/src/api/devices.py`) — GET/POST/DELETE /api/v1/devices
- [x] 设备管理页面 (`frontend/src/views/DeviceManagementView.vue`)
- [x] 路由配置 (`frontend/src/router/index.ts`) — /settings/devices
- [x] i18n 翻译 (zh-CN + en)
- [x] 设置页「开发者」分区卡片 + 链接

#### 后端任务

| 任务 | 文件 | 说明 |
|------|------|------|
| 设备模型 | `models/device.py` | platform, app_version, os_version, device_model, last_ip, last_seen_at |
| 设备 CRUD | `api/devices.py` | GET /api/v1/devices (去重/会话), POST /revoke |
| 在线状态 | `api/admin.py` | GET /api/v1/admin/devices/online |
| 登录集成 | `api/auth.py` | 登录/注册时创建设备记录 |

#### 前端任务

| 任务 | 文件 | 说明 |
|------|------|------|
| 设备管理页面 | `views/DeviceManagementView.vue` | 在线设备 + 去重视图 + 会话管理 |
| 设备卡片组件 | `components/device/DeviceCard.vue` | 平台图标 + 在线状态 + 最近活跃 |
| 设备撤销对话框 | `components/device/DeviceRevokeDialog.vue` | 确认撤销设备 |

#### 数据模型

```typescript
interface Device {
  id: string
  user_id: string
  name: string              // 设备名称
  platform: 'ios' | 'android' | 'web'
  app_version: string
  os_version: string
  device_model: string
  last_ip?: string
  last_seen_at?: string
  revoked_at?: string
  created_at: string
}
```

---

### Phase 14.5: Auth 系统重构 + 设置页优化 ✅ 已完成

**目标**: 对齐 BeeCount 的认证与用户管理系统，优化设置页 UI

**参考**: `reference/BeeCount-Cloud/src/routers/auth.py`, `reference/BeeCount-Cloud/src/models.py`

#### 已完成

- [x] 修复注册参数顺序 bug (LoginView.vue)
- [x] 注册返回 AuthTokenResponse (含 token + user)，注册后自动登录
- [x] 登录支持 username 或 email
- [x] 后端错误信息改为中文
- [x] User 模型加 is_admin / is_enabled 字段
- [x] 第一个注册用户自动成为管理员
- [x] 密码修改 API (`POST /auth/change-password`)
- [x] 成员管理 API (`GET/POST/PATCH/DELETE /auth/members`) — 管理员专属
- [x] 前端 PasswordChangeDialog 组件
- [x] 前端 MemberManagementView 页面
- [x] SettingsView 账号管理分区（修改密码 + 成员管理入口）
- [x] 路由 `/settings/members`
- [x] i18n 翻译 (zh-CN + en)
- [x] API 客户端 401 处理优化（登录/注册不跳转）
- [x] MCP SSE 工具调用全量测试通过 (18/18)
- [x] 数据库迁移 + 测试账号清理
- [x] 设置页 UI 重构（移除媒体设置，重新排序 sections）
- [x] 子页面返回导航（Developer/Devices/Members 都有返回按钮）
- [x] MemberManagementView 刷新后不再跳回设置页
- [x] 修复登录后仍显示 mock 数据（6 个 bug 修复）
- [x] pet store 初始化时清除 mock ID
- [x] useRecordStore 只在 demo 模式合并 mock 数据
- [x] useRecordStore.fetchRecords 实际调用 API
- [x] 路由守卫登录后自动加载真实数据
- [x] HomeView 真实模式使用 stores 数据
- [x] 所有主页面添加空状态（Home/Profile/Details/Insights/Photos）

#### API 端点

| 端点 | 方法 | 说明 |
|------|------|------|
| `/api/v1/auth/register` | POST | 注册，返回 token + user |
| `/api/v1/auth/login` | POST | 登录（支持 username/email） |
| `/api/v1/auth/me` | GET | 获取当前用户 |
| `/api/v1/auth/change-password` | POST | 修改密码 |
| `/api/v1/auth/members` | GET | 列出成员（管理员） |
| `/api/v1/auth/members` | POST | 创建成员（管理员） |
| `/api/v1/auth/members/{id}` | PATCH | 修改成员角色/状态（管理员） |
| `/api/v1/auth/members/{id}` | DELETE | 删除成员（管理员） |

#### 数据模型

```typescript
interface User {
  id: string
  username: string
  email: string
  is_active: boolean
  is_admin: boolean      // 管理员标志
  is_enabled: boolean    // 启用/禁用
  created_at: string
}
```

---

### Phase 15: AI 助手页面 ⏳ 待执行

**目标**: 前端 LLM 对话界面，支持工具调用

#### 前端任务

| 任务 | 文件 | 说明 |
|------|------|------|
| AI 助手页面 | `views/AiAssistantView.vue` | 对话界面 + 工具调用展示 |
| 消息列表组件 | `components/ai/MessageList.vue` | 用户/AI 消息 + 工具调用卡片 |
| 输入框组件 | `components/ai/ChatInput.vue` | 多行输入 + 发送按钮 |
| 工具调用卡片 | `components/ai/ToolCallCard.vue` | 工具名 + 参数 + 结果 |
| AI 服务 | `api/ai.ts` | POST /api/v1/ai/chat (SSE 流式) |
| 路由配置 | `router/index.ts` | /ai-assistant 路由 |

#### 功能说明

- 复用现有 AI 配置（aiSettings store）
- 支持自然语言操作数据（"帮我记录 Luna 体重 4.5kg"）
- 支持数据分析查询（"本月花费总结"）
- SSE 流式响应，实时显示
- 工具调用结果展示（体重列表、花费统计等）

---

### Phase 16: 年度报告 ⏳ 待执行

**目标**: 对齐 BeeCount 的 12 页沉浸式年度报告

**参考**: `reference/BeeCount-Cloud/frontend/packages/web-features/src/features/annual-report/`

#### 前端任务

| 任务 | 文件 | 说明 |
|------|------|------|
| 年度报告页面 | `views/AnnualReportView.vue` | 12 页轮播 + 键盘/触摸/滚轮导航 |
| 数据聚合 | `utils/reportAggregate.ts` | 纯函数，离线聚合 |
| 数据获取 | `utils/reportDataFetch.ts` | 分页获取，最大 10K |
| 12 个页面组件 | `components/report/Page*.vue` | 详见下方 |

#### 12 页结构

| 页码 | 组件 | 内容 |
|------|------|------|
| 1 | PageWelcome | 欢迎页，年份选择 |
| 2 | PageOverview | 核心指标（记录数、天数、体重变化） |
| 3 | PageYoY | 年度对比（今年 vs 去年） |
| 4 | PageMonthlyTrend | 月度趋势柱状图 |
| 5 | PageCategories | Top 花费分类 |
| 6 | PageHours | 按小时分布（早晚高峰） |
| 7 | PageWeekday | 工作日 vs 周末 |
| 8 | PageExtremes | 极值（最大单笔、最贵一天） |
| 9 | PageHabits | 习惯（连续记录天数、日均花费） |
| 10 | PageTags | 标签分析 |
| 11 | PageAchievements | 解锁成就 |
| 12 | PageOutro | 分享 + 关闭 |

#### 数据聚合逻辑

```typescript
// 输入：今年 + 去年的记录（并行获取）
// 输出：12 页所需的全部数据
interface ReportData {
  totalRecords: number
  recordingDays: number
  totalExpense: number
  yoyChange: number
  monthlyTrend: { month: number; expense: number }[]
  topCategories: { name: string; amount: number }[]
  hourBuckets: { hour: number; count: number }[]
  weekdayVsWeekend: { weekday: number; weekend: number }
  extremes: { largest: ExpenseRecord; cheapest: ExpenseRecord }
  habits: { maxStreak: number; avgDaily: number }
  tags: { name: string; count: number }[]
  achievements: Achievement[]
}
```

---

### Phase 17: Insights 增强 ⏳ 待执行

**目标**: 补全趋势分析 + 成就 + 异常检测

#### 前端任务

| 任务 | 文件 | 说明 |
|------|------|------|
| 花费趋势卡片 | `components/insights/ExpenseTrendCard.vue` | 对齐 WeightTrendCard（趋势方向+速率+稳定性） |
| 事件趋势卡片 | `components/insights/EventTrendCard.vue` | 事件频率趋势分析 |
| 成就展示卡片 | `components/insights/AchievementCard.vue` | 解锁成就 + 进度条 |
| 异常检测卡片 | `components/insights/AnomalyCard.vue` | 异常值 + 分类归属 |
| InsightsView 更新 | `views/InsightsView.vue` | 集成新卡片到各 Tab |

#### 花费趋势分析指标

| 指标 | 说明 |
|------|------|
| 趋势方向 | 线性回归斜率：↑增长/↓下降/→稳定 |
| 变化速率 | ¥/月，如 +¥200/月 |
| 稳定性评分 | CV = 标准差/均值，CV<20% 稳定，20-40% 一般，>40% 波动大 |
| 环比变化 | 本月 vs 上月，百分比变化 |

#### 事件趋势分析指标

| 指标 | 说明 |
|------|------|
| 事件频率 | 次/月，如 2.5 次/月 |
| 趋势方向 | 线性回归：↑增加/↓减少/→稳定 |
| 类型分布变化 | 各类型占比变化 |
| 高频事件 | 最常发生的事件类型 |

#### 成就系统（utils/achievements.ts 已有）

| 分类 | 成就 | 条件 |
|------|------|------|
| 打卡 | 初次打卡 | 首次完成打卡 |
| 打卡 | 连续7天 | 连续打卡7天 |
| 打卡 | 连续30天 | 连续打卡30天 |
| 记录 | 记录达人 | 累计100条记录 |
| 记录 | 记录大师 | 累计500条记录 |
| 健康 | 体重稳定 | 30天体重CV<5% |
| 健康 | 定期体检 | 每年至少1次体检 |
| 花费 | 精打细算 | 月花费低于平均 |
| 花费 | 预算达人 | 连续3个月不超预算 |
| 照片 | 摄影师 | 累计100张照片 |
| 照片 | 收藏家 | 累计20张收藏 |
| 特殊 | 养宠周年 | 满1年 |
| 特殊 | 数据丰富 | 体重+花费+事件+照片全有 |

#### 异常检测（utils/anomalyDetection.ts 已有）

- 中位数 + 偏差算法（BeeCount 方案）
- 检测体重异常波动、花费异常高/低、事件频率异常
- 按分类归属（体重/花费/事件）
- 置信度评分

---

### Phase 15: AI 助手页面 ✅ 已完成

**目标**: 实现 AI 聊天助手，支持 MCP 工具调用，演示模式和登录模式都能使用

#### 已完成

**后端 (Python)**

- [x] AI 聊天服务 (`server/src/services/ai_chat_service.py`)
  - `AIChatService` — 真实模式，调用 LLM API + MCP 工具
  - `MockAIChatService` — 演示模式，模拟 AI 回复 + MCP 工具调用
  - 15 个 MCP 工具定义 (OpenAI Function Calling 格式)
- [x] AI 聊天 API (`server/src/api/ai_chat.py`)
  - `POST /api/v1/ai-chat/chat` — 发送消息，获取 AI 回复
  - 支持访客模式（无认证）和登录模式
- [x] Mock 数据 (`server/src/mock/data.py`)
  - 宠物、体重、花费、事件、照片完整 mock 数据
  - 与前端 `mock/data.ts` 保持一致
- [x] 路由注册 (`server/src/main.py`)

**前端 (TypeScript/Vue)**

- [x] AI API 客户端 (`frontend/src/api/ai.ts`)
  - `sendChatMessage()` — 发送聊天消息
  - `checkAiHealth()` — 健康检查
  - `generateMessageId()` — 生成消息ID
  - `formatToolResult()` — 格式化工具调用结果
- [x] AI 助手页面 (`frontend/src/views/AiAssistantView.vue`)
  - 对话消息列表（用户蓝色，AI 白色）
  - 工具调用可视化（可展开/折叠）
  - 快捷问题按钮
  - 加载状态动画
  - 响应式布局
- [x] AI 覆盖层 (`frontend/src/components/layout/AppHeader.vue`)
  - 桌面端：顶部导航栏 Bot 图标按钮
  - 移动端：顶部导航栏 Bot 图标按钮
  - 全屏覆盖模式（z-index: 9999）
  - 返回按钮关闭覆盖层
  - 打开时隐藏底部导航栏
- [x] 共享状态 (`frontend/src/composables/useAiOverlay.ts`)
  - `isAiOverlayOpen` — 覆盖层开关状态
  - `openAiOverlay()` / `closeAiOverlay()` — 控制函数
- [x] 路由配置 (`frontend/src/router/index.ts`) — `/ai`
- [x] i18n 翻译 (zh-CN + en) — `ai.*` 命名空间
- [x] API 客户端白名单 (`frontend/src/api/client.ts`) — `/ai-chat/chat`

#### 技术实现

| 组件 | 说明 |
|------|------|
| `server/src/services/ai_chat_service.py` | AI 聊天服务 (LLM + MCP 工具) |
| `server/src/api/ai_chat.py` | AI 聊天 API 端点 |
| `server/src/mock/data.py` | 后端 mock 数据 |
| `frontend/src/views/AiAssistantView.vue` | AI 助手页面 |
| `frontend/src/api/ai.ts` | AI API 客户端 |
| `frontend/src/composables/useAiOverlay.ts` | AI 覆盖层状态管理 |

#### 功能特性

| 特性 | 说明 |
|------|------|
| ✅ 访客模式 | 使用 Mock 数据，模拟 AI 回复 |
| ✅ 登录模式 | 使用真实 LLM API + MCP 工具 |
| ✅ MCP 工具可视化 | 显示调用的工具、参数、结果、耗时 |
| ✅ 快捷问题 | 一键提问常见问题 |
| ✅ 全屏覆盖 | 手机端全屏对话界面 |
| ✅ 国际化 | 支持中文/英文 |
| ✅ 响应式 | 桌面端和移动端适配 |

#### 测试结果

```bash
# 后端测试
Query: weight → Tool calls: 2 (list_pets, list_weights) ✅
Query: expense → Tool calls: 2 (list_pets, list_expenses) ✅
Query: events → Tool calls: 2 (list_pets, list_events) ✅
Query: stats → Tool calls: 2 (list_pets, get_pet_stats) ✅

# 前端测试
npm run typecheck ✅
npm run check ✅
```

---

### Phase 16: 年度报告 ✅ 已完成

**目标**: 实现 12 页沉浸式年度报告，对齐 BeeCount 的交互体验

#### 已完成

**数据层 (`frontend/src/utils/report/`)**

- [x] `types.ts` — 类型定义 (AnnualReportData, MonthBucket, CategoryStat, HourBucket, Achievement 等)
- [x] `aggregate.ts` — 数据聚合纯函数 (月度分布/分类统计/时段分布/工作日周末/成就计算)
- [x] `fetch.ts` — 数据获取 (真实模式从 stores 获取, 演示模式用 mock 数据)
- [x] `insights.ts` — 洞察句生成 (规则引擎, 每页一个洞察函数)
- [x] `index.ts` — Barrel 导出

**动画组件 (`frontend/src/components/report/`)**

- [x] `BigNumber.vue` — 翻牌数字动画 (requestAnimationFrame + easeOutCubic)
- [x] `AnimatedBar.vue` — 横向条形图动画 (IntersectionObserver + CSS transition)
- [x] `ProgressDots.vue` — 进度指示器
- [x] `InsightLine.vue` — 洞察句逐字动画 (stagger + blur, 支持 i18n)
- [x] `PageContainer.vue` — 页面容器 (统一入场动画)

**12 页组件 (`frontend/src/components/report/`) — 深色沉浸式设计**

- [x] `Page1Welcome.vue` — 欢迎页 (深色背景 + 年份大字 + 宠物头像右下角)
- [x] `Page2Overview.vue` — 总览 (左对齐统计卡片 + BigNumber)
- [x] `Page3YoY.vue` — 同比对比 (深色条形图 + 变化百分比)
- [x] `Page4MonthlyTrend.vue` — 月度趋势 (深色柱状图 + 峰值/低谷高亮)
- [x] `Page5Categories.vue` — 分类排行 (排行列表样式)
- [x] `Page6Hours.vue` — 时段分布 (4 列卡片 + PEAK 标签)
- [x] `Page7Weekday.vue` — 工作日 vs 周末 (对比卡片 + 倍数高亮)
- [x] `Page8Extremes.vue` — 极端时刻 (Timeline 时间轴)
- [x] `Page9Habits.vue` — 习惯画像 (火苗条 + 统计卡片)
- [x] `Page10Tags.vue` — 标签词云 (Flex wrap + 字号比例)
- [x] `Page11Achievements.vue` — 成就墙 (2×3 Grid + Rare 金色光晕)
- [x] `Page12Outro.vue` — 终幕 (致谢 + 操作按钮)

**主容器 + 集成**

- [x] `AnnualReportView.vue` — 主容器 (深色背景 + 滑动切换动画 + 导航按钮)
- [x] `PosterDialog.vue` — 海报生成弹窗 (html-to-image + 下载)
- [x] `YearPickerDialog.vue` — 年份选择弹窗 (动态年份范围 + 3列网格)
- [x] 路由配置 — `/annual-report` 独立路由 (standalone: true)
- [x] AppHeader — 桌面端/移动端年度报告入口按钮 (Sparkles 图标)
- [x] HomeView — 添加年度报告入口按钮 (渐变背景 + 箭头)
- [x] Page1Welcome — 使用宠物头像 (支持真实头像图片)

**i18n 翻译**

- [x] `zh-CN.ts` — 年度报告中文翻译 (report.* + home.annualReport.*)
- [x] `en.ts` — 年度报告英文翻译
- [x] 新增 `report.entry.*` — 入口相关翻译

**Bug 修复 & 优化**

- [x] 修复 i18n 键名显示问题 — InsightLine 组件使用 t() 函数翻译
- [x] 修复 props 未定义问题 — defineProps 返回值赋值给 props 变量
- [x] 修复图表裁切问题 — 移除 overflow: hidden, 增加 grid.top
- [x] 修复 markPoint 裁切 — 增加 grid.top 到 40, 添加 symbolOffset
- [x] 深色设计风格 — 参考 BeeCount 深棕黑背景 #1a1510
- [x] Lucide 图标替换 — 所有 emoji 替换为 Lucide 图标
- [x] 响应式适配 — 手机端/桌面端自适应布局

#### 技术实现

| 组件 | 说明 |
|------|------|
| `utils/report/types.ts` | 类型定义 |
| `utils/report/aggregate.ts` | 数据聚合纯函数 |
| `utils/report/fetch.ts` | 数据获取 (stores + mock) |
| `utils/report/insights.ts` | 洞察句规则引擎 |
| `components/report/*.vue` | 12 页组件 + 动画组件 |
| `views/AnnualReportView.vue` | 主容器 |

#### 功能特性

| 特性 | 说明 |
|------|------|
| ✅ 12 页沉浸式轮播 | 键盘/触摸/滚轮导航 + 滑动切换动画 |
| ✅ 深色设计风格 | 参考 BeeCount 深棕黑背景 |
| ✅ 年份选择 | 动态计算可选年份, 3列网格弹窗 |
| ✅ 多入口 | AppHeader 按钮 + HomeView 入口卡片 |
| ✅ 宠物头像 | 欢迎页显示真实宠物头像 |
| ✅ 响应式设计 | 手机端/桌面端自适应布局 |
| ✅ Lucide 图标 | 全部使用 Lucide 图标，无 emoji |
| ✅ 设计规范 | 遵循 haypet-design 设计系统 |
| ✅ 数据聚合 | 纯函数离线计算, 复用 utils/stats.ts |
| ✅ 动画效果 | BigNumber 翻牌/条形图生长/逐字动画 |
| ✅ 同比对比 | 今年 vs 去年 |
| ✅ 成就系统 | 复用 utils/achievements.ts |
| ✅ 海报生成 | html-to-image 下载 |
| ✅ 洞察句 | 规则引擎, 数据驱动, i18n 支持 |
| ✅ 国际化 | 中文/英文 |
| ✅ 演示模式 | Mock 数据支持 |
| ✅ 图表优化 | markPoint/markLine 完整显示 |

#### 验证结果

```bash
npm run typecheck ✅
```

---

### Phase 17: 鹦鹉宠物管理升级 ✅ 已完成

**目标**: 聚焦鹦鹉宠物管理，添加品种标准、新增字段、配置文件、Mock 数据升级

#### 已完成

**配置文件 (`frontend/src/config/`)**

- [x] `parrot-standards.json` — 鹦鹉品种标准配置（12 种鹦鹉，含体重/花费/事件/年龄阶段）
- [x] `pet-types.ts` — 宠物类型常量（鹦鹉品种列表 + 其他宠物类型）
- [x] `parrot-categories.ts` — 鹦鹉花费分类 + 事件类型（i18n key，鹦鹉专用排前面）
- [x] `breedLookup.ts` — 品种标准查询工具函数（年龄阶段、体重范围、健康指标）

**后端升级**

- [x] `server/src/models/pet.py` — 新增 `contract_date`、`band_number`、`birthplace`、`breeder` 字段，默认类型改为 `parrot`
- [x] `server/src/schemas/pet.py` — 更新 PetCreate、PetUpdate、PetResponse
- [x] `server/src/migrations/add_parrot_fields.py` — 数据库迁移脚本

**前端 API/Store**

- [x] `frontend/src/api/pets.ts` — 更新 Pet 接口，新增字段
- [x] `frontend/src/stores/pet.ts` — 确认新字段处理

**前端组件**

- [x] `frontend/src/components/pet/PetEditDialog.vue` — 重写表单，新增字段（脚环号、出生地、繁殖者、开始饲养日期），默认选择 parrot 类型，支持鹦鹉品种搜索
- [x] `frontend/src/views/PetProfileView.vue` — 新增字段展示/编辑（脚环号、出生地、繁殖者）

**Mock 数据 & i18n**

- [x] `frontend/src/mock/data.ts` — 升级为鹦鹉 Mock 数据（3 只鹦鹉：虎皮、小太阳、非洲灰），体重单位改为克
- [x] `frontend/src/locales/zh-CN.ts` — 新增翻译（鹦鹉品种、花费分类、事件类型、新字段）
- [x] `frontend/src/locales/en.ts` — 新增英文翻译

#### 技术实现

| 组件 | 说明 |
|------|------|
| `config/parrot-standards.json` | 12 种鹦鹉品种标准（体重/花费/事件/年龄阶段） |
| `config/pet-types.ts` | 宠物类型常量（默认 parrot） |
| `config/parrot-categories.ts` | 花费分类 + 事件类型（i18n key） |
| `utils/breedLookup.ts` | 品种标准查询工具函数 |

#### 功能特性

| 特性 | 说明 |
|------|------|
| ✅ 12 种鹦鹉品种 | 虎皮、牡丹、玄凤、小太阳、和尚、非洲灰、亚马逊、凤头、金刚、折衷、环颈、锥尾 |
| ✅ 年龄阶段 | baby(≤6月) / juvenile(≤12月) / adult(≤84月) / senior(>84月) |
| ✅ 体重标准 | 根据品种和年龄阶段提供合理体重范围（单位：克） |
| ✅ 新增字段 | 脚环号(band_number)、出生地(birthplace)、繁殖者(breeder) |
| ✅ 配置文件管理 | 花费分类、事件类型通过配置文件管理，使用 i18n key |
| ✅ 鹦鹉专用分类 | 笼子、栖杠、鸟粮、营养品、剪羽、洗澡、修甲、喙部护理、羽毛护理 |
| ✅ Mock 数据 | 3 只鹦鹉的完整数据（体重、花费、事件、照片） |
| ✅ 数据库迁移 | 支持旧数据迁移脚本 |

#### 验证结果

```bash
npm run check ✅ (typecheck + imports + api calls)
python -c "from src.main import app; print('[OK]')" ✅
```

#### 后续修复

- [x] 添加鹦鹉颜色配置 (`config/parrot-colors.ts`)
- [x] 后端 Pet 模型新增 `color` 字段
- [x] PetEditDialog 添加颜色下拉选择器
- [x] PetProfileView 添加颜色字段展示/编辑
- [x] 修复 MOCK_REMINDERS 缺失错误
- [x] 修复类型/品种/颜色显示英文问题（使用翻译函数）
- [x] 修复体重单位默认值改为克(g)
- [x] HomeView 添加体重单位转换函数
- [x] InsightsView 添加体重单位转换函数
- [x] WeightSafetyRange/WeightComparison/WeightTrendCard 修复单位显示
- [x] WeightYearCurve 修复 markPoint 裁切问题
- [x] 洞察页曲线根据时间维度显示不同数据
- [x] Mock 数据补充宠物头像和封面图片

#### 待后续执行

- 洞察页集成（显示品种标准范围对比）

---

### Phase 18: Insights 增强 + 分享功能 ✅ 已完成

**目标**: 完善数据分析功能，添加图片导出分享和二维码

#### 已完成

**依赖安装**

- [x] `html-to-image` — DOM → PNG 图片导出
- [x] `qrcode` — 二维码生成
- [x] `@types/qrcode` — TypeScript 类型

**工具函数 (`frontend/src/utils/share.ts`)**

- [x] `generateQRCode()` — 生成二维码 Data URL
- [x] `exportToPng()` — 导出 DOM 元素为 PNG
- [x] `downloadImage()` — 下载图片
- [x] `copyToClipboard()` — 复制到剪贴板
- [x] `shareContent()` — Web Share API 分享
- [x] `getShareLink()` — 生成分享链接

**分享组件 (`frontend/src/components/share/`)**

- [x] `QRCode.vue` — 二维码组件
- [x] `SharePoster.vue` — 分享海报（9:16 竖版，宠物头像 + 数据 + 二维码）
- [x] `ShareDialog.vue` — 分享弹窗（下载 + 复制链接 + 分享）

**Insights 增强 (`frontend/src/components/insights/`)**

- [x] `ExpenseTrendCard.vue` — 花费趋势卡片（线性回归 + 稳定性评分）
- [x] `EventTrendCard.vue` — 事件趋势卡片（频率分析 + 类型分布）

**集成**

- [x] `InsightsView.vue` — 分享按钮（时间维度切换右边）
- [x] `Page12Outro.vue` — 年度报告终幕添加分享按钮
- [x] `AnnualReportView.vue` — 集成 ShareDialog

**i18n 翻译**

- [x] `zh-CN.ts` — 新增分享、花费趋势、事件趋势翻译
- [x] `en.ts` — 新增英文翻译

#### 技术实现

| 组件 | 说明 |
|------|------|
| `utils/share.ts` | 图片导出 + 二维码生成工具函数 |
| `components/share/SharePoster.vue` | 分享海报组件 |
| `components/share/ShareDialog.vue` | 分享弹窗容器 |
| `components/share/QRCode.vue` | 二维码组件 |
| `components/insights/ExpenseTrendCard.vue` | 花费趋势分析卡片 |
| `components/insights/EventTrendCard.vue` | 事件趋势分析卡片 |

#### 功能特性

| 特性 | 说明 |
|------|------|
| ✅ 图片导出 | html-to-image 生成 2x 高清图片 |
| ✅ 二维码 | qrcode 库生成自定义链接二维码 |
| ✅ 分享海报 | 9:16 竖版，宠物头像 + 数据 + 二维码 |
| ✅ 花费趋势 | 线性回归分析 + 稳定性评分 |
| ✅ 事件趋势 | 月均频率 + 类型分布 + 趋势方向 |
| ✅ 多入口 | 洞察页 + 年度报告终幕 |
| ✅ 响应式 | 桌面端/移动端适配 |

#### 验证结果

```bash
npm run check ✅
```

---

### Phase 19: 测试与部署 ✅ 已完成

**目标**: Docker 容器化部署，对齐 BeeCount 部署方案

#### 已完成

**Docker 容器化**

- [x] `Dockerfile` — 多阶段构建（node:20-alpine + python:3.12-slim）
- [x] `docker-compose.yml` — 单容器 + 单 volume
- [x] `docker-compose.postgres.yml` — PostgreSQL 可选 overlay
- [x] `.dockerignore` — Docker 构建忽略文件

**健康检查 + Bootstrap**

- [x] `server/src/api/health.py` — `/healthz` + `/ready` 端点
- [x] `server/src/bootstrap.py` — JWT_SECRET 自动生成 + 持久化
- [x] `server/src/bootstrap_admin.py` — 管理员自动创建 + 密码打印
- [x] `server/src/main.py` — 集成 bootstrap + 健康检查 + SPA serve
- [x] `server/src/config.py` — 新增 DATA_DIR, WEB_STATIC_DIR 配置

**测试**

- [x] `server/tests/test_health.py` — 健康检查测试
- [x] `server/tests/test_auth.py` — 认证 API 测试
- [x] `server/tests/test_pets.py` — 宠物 CRUD 测试

**文档**

- [x] `README.md` — 项目介绍 + 快速开始
- [x] `docs/deployment.md` — Docker 部署指南
- [x] `.env.production` — 生产环境配置

#### 技术实现

| 组件 | 说明 |
|------|------|
| `Dockerfile` | 多阶段构建，前端构建 + Python 运行 |
| `docker-compose.yml` | 单容器 + 单 volume (`./data:/data`) |
| `server/src/bootstrap.py` | JWT_SECRET 自动生成 + 持久化 |
| `server/src/bootstrap_admin.py` | 管理员自动创建 + 密码日志 |
| `server/src/api/health.py` | 健康检查端点 |

#### 功能特性

| 特性 | 说明 |
|------|------|
| ✅ Docker 部署 | 多阶段构建，单容器方案 |
| ✅ 健康检查 | `/healthz` + `/ready` |
| ✅ JWT 管理 | 自动生成 + 持久化到 `/data/.jwt_secret` |
| ✅ 管理员自动创建 | 数据库为空时自动创建 admin |
| ✅ SPA 支持 | FastAPI 直接 serve 前端 |
| ✅ PostgreSQL 可选 | docker-compose overlay |
| ✅ 测试覆盖 | 健康检查 + 认证 + 宠物 CRUD |

#### 验证结果

```bash
# 前端检查
npm run check ✅

# 后端导入
python -c "from src.main import app; print('[OK]')" ✅

# 后端测试（使用测试数据库）
$env:DATABASE_URL="sqlite:///./test_haypet.db"; python -m pytest tests/ -v
- test_health.py: 2 passed ✅
- test_auth.py: 6 passed ✅
```

---

### Phase 11: 同步与备份 ✅ 已完成

**目标**: 对齐 BeeCount 同步架构，实现 WebSocket 实时推送 + rclone 备份

#### 已完成

**同步模型 (`server/src/models/sync.py`)**

- [x] `SyncChange` — 同步变更日志（不可变增量事件流）
- [x] `SyncCursor` — 同步游标（记录同步位置）
- [x] `BackupRemote` — 备份远端配置
- [x] `BackupSchedule` — 备份计划
- [x] `BackupRun` — 备份运行记录

**WebSocket 实时推送**

- [x] `server/src/websocket_manager.py` — WS 连接管理 + 广播
- [x] `server/src/routers/ws.py` — WebSocket 路由（JWT 认证 + 心跳）

**同步路由 (`server/src/routers/sync/`)**

- [x] `__init__.py` — 同步路由包
- [x] `push.py` — POST /sync/push（LWW 冲突解决）
- [x] `pull.py` — GET /sync/pull（增量拉取）

**备份系统 (`server/src/services/backup/`)**

- [x] `runner.py` — 备份运行编排（VACUUM INTO + tar 打包）
- [x] `server/src/routers/backup.py` — 备份 API 端点

**导入导出**

- [x] `server/src/routers/export.py` — CSV 导出端点

**工具函数**

- [x] `server/src/utils/auth.py` — 新增 `decode_token()` 函数

#### 技术实现

| 组件 | 说明 |
|------|------|
| `models/sync.py` | 同步相关模型（SyncChange, SyncCursor, BackupRun 等） |
| `websocket_manager.py` | WS 连接管理 + 广播 |
| `routers/sync/push.py` | LWW 冲突解决 + 增量推送 |
| `routers/sync/pull.py` | 增量拉取 |
| `services/backup/runner.py` | SQLite VACUUM INTO + tar 打包 |

#### 功能特性

| 特性 | 说明 |
|------|------|
| ✅ WebSocket 实时推送 | Per-user 连接管理 + 心跳 |
| ✅ LWW 冲突解决 | Last-Writer-Wins + device_id tiebreaker |
| ✅ 增量同步 | change_id 自增 + 游标拉取 |
| ✅ CSV 导出 | 流式导出体重/花费/事件 |
| ✅ 备份系统 | VACUUM INTO + tar 打包 |

#### 验证结果

```bash
python -c "from src.main import app; print('[OK]')" ✅
```


