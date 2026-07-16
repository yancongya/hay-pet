---
name: haypet-check
description: Hay!Pet 全应用验收技能。凡是用户要求检查、测试、验收、确认完成、跨端对齐、回归、提交前验证，或声称 Web/Flutter/后端功能已经完整时都必须使用。强制区分代码实现、自动化通过、真实账号验证、视觉验证和设备验证；覆盖页面逐字段契约、真实账号 Web/Flutter 互通以及记录专项流程，禁止用 mock、单元测试或接口可用代替完整验收。
---

# Hay!Pet 全应用功能验收技能

## 用途

验证用户实际能看到和操作的结果，防止“测试通过但页面字段错误”。适用于：
- 完成某个 Phase 后验证实现完整性
- 提交前回归检查
- 修复 bug 后验证
- 跨端（Web vs Flutter）对齐检查
- 对任何页面或全应用进行完整性自检
- 回答“是否已经实现/完善/测试通过”

## 不可跳过的验收门禁

### 1. 先定义验收范围

列出本次涉及的页面、用户动作、后端实体和客户端。不得只根据改动文件推断范围；同时检查数据的生产端和消费端。

页面至少按需覆盖：首页、档案、明细、新建记录、洞察、相册、网课、设置及其二/三级页面、AI、报告。

### 2. 建立逐字段契约矩阵

对于每个被检查的实体，先写出下表再判断完成：

| 页面/组件 | 展示或编辑字段 | 后端字段/API | Web 来源 | Flutter 来源/缓存 | 新增 | 编辑 | 刷新 | 重登 | 跨端 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 示例：宠物档案 | 头像 | `avatar_url` | `PetAvatar` | shared `PetAvatar` + Drift | - | [ ] | [ ] | [ ] | [ ] |

逐字段检查至少包括：

- 原始值、显示文案和本地化是否一致，禁止直接显示英文枚举值。
- 头像、媒体和默认资源是否使用同一个 URL/path resolver。
- 日期、单位、分类、标签、排序、启用状态是否来自统一配置或稳定 ID。
- 首页摘要与详情页是否读取同一业务字段，禁止从备注、创建时间或 mock 数据推导替代值。
- nullable、空数组、删除和部分更新是否不会覆盖其他字段。

### 3. 真实账号双端验收

默认遵循 `docs/development-standards.md`：

1. 确认 Web、Flutter 指向同一后端，并记录两端认证 user ID。
2. 使用 API 创建足量且可辨认的真实数据，不直接编辑数据库。
3. Web 执行新增或编辑，Flutter 刷新/同步后逐字段核对。
4. Flutter 执行新增或编辑，Web 刷新/同步后逐字段核对。
5. 两端都执行刷新、退出重登；缓存不得掩盖远端错误。
6. 直接查询 API 作为第三方证据，区分 UI 错误与后端错误。

只验证 API 或同步协议不能写成“Web/Flutter 已互通”。只验证一端不能写成“跨端通过”。

### 4. 交互与视觉检查

自动化测试不能发现所有布局和语义问题。对改动页面至少检查：

- 页面正常、加载、空、错误、无权限状态。
- 明暗主题；窄屏手机和常见桌面宽度。
- 点击、长按、滑动、返回、弹窗、日期/时间选择、上传和删除确认。
- 无 overflow、遮挡、固定黑色文本、不可点击区域或错误跳转。
- 动态内容不会改变固定控件尺寸；长文本、空标签和缺失头像有 fallback。
- Flutter Web 仅作浏览器 smoke；原生能力必须标记设备验证状态。

必要时用 Playwright/browser 截图核对 Web；Flutter 使用 widget test 加实际预览。截图本身只能证明可见状态，不能证明保存和同步。

### 5. 自动化覆盖要求

修复一次人工发现的遗漏时，优先增加能阻止复发的契约测试，而不是只改 UI：

