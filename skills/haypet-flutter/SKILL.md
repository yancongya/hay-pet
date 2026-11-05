---
name: haypet-flutter
description: Hay!Pet Flutter 页面、Riverpod、repository、Drift 和原生适配实现规范；用于客户端开发，不替代跨端验收。
---

# Hay!Pet Flutter Implementation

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

- 默认真实账号模式，显式 demo 只用于视觉 fallback。
  不能用 `demo-token` 代表后端游客账号或验收通过。
- Web 通过 API，原生通过既有 API/Drift/sync repository 链；
  widget 不自行构建 repository。API 客户端绑定创建它的账号 session，旧请求
  不得在等待期间读取新账号的 token；异步返回后复核 session 和 provider 生命周期。
- 混合记录列表、近期记录、附件关联和跨类型摘要使用
  `unifiedRecordsProvider`，不能各页面维护独立 mock timeline。
- 新同步实体沿用稳定 ID、pending queue、cursor pull、幂等 apply、
  删除 tombstone 与账号隔离；不另造同步层。
- 单位、日期、种类标签、头像须与档案及配置来源一致。
  原始枚举值和格式化后的单位不能重复呈现。
- 未实现的入口或数据失败不能用假数据、静默 fallback 或“即将上线”掩盖。

## 组件与功能约束

- 主题集中在现有 ThemeData/ColorScheme，复用 MD3 控件及当前移动壳层。
  不叠加 Web 式导航/卡片壳，也不逐屏复制样式常量。
- 记录编辑为全屏 editor：类型、分类、数值/描述、日期时间、备注、附件。
  体重没有分类，单位来自设置，日期/时间选择和错误提示必须本地化。
- 明细列表为连续时间线；可见日期驱动周期标签，周期按钮跳转日期组。
  日历模式才按月份过滤，搜索/类型过滤不得破坏跨月滚动。
- 洞察三类统计使用同一周期范围；派生计算放 provider/纯函数，不在每个
  widget 中重复计算。年报、三份海报和打印动画按当前功能契约完整保留。
- 设置优先使用已有分组行、开关、选项面板。登录归属云同步流程，
  同步动作、账号管理和设备管理不能都接到同一个占位面板。
- 头像、长文本、空数据、主题切换、窄屏和动画进退场须检查 overflow。

## 运行和验收

日常 macOS/Linux Flutter Web 使用 `flutter/README.md` 的
`flutter run -d web-server`；Windows 使用 `scripts/flutter-dev.ps1 -RealData`。
构建及复用遵循 `docs/development-standards.md` 的 Build and Cleanup：只在需要时构建；
旧构建必须有匹配源码、依赖与参数的证据才能复用，且仅证明本轮实际覆盖的浏览器行为。

运行 `dart format`、`flutter analyze`、共享
`scripts/run-flutter-test.sh` 和对应真实账号旅程。
完成前加载 `skills/haypet-check/SKILL.md`。
浏览器通过不能写成原生通过；权限、后台播放、闹钟、Drift 原生路径分别记录证据。
