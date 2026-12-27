# BeeCount / BeeCount-Cloud 最新源码对照与 HeyPet 后续开发规格

取证日期：2026-12-27 19:57（UTC+8）。只读检索与真实独立浅克隆；没有运行上游应用、迁移真实数据或修改现有 reference submodule。独立源码在 `F:/HeyPet-References/BeeCount` 及 `F:/HeyPet-References/BeeCount-Cloud`，两个 checkout 均干净。

| 项目 | 现有固定参考（6/23） | 最新 main 实际 checkout | 最新正式 Release（GitHub API） | 文件变化（完整 Git tree） |
|---|---|---|---|---|
| BeeCount | `52f59207` | `974b6e0c4c6b47acbdbc388b733e5869e1c667ea` | [4.3.0](https://github.com/TNT-Likely/BeeCount/releases/tag/4.3.0)，12/27 19:28 | 764→2508；+1866/~271/-122 |
| BeeCount-Cloud | `3a7088e` | `3576a9f6654ffe6a98dac506831948c80cf655de` | [1.13.0](https://github.com/TNT-Likely/BeeCount-Cloud/releases/tag/1.13.0)，12/27 19:29 | 508→670；+162/~180/-0 |

精确路径差异详见 `output/playwright/p6-update-20261227/formal-heypet/BeeCount*-upstream-tree-diff.json`；GitHub API tree `truncated=false`，hash 与本地 checkout 一致。文件数量不是功能完成百分比。上游明确建议先升级配套 Cloud 1.13.0，再升级 App 4.3.0；Cloud 版本说明提供数据库、附件、配置备份和 migration 前置门槛。

## 产品与开发边界（用户 19:54 澄清）

- Flutter **客户端**：Android/iOS 本地优先，浏览器 Flutter Web 仅为同份客户端的预览/验收；离线宠物生活记录、相册、档案与个人配置是核心。
- FastAPI + Vue **服务端与管理端**：Docker 单镜像承载 Web 和后端；管理账号、设备、系统预设、日志/同步、备份和版本，保有业务查看/管理及原权限。不开一个额外后端，不把 Vue 误当 Flutter 预览，也不强行换 React。
- 唯一协议：后端持久化/服务端配置是共享事实；Flutter 读取、缓存、离线队列并同步本账号实体；管理端同一配置和业务 API。生成公开的内置预设离线快照，不复制独立常量。旧值、历史记录、账号隔离、导出与资产路径保持兼容。

## 逐项比较与实施次序

| 主题 | 上游当前源码线索（独立实现的参考） | HeyPet 当前边界 | 建议验收 |
|---|---|---|---|
| S1 预设统一 | Cloud 分类层级解析/父级修复迁移、类别图标默认值测试；App `test/cloud/sync/category_outbox_transaction_test.dart` 和统一数据定义 | `server/src/defaults/pet_config.py`、PetConfig API、Flutter fallback 与 Vue fallback 分叉；当前 7 类型/6 品种/10 配色/7头像条目，Web 旧备用45品种 | canonical catalog + generated fallback，保留旧 alias，8个缺色补齐，未知基准空值，用同账号新增预设/两端刷新/旧记录/禁用项验收 |
| S2 协议与兼容 | Cloud `tests/test_version_compatibility.py`，App `integration_test/cloud_version_compatibility_live_test.dart`；上游配套发行建议先升级服务 | 设备可读取 app version/build，尚无明确最小/推荐客户端与服务端 schema 协议门；PetConfig schema/data version 已有但缺完整升级策略 | 明确 `/health` 或独立 capabilities 的服务版本/最小兼容协议、只读升级提示；N/N−1 两端互操作，版本不兼容不损坏数据；不强制用户热更新 |
| S3 同步正确性 | Cloud `alembic/versions/0025_sync_operation_id.py`、`src/services/sync_health.py`；App `sync_engine_outbox.dart`、`sync_outbox_test.dart`，Cloud sync docs 描述删除 tombstone/恢复确认 | HeyPet 已有 outbox、cursor、receipt 逐项验证、账号隔离、既有 record/photo/catalog 同步服务；不重建 | 差分审计操作幂等、冲突可观察、离线删除不复活、断网/重登/重试、恢复确认、设备诊断 UI；补实际缺口而非照搬 |
| S4 Docker/迁移/备份 | Cloud Alembic 有独立 revision，迁移/回滚/备份文档、Web admin backup 与设备同步健康 | Docker 构建已存在；当前 `main.py` create_all、`migrations/runtime_schema.py` 与增列脚本；NAS真实生产并未本轮部署 | 版本化 migration plan，从旧目录复制到隔离数据卷，校验数据库/媒体/配置哈希、升级/回滚、恢复与健康探针。Docker 镜像按固定版本/digest，不盲用 latest |
| S5 客户端体验 | App 4.3.0 账户重构、年度回顾、本地 AI 和组件/预览包，Cloud 对应年度报告 | HeyPet 已完成本轮 Miuix 核心页面、报告和热更新测试；不接入账本语义或未经审查的 3D 播放器/音频资源 | 以宠物生命周期/年度成长/健康趋势/照片为自己的目标，用同组件主题、专属可达页面与真实性能证据，不因上游有新UI就重做现有UI |
| S6 发行链 | App 独立 release workflow，Cloud 独立镜像 workflow，说明配套版本 | HeyPet 本地已验证签名 APK、私有 OTA staging、双更提示、独立发布 dry-run | 客户端签名基包 + 兼容 Dart 补丁 + 完整 APK；服务器只走镜像/迁移发布，联动兼容矩阵/staging/回滚；公开发布与生产配置需用户批准 |

## 实施与许可

当前阶段先 S1（用户明确要求），然后 S2/S3 依据真实缺口、S4 隔离 Docker 验收。既有 2.0.0+1 签名检查 APK 及报告是修改前证据，下一批数据/协议更改应重新测试构建。服务端仍保留既有 Vue 管理入口；客户端和云端发布彼此独立但版本兼容先验收。

最新 BeeCount `LICENSE_EN` 仍为非商业授权文本；BeeCount-Cloud 最新 `LICENSE` 为 GNU AGPL-3.0，README 明确正式版 1.12.0 之后采用 AGPL-3.0-only。只观察公开接口、工程模式、失败边界及交互原则，然后独立实现 HeyPet，不能直接复制上游受限代码、资产或违反许可的依赖；任何代码复用、商用授权或开源安排另行评估。上游仓库不执行构建或脚本，保留用户原参考基线以便复核。


## 20:19 解耦建议：先可独立构建，后考虑拆仓

当前保留单 Git 仓库，明确三个边界：`flutter/` 客户端、`server/ + frontend/` Cloud 部署单元、共享协议/公开生成快照/跨端集成测试。两套前端不共享 UI 实现，但都消费同一服务端契约；单一目录生成脚本及 native/web 可独立构建。将 Git 变更范围路由至客户端、Cloud 或共享协议，分别构建、测试和发布。高耦合需求先改协议及兼容窗口，其他需求只变更必要端。只有满足（1）客户端与 Cloud 独立版本/构建/回滚，（2）共享 API/数据契约有明确版本和产物，（3）N/N−1 实际兼容矩阵，（4）跨端变更可由 CI 验收，不依赖手动复制同步后，再评估物理拆仓。不要为了形式上的 BeeCount 分仓破坏目前真实可用的同仓工作流。