- 后端：schema、权限、PATCH/partial update、业务表落库、同步 push/pull。
- Web：API 类型、store/composable、组件最终显示和保存请求。
- Flutter：JSON、repository/Drift、provider、组件最终文本与交互。
- 跨端：同一 fixture 在 Web 和 Flutter 的字段映射必须一致。

测试名称应描述业务契约，避免硬编码容易过期的实现版本，除非迁移版本本身就是测试目标。

## 结论分级

最终报告必须逐项使用以下状态，不能合并为一句“全部测试通过”：

| 状态 | 含义 |
| --- | --- |
| 已实现 | 代码路径存在且已审查 |
| 自动化通过 | 对应测试命令通过，仅证明覆盖范围 |
| 真实账号通过 | 已使用真实后端账号验证持久化 |
| 跨端通过 | 相同 user ID 在两端执行并核对 |
| 视觉通过 | 已在声明的主题和 viewport 检查 |
| 设备通过 | 已在真实 Android/iOS 验证 |
| 未验证 | 本轮没有证据，必须明确列出 |
| 失败/阻塞 | 给出复现路径和原因 |

禁止以下等价替换：

- `flutter analyze` 通过 != Flutter 页面功能完整。
- 单元测试通过 != 真实账号通过。
- API 返回 200 != UI 显示、保存或同步正确。
- Web 与 Flutter 使用同一后端 != 使用同一账号或已经互通。
- demo/mock 截图正常 != 功能验收通过。

## 全应用页面检查

对本次范围内的每个页面至少执行：进入、读取、创建、编辑、删除（适用时）、刷新、重登、跨端核对。首页和详情页必须共享数据语义；设置入口必须进入真实功能页，不能以占位入口计为实现。

## 记录专项检查清单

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
  - [ ] 账号私有分类/标签通过后端 `user_tags` 和同步契约持久化；系统 taxonomy 由 Web 配置中心管理、Flutter 只读同步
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

- [ ] 后端 focused/full pytest 通过
- [ ] npm run typecheck (Web) 通过
- [ ] npm run test:run (Web) 通过
- [ ] flutter analyze (Flutter) 通过
- [ ] flutter test (Flutter) 通过
- [ ] git diff --check 通过
- [ ] flutter run (Web/移动端) 无渲染错误
- [ ] 体重记录完整流程: 打开 → 输入 → 保存 → 列表显示
- [ ] 花费记录完整流程: 打开 → 选择分类 → 输入金额 → 保存 → 列表显示
- [ ] 事件记录完整流程: 打开 → 选择类型 → 开启打卡 → 设置循环 → 保存 → 列表显示
- [ ] 图片上传完整流程: 选择文件 → 预览 → 删除 → 保存后出现在相册
- [ ] 打卡完整流程: 创建打卡任务 → 打卡 → 统计更新 → 倒计时显示
- [ ] 自定义分类: 添加 → 显示在网格 → 持久化 (刷新后还在)

## 执行命令基线

```bash
# Flutter 端
cd flutter && flutter analyze

# Web 端
cd frontend && npm run typecheck && npm run test:run && npm run build

# 后端
cd server && PYTHONPATH=. .venv/bin/python -m pytest -q

# 仓库根目录
git diff --check
```

## 强制报告格式

```markdown
## 验收范围
- 页面/实体/客户端：...

## 证据
- 自动化：命令 + 结果
- 真实账号：账号类别、user ID、数据建立方式
- 跨端：操作端、观察端、字段结果
- 视觉：viewport、主题、截图/观察结果

## 状态
- 已实现：...
- 自动化通过：...
- 真实账号通过：...
- 跨端通过：...
- 视觉通过：...
- 设备通过：...
- 未验证：...
- 失败/阻塞：...
```

运行此 skill 时逐项标记 `[x]` 已完成、`[ ]` 未完成、`[-]` 不适用。任何未执行项都必须进入“未验证”，不能因其他测试通过而省略。
