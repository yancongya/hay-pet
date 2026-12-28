---
name: haypet-flutter
description: HeyPet Flutter 页面、Riverpod、repository、Drift 和原生适配实现规范；用于客户端开发，不替代跨端验收。
---

# HeyPet Flutter Implementation

## 按任务读取

- 数据来源、模式和账号隔离：`docs/flutter/DATA_CONTRACT.md`
- 功能迁移流程：`docs/flutter/DEVELOPMENT_GUIDE.md`
- 现有组件/参考定位：`docs/flutter/COMPONENT_MAP.md`
- 记录、洞察、设置、相册、网课、标签、原生：
  `docs/flutter/features/<feature>.md`
- 测试平台和可用命令：`docs/flutter/TESTING_PLATFORMS.md`、
  `scripts/README.md`

只加载当前功能相关文档。BeeCount 作为结构/交互参考；用
`skills/beecount-align/SKILL.md` 定位真实存在的文件，不复制财务领域模型、
认证体系或同步后端。依赖版本以 `flutter/pubspec.yaml` 和 lockfile 为准。

## 修改顺序

1. 查明 Web 行为、后端字段和 Flutter repository/provider 的对应关系。
2. 更新已有功能契约；新功能需要时创建契约，不重建已有功能骨架。
   PowerShell 可用 `scripts/scaffold-flutter-feature.ps1`，不是所有平台的前置条件。
3. 复用共享 widget、主题、头像/media resolver、格式器和 provider。
4. 增加组件最终显示、交互和 repository 映射测试，再执行真实账号验证。

## 数据与状态

- 默认真实账号模式；显式 demo 是独立的临时交互沙盒。样例只播种一次，正常记录 CRUD 仅存当前会话内存，退出/重新进入恢复样例，不访问持久化访客/账号记录与同步队列。演示可验证自身隔离和交互，不能用 `demo-token` 代表后端游客账号或真实账号验收通过。
- Web 通过 API，原生通过既有 API/Drift/sync repository 链；
  widget 不自行构建 repository。API 客户端绑定创建它的账号 session，旧请求
  不得在等待期间读取新账号的 token；异步返回后复核 session 和 provider 生命周期。
- 混合记录列表、近期记录、附件关联和跨类型摘要使用
  `unifiedRecordsProvider`，不能各页面维护独立 mock timeline。首页最新体重取完整活动宠物记录，不受洞察/图表的查询范围限制。
- 新同步实体沿用稳定 ID、pending queue、cursor pull、幂等 apply、
  删除 tombstone 与账号隔离；不另造同步层。
- 单位、日期、种类标签、头像须与档案及配置来源一致。
  原始枚举值和格式化后的单位不能重复呈现。
- 未实现的入口或数据失败不能用假数据、静默 fallback 或“即将上线”掩盖。

## 组件与功能约束

- 主题集中在现有 Miuix 风格 ThemeData/ColorScheme，复用 Flutter 原生交互语义及当前移动壳层。
  不叠加 Web 式导航/卡片壳，也不逐屏复制样式常量。
- 记录编辑为全屏 editor：类型、分类、数值/描述、日期时间、备注、附件。
  体重没有分类，单位来自设置，日期/时间选择和错误提示必须本地化。
- 明细列表为连续时间线；可见日期驱动周期标签，周期按钮跳转日期组。
  日历模式才按月份过滤，搜索/类型过滤不得破坏跨月滚动。
- 洞察三类统计使用同一周期范围；派生计算放 provider/纯函数，不在每个
  widget 中重复计算。年报、三份海报和打印动画按当前功能契约完整保留。
- 表单短选择器复用 `HayPetSelect` 居中 wheel，固定 extent 吸附、邻项轻淡、确认才触发 onChanged、取消/系统返回不能触发回调。长列表保留搜索，compact toolbar/一次性 action 快捷菜单不强制二次确认；偏好设置可用 `wheel: true` 自定义 trigger。
- 设置优先使用已有分组行、开关、选项面板。登录归属云同步流程，
  同步动作、账号管理和设备管理不能都接到同一个占位面板。
