---
name: haypet-check
description: Hay!Pet 全面功能检查技能。验证记录创建系统完整功能——包括表单、上传、分类、打卡、后端 API、Web 前端对齐。触发关键词:"检查项目"、"运行检查"、"验证记录功能"、"check records"。
---

# Hay!Pet 记录功能全面检查技能

## 用途

逐项验证记录功能完整性，防止遗漏。适用于：
- 完成某个 Phase 后验证实现完整性
- 提交前回归检查
- 修复 bug 后验证
- 跨端（Web vs Flutter）对齐检查

## 检查清单

### A. 记录表单核心功能 (RecordFormDialog / RecordForm.vue)

#### A1. 记录类型切换
- [ ] 3 个 Tab 标签: 体重 / 花费 / 事件
- [ ] 每个 Tab 有对应图标 (Scale / DollarSign / ClipboardList)
- [ ] 切换 Tab 时表单字段动态切换
- [ ] 编辑模式下 Tab 锁定不可切换
- [ ] 默认打开类型为 weight

#### A2. 体重表单 (Weight)
- [ ] 大号数字输入 (font-size: 28px, font-weight: 800, 居中)
- [ ] 精度 precision=1, 步进 step=0.1, 最小值 0
- [ ] 单位显示 (kg/g/lb 来自 setting)
- [ ] 提示文字: "记录体重"

#### A3. 花费表单 (Expense)
- [ ] 大号 ¥ 符号 (font-size: 28px, font-weight: 800, primary 色)
- [ ] 大号金额输入 (font-size: 28px, font-weight: 800, 居中)
- [ ] 精度 precision=2, 步进 step=1, 最小值 0
- [ ] 提示文字: "输入金额"
- [ ] 分类图标网格 (见 A5)

#### A4. 事件表单 (Event)
- [ ] 事件类型图标网格 (见 A5)
- [ ] 事件/打卡切换 toggle (ClipboardList / Repeat 图标)
- [ ] 开启打卡后显示循环设置:
  - [ ] 5 种循环选项: 无/每天/每周/每月/每年 (grid 布局)
  - [ ] 循环间隔数字输入 (min=1, max=365)
  - [ ] 间隔单位标签 (天/周/月/年)
  - [ ] 提醒时间选择器 (HH:mm)
- [ ] 未开启打卡时不显示循环设置

#### A5. 分类图标网格 (Category Grid)
- [ ] 圆形图标 (52x52px)
- [ ] 选中态: ring (box-shadow 0 0 0 2px color) + tinted 背景 (color + 18 透明度)
- [ ] 4 列网格 (桌面端) / 3 列网格 (移动端)
- [ ] 默认 6 个花费分类: food, medical, grooming, toys, supplies, other
- [ ] 默认 6 个事件类型: vaccination, checkup, deworming, illness, surgery, other
- [ ] 每个分类有对应 Lucide 图标 + 颜色
- [ ] "+ 自定义" 按钮 (虚线边框圆形)
- [ ] 自定义分类对话框:
  - [ ] 名称输入 (maxlength=10)
  - [ ] 图标选择器 (28 个 Lucide 图标 × 7 列网格)
  - [ ] 选中图标高亮 (ring + primary color)
  - [ ] 自动分配颜色 (10 色循环)
  - [ ] 保存到 localStorage (Web) / SharedPreferences (Flutter)
- [ ] 自定义分类出现在对应类型的网格中

