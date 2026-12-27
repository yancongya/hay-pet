# S1 统一宠物预设目录：实现与验证记录

## 实现（12/27 20:15）

- 后端唯一手工维护源 `server/src/defaults/pet_config.json`，加载器 `pet_config.py` 只读并复制；`scripts/generate-pet-config.py` 同步 Flutter Dart 与 Vue JSON 的公开内置快照；`--check` 与测试/只读发布 workflow 阻止漂移。Docker 的 `COPY server/src` 包含 JSON，实际 Docker 镜像仍须独立构建验收。
- 7 类型、45 品种、33 配色、4 年龄阶段、7 头像条目/5 个独立图片，记录分类 expense 8/event 16/photo_tags 4。旧 Web 的 39 个额外品种和 23 个配色定义已补齐，原 6 品种的既有数值不改；新增未提供可靠基准的品种保持未知，不用 0 表示真实正常体重。先前 Web 的玄凤/牡丹中文词条互换已纠正。新品种保留旧中文名称 aliases，既有档案原值保留，不批量重写。历史医学/统计基准作为旧参考，独立健康判断需证据审核。
- Flutter 与 Vue 消费同一生成目录，运行时已登录后端为权威；Flutter 解析并缓存 catalog_revision、account_override_version、年龄阶段、寿命字段与别名。有效会话恢复前台时最多每30秒刷新一次，不轮询、不重新安装；账号切换/离线回退保留既有隔离。Web 管理端保存/升级/上传/回滚后刷新同账号 effective；原 Vue 管理端不删除。
- 服务器 `GET /pet-config/catalog-upgrade` 管理员只读预览；`POST` 需要 expected_version 和 target_catalog_revision。已有快照默认不自动变动；明确确认新增 r2 品种/颜色/记录分类，跳过缺失父类型、缺色、重名、已有 ID；不得复活已删除的 r1 ID；保留管理员自定义数据与旧历史。配置中心按钮显示新增/跳过并要求确认；有未保存草稿、版本过期或普通账号不得申请。普通全量保存可传 expected_version 防止陈旧写入，服务端配置计数不由客户端跳号。当前单进程锁；多 worker/PG 全局并发的事务唯一约束仍未验证，不能声称已解决所有竞争。
- 暂不把旧账户的资料 schema 改成动态任意字段，也未完成私有头像改名/删除/内容安全校验；现有上传仅 MIME+扩展名、尺寸门槛，仍是后续接口增强项。旧有 SQLite schema、数据、私有头像目录/备份键、MCP 业务接口保持不变。

## 实测证据

证据目录：`output/playwright/s1-unified-catalog-20261227/`。

- 生成快照一致性及引用完整性 Python 2/2；Flutter r1 48/48。Vue 初轮 55/56，SettingsView mock 不提供新 computed，修正兼容后 r2 类型检查暴露 label 联合类型，保留原始失败日志；r3 类型检查 exit0、8文件83/83（含 Web admin upgrade 预览/确认、未保存保护、权限）。
- Flutter r2 analyze 两条括号 lint，r3 修正后 analyze exit0；扩展定向包括真实 provider 恢复前台刷新、账号缓存隔离、旧别名/档案、更新器与设置行为 86/86。后端 r1 7/7、r2 8/8（新增旧快照迁移）、r3 15/15（含用户标签与导入导出）；移除真实测试数据未放宽生产安全检查。
- 真实隔离 HTTP：首次 PowerShell -Form 上传实际 Content-Type 不匹配，返回 400，后端及 QA 数据清理；r2 明确发送 image/jpeg 的合法素材，`network-api-r2-result.json` exit0，实际后端初始 7/45/33/7，管理员新增后 version2，旧版本写入拒绝409，不同账户 avatar override version 1/0 且资源列表隔离；普通账号使用真实 HTTP 拉取系统新增类型/品种/头像及自己的私有头像，Flutter repository `network-flutter-r2-result.json` exit0 1/1，明确 source=backend。`network-cleanup-r2-result.json` backendStopped/runtimeRemoved/smokePassed 均 true。未连接真实生产账号或数据库；不会把 HTTP smoke 误当全部真机 UI 验收。
- 全量 Flutter 3903/10/6 上一候选基线精确失败集合（Windows symlink errno1314），当前修改后全量进行中；随后 Vue 全量和构建、Flutter Web/本地正式签名候选重构建串行自动衔接。完整候选仍未正式发布；先前 19:44 APK 不包含本轮目录变更，不混淆。

### 20:20 头像上传安全补强（服务端单独推进）
- 复用既有 `media_image_safety.passive_svg` 和 raster 解码校验，为头像上传添加真实内容/格式一致性、被动 SVG、5MB+1 有界读取；读取端继续使用同一校验规则，避免重复实现。合法 MIME 为 generic octet-stream 时仍需实际内容校验；拒绝伪装图片、不安全 SVG 后不产生文件。旧外部损坏数据的读取/签名拒绝门槛不放宽。
- r4 后端67通过、6失败均为 `test_supported_namespaces_still_reject_symlink_aliases` 在 Windows 创建测试符号链接阶段的 WinError 1314 权限基线，不是业务失败；保留日志并记录环境限制。补充伪造 raster/后缀不匹配前置拒绝、合法 generic MIME 测试，r5 排除仅6个已证实权限失败用例复验中。修改测试输入从假的字节换成实际 PNG/WebP，导入/导出仍逐字节断言原始媒体和头像，真实生产安全未放宽。客户端/管理端全量测试过程中没有改客户端源码。
