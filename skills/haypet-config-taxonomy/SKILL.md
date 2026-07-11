---
name: haypet-config-taxonomy
description: Hay!Pet 配置中心/分类标签治理技能。凡是修改 Web 统一配置管理、宠物类型/品种/颜色、事件类型、花费分类、相册标签、图标、颜色、排序，或让 Flutter 客户端同步这些配置时必须使用。触发词包括: 配置中心、标签管理、分类管理、事件类型、花费分类、相册标签、图标排序、Flutter 同步配置、taxonomy。
---

# Hay!Pet 配置中心 / Taxonomy 治理规范

## 目标

Hay!Pet 的分类、标签、图标、颜色、排序必须以 Web 配置中心为唯一管理入口。其他 Web 页面和 Flutter 客户端只读取配置，不再各自维护一份硬编码分类表。

这个 skill 适用于：

- 宠物类型、品种、颜色、年龄阶段、体重基准、月均花费、默认头像。
- 花费分类、事件类型、系统日志类型。
- 相册固定来源标签和用户自定义标签。
- 分类/标签的图标、颜色、排序、启用状态、别名迁移。
- Web 页面和 Flutter 客户端读取、缓存、fallback、同步这些配置。

## 核心原则

1. **Web 是管理后台**
   - 配置新增、编辑、排序、启用/禁用、导入/导出都在 Web 设置页完成。
   - Flutter 是只读客户端，只读取登录账号的后端配置并缓存。

2. **后端 `/api/v1/pet-config` 是唯一真实配置源**
   - 先扩展后端默认配置和 schema，再改前端/Flutter。
   - 本地静态文件只能作为 fallback 或迁移参考。

3. **分类/标签必须是结构化对象**
   - 不要只存字符串数组。
   - 每个分类/标签至少要有 `id`、`label`、`icon`、`color`、`sort`、`enabled`。
   - 需要迁移旧值时使用 `aliases`，不要在 UI 里写 if/else 映射。

4. **图标名称要跨端可解析**
   - Web 使用 lucide 图标名。
   - Flutter 通过固定 resolver 映射同名图标。
   - 新增图标必须同时检查 Web 和 Flutter resolver。

5. **硬编码只能 fallback**
   - `displayEventType()`、`displayExpenseCategory()`、`EVENT_TYPES`、`EXPENSE_CATEGORIES`、tag color map 等只能作为兜底。
   - 新功能和主路径必须从配置中心读取。

## 推荐配置结构

在 `PetConfig` 中新增或维护类似结构：

```json
{
  "record_categories": {
    "expense": [
      {
        "id": "food",
        "label": "食物",
        "icon": "Bowl",
        "color": "#8b5cf6",
        "sort": 10,
        "enabled": true,
        "aliases": ["supplies"]
      }
    ],
    "event": [
      {
        "id": "checkup",
        "label": "体检",
        "icon": "Stethoscope",
        "color": "#10b981",
        "sort": 10,
        "enabled": true,
        "system": false,
        "aliases": []
      }
    ],
    "photo_tags": [
      {
        "id": "weight",
        "label": "体重记录",
        "icon": "Scale",
        "color": "#21A67A",
        "sort": 10,
        "enabled": true,
        "fixed": true
      }
    ]
  }
}
```

## 固定实施顺序

### 1. 后端配置契约

先改：

- `server/src/defaults/pet_config.py`
- `server/src/schemas/pet_config.py`
- `server/tests/test_pet_config_contract.py`

要求：

- 默认配置包含 expense/event/photo_tags。
- 管理员保存后版本号递增。
- 普通真实账号可读取。
- demo/visitor 不应写后端配置。

### 2. Web 类型和 API

再改：

- `frontend/src/api/petConfig.ts`
- `frontend/src/composables/usePetConfig.ts`
- 必要时新增 `frontend/src/utils/taxonomyLookup.ts`

要求：

- 提供 `expenseCategories`、`eventTypes`、`photoTags` 的 computed 或 resolver。
- 提供 `label/icon/color/sort/enabled/alias` 查询。
- 所有 resolver 都要在配置缺失时 fallback。

### 3. Web 管理面板

再改：

- `frontend/src/views/PetConfigManagementView.vue`
- 必要时拆子组件到 `frontend/src/components/settings/`

面板建议分组：

- 宠物档案配置：类型、品种、颜色、年龄阶段、体重基准、默认头像。
- 记录分类配置：花费分类、事件类型、系统日志类型。
- 相册标签配置：固定来源标签、自定义标签。
- 图标颜色配置：统一图标名、颜色、排序、启用状态。

管理面板必须支持：

- 新增、编辑、删除或禁用。
- 排序。
- 图标、颜色选择。
- JSON 导入/导出。
- 保存前校验 id 唯一、sort 数字、颜色合法、固定 tag 不可删除。

### 4. 替换 Web 页面硬编码

再替换：

- 记录新增/编辑页分类选择。
- 明细页筛选和记录渲染。
- 洞察/报告聚合标签。
- 相册筛选、标签管理、固定来源 tag。

要求：

- UI 只读 resolver，不直接读原始 JSON 字段。
- 旧硬编码函数保留 fallback，但主路径不得依赖它。

### 5. Flutter 只读同步

再改：

- `flutter/lib/models/pet_config.dart`
- `flutter/lib/repositories/default_pet_config.dart`
- `flutter/lib/providers/pet_config_provider.dart`
- 新增或扩展 Flutter taxonomy resolver。

要求：

- Flutter 登录真实账号后读取 `/pet-config`。
- demo/visitor 使用内置默认配置。
- 记录入口、洞察、报告、相册标签读取同一套配置。
- Flutter 不提供编辑配置入口。

### 6. 固定验证

每批改动至少运行：

```bash
cd frontend && npm run check
cd frontend && npm run test:run -- src/utils/breedLookup.test.ts
cd flutter && flutter analyze <touched dart files>
cd flutter && flutter test <touched tests>
scripts/smoke-pet-config-sync.sh
git diff --check
```

如新增 taxonomy 测试，优先命名为：

- `frontend/src/utils/taxonomyLookup.test.ts`
- `flutter/test/taxonomy_config_test.dart`

## 禁止事项

- 不要先改 Flutter UI，再回头补 Web 配置。
- 不要让 Flutter 编辑配置。
- 不要把新分类只写进 `mock/data` 或本地常量。
- 不要用中文 label 作为数据库值；记录值必须是稳定 `id`。
- 不要删除旧 id；需要迁移时用 `aliases` 或迁移脚本。
- 不要在多个组件各写一份 icon/color/sort 映射。

## BeeCount 参考点

修改分类/标签前先参考：

- `reference/BeeCount/lib/pages/category/category_manage_page.dart`
- `reference/BeeCount/lib/pages/category/category_edit_page.dart`
- `reference/BeeCount/lib/pages/category/icon_picker_page.dart`
- `reference/BeeCount/lib/pages/tag/tag_manage_page.dart`
- `reference/BeeCount/lib/widgets/category/category_selector.dart`
- `reference/BeeCount/lib/widgets/biz/tag_chip.dart`
- `reference/BeeCount-Cloud/frontend/packages/web-features/src/lib/categoryIconMap.ts`
- `reference/BeeCount-Cloud/frontend/packages/web-features/src/lib/tagColorPalette.ts`

复制层级和数据治理思路，不复制 BeeCount 账本业务语义。
