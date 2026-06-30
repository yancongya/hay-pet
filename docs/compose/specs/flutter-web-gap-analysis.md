# Flutter vs Web 概览页差距清单

生成时间: 2026-06-30

## 概览页 (HomeView)

### 已对齐
- WelcomeBanner（渐变/封面图）
- ProfileCard（72px头像+性别标签+描述+箭头）
- StatCard（横排+change badge+水印装饰）
- HayPetBottomBar（浮动胶囊+中间记录按钮）

### 未对齐
1. 最近事件只显示体重记录，应合并体重+花费+事件（需 expense/event provider）
2. 待办事项组件 PendingTaskTile 已创建但未接入 DashboardPage
3. 统计卡片点击应跳转到明细页对应类型筛选

## 明细页 (DetailsView) — 缺失全部核心功能

1. 类型筛选按钮（体重/花费/事件切换）
2. TimeScopeSelector（月/季/年/全部 + 前后月份导航）
3. 搜索栏（展开收起 + debounce 搜索 + 清除按钮）
4. 系统日志开关（Eye/EyeOff 切换）
5. 待办任务区域（倒计时+打卡按钮，仅事件筛选时显示）
6. 日期分组记录列表（日历图标+日期标题+记录行）
7. RecordRow 缺编辑/删除操作和图片显示
8. 无限滚动（pageSize=30 + sentinel）
9. 统计卡片（按当前月份计算的体重/花费/事件数量）
10. 空状态区分搜索无结果 vs 无记录

## 前置依赖

以上功能需要以下 provider 尚未创建:
- expenseStateProvider (Drift 表已建，repo 已有，缺 Riverpod provider)
- eventStateProvider (同上)
- settingsStateProvider (体重单位等)
