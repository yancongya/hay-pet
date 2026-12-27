# S2 服务端能力发现与账号头像治理（20:36 截止）

## S1 最终构建边界

- S1 Flutter 全量 3905通过/10跳过/6失败，失败路径及 errno1314 数量与上一全量完全一致；无新增，原 Windows 权限限制未改。Vue 48文件703/703，Vue 构建0、Flutter Web 构建0。
- S1 本地签名候选：`output/playwright/s1-unified-catalog-20261227/HeyPet-2.0.0-S1-signing-check.apk`，实际 aapt/apksigner 回读 io.github.yancongya.heypet、2.0.0+1、证书 SHA256 `87322b3f36c6a406616d6f2e2dfcc8f8ae0a21579068e9cbb3cc101a03eac844`，文件 SHA256 `990b776b5db28d3914e73053403a46b4a07dea5d607a020e356d12a8caa7c07c`，80,183,069 B。候选为不可访问示例 API 的签名验证包，非生产发布，不包含随后 S2 客户端 About 变更。

## 功能与边界

- 复用既有 FastAPI `health` router 的 `/api/v1/capabilities` 公共只读端点，健康/ready 仍保持原语义。来自 Docker 环境变量 APP_VERSION 的真实 semver 构建标签或 null，API majors `[1]`、设置协议 `[1,2]`、内置目录 revision2、已实现特性。最低/推荐客户端版本未经过正式发行兼容矩阵，明确 null，不编造强制升级、不因旧服务端404而阻断真实登录/同步。Flutter About 读取已验证会话对应服务，非登录/演示不请求，失败/旧服务器显示未知，点按重试；接口只读不触发下载或发版。
- 私有头像直接使用现有账号覆盖表，PATCH 支持改名/排序/启停，独立 expected_version 防陈旧写入；资产 URL 不可在 PATCH 更改，停用保留资源和历史引用。effective selector 只包含启用项，`account_avatar_presets` 仅本账号完整管理列表。Web 管理端新增独立区，普通账号可操作自己头像，全局配置草稿仍分开；不重复开发 Flutter 管理界面，Flutter 现有选择器继续读取有效目录。
- 复用既有安全图像读取的 passive SVG/raster 校验，在上传前有界检查真实内容并拒绝伪格式/主动 SVG；有效通用 MIME 仍验证真实格式。复用现有同步 SQLite writer reservation 模式（抽共享 helper）保证单机 SQLite 版本写入边界，未宣称 Postgres 或多进程生产部署已验收。D1 逻辑解耦是用户 20:30 明确延期专项，当前不拆仓、不迁移线上服务。

## 证据

`output/playwright/s1-unified-catalog-20261227/`：头像安全 r4 全部相关测试 67过/6 Windows symlink setup WinError1314失败；r5 68通过、6已证明权限基线 deselected。S2 后端能力+目录5/5；账号头像生命周期/媒体命名空间/记录推送/数据还原等 r6 118通过、排除6已知权限限制，实际独立 SQLite 两连接竞争测试1/1（同版本2个并发提交，一成功一409）。

`output/playwright/s2-capabilities-avatar-20261227/`：Flutter 首轮 analyze 1条测试括号lint，保留日志；r2 analyze0，定向49/49（包括版本解析、旧服务端404不影响既有认证、回归更新UI）；Web typecheck0，4文件53/53（真实组件挂载/管理预览、私有头像动作、普通账号边界）。

真实网络隔离 FastAPI + 普通 Flutter 账号：实际 APP_VERSION=2.0.0-qa.1，capabilities build 回读一致；预设管理员版本2、过期提交409；私有头像 version1→4，实际排序、停用、恢复，另一账号0且无法 PATCH本人头像，文件保持存在。Flutter 真实 HTTP repository+能力发现 smoke 1/1；后端及测试数据清理确认。旧服务端404是 MockClient兼容测试，未声称真实旧版本部署验收。真实 Web 管理 UI 浏览器检查已排队等待新 Vue 编译输出。全量 Flutter→Vue→Flutter Web→新签名本地候选已串行排队。

待办：最终全量比较、实际构建与新候选启动检查；D1 延后，不在当前发行前引入额外大功能。正式 signing portable recovery、正式 Shorebird app/patch签名和正式下载源/真实服务器配套发布、ARM64物理设备/iOS未实际验收或未授权，不声称上线已就绪。

### 20:40 全量 Flutter 最后回归

`flutter-full-comparison.json` 实际结果 3909通过/10跳过/6失败；六个测试名称与S1精确一致，errno1314计数6，新增失败=[]，比较gate exit0。原失败证据保留，不宣称全量零失败。Vue全量及后续 signed/Web build 按门禁运行。另已确认本机 Docker29.9.2/Compose5.6.1 可用；排队使用唯一本地 QA tag 及隔离容器/卷验证镜像真实 `/ready`、能力版本、目录数量及 Web 入口，非部署生产服务器。` .dockerignore` 加入 server/data 和签名私密文件扩展名，避免进入Docker构建上下文。

