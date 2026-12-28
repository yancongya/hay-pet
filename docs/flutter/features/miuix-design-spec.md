# HeyPet × Miuix 设计体系改造 SPEC

- 文档日期：2026-12-27
- 状态：待实施（本次仅完成规划，不代表任何页面已改造或验收）
- Windows 主工作区：`F:\hay-pet`，分支 `flutter-rebuild`
- 基线：`c9863b4e78dd5eb0ff255598a82dc9a0de57e4dc`。Windows Flutter 3.44.4 / Dart 3.12.2，较 Mac 基线自动调整 `meta` 与 `test_api` 两项锁定版本；不得将本地依赖变化当成设计改造提交。
- 当前执行顺序、进度及证据唯一入口：[PLAN.md](../../PLAN.md)。本文是设计及验收契约，不是第二份进度表。

## 1. 目标与取舍

在现有 Flutter 客户端中实现接近 Miuix 的清爽、紧凑、连续圆角、分组式界面及自然交互。保持 HeyPet 的品牌橙色、宠物内容表达和现有业务流程，避免将产品做成小米系统设置的复制品。

Miuix 原库使用 Kotlin Compose Multiplatform（非 Flutter package）。本轮不迁移 Kotlin、不引入 Compose 渲染层、不重写 Vue/FastAPI。以官方组件、规范和公开演示为视觉参考，独立在 Dart 中实现，复用 Flutter 的 Material/Scaffold、语义、焦点、手势和无障碍能力，不另建一套业务组件/状态来源。BeeCount 继续为交互顺序与业务层级参考；Miuix 负责视觉层级、布局和反馈。现有 Web 功能和数据源是跨端验收对照，待 Flutter 设计样板确认后，独立评估 Vue 的 tokens/基础组件对齐，不在本轮无差别翻新 Web。

