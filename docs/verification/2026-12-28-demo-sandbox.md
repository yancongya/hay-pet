# 演示沙盒与首页最新体重验证（2026-12-28）

## 原因与变更

- 首页的“最新体重”此前直接读取 `WeightState.filteredRecords`：默认 31 天，样例最新一次为 2026-07-02。因此完整明细有记录但首页显示空值。首页改读当前宠物完整、已排序的 WeightState 记录及两笔最近变化值；历史图表周期保留原语义。不移动样例日期来掩盖缺陷。
- 首页底部新增入口之前阻止 demo。记录编辑器即使由明细打开，也默认构造需要持久账号 namespace 的 NativeMediaStore use claim，导致 demo 保存失败。现使用原有 session-scoped InMemory 场景 repositories 和 MediaAccessService 的非持久 session-bound use，仍拒绝已退出会话/切换宠物后的草稿。记录附件只保存当前会话临时引用，demo 不进入 real-account 上传分支。原生系统文件选择器自身的临时缓存不归 app 保证清理。
- 初始两个样例宠物的记录只播种一次，事件/花费/相册删完后重新读取不重生；新建宠物无样例。退出、重新进入或应用进程重启重新创建 repository。实际登录账户、访客 Drift 记录与同步队列不复用 demo 内存。
- Demo 云服务页、旧版数据和配置导入/导出显示不可用原因，避免临时记录被默认写成永久备份；SyncBackupNotifier demo 启动不读取实际备份凭据、持久队列，也不允许写真实备份配置或连接/上传。完整原生 V2 adapter 本来只允许 visitor，继续保持。模拟同步内存分支仍不连接实际远端。

## 自动化证据

同一工作区实际 Flutter Windows 测试：

```powershell
cd flutter
flutter test --no-pub test/demo_sandbox_test.dart test/sync_backup_screen_test.dart test/home_shell_contract_test.dart test/record_form_dialog_contract_test.dart test/weight_ordering_test.dart test/record_projection_test.dart --reporter expanded
```

**46/46 通过**。新专项 6 项：

1. 2000 年历史体重仍为最近记录；月/年图表范围不误变、单位换算保持原规则。
2. 原始样例仍存在于首次新增前，删除全部记录后查询不自动播种，新宠物无样例。
3. 测试独立内存 Drift 访客库：创建 79g，进入 demo 后体重/花费/事件新增、编辑、删除、重新查询；访客原记录保持 1 条，expense/event/媒体 use claim 保持 0 条。退出后旧 MediaUse 不能再执行、访客体重保持 79g，再进入 demo 恢复 43g 与 5 条初始体重。
4. 禁止访问 durable database/sync queue/backup secrets 的测试替身；demo 初始不读保存的 S3 配置，修改服务、自动同步、DAV/S3 配置、测试连接、上传快照均不影响已保存测试配置，完整备份 adapter 禁用。
5. 实际 Flutter widget 验证数据导入、导出、配置迁移、云服务页面明确提示临时沙盒，不提供导出及真实同步动作。
6. 实际 HomeScreen widget 用已标记 demo 会话，首页显示 43.0g/+1.0g；点击真正底部新增、触摸可命中数字键盘输入 51.7 并完成保存，首页立即更新为 51.7g；打开正常编辑器更新，同一记录不重复新增。键盘末行实际滚动到可命中位置，测试不忽略 hit-test 告警。

证据文件（本地 QA 产物，非仓库运行依赖）：`output/qa-runtime/demo-sandbox-20261228/test-final.log`。第一次尝试发现测试末行按钮未真正命中，校正滚动和测试视口后重新执行整个相关测试集；最终无 hit-test 告警、RenderFlex overflow 或 Flutter exception。既有旧测试并行创建 Drift 内存库会产生多实例 debug 警告，不等价于真实账号数据库错误。18 个相关文件静态分析仅发现 3 处新增 guard 的大括号格式提示，补齐括号后对两个文件复查无问题（无逻辑变化）；相关路径 `git diff --check` 通过。

## 边界

本轮没有触碰用户实际项目、真实账号库或实体设备，未安装 APK、未发版、未推送。Flutter 测试覆盖实际 widget 与本机测试数据库、session/provider 合同，不替代真机截图、Android 真实相册/摄像头文件选择或后端真实账号互通验收。新专项已进入原 canonical quick Flutter 列表。
