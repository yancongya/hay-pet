# Phase 16: 年度报告 - 执行计划

## 目标
实现 Hay!Pet 2.0 的 12 页沉浸式年度报告，对齐 BeeCount 的交互体验。

## 技术栈
- **框架**: Vue 3 + TypeScript
- **动画**: CSS Animations + requestAnimationFrame
- **图表**: 自定义 SVG/CSS 动画（非 ECharts）
- **海报**: html-to-image
- **样式**: CSS Variables + scoped CSS

---

## 任务分解

### Wave 1: 数据层 (优先级: P0)

#### 16.1 类型定义 (`frontend/src/utils/report/types.ts`)
```typescript
// 核心数据结构
interface AnnualReportData {
  year: number
  petId: string
  petName: string
  petAvatar: string
  hasSufficientData: boolean  // >= 20 笔才生成报告

  // 整体规模
  totalRecords: number
  totalWeights: number
  totalExpenses: number
  totalEvents: number
  totalPhotos: number
  totalDays: number
  recordingDays: number

  // 同比 (去年)
  prevYear: { totalRecords, totalExpenses, totalEvents }
  yoyRecordChange: number
  yoyExpenseChange: number

  // 月度分布
  monthlyData: MonthBucket[]
  peakMonth: number
  troughMonth: number

  // 花费分类
  topCategories: CategoryStat[]

  // 时段分布
  hourBuckets: HourBucket[]

  // 工作日/周末
  weekdayAvgExpense: number
  weekendAvgExpense: number
  weekendBoost: number

  // 极端时刻
  largestExpense: ExpenseRecord | null
  mostExpensiveDay: DayStat | null
  firstRecord: any | null

  // 习惯
  maxConsecutiveDays: number
  avgDailyExpense: number
  recordsPerWeekAvg: number

  // 成就
  achievements: Achievement[]
}
```

#### 16.2 数据聚合 (`frontend/src/utils/report/aggregate.ts`)
- 纯函数，离线计算
- 输入：今年 + 去年的记录
- 输出：AnnualReportData
- 复用 `utils/stats.ts` 的统计函数

#### 16.3 数据获取 (`frontend/src/utils/report/fetch.ts`)
- 从 stores 获取数据（demo 模式用 mock，真实模式用 API）
- 并行获取今年 + 去年数据
- 最小数据量：20 笔记录

#### 16.4 成就计算 (`frontend/src/utils/report/achievements.ts`)
- 复用现有 `utils/achievements.ts`
- 扩展年度报告专属成就

#### 16.5 洞察句生成 (`frontend/src/utils/report/insights.ts`)
- 纯规则引擎，根据数据生成洞察文本
- 每页一个洞察函数

---

### Wave 2: 动画组件 (优先级: P0)

#### 16.6 BigNumber 翻牌组件 (`frontend/src/components/report/BigNumber.vue`)
- requestAnimationFrame + easeOutCubic 数字滚动
- 支持前缀/后缀（¥、%、kg）
- 响应式字号

#### 16.7 AnimatedBar 横向条形图 (`frontend/src/components/report/AnimatedBar.vue`)
- width: 0→目标% 动画
- stagger 入场效果
- 颜色自定义

#### 16.8 ProgressDots 进度条 (`frontend/src/components/report/ProgressDots.vue`)
- 当前页 / 总页数
- width + opacity 状态切换

#### 16.9 InsightLine 洞察句 (`frontend/src/components/report/InsightLine.vue`)
- 逐字 stagger 动画
- blur 消散效果

#### 16.10 PageContainer 页面容器 (`frontend/src/components/report/PageContainer.vue`)
- 统一页面结构
- 入场/出场动画
- 视口触发 (IntersectionObserver)

---

### Wave 3: 12页组件 (优先级: P0)

#### 16.11 Page1Welcome (`frontend/src/components/report/Page1Welcome.vue`)
- 居中大字年份 + 副标题
- 宠物头像 + 名称
- 滚动提示动画

#### 16.12 Page2Overview (`frontend/src/components/report/Page2Overview.vue`)
- 2×2 Grid 展示 4 个核心指标
- BigNumber 组件：总笔数 / 记录天数 / 总花费 / 总事件
- 洞察句：满勤/普通模式

#### 16.13 Page3YoY (`frontend/src/components/report/Page3YoY.vue`)
- 双柱图：今年 vs 去年
- 指标：花费/事件/记录 同比变化
- 增减箭头动画

#### 16.14 Page4MonthlyTrend (`frontend/src/components/report/Page4MonthlyTrend.vue`)
- 12 个月柱状图
- 峰值月(金色) / 低谷月(蓝色) 高亮
- stagger 生长动画

#### 16.15 Page5Categories (`frontend/src/components/report/Page5Categories.vue`)
- Top 5 花费分类
- AnimatedBars 横向条形图
- emoji 映射 + 百分比

#### 16.16 Page6Hours (`frontend/src/components/report/Page6Hours.vue`)
- 4 列 Grid 卡片
- 时段：深夜/早晨/下午/傍晚
- PEAK 标签动画

#### 16.17 Page7Weekday (`frontend/src/components/report/Page7Weekday.vue`)
- 2 列对比卡片
- 工作日 vs 周末花费
- 倍数高亮