### 20:56 最终候选与 Linux 安全补验

- S2 Flutter 全量 3909通过/10跳过/6同名 Windows errno1314（无新增）；Vue 48文件704/704，Vue build0，Flutter Web build0。最终本地签名候选 `HeyPet-2.0.0-S2-signing-check.apk`，80,183,153 B，SHA256 `3fd1fd20283cc0736ed1a21a91b25462c9e5e66bd4696a0ef0c87b56731298b8`，实际证书 `87322b3f36c6a406616d6f2e2dfcc8f8ae0a21579068e9cbb3cc101a03eac844`，包名 `io.github.yancongya.heypet` 2.0.0+1。20:52隔离Android x86_64 AVD `HeyPet_S2_QA` 首装/启动实际通过；20:54 实际 About 页面截图和 XML 读回 HeyPet 2.0.0+1、android-direct、当前普通构建不支持签名热补丁、整包渠道未配置、服务能力未知，AndroidRuntime 两份错误日志空。只清理自建 AVD，APK 摘要仍匹配（native-cleanup-result.json exit0）。用户已收截图。
- Web 浏览器首轮密码字段歧义、第二轮确认按钮定位歧义（记录首两轮原始日志，临时凭据已脱敏），r3真实Chrome headless 登录实际 FastAPI，私有头像改名/停用/恢复/排序4次PATCH 200，最终API回读名称/排序5/启用/账号覆盖v5一致，page error 0，临时后端/浏览器runtime清理，截图已交用户。没有重写应用代码来迁就定位误判。
- Docker 首次 `npm ci` 网络 ECONNRESET，r2同一Dockerfile无放宽依赖/安全校验实际完成。镜像 `heypet-local-qa:20261227-s2`，ID `sha256:cbe42458f473179ebab287ecee68724a3267ffca498bee6fa0eaf5527dd34f05`，隔离本地 Docker `/ready` 成功、`APP_VERSION` 回读2.0.0-qa.2、目录r2/45品种/33配色、Web入口HeyPet；20:53容器及专用数据卷清理，候选镜像保留。非生产部署。
- 用户询问 Windows errno1314 影响后要求继续补验。在实际上述 Linux Docker 镜像用只读测试源、网络隔离、pytest临时Linux数据目录运行后端原6个符号链接用例，20:55 `linux-backend-symlink-result.json` exit0，6/6通过、53 deselected（仅运行此前权限阻塞范围），容器已删除；未改 Windows 权限。Flutter 对应6项暂未实测Linux；cirruslabs 3.44.4 image tag无 manifest，官方Flutter Linux发布清单确认3.44.4 stable hash ad70ec4617166f1c38e5d2bfd388af71fda14f06。正在构建自用独立 Linux Flutter测试镜像（官方Git固定tag及hash）；仅只读挂载 Flutter目录，将测试需要的源码复制进容器Linux工作区，执行原6项安全断言。未经实际结果不宣称已通过，不影响Android候选。

### 21:01 客户端 Linux 符号链接安全补验完成

官方 Linux stable 3.44.4 发布清单 hash `ad70ec4617166f1c38e5d2bfd388af71fda14f06`，官方 Git tag 实际克隆并比对完整 revision；本地隔离 Docker `heypet-flutter-linux-qa:3.44.4` 构建0，实际 Flutter 3.44.4/Dart3.12.2。真实当前 Flutter 源码只读挂载，复制至 Linux 容器内部工作区，执行此前 Windows errno1314 阻塞的四个测试文件内六条原测试，真实 `linux-flutter-symlink-result.json` exit0、6/6、容器已自动释放。没有提高 Windows 权限或改变断言。与后端 Linux 同类6/6合计12/12；这证明对应 Linux 分支真实安全用例通过，不能因此声称 Windows 原权限失败变为 Windows 全绿。保留 Linux QA 镜像便于以后低成本补验；不部署、不发布。额外 Linux backend storage/accounting/media/catalog/version 范围正在验证。

### 21:02 最后一轮 Linux 后端回归完成

同一隔离镜像 `heypet-local-qa:20261227-s2` 的真实 Linux 后端存储计量、存储统计、媒体命名空间、数据传输契约及宠物目录/版本范围 pytest **104 passed**（70.20s），exit 0；`linux-backend-storage-result.json` 确认临时容器已清理，600 条为依赖弃用警告，不计为失败。此为重叠的定向补验，不与之前统计简单相加。Windows 原权限不变。S2 当前约定的本地开发与候选验收完成；未提交/推送/部署/发布。正式 Android 发行尚需真实签名恢复备份、正式 Shorebird 项目与下载/服务地址确认；D1 解耦留在后续清单。