参考：
- [Miuix 源码与许可证](https://github.com/compose-miuix-ui/miuix)（Apache-2.0；仅在确实复制受许可代码时保留许可证及必要署名，本轮优先独立实现）。
- [Miuix 官方组件和演示](https://compose-miuix-ui.github.io/miuix/)；[接入文档](https://compose-miuix-ui.github.io/miuix/guide/getting-started)。
- 官方仍标注实验性；M0 记录参考版本/commit、组件路径和演示状态，以固定快照作为视觉基准，不跟随 upstream 的未来变化自动升级。

## 2. 不可破坏的契约

- 继续使用 `HayPetApp`、Riverpod、repositories、Drift、Web API/sync、同账号 user ID 与现有路由。主题切换不能重置登录、筛选、已选宠物、草稿或 pending queue。
- `settingsProvider` 仍是 themeMode、locale 与设置持久化来源；不增加另一份设置数据库、不擅自扩展 API 字段。保留系统/浅色/深色、中文及英文。
- `unifiedRecordsProvider`、记录类型与稳定 ID、权重单位、精度、标签、媒体访问/播放、离线保留恢复、权限守卫和 app-lock 生命周期保持原逻辑；禁止为样式重建 repository、改 schema、清缓存或用 mock 代替真实数据。
- 记录编辑保留 fullscreen editor、类型 → 分类 → 数值/详情 → 时间 → 备注/附件的顺序；体重无分类并读取用户单位。保持现有删除/恢复等危险确认和系统权限提示。
- 本轮不发版、不部署、不改远端数据。用户未授权的 commit/push 不做；既有 P1–P7 缺口不因视觉改造被关闭。若 P1/P5 原生数据安全或升级任务与样式冲突，先解决数据风险。

## 3. 已核实的实现入口与复用策略

| 层 | 已存在的路径 / 类 | 改造原则 |
| --- | --- | --- |
| 应用与主题 | `flutter/lib/app.dart`（HayPetApp/MaterialApp），`flutter/lib/theme/theme.dart`（HayPetColors/HayPetTheme），`flutter/lib/theme/tokens.dart` | 保留统一 light/dark ColorScheme 和 settingsProvider。扩展现有语义 tokens，优先 ThemeExtension 或已有类，不再另起并行主题。 |
| 主壳层 | `screens/home/home_screen.dart`、`widgets/shell_header.dart`、`widgets/hay_pet_bottom_bar.dart` | 保持现有 5 个 Tab 及中央新增入口的语义与索引、返回/滚动/会话保护。只改样式和容器；统一 SafeArea，避免双算底部 padding。 |
| 通用结构 | `widgets/common/section_card.dart`（SectionCard/SectionTitle），`widgets/common/app_empty.dart`、`widgets/pet_picker_tile.dart` | 优先兼容扩展现有组件；复用现有 loading/empty/error 状态，不批量替换所有 widgets。 |
| 设置样板 | `screens/settings/settings_screen.dart`、`screens/settings/settings_subpage_widgets.dart`（SettingsSubpageScaffold）、`providers/settings_providers.dart` | 分组卡片、列表行、次级文字、开关、选择器、弹窗。复用 callbacks、校验、权限及原有设置字段。 |
| 首页样板 | `widgets/dashboard_page.dart`、`hero_card.dart`、`profile_card.dart`、`stat_card.dart`、`recent_record_tile.dart`、`pending_task_tile.dart` | 宠物头像/主信息、待办、统计、近期记录的层次不变；减少重复背景和边框，保留快速新增。 |
| 核心业务 | `screens/details_screen.dart`、`widgets/record/record_form_dialog.dart`、`category_icon_widget.dart`、`date_time_picker_widget.dart`、`image_upload_widget.dart` | 复用既有全屏、输入与附件交互；不得修改提交条件和同步行为。 |
| 专项页面 | `screens/insights/`、`screens/photos/`、`screens/online_lessons/`、`screens/reports/`、`screens/ai/`、`screens/pet_profile/`、`screens/weight/`、`screens/auth/`、`screens/settings/` | 共享 tokens/基础控件，保留专属图表、相册、网课、报告、AI、档案、认证交互。严格按既有 [COMPONENT_MAP](../COMPONENT_MAP.md) 和 [DATA_CONTRACT](../DATA_CONTRACT.md) 定位 Web/BeeCount/API 参考。 |

当前 `HayPetTheme` 已采用 Material3，现有 tokens 间距 4/8/12/16/24/32、圆角 8/12/16/20，主色浅色 #D9772B、深色 #FFA366；不假设全项目已使用统一 tokens，M0 需统计硬编码、重复组件、重绘和大面积背景。

## 4. 设计系统提案（M0/M1 样板确定最终值）

| 项目 | 候选规格与验收 |
| --- | --- |
| 色彩 | 保留品牌橙，基础面板使用清淡中性色、深色分级背景。语义成功/警告/错误使用现有 HayPetSemantic；颜色不可成为唯一状态信号。文本对比度普通文字 ≥4.5:1、大字 ≥3:1；禁用文字依语义区分。 |
| 间距 | 保留现有 spacing scale；建议页面 16dp、卡片间 12dp、组内 8–12dp、卡内 16dp；对齐同一栅格，避免边框套边框及冗余留白。窄屏按内容换行，而非强制固定高度。 |
| 连续圆角 | 先基于现有 Flutter 圆角/可复用 ShapeBorder 实现接近 Miuix 的连续轮廓。卡片 16–20dp、普通控制 12–16dp、焦点/标签胶囊；由 M1 真机截图确定，不为追求几何近似引入未经验证的 GPU shader。 |
| 字体 | 系统字体，中文与英文实测；页标题建议 22–28sp，组标题 15–17sp，正文 14–16sp，次要 12–13sp。文本缩放 1.0/1.3/2.0 下不截断关键操作。保留日期、单位及无障碍读法。 |
| Surface | 页面背景、卡片、浮层三个主要层次；浅色弱阴影，深色优先色阶。只在视觉确有需要时加模糊/玻璃；低性能设备、Web/禁动设置使用不透明回退，禁止全页面持续滤镜。 |
| 交互 | Touch target ≥48dp，鼠标 hover、键盘 Tab/Enter、焦点可见、返回/Escape、屏幕阅读器名称及状态；长按与滑动不阻塞已有操作。普通过渡候选 120–220ms、弹层 180–280ms，遵守减少动态效果。 |
| 适配 | 320/390/768/1280 CSS logical px，系统安全区、软键盘、大字体、中英文。无导航遮挡、水平溢出；宽屏不无限拉宽表单。 |

## 5. 组件合同

优先从现有组件提炼，再按必要增加纯展示组件（命名保持 HayPet，避免误导为官方 Miuix 包）。

| 组件族 | 要求 |
| --- | --- |
| 页面壳/导航 | 标题/返回/右侧动作、底部导航和中央新增、宽屏布局；Tab 切换不重建数据会话、保留状态。 |
| 分组卡/列表 | 同组第一/中间/最后圆角、可选分隔线；leading icon、标题/副标题/trailing value 或 switch；长文可换行。危险、禁用、加载、错误分别呈现。 |
| 按钮/选择/开关 | 主/次/弱/危险、pressed/disabled/loading/focus，统一键盘、点击防重入与无障碍。保留 onChanged/onPressed 契约。 |
| 输入/表单 | 单行/多行、数字、标签、搜索、日期/时间、附件，清空/校验/错误；现有 controller/focus、提交及格式化逻辑不变。 |
| 弹层 | OverlayDialog、bottom sheet、菜单、选择器等的 Flutter 对应样式。滚动、键盘、焦点恢复、取消/确认/遮罩与原有语义一致；不把所有表单改成弹窗。 |
| 状态/反馈 | 空、加载、离线、失败、重试、权限拒绝、同步进行/待同步、成功反馈；不掩盖服务异常。 |
| 视觉样板 | 先新增开发用 widget gallery 或 demo route（非生产入口、无正式账号数据）；覆盖每种组件状态、双主题和文字缩放。真实页面接受另行按同账号证据判定。 |

## 6. 执行里程碑（进度只在 PLAN 登记）

| 里程碑 | 工作 | 退出门槛 |
| --- | --- | --- |
| M0 基线调查 | 固定 upstream commit/演示；记录 24 个当前 screen Dart 文件对应可达场景（以实际路由矩阵复核）、共享组件/hardcoded 样式清单，保留旧版截图、运行时/功能基线；隔离开发数据库、检查 Windows Bash 脚本的 .venv/bin、mktemp、进程/路径假设，按既有 canonical runner 作 Windows 适配，不另起重复测试框架。 | 参考 commit/路径可追溯；可重现旧 UI/同账号样板和当前静态/功能测试；脚本平台边界明确。 |
| M1 设计基础 | ThemeData/ColorScheme/tokens 与通用组件，建立可观察样板，保留品牌、亮暗、系统模式与现有语义。 | 组件状态测试与视觉矩阵通过；主题实际切换且不动数据；用户确认新的设计方向，才扩大页面覆盖。 |
| M2 设置页、首页、导航 | 设置分组及 subpage shell；首页、导航、头像和待办/统计组。 | 真实同账号设置持久化、重登、Web 对照；首页/设置完整滚动、键盘/焦点、窄屏图及实际操作，保留旧壳行为。 |
| M3 主业务 | 明细、记录新增/编辑、标签分类、体重读写、日期/附件、打卡、档案；优先解决用户可见高频流程。 | Web 与 Flutter 同账号双向 CRUD、kg/lb/g、日期/时区、标签、备选状态、删除确认，字段级矩阵通过。 |
| M4 其余专项 | 洞察/年报、照片、网课/计时、AI、认证及全部设置子页；保持专属组件、媒体交互和恢复/权限门禁。 | 所有可达页面按角色实际遍历；关键操作、滚动、媒体真实字节/离线行为及原生入口按能力验证。 |
| M5 全量回归与收尾 | 全量 Flutter/Web/backend 适用回归、双端真实账号旅程、Android 模拟器测试、旧库升级/离线恢复，Mac iOS 可用时验收；删除仅此改造引入的冗余兼容组件，更新证据和 feature contract。 | 无未解释失败/新增跳过/关键功能退化；完整证据并写明真机和 iOS 未检项。不擅自发版或部署。 |

## 7. 验收与测试矩阵

遵循 [haypet-check](../../../skills/haypet-check/SKILL.md)、[平台测试](../TESTING_PLATFORMS.md)、[开发规范](../../development-standards.md)。

### A. 每批最小自动验证
- `dart format`（仅修改的 Dart 文件）、`flutter analyze`、针对改动的 widget/contract 测试、`git diff --check`。既有测试的失败先复现并分类；不得删除断言、降低覆盖或把真实失败解释为误报。
- 壳/设置定向：`flutter/test/home_shell_contract_test.dart`、`settings_navigation_test.dart`、`settings_field_widgets_test.dart`、`widget_test.dart`；业务批：`record_form_dialog_contract_test.dart`、`image_upload_widget_test.dart`、`media_video_player_test.dart` 等。M0 记录当前实际测试执行数，不用历史报告冒充此次通过。
- 视觉契约新增 deterministic widget/golden tests：锁定字体、设备像素比、尺寸/主题/语言、动画帧；golden 不是实际产品截图，也不能覆盖真实账号。
- `flutter pub get`、Windows 环境与 Flutter 原生 asset hook 的失败须检查实际退出状态和输出；全量沿用 `scripts/run-flutter-test.sh` 的失败判定策略；先适配 Windows 再声明等价全量通过。

### B. 浏览器与真实操作
| 维度 | 必须覆盖 |
| --- | --- |
| 端与账号 | Vue 5180、Flutter Web 5190、FastAPI 8080（隔离端口冲突时使用独立端口）；同一个新建测试后端/account user ID；游客、访客、真实账号与权限拒绝分开。Demo 仅视觉 fallback。 |
| 页面/状态 | 主页、明细、洞察、网课、设置、照片、档案、各类详情/二级页；normal/loading/empty/error/unauthorized；搜索、滚动、弹层、长文、键盘与焦点。 |
| 视觉 | 320/390/768/1280；浅/深/跟随系统、中英文、文本缩放 1.0/1.3/2.0。组件组合覆盖全矩阵；实际页面按风险组合覆盖，关键页至少窄屏双主题双语言及宽屏。检查所有截图、终态和有代表性的动画中间帧，记录实际覆盖而不夸大全排列。 |
| 功能 | 真实表单创建/编辑/删除、Web <-> Flutter 同 ID/值/单位/API 回读、刷新/重登、权限/账号切换、断网重连、选择和草稿不丢。 |
| 性能 | 同设备同数据比较 M0/M1/M5 的首帧、滚动帧和交互延迟；记录 p95/掉帧及内存，原则上无可复现 >10% 退化，超过时分析并修复或明确例外；低性能与禁动回退。 |

### C. 真实设备与全量
- Windows 已安装 Flutter、Android SDK/模拟器配置。先检查实际 `flutter doctor -v`、`flutter devices`、AVD 启动及 JDK/Gradle/权限，证据不足时只记工具存在。使用项目 `flutter/integration_test/app_navigation_test.dart`；新增真实登录、UI/同步、权限、离线恢复、后台音频等按对应产品契约验证，模拟器与真机分别记录。iOS 构建/验收保留 Mac，不能在 Windows 宣称通过。
- 项目现有 `smoke-sync-e2e.sh`、`smoke-authenticated-sync-journey.mjs`、`audit-web-pages.mjs` 是 canonical 证据链。Windows 用仓库 PowerShell 启动入口 `scripts/flutter-dev.ps1 -RealData`，后端使用 `server/.venv/Scripts/python.exe`，适配 canonical 脚本本身并保持隔离数据库/端口/清理语义；不拿 Git Bash 下意外跳过或 WSL 的不同 SDK 环境冒充 Windows 原生通过。
- 后端健康测试 5/5、Web typecheck、Flutter analyze 仅为 2026-12-27 Windows 迁移时已有基础证据；尚无本轮真实账号全栈、浏览器截图、Android/iOS 设备或完整回归结果。M0 重新记录环境与运行证据。

### D. 证据与回滚
- 每批使用独立运行 ID，记录 Git SHA/本地 diff、SDK、实际命令与退出码/通过/失败/跳过、backend origin、测试账号类别及同 ID 核验、主题/尺寸/语言/设备。不得存储密码、token 或个人真实数据。截图与 JSON 放 `output/playwright/`，结论放 `docs/verification/YYYY-MM-DD-...md`，更新对应 feature contract 与 PLAN。
- 一次只推进可复核组件族/页面；回滚仅撤销本批样式，保持数据库和同步队列不变，不覆盖用户其他本地修改。旧版对比图和实际失败证据保留；临时构建/缓存按既有清理规则处理。
- 完成定义：M0–M5 已按范围取得证据，所有被替换的 UI 组件的交互契约不降级，原有同步/权限/脱机与关键 UI 通过；未验收平台或真实设备能力明确写为待测，不标为已完成。P1–P7 的既有功能问题分开推进。


## 2026-12-28 共用控件补齐

本轮实际扫描：Flutter 原生 DropdownButton 1 处、DropdownButtonFormField 8 处，
PopupMenuButton 6、日期选择 7、时间选择 5、AlertDialog 29、BottomSheet 26、
SegmentedButton 7。下拉选择和操作菜单语义分离，不一律替换成同一模态。

- 共用主题已有开关、Chip、按钮、对话框和底部面板的颜色/形状；补齐
  单/复选、分段、菜单、日期、时间组件的统一语义色和圆角，保留 Flutter 可访问性及原有选择、取消交互。
- 新增 `miuix_shared_controls_test.dart`，覆盖配置角色及 390/320dp、明暗、1×/2×真实点击选择与确认。
  与既有按钮、设置分组矩阵合计 32/32 通过。
- 优先复用统一选择器；长品种/标签列表保留可搜索选择面板。短表单选择使用固定高度、居中高亮、滚动吸附的 wheel 弹层，确认/取消明确分离；预览滚动、点击或键盘移动不会立即改业务值。偏好设置的自定义 ListTile trigger 可显式 `wheel: true`；带 `child` 的紧凑周期工具栏默认保留一次点击的快速菜单，带 isAction 的菜单同样保留原语义。禁用项可见但不可确认、nullable 以 option 对象区分取消结果；不循环复制选项。保持触及区 ≥48dp、浅深主题、大字体、系统返回/键盘 Esc 及无障碍。禁止通过尺寸硬裁切或更改业务字段实现视觉对齐。
- 待统一选择器迁移及真机视觉复核完成，再认定本轮对齐完成。日期时间保留原生交互与本地化，不重造日历。

- 统一选择器迁移 9 个表单、3 个周期选择入口，源代码不再使用 DropdownButton/FormField。最终 12 文件 90/90 联合通过，实测浅/深档案与选中菜单；相册 6 个实际组件截图已核看，390dp 初始筛选 144dp，320dp 双倍字号 202dp。尚待真机验收。

## 2026-12-28 主题与导航个性化补充

保留品牌橙默认主题及原有账号同步 themeMode 字段。主题设置新增经对比度验证的
蓝、绿主色预设与贴底/悬浮、文字显示模式、选中胶囊开关和实时预览。客户端专属
外观数据使用已有账号作用域的本机偏好，不扩展服务器同步字段。中央新增入口与
四个主导航目的地的索引、业务状态不变；详细契约以 [settings.md](settings.md) 为准。


### 主导航手势补充（2026-12-28）

主导航支持主页、明细、洞察、相册四页相邻左右拖动，不循环，中央新增记录始终是动作而非分页，网课仍是独立附加页面。常驻 Offstage Stack 保持原各页滚动/筛选及挂载状态。系统手势边缘留出至少 24dp，竖滑、图表及内层控件优先。手势中两个实际 Tab 同宽同速平移，拖拽进度为净位移与可用宽度之比，取消回弹；点击可直接平移到非相邻目标，同一控制器的过渡最长 260ms，并遵从减少动画设置。实体与组件测试必须区分。

### 页面切换动效与返回方式（2026-12-28）

- 主题设置的底部导航仅三项开关：悬浮胶囊、显示文字、选中胶囊；旧 selected-only 标签偏好按文字开启迁移，不改变账户或云端设置。 外观模式为跟随系统及深色模式两个开关，系统模式时深色开关显示有效亮暗但不可操作；色盘七色固定单行，普通宽度自适应、窄屏横向滚动保留48dp触控。
- 交互动效独立成组：页面切换动画支持平移过渡（默认）、跟随系统（可选）、减少动态效果（可选）。主页四个 Tab 及新增记录使用同一本机策略；保持两页连续跟手平移与原有取消、回弹、保活、编辑保护。
- Android Flutter AccessibilityBridge 读取系统 transition_animation_scale；为 0 时系统默认减少动效，即使 animator_duration_scale 为 1。默认平移采用保留动画时长的 controller；仍可显式选跟随系统或减少动态效果；绝不修改系统设置。
- 预测式返回开关切换 Android MaterialPageRoute 的预测式与普通 Zoom 过渡；不禁用 Android 全局返回手势、不改变其他平台、不影响 PopScope、退出确认及草稿保护。外观偏好仍采用现有设备/账号范围；演示模式只在本次会话有效。

- 主导航与子标签的手势分级：明细全部/体重/花费/事件、洞察体重/花费/事件按当前可达子标签优先认领横拖。到达首尾再向外拖动时才交给主导航；同次手势只切换一层，取消回弹。图表横向交互、记录行左滑删除、系统边缘返回及纵向滚动仍优先。子标签的顶部工具栏、日期/筛选栏及主导航固定，仅内容区在横拖和点击切换时执行短距离平移；保留单一实际内容树避免重复挂载 ScrollController/GlobalKey，主页面整宽双页平移保持原实现。
