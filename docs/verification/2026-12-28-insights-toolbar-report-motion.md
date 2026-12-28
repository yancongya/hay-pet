# 2026-12-28 洞察「最新」按钮与分享打印动效

- 分享左侧为「最新」而非刷新。原逻辑在全部时间禁用，或者已经处于最新周期时只 setState 而肉眼无变化。保留以当前洞察类型最新记录为优先、宠物其他记录为回退、没有任何记录为当前日期的规则。历史周期正常跳转；全部时间按下「最新」回到最新月份；已经在目标周期时短提示，说明操作结果，不制造额外数据读写。
- 分享仍使用同一 ReportPrintDialog 和现有 3.8 秒打印机/纸张/内容渐显动画；原 MediaQuery 系统减少动画判断忽略本机显式平移动效设置，且 AnimationController 默认可能自动缩短。改用共享 HayPetAppearance.tabMotionEnabled + AnimationBehavior.preserve：跟随系统时依系统偏好，明确选择平移时真实播放，明确减少动效时即时显示。打印动作完成前，尚不可见的导出/分享操作不允许提前点击。
- 继续沿用 372px 固定报告画布、原导出/图片保存流程、Pet/会话隔离和返回方式。没有更改报告统计、数据契约、网络或权限。

测试新文件 `flutter/test/insights_toolbar_report_test.dart`：实际洞察页点击最新、全部时间、无记录反馈，以及分享弹出报告在四种动效配置下开场/中间/结束纸张尺寸、按钮交互和固定导出画布。旧 report 12/12、旧洞察窄屏 5/5、新专项真实洞察页 6/6 全部通过（分别轮次）。初轮并行手势文件 cascade 编译错误由负责人修复；新测试曾使用错误标签“保存图片”，更正实际“下载图片/系统分享”定位并按真实时长推进帧后通过。三阶段打印画面已逐张查看。输出根目录 `output/qa-runtime/insights-toolbar-report-20261228/`，截图来自测试环境、不是手机实机。未操作用户手机、发布或推送。

最终日志：main-final-pass.log；旧报告见 main-first.log，旧洞察见 main-insights-retest.log。代表截图：insight-share-print-opening.png、middle.png、complete.png（完整文件同前缀）。