- 头像、长文本、空数据、主题切换、窄屏和动画进退场须检查 overflow。
- 真机 Tab 硬切先核实 Android transition_animation_scale、Flutter disableAnimations 与本机外观偏好，不能仅凭热重载 code0 判定新版已生效。主题设置默认平移，保留显式跟随系统和减少动态效果；旧未标记系统默认迁移平移，显式减少动效保留；不得修改手机全局动画设置。底部导航使用三个二元开关，预测式返回只切换 Android 路由过渡，保持系统手势及草稿保护。
- DEV 热开发优先保留原 Flutter attach 会话；兼容的本机 AppearanceNotifier setter 和有默认 getter 的新 nullable bool 外观字段允许热载，初始化、非空字段/控制器、数据库、持久化或 native 改动仍保守校验。重新 attach 后的 attached 只表示连接，未证明当前源码已应用；必须实际热载并查看界面与异常日志。切勿仅为了修改监听逻辑而反复 detach，Android 调试日志滚动丢失服务地址时可能需要一次重新打开 DEV。
- 横滑路由需要在真实子Tab间按方向优先处理，首尾向外才交给主Tab；子Tab点击与拖动只平移下方内容，顶部筛选、日期工具栏和主导航原位不动；记录行删除、图表触控、系统边缘返回及竖滑优先。网课是 Navigator 子路由，隐藏主底栏并返回实际入口；Home 生命周期唯一播放器 runtime 保留定时播放与背景记录，账号/宠物切换须阻断旧媒体和旧视图。
- 视觉治理先检查实际可达页面及真实渲染；对照固定 Miuix 上游、项目现有组件，复用统一分段、筛选、搜索、选择器、开关和弹层，禁止仅凭控件类名批量替换。保留主次/危险/禁用语义、原业务、至少48dp触控区、系统返回与内层手势，320dp双倍字体和明暗模式真实验证。报告纸面独立，仅治理外部操作。

## 运行和验收

日常 macOS/Linux Flutter Web 使用 `flutter/README.md` 的
`flutter run -d web-server`；Windows 使用 `scripts/flutter-dev.ps1 -RealData`。
构建及复用遵循 `docs/development-standards.md` 的 Build and Cleanup：只在需要时构建；
旧构建必须有匹配源码、依赖与参数的证据才能复用，且仅证明本轮实际覆盖的浏览器行为。

运行 `dart format`、`flutter analyze`、共享
`scripts/run-flutter-test.sh` 和对应真实账号旅程。
完成前加载 `skills/haypet-check/SKILL.md`。
浏览器通过不能写成原生通过；权限、后台播放、闹钟、Drift 原生路径分别记录证据。

## Windows Android DEV 热重载（优先开发方式）

UI、布局、Dart 业务迭代使用已隔离的 `io.github.yancongya.heypet.dev`（HeyPet DEV），而不是反复构建正式签名 APK。明确设备/USB 调试授权后：

```powershell
pwsh -File scripts/flutter-dev.ps1 -Mode android -DeviceId DEVICE -Check
pwsh -File scripts/flutter-dev.ps1 -Mode android -DeviceId DEVICE
# 现有 DEV 前台调试实例还在运行时，断开后可重新连接而不安装：
pwsh -File scripts/flutter-dev.ps1 -Mode android -DeviceId DEVICE -Attach
```

保持交互进程存活，r 热重载、R 热重启；代理使用 `-Machine` 并从 Flutter 的 `app.start` 事件读取 appId，发送一行 JSON 数组请求 `[{"id":1,"method":"app.restart","params":{"appId":"ACTUAL_ID","fullRestart":false}}]`，核对响应 success/code 与实际截图。变化涉及原生代码、权限、插件、资源/生成配置时才重建 DEV；最终验收使用原正式签名 no-upload 候选。DEV 与正式版不同包名、存储空间、签名，不擅自覆盖或读取正式账号数据。不要把 debug 热重载当作 Shorebird 正式热补丁或一键发版。

- DEV 热开发须区分纯渲染变动与 State 初始化结构变动：新增 late controller、TickerProvider/mixin、provider 沙盒结构、数据库 schema 时，热重载不会重跑旧 State.initState；应一次热重启并先确认用户可接受临时会话重置。即使 machine result code=0，也要实际验证关键交互和检查后续 Flutter 异常日志（包括 LateInitializationError），不能把编译同步成功当作运行验收。

### 保存即同步（Android DEV）

已有 DEV 调试包且在手机前台时，用同一入口 `pwsh -File scripts/flutter-dev.ps1 -Mode android -DeviceId DEVICE -Attach -AutoReload`：监听手机开发代码的保存，稳定1.5秒后自动发送 machine 热重载，不安装、不中断页面。连接期间手动 r=热重载，R=明确热重启，d=detach（保留应用运行）。状态/controller/provider/数据库等结构变更不会自动重启；原生配置、依赖或资源变更不会自动构建。批量改代码并运行验收时可以临时创建 `output/qa-runtime/flutter-auto-reload.pause` 阻止自动同步，完成测试再移除。只有前台确认为独立 DEV 才动作。失败保留待同步差异，修正后再保存；不自动抢占/启动手机。
