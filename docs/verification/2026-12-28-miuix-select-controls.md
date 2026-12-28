# Miuix 选择器统一（2026-12-28）

## 合同

参考固定 Miuix upstream `11f6898ce364ff38a8b5f4bfb0e0c3a66094aa06`
的 `docs/components/extended/overlaydropdownpreference.md`、`ListPopup.kt` 和
`OverlayDropdownMenu.kt`：圆角 16dp、surfaceContainer、短菜单宽 200–288dp、
约 50dp 项、选中标记与禁用状态。不搬运 Kotlin，不添加依赖，不触碰数据契约。
BeeCount 的 ledger selector 参考仅用于长列表即时选择、搜索及取消语义。

- `HayPetSelect<T>`：受控值和回调；短列表使用带勾选、材质色阶、
  圆角容器的锚定弹出层；超过八个选项则用有界可搜索 sheet。
- 统一档案编辑/新建（类别、品种、颜色、性别）、AI 服务商类型、
  MCP 有效期、本机恢复目标、相册账号标签。同步统一明细/洞察/相册周期选择。
  原始标识、级联清空、禁用、错误处理、恢复范围、标签和周期动作保持不变。
- 有效期的 null 为真实“永不过期”选项；用非空选项对象作为路由返回值，
  取消不触发 onChanged。相册“跳到最新月份”为独立动作，不冒充已选范围。
- 不把“更多筛选”、“编辑/删除自定义字段”等 3 处动作菜单强行改成单选；
  由 ThemeData 管理其外观。不要为视觉覆盖原生日期/时间控制的本地化或无障碍。
- 不迁移 Web 管理端；不改 API、Drift、同步或用户数据。

## 其余控件审视

优先以共享 ThemeData（分段、勾选、单选、日期、时间、动作菜单）统一产品视觉。
页面专属媒体预览、记录输入、日期时间、系统权限或危险操作确认保留其交互；
对话框和底部面板需要的是同一色阶、间距和圆角，而非无差别换实现。
相册筛选的窄屏字体换行及头像、网课等专用组件继续按各自已有契约验证。

## 证据

组件测试 `flutter/test/miuix_select_test.dart`（8 项）：
- 真实档案组件内修改宠物 type 后核对 repository 与身价保留（亮/暗）。
- 320dp，亮/暗及 1×/2× 字体：短弹层选中、禁用、不误触、
  null 有效期、Escape/取消不写。
- 长列表检索无结果、禁用、按稳定 ID 选择；无可用候选与禁用选择不能打开。
- 涉及明细、洞察、相册、恢复页面的既有交互回归保留。
- 静态检查、截图与最终组合结果另见本轮 `output/qa-runtime/miuix-select-20261228`。
  截图来自隔离 widget fixture，不代表手机真机或真实账号验收。

组合测试首次成功 71 项，其余为旧 locator，修复后 9 文件组合中 77 项通过、2 项 profile 截图夹具暴露 MissingPluginException。明确使用 SharedPreferences mock 和内存数据库后，含两项真实档案截图的 8/8 再次通过（不把前次 2 失败改写为零失败）；其余 71 项此前已通过，最终全门禁由统一 runner 复核。