#### A6. 图片上传 (Image Upload)
- [ ] 上传按钮: 80x80px 虚线边框方块
- [ ] 上传格式: image/* (可选 video/*)
- [ ] 图片大小限制: maxRecordPhotoSize (默认 5MB)
- [ ] 视频大小限制: maxVideoSize (默认 50MB)
- [ ] 多文件支持 (maxCount=3)
- [ ] 文件计数限制提示
- [ ] 缩略图网格 (80x80px)
- [ ] 悬停显示操作: 查看 (Eye) + 删除 (Trash2)
- [ ] 删除确认对话框
- [ ] 全屏预览 overlay (图片或视频)
- [ ] 视频预览带 controls + autoplay
- [ ] 提示文字: "共可上传 {max} 张"

#### A7. 日期时间选择
- [ ] 格式: YYYY-MM-DDTHH:mm
- [ ] 默认值: 当前本地时间
- [ ] 可选清除

#### A8. 备注输入
- [ ] TextArea (2 行)
- [ ] 可选 placeholder

#### A9. 表单验证
- [ ] 日期必选 → warning "选择日期时间"
- [ ] 体重类型: weight > 0 → warning "无效体重"
- [ ] 花费类型: amount > 0 + category 必选 → warning
- [ ] 事件类型: eventType 必选 + 打卡时 recurrence ≠ none → warning

#### A10. 保存流程
- [ ] 构建 baseData: { date, notes, images }
- [ ] 体重: addRecord({ weight, unit })
- [ ] 花费: addRecord({ amount, category, description })
- [ ] 事件: addRecord({ record_type, description, event_category, recurrence_type, ... })
- [ ] 有图片时: photosStore.syncFromRecord()
- [ ] 成功 message / 失败 message
- [ ] 编辑/新建区分标题和保存逻辑

### B. 编辑模式
- [ ] 从记录行点击打开编辑
- [ ] 预填所有字段
- [ ] 类型 Tab 锁定
- [ ] 标题变为 "编辑记录"
- [ ] 保存调用 updateRecord 而非 addRecord

### B2. Flutter 明细列表对齐
- [ ] 明细 tab 顶部使用主壳 Header，不再另起 Web 风格多层页面壳
- [ ] 控制区固定为一行周期导航 + 一行类型/视图控制，避免多行筛选堆叠
- [ ] 列表模式展示全量混合 timeline，可连续滚动跨月/跨季/跨年
- [ ] 月/季/年标签随当前可见日期分组更新，不作为列表硬过滤
- [ ] 周期左右按钮在列表模式跳转到对应日期分组
- [ ] 类型、搜索、系统日志筛选不会破坏跨周期连续滚动
- [ ] 日历模式按月显示记录点位，并展示选中日期记录
- [ ] 点击记录行进入对应编辑页

### C. 打卡系统

#### C1. 打卡任务创建
- [ ] isCheckinTask = true 时创建 checkin_task
- [ ] 初始化: total_checkins=0, missed_count=0, streak=0
- [ ] next_due_date = 当天

#### C2. 打卡执行
- [ ] completeCheckin(taskId) 流程:
  - [ ] 创建 checkin_record (description + "第N次打卡")
  - [ ] 判断是否补卡 (today > next_due_date)
  - [ ] total_checkins +1
  - [ ] missed_count 调整 (补卡时 -1)
  - [ ] streak +1
  - [ ] last_checkin_date = today
  - [ ] next_due_date = calculateNextDue()

#### C3. 倒计时显示
- [ ] getCountdown(task): 返回到期/逾期天数
- [ ] pendingTasks: 当天及之前到期
- [ ] upcomingTasks: 未来 7 天到期
- [ ] 列表显示: 未到期/已逾期/已完成

#### C4. 循环计算
- [ ] daily: +interval 天
- [ ] weekly: +7*interval 天
- [ ] monthly: +interval 月
- [ ] yearly: +interval 年

### D. Flutter Repository 层

#### D1. Expense Repository
- [ ] ExpenseRepository 抽象接口 (5 方法)
- [ ] InMemoryExpenseRepository
- [ ] DriftExpenseRepository (expense_rows 表)
- [ ] ApiExpenseRepository (HTTP CRUD)
- [ ] SyncingExpenseRepository (sync wrapper)
- [ ] Repository Provider (web/io 注入)

#### D2. Event Repository
- [ ] EventRepository 抽象接口 (5 方法)
- [ ] InMemoryEventRepository
- [ ] DriftEventRepository (event_rows 表)
- [ ] ApiEventRepository (HTTP CRUD)
- [ ] SyncingEventRepository (sync wrapper)
- [ ] Repository Provider (web/io 注入)

#### D3. Riverpod Providers
- [ ] expenseRepositoryProvider
- [ ] eventRepositoryProvider
- [ ] expenseStateProvider (ExpenseState + ExpenseNotifier)
- [ ] eventStateProvider (EventState + EventNotifier)
- [ ] recordFormProvider (RecordFormState — 全局表单对话框状态)

#### D4. Provider 功能
- [ ] ExpenseState: records list, loading, error
- [ ] ExpenseNotifier: addRecord, updateRecord, deleteRecord, fetchRecords
- [ ] Expense 统计: totalAmount, byCategory, averageAmount
- [ ] EventState: records list, loading, error
- [ ] EventNotifier: addRecord, updateRecord, deleteRecord, fetchRecords
- [ ] Event 统计: byType, getTypeLabel, getTypeColor, getTypeIcon
- [ ] Event 打卡: checkinTasks, pendingTasks, upcomingTasks
- [ ] Event 打卡方法: completeCheckin, createCheckinTask, getCountdown, calculateNextDue
- [ ] RecordFormState: isOpen, defaultType, editRecord, openForm, openEdit, closeForm

### E. 数据模型对齐

#### E1. ExpenseRecord
- [ ] id, petId, amount, category, date
- [ ] notes?, images[], createdAt, updatedAt
- [ ] copyWith, fromJson
- [ ] ExpenseDraft: amount, category, date, notes?, images[]

#### E2. EventRecord
- [ ] id, petId, recordType, description, date
- [ ] notes?, images[], eventCategory, recurrenceType
- [ ] recurrenceInterval, reminderTime?, totalCheckins, missedCount, streak
- [ ] lastCheckinDate?, parentTaskId?, checkinDate?, nextDueDate?
- [ ] createdAt, updatedAt
- [ ] copyWith, fromJson
- [ ] isCheckinTask, isCheckinRecord, isSystem, isRecurring getters
- [ ] EventDraft: 完整字段 + toApiJson

#### E3. RecordType (Flutter)
- [ ] enum RecordType { weight, expense, event }

### F. 后端 API

#### F1. Expense Endpoints
- [ ] GET /api/v1/pets/{pet_id}/expenses
- [ ] POST /api/v1/pets/{pet_id}/expenses
- [ ] GET /api/v1/pets/{pet_id}/expenses/{id}
- [ ] PUT /api/v1/pets/{pet_id}/expenses/{id}
- [ ] DELETE /api/v1/pets/{pet_id}/expenses/{id}

#### F2. Event Endpoints
- [ ] GET /api/v1/pets/{pet_id}/events
- [ ] POST /api/v1/pets/{pet_id}/events
- [ ] GET /api/v1/pets/{pet_id}/events/{id}
- [ ] PUT /api/v1/pets/{pet_id}/events/{id}
- [ ] DELETE /api/v1/pets/{pet_id}/events/{id}

#### F3. Backend Bug Fixes
- [ ] models/__init__.py 包含 EventRecord
- [ ] export.py 使用正确 pet_id (非 current_user.id)

### G. 导航集成

#### G1. 底部栏记录按钮
- [ ] 底部栏中心 "+" 按钮 → 打开 RecordFormDialog
- [ ] 默认打开体重 Tab
- [ ] 无宠物时先弹出宠物选择器
- [ ] 替换旧的 _openWeightComposer / QuickWeightSheet

#### G2. 记录行编辑
- [ ] 记录行 (RecordTile) 点击 → 打开 RecordFormDialog 编辑模式
- [ ] 预填 + 锁定类型

#### G3. 相册同步
- [ ] 保存记录时如果有图片 → 自动 syncFromRecord
- [ ] 图片自动打标签 (体重记录/花费记录/事件记录)
- [ ] 医疗相关分类额外加 "医疗" 标签

### H. 运行时验证

- [ ] npm run typecheck (Web) 通过
- [ ] flutter analyze (Flutter) 通过
- [ ] flutter run (Web/移动端) 无渲染错误
- [ ] 体重记录完整流程: 打开 → 输入 → 保存 → 列表显示
- [ ] 花费记录完整流程: 打开 → 选择分类 → 输入金额 → 保存 → 列表显示
- [ ] 事件记录完整流程: 打开 → 选择类型 → 开启打卡 → 设置循环 → 保存 → 列表显示
- [ ] 图片上传完整流程: 选择文件 → 预览 → 删除 → 保存后出现在相册
- [ ] 打卡完整流程: 创建打卡任务 → 打卡 → 统计更新 → 倒计时显示
- [ ] 自定义分类: 添加 → 显示在网格 → 持久化 (刷新后还在)

## 使用方法

```bash
# Flutter 端
cd flutter && flutter analyze

# Web 端
cd frontend && npm run typecheck

# 后端
cd server && python -c "from src.main import app; print('[OK]')"
```

运行此 skill 时，逐项检查清单，标记 [x] 已完成、[ ] 未完成、[-] 不适用。
每次完成一个 Phase 后运行此清单验证。
