# P0+P1 基础设施与组件体系修复计划

**Goal:** 建立设计 Token 体系、标准 i18n 系统、提取公共组件、消除重复代码、拆分大文件

---

## Phase A: 设计 Token 体系

### Task 1: 创建 HayPetTokens 语义化 Token

**文件:** `flutter/lib/theme/tokens.dart` (新建)

包含:
- `HayPetSpacing` — 间距常量 (xs=4, sm=8, md=12, lg=16, xl=24, xxl=32)
- `HayPetRadius` — 圆角常量 (sm=8, md=12, lg=16, xl=20, full=999)
- `HayPetTextStyles` — 语义化文字样式 (title/body/label/caption)
- `HayPetShadows` — 阴影定义 (card, elevated)
- `HayPetSemantic` — 语义色 (success/warning/error/info 的亮暗两套)

### Task 2: 将现有 HayPetColors 集成到 Token 体系

**文件:** `flutter/lib/theme/theme.dart` (修改)

将 HayPetColors 保留为向后兼容别名，新代码使用 HayPetTokens。

### Task 3: 全局替换魔法数字

搜索所有 `SizedBox(height:` / `BorderRadius.circular(` / `EdgeInsets` 中的硬编码数字，替换为 Token 引用。

---

## Phase B: 国际化系统

### Task 4: 创建 ARB 文件 + gen-l10n 配置

**文件:**
- `flutter/lib/l10n/app_zh.arb` — 中文
- `flutter/lib/l10n/app_en.arb` — 英文
- `flutter/l10n.yaml` — gen-l10n 配置
- `flutter/pubspec.yaml` — 添加 generate: true

### Task 5: 迁移硬编码字符串到 ARB

逐个文件迁移:
- `home_screen.dart` (~35 个字符串)
- `pet_profile_screen.dart` (~32 个字符串)
- `details_screen.dart` (~11 个字符串)
- `weight_screen.dart` (~0 中文，需统一为中文 ARB key)

### Task 6: 接入 AppLocalizations

**文件:** `flutter/lib/app.dart` — 添加 localizationDelegates + supportedLocales
**文件:** `flutter/lib/app.dart` — locale 改为跟随系统

---

## Phase C: 公共组件提取

### Task 7: 提取 PetAvatar 组件

**文件:** `flutter/lib/widgets/common/pet_avatar.dart` (新建)

合并 3 处重复的 `_PetAvatar` 实现。

### Task 8: 提取 AppEmpty 空状态组件

**文件:** `flutter/lib/widgets/common/app_empty.dart` (新建)

统一空状态样式。

### Task 9: 提取 SectionCard 分区卡片

**文件:** `flutter/lib/widgets/common/section_card.dart` (新建)

### Task 10: 提取 Skeleton 加载骨架

**文件:** `flutter/lib/widgets/common/skeleton.dart` (新建)

### Task 11: 消除 _StatCard 重复

将 `home_screen.dart` 和 `pet_profile_screen.dart` 中的私有 `_StatCard` 替换为共享 `widgets/stat_card.dart`。

---

## Phase D: 文件拆分

### Task 12: 拆分 home_screen.dart

将 962 行拆为:
- `home_screen.dart` — 主壳层（导航 + FAB）
- `widgets/dashboard_page.dart` — 仪表盘页面
- `widgets/shell_header.dart` — 顶部导航栏
- `widgets/quick_weight_sheet.dart` — 快速体重记录表单
- `widgets/pet_picker_tile.dart` — 宠物选择列表项

### Task 13: 重构各屏幕使用公共组件

将 `pet_profile_screen.dart` / `details_screen.dart` / `weight_screen.dart` 中的重复组件替换为共享组件。