#### 16.18 Page8Extremes (`frontend/src/components/report/Page8Extremes.vue`)
- Timeline 时间轴卡片
- 最大花费 / 最贵一天 / 第一笔记录
- 卡片 stagger 入场

#### 16.19 Page9Habits (`frontend/src/components/report/Page9Habits.vue`)
- 火苗条动画
- 最长连续记录 / 日均花费 / 周均笔数
- BigNumber 组件

#### 16.20 Page10Tags (`frontend/src/components/report/Page10Tags.vue`)
- 标签词云
- Flex wrap 布局
- 字号按 count 比例

#### 16.21 Page11Achievements (`frontend/src/components/report/Page11Achievements.vue`)
- 2×3 Grid 成就卡片
- Rare 成就金色光晕
- 解锁/未解锁状态

#### 16.22 Page12Outro (`frontend/src/components/report/Page12Outro.vue`)
- 居中致谢 + 宠物头像
- 分享/重新开始/关闭按钮
- 中央光晕脉动

---

### Wave 4: 主容器 + 集成 (优先级: P1)

#### 16.23 AnnualReportView (`frontend/src/views/AnnualReportView.vue`)
- 12 页轮播容器
- 键盘/触摸/滚轮导航
- 进度条
- 页面切换动画

#### 16.24 海报生成 (`frontend/src/components/report/PosterDialog.vue`)
- html-to-image 生成
- 9:16 比例
- 下载功能

#### 16.25 路由 + 入口
- `/annual-report/:petId?year=2026` 路由
- HomeView 添加「年度报告」入口按钮
- 设置页添加入口

#### 16.26 i18n 翻译
- zh-CN + en 语言包
- 12 页文案 + 洞察句 + 成就描述

---

## 文件结构

```
frontend/src/
├── utils/report/
│   ├── types.ts           # 类型定义
│   ├── aggregate.ts       # 数据聚合
│   ├── fetch.ts           # 数据获取
│   ├── achievements.ts    # 成就计算
│   ├── insights.ts        # 洞察句
│   └── index.ts           # Barrel 导出
├── components/report/
│   ├── BigNumber.vue      # 翻牌数字
│   ├── AnimatedBar.vue    # 条形图
│   ├── ProgressDots.vue   # 进度条
│   ├── InsightLine.vue    # 洞察句
│   ├── PageContainer.vue  # 页面容器
│   ├── Page1Welcome.vue   # 欢迎页
│   ├── Page2Overview.vue  # 总览
│   ├── Page3YoY.vue       # 同比
│   ├── Page4MonthlyTrend.vue # 月度趋势
│   ├── Page5Categories.vue # 分类排行
│   ├── Page6Hours.vue     # 时段分布
│   ├── Page7Weekday.vue   # 工作日/周末
│   ├── Page8Extremes.vue  # 极端时刻
│   ├── Page9Habits.vue    # 习惯画像
│   ├── Page10Tags.vue     # 标签词云
│   ├── Page11Achievements.vue # 成就墙
│   ├── Page12Outro.vue    # 终幕
│   └── PosterDialog.vue   # 海报弹窗
└── views/
    └── AnnualReportView.vue # 主容器
```

---

## 动画策略

### 核心原则
1. **GPU 加速**: 只用 `transform` + `opacity`，不触发 layout
2. **视口触发**: IntersectionObserver，`once: true` 只播放一次
3. **Stagger 入场**: `delay: i * 0.12 + 0.2` 逐项入场
4. **缓动曲线**: `cubic-bezier(0.16, 1, 0.3, 1)` easeOutExpo

### 实现方式
- **CSS Animations**: 关键帧动画
- **requestAnimationFrame**: 数字滚动
- **Transition**: Vue 内置过渡

---

## 数据流

```
用户点击「年度报告」
    ↓
AnnualReportView 初始化
    ↓
fetchAnnualReportData(petId, year)
    ├── 从 stores 获取今年数据
    ├── 从 stores 获取去年数据
    └── aggregate() 聚合计算
    ↓
渲染 12 页组件
    ↓
IntersectionObserver 触发动画
```

---

## 最小数据量
- **阈值**: 20 笔记录
- **不足时**: 显示简化版报告 + 引导提示

---

## 依赖检查
- [x] `utils/stats.ts` - 统计函数
- [x] `utils/achievements.ts` - 成就系统
- [x] `stores/weight.ts` - 体重数据
- [x] `stores/expenses.ts` - 花费数据
- [x] `stores/events.ts` - 事件数据
- [x] `stores/photos.ts` - 照片数据
- [ ] `html-to-image` - 海报生成（需安装）

---

## 验证标准

1. **功能验证**
   - [ ] 12 页正确渲染
   - [ ] 数据聚合准确
   - [ ] 成就解锁正确
   - [ ] 海报生成成功

2. **动画验证**
   - [ ] BigNumber 翻牌流畅
   - [ ] 条形图生长动画
   - [ ] 页面切换动画
   - [ ] Stagger 入场效果

3. **响应式验证**
   - [ ] 桌面端 (>768px)
   - [ ] 移动端 (<768px)

4. **类型检查**
   - [ ] `npm run typecheck` 通过

---

## 预估工时
- Wave 1 (数据层): 2-3h
- Wave 2 (动画组件): 2-3h
- Wave 3 (12页组件): 4-6h
- Wave 4 (集成): 2-3h
- **总计**: 10-15h
