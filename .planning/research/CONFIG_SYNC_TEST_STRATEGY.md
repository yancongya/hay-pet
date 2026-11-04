# 配置中心真实账号联调策略

来源：参考 `.omo/research/config-test-strategy.md`，并按当前 Hay!Pet 后端配置中心实现修正。

## 结论

配置中心、账号同步、设备管理、成员管理、存储统计等数据功能，默认使用真实账号 + 后端 API 作为开发和验收主线。

demo/游客模式只用于：
- 视觉验收
- 空态展示
- mock 数据演示
- 无后端或接口失败时的降级验证

## 当前主源

配置主源是后端接口：

- `GET /api/v1/pet-config`
- `PUT /api/v1/pet-config`

`frontend/src/config/pet-types.ts`、`frontend/src/config/parrot-standards.json` 等本地配置只能作为迁移参考或 fallback，不再作为 Web/Flutter 的长期主配置源。

## 真实账号联调链路

目标链路：

1. 使用真实账号登录 Web。
2. Web 管理员在“宠物配置中心”修改类型、品种、成年体重基准、颜色或默认头像列表。
3. 后端保存新配置版本。
4. Flutter 使用同一真实账号登录并拉取 `/api/v1/pet-config/effective`。
5. Flutter 档案页选择器、头像列表、成年体重基准与 Web 配置保持一致。
6. 离线或接口失败时，Flutter 使用本地缓存；没有缓存时使用内置默认配置。

## 开发顺序

1. Flutter 配置模型与 API client。
2. Flutter 配置 repository/provider，本地缓存 `schema_version/version/updated_at/config`。
3. Flutter 档案页接入配置中心：类型、品种、颜色、默认头像列表、成年体重基准。
4. Web 档案页从本地配置切换到配置中心 store，保留本地 fallback。
5. 添加真实账号联调 smoke：Web 保存配置，Flutter 拉取配置，后端查版本。
6. 再补 demo/游客同结构 mock，确保 UI 不依赖真实账号才能渲染。

## 验收标准

- Web 配置保存后，后端 `PetConfigVersion.version` 增加。
- Flutter 登录真实账号后读取到最新版本号。
- Flutter 新建/编辑宠物档案时，类型、品种、颜色、头像选项来自同一配置。
- Flutter 健康分析使用配置中的成年体重基准。
- 断网或后端不可用时，已有缓存仍可渲染；无缓存时使用内置默认配置。
- demo/游客模式不参与后端持久化断言。

## 证据边界

此文件是配置联调策略的唯一研究入口，不再新增大小写不同的重复策略文件。
账号模式以 `docs/development-standards.md` 为准：真实后端游客账号与
本地 demo/未登录 visitor 不同，禁止把它们的验收结果混用。
Flutter 只读消费全局配置；账号私有标签按独立同步契约处理。
构建 hook 失败、测试跳过和设备不可用必须分别记录，不得以零退出码替代完成证据。
