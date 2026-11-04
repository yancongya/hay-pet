---
name: haypet-config-taxonomy
description: Hay!Pet 系统配置与账号私有标签治理。修改宠物类型、品种、记录分类、固定来源标签、用户标签、图标、颜色、排序及其跨端读取或同步时使用；明确管理员系统配置与双端可编辑用户标签的边界。
---

# Hay!Pet 配置与标签治理

开发和数据模式以 `docs/development-standards.md`、
`docs/flutter/DATA_CONTRACT.md` 为准；用户标签字段、兼容和同步契约见
`docs/flutter/features/user-tags-sync.md`。本 Skill 只维护责任边界和定位入口。

## 先区分数据所有者

| 数据 | 权威来源 | 写入方 | Flutter 行为 |
| --- | --- | --- | --- |
| 系统 taxonomy：宠物类型、品种、颜色、基准、记录分类和固定来源标签 | `/api/v1/pet-config`，系统配置版本 | Web 管理员；后端校验管理员权限 | 只读、缓存和刷新 |
| 账号私有标签：相册、事件、网课标签 | `/api/v1/tags`、`user_tags`，账号级 `user_tag` 同步实体 | 所属账号的 Web 和 Flutter 客户端 | 可编辑，使用账号同步与离线队列 |

- “Flutter 不编辑配置”仅指系统 taxonomy，不限制账号私有标签的编辑。
- `pet_config.record_categories.photo_tags` 属于系统 taxonomy，包括固定来源标签；不得存放账号私有标签。
- 系统配置版本和用户标签同步版本分开维护，不能相互覆盖或用全量配置保存代替标签 CRUD。
- `/api/v1/pet-config/effective` 提供登录账号的有效配置，包含账号头像覆盖；它不是用户标签存储接口，也不代表普通账号可以编辑全局 taxonomy。
- 管理面板的系统 taxonomy 区域只管理系统项；用户标签入口按账号和 scope 管理。合并选择器可同时展示两者，但必须保留来源和写入边界。

## 结构与展示

- 系统分类使用稳定 `id` 和结构化 `label/icon/color/sort/enabled`，旧值兼容使用 `aliases`，不在页面内各写一套映射。
- 用户标签使用其独立 schema 的 `name/normalized_name/scope`，图标和颜色可选；不要机械套用系统分类的必填字段。
- 标签定义是结构化实体，记录引用保存稳定 tag ID；记录中的 ID 数组不是重复的标签目录。
- 名称、显示标签和翻译不作为数据库身份；旧 label 的解析和惰性迁移按用户标签契约处理，不在启动时批量重写远端记录。
- Web 与 Flutter 复用各自统一 resolver；新增图标检查双端解析，排序、启用状态和别名语义一致。
- 本地常量仅用于明确的 fallback 或迁移；真实路径读取后端，不能回退到 mock 后仍声称配置同步成功。
- 固定来源标签不得删除或禁用；已有 ID 不直接移除，先明确兼容或迁移方案。
- 用户标签停用与删除不同；删除使用 tombstone，离线设备不得复活已删除标签。

## 按范围实施

先检查现有实现，只调整受影响层，不把下列入口当作每次都必须重建的清单。

### 系统配置

1. 核对后端契约和管理员写权限：`server/src/api/pet_config.py`、`server/src/defaults/pet_config.py`、`server/src/schemas/pet_config.py`、`server/tests/test_pet_config_contract.py`。
2. 复用 Web API、读取和管理入口：`frontend/src/api/petConfig.ts`、`frontend/src/composables/usePetConfig.ts`、`frontend/src/views/PetConfigManagementView.vue`。
3. 复用 Flutter 模型、远端读取和缓存：`flutter/lib/models/pet_config.dart`、`flutter/lib/repositories/api_pet_config_repository.dart`、`flutter/lib/providers/pet_config_provider.dart`。
4. 复用现有 resolver：`frontend/src/utils/taxonomyLookup.ts`、`flutter/lib/utils/taxonomy_resolver.dart`。不要新增平行查找工具或把系统配置编辑入口放进 Flutter。

