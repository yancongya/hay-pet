# 2026-12-28 网课快捷入口与七色主题验收

- 网课开关由宠物档案迁入网课页面，仍按宠物及本地账号隔离。演示模式可临时操作，退出后重置。播放及记录不受影响。
- 主题增加七色圆点直接点选，兼容旧主题键。实际组件截图已人工查看，390 常规尺寸及 320 双倍字号的明暗布局通过。
- 七色 38/38 首轮及最终布局 8/8；网课 33/33 专项；统一 quick 228/228，完整 repo / Flutter 门禁 4038 通过、15 跳过、六个 Windows 权限受限测试在 Linux 原样 6/6 通过；最终 gate_passed=true、source_unchanged=true（14:00:30）。
- 实际 DEV 热重载成功 2,839ms、35/2495 libraries，进程保持 29617。正式版和 DEV 安装时间均不变，未重启、未重新安装或发布。尚未在本次实体机操作新色板或网课开关，图片为电脑 Flutter 实际组件渲染。
- 证据：`output/playwright/qa-lesson-accent-final-20261228-1358/qa-report.json`、`output/playwright/qa-lesson-accent-full-20261228-1357/qa-report.json`、`output/qa-runtime/accent-palette-20261228/`、`output/qa-runtime/lesson-shortcut-20261228/`、`output/qa-runtime/physical-dev-hot-restart-20261228-1340/lesson-accent-hot-reload.json`。