维护管理面板现有编辑、排序、图标颜色、导入导出和校验能力；保存时检查唯一 ID、合法颜色、整数排序和固定标签保护。
验证管理员保存后的版本更新，以及普通账号和 Flutter 刷新后的读取结果。

### 账号私有标签

1. 从 `docs/flutter/features/user-tags-sync.md` 出发，核对 `server/src/api/tags.py`、`server/src/schemas/user_tag.py` 和 `server/src/services/user_tag_service.py`。
2. REST 与 sync push 复用业务服务，在同一事务内写入标签和 `SyncChange(entity_type=user_tag)`；账号隔离由后端执行。
3. Web 复用 `frontend/src/api/userTags.ts`、`frontend/src/stores/userTags.ts`、`frontend/src/composables/useUserTags.ts`。
4. Flutter 复用 `flutter/lib/providers/user_tag_providers.dart` 和 `flutter/lib/repositories/syncing_user_tag_repository.dart`，保留离线排队、幂等应用和 tombstone。
5. 双端选择器合并系统项与当前账号标签，记录仍保存稳定 ID；不要将用户标签编辑绕到管理员配置面板。

仅改标签时不要求先扩展全局 `PetConfig`；仅改系统配置时不改写账号标签表。

## 验证入口

以下 Bash 命令均从仓库根目录执行，子目录命令使用子 shell，不改变后续命令的工作目录。
按改动范围选择，先对实际修改的 Dart 文件执行 `dart format`；平台、依赖及完整回归入口见 `scripts/README.md`。

```bash
# 静态检查
npm --prefix frontend run check
(cd flutter && flutter analyze)
git diff --check

# 系统配置契约与 resolver
(cd server && .venv/bin/python -m pytest tests/test_pet_config_contract.py -q)
npm --prefix frontend run test:run -- src/utils/taxonomyLookup.test.ts src/utils/breedLookup.test.ts
bash scripts/run-flutter-test.sh test/taxonomy_config_test.dart test/pet_config_repository_test.dart

# 账号私有标签契约与同步
(cd server && .venv/bin/python -m pytest tests/test_user_tags_contract.py -q)
npm --prefix frontend run test:run -- src/stores/__tests__/userTags.test.ts
bash scripts/run-flutter-test.sh test/user_tag_sync_test.dart
```

需要真实后端契约验证时，使用现有隔离 smoke；这些命令会启动临时后端并写入测试数据。
先确认脚本端口空闲，不复用或停止其他任务的服务；端口覆盖变量见脚本和 `scripts/README.md`。

```bash
bash scripts/smoke-pet-config-sync.sh
bash scripts/smoke-user-tags-sync.sh
```

这些 smoke 证明其实际覆盖的 API/Flutter repository 行为，不等于双端表单或真机验收。
完整验收使用 `skills/haypet-check/SKILL.md`：系统配置核对管理员写入和普通账号读取；
用户标签核对同一账号双端新增、编辑、刷新、重登、离线重连、停用/删除及另一账号隔离。
Demo/mock 只作视觉 fallback，未执行的证据级别明确标为未验证。

## BeeCount 参考

需要比较分类选择、图标或标签管理交互时，按 `skills/beecount-align/SKILL.md` 只读检索：

- `reference/BeeCount/lib/pages/category/category_manage_page.dart`
- `reference/BeeCount/lib/pages/category/category_edit_page.dart`
- `reference/BeeCount/lib/pages/category/icon_picker_page.dart`
- `reference/BeeCount/lib/pages/tag/tag_manage_page.dart`
- `reference/BeeCount/lib/widgets/category/category_selector.dart`
- `reference/BeeCount/lib/widgets/biz/tag_chip.dart`
- `reference/BeeCount-Cloud/frontend/packages/web-features/src/lib/categoryIconMap.ts`
- `reference/BeeCount-Cloud/frontend/packages/web-features/src/lib/tagColorPalette.ts`

借鉴交互和治理思路，不复制账本语义，也不改变 Hay!Pet 的系统/账号数据边界。
