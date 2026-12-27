# GitHub Releases 发行准备与公开前检查

## 21:26–21:33 原仓库 GitHub Releases 分发准备（仍私有）

用户明确以后公开原源码仓库 `yancongya/hay-pet` 再使用其 Releases；现阶段不公开、不发版、不推送。仓库目前的真实 GH read-only 回读为 PRIVATE，默认 main，3 个 remote branches（flutter-rebuild/main/refactor/database-restructure）与本地 remote-tracking SHA 全部相同；0 tags、0 actions runs、0 issues、0 PR、0 releases、未设置 root license。当前开发分支 flutter-rebuild 且本地存在未提交变更，未来发行应基于审核合并后的确定 commit/tag，而不是现有 main 或离线测试包。独立 Docker 服务端暂不部署，和发布分发是两条独立路线。

- 稳定配置：`https://github.com/yancongya/hay-pet/releases/latest`（浏览器页面），`https://github.com/yancongya/hay-pet/releases/latest/download/android-direct-manifest.json`（元数据资产）。原仓库私有时匿名请求不可用，正常 fail-closed，不内置 PAT。每个未来被标记为 latest 的稳定 Android Release 同时附上对应签名 APK 与固定名称的 manifest；后端容器发行单独标记/管理，不要覆盖 Android latest 指针。
- 官方 GitHub [release 链接规则](https://docs.github.com/en/repositories/releasing-projects-on-github/linking-to-releases)，公开官方 cli/cli checksums 资产的真实匿名 GET 观测 302 github.com → 302 github.com → 200 release-assets.githubusercontent.com（只记录 host/status/query 是否存在，未记录临时签名参数）。原客户端拒绝所有重定向，直接设 URL 会使实际更新检查不可用。现仅允许 HeyPet 固定 latest asset 到同 repo 同文件名 tag asset，再到 GitHub 精确 CDN；2 次上限、HTTPS 443、无 userinfo/fragment/授权头、只 CDN 允许短期签名 query；任意其他来源/跨仓库/重定向/私有 404/超 16KiB 均 fail-closed。manifest 不能控制导航或安装，固定浏览器下载页与证书/版本核验保持不变。相关 16/16 测试通过、2 文件 analyze 无问题（github-release-redirect-tests-result.json、github-release-redirect-analyze-result.json）。
- `scripts/build-android-release.ps1` 已默认上述 GitHub URL，PlanOnly 真实回读正确；仍要求实际 API endpoint，不擅自部署或注入用户个人地址。正在生成仅本地的新 2.0.0+9102 候选以实际验证整包检查配置；example.invalid API、不得发版、不得 upload-from。之前 9101 APK 不是这次 GitHub 修正后的包。
- 公开前的本地 redacted 启发式审计：317 reachable commits，4079 unique blobs 全部检查大小/文本，3962 text blobs，1085 nonignored worktree files（1001 text），无超大跳过。无匹配已知 GitHub/OpenAI/AWS 私钥形式；旧历史 `hay-pet-front/.env.example` 有带项目标识的 Supabase anon JWT（非 service_role）；历史临时 pooler URL有项目式标识及占位密码，两个旧脚本匹配通用密码；现有 Flutter credential URL 命中为测试 fixture。现有 .env.production 已追踪的 JWT_SECRET 为占位，server/.env.example 的固定开发示例值需确保生产不会采用。此为静态模式排查，不能证明所有秘密都不存在。真实 GH 3 branches tips 匹配，当前无远端 actions/issue/PR/release 内容；二进制内容/图像版权与个人信息仍需审查。
- 历史有92条二进制/媒体路径，包含 Pinterest 等第三方设计参考图、旧版本 UI 截图及测试截图；仓库暂无 root LICENSE，BeeCount 系参考子模块和其他资源需确认分发许可/授权，不复制其受限素材源码。公开不等于自动开源许可；用户将来确定许可时再设置。依 [GitHub 可见性说明](https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/managing-repository-settings/setting-repository-visibility)，公开可暴露历史及工作流日志，公开前必须复核历史、旧 Supabase 项目关联和资源许可；若需移除历史内容或轮换凭据，须另行明确审批，不执行改历史、删除分支或可见性修改。原签名/恢复口令始终在仓库外，不纳入发行或提交。

### 首次正式 Android Release 草稿（未发布）

- 统一 HeyPet 品牌；Miuix 客户端界面、档案、记录和设置。
- 统一宠物类型/品种/配色/头像预设，私有头像管理及版本契约。
- Android direct：Shorebird 签名热补丁及 GitHub 完整 APK 更新入口。
- 正式包名 `io.github.yancongya.heypet`，正式拟版本 2.0.0+1；旧测试安装包不自动迁移为该包，须走数据同步/导出导入。
- 已验证：本地 Flutter/Web/Docker 测试、模拟器、QA 热更新和回滚、正式签名恢复。仍未验证：公开仓库真实 release feed、生产服务、ARM64 实机及正式基包/正式补丁。不要将本草稿视为已发布 CHANGELOG。

发布时须在明确批准后执行：安全/版权及许可审查 → 确定合并候选 commit 与实际服务配置 → 构建/验签/真实数据测试 → 审核公开权限/发行内容 → 正式 base 上传、GitHub Release 同步 APK 和 manifest → 匿名读取 latest feed 与实机验证。任何公开步骤都不在本次授权内。

21:34 真实匿名请求原私有仓库固定 manifest URL 返回 HTTP 404（未使用凭据、未携带 token），符合当前不公开/无 release 状态；证据 github-private-anonymous-evidence.json。

21:38 在本地只读追踪历史 anon JWT 的唯一项目标识（不记录原值）：命中历史 6 个路径，当前非忽略工作树 0 个路径。证据 github-legacy-project-propagation.json。清理范围初步收敛：旧 hay-pet-front 环境样例、旧配置/手动测试/文档及 Supabase .temp 文件；当前运行代码不依赖该标识。公开前应该在隔离副本模拟清理这些历史值以及未获许可的参考/测试截图，保留工作工程和原仓库不变；实际远程历史替换、凭据轮换、许可选择必须另行确认。

### 21:39 9102 GitHub 分发候选真实验收完成

- Shorebird no-upload 构建 exit0、正式 app ID、Flutter 3.44.4、managed 签名；实际 APK `HeyPet-2.0.0-9102-GITHUB-OFFLINE-DO-NOT-PUBLISH.apk`，86,557,219 B，SHA256 `803eebadeadb6d69f17f0f4e53ab53235199f7cfdc7266235991346bd8fd4e8d`，正式包名/2.0.0+9102/原正式证书验签通过，证据 github-native-9102/verified-apk-manifest.json。
- 独立 Android 16 x86_64 模拟器实际安装、启动、进入设置/关于、点击整包更新；热更新可检查、整包更新已从「未配置」变为「未能确认版本，请稍后重试」：当前私有仓库无 release，已独立实测匿名 HTTP 404，符合预期；不声称正式 GitHub release 下载通过。AndroidRuntime 无崩溃，about-checked.png/XML；自建 AVD 完整清理，APK SHA 未变（result.json 全 true）。
- 21:39 真实 Shorebird app list HeyPet 仍 - -，原 QA 保留；GitHub 仍 PRIVATE、releases 数 0。用户当前源码没有旧 Supabase 项目标识，对应值仅在6个历史路径中；公开前清理方案见上，不实际修改历史。
- 本轮已完成可独立执行的 GitHub Release 技术准备（固定地址、窄范围跳转和原始证书/版本门禁、一键本地构建、受控模拟器、公开前审查与草稿）。仍待以后公开前独立历史清理演练、第三方参考许可/根 LICENSE 确认、真实服务端及 ARM64 接入、用户另行批准公开/发布。D1 解耦延后。未提交、推送、打标签、发布或更改可见性。

### 21:52 公开前隔离历史清理演练（全部成功，正式仓库不动）

用户 21:48 要求继续；在正式工程被 Git 忽略且 ACL 受当前 Windows 用户/SYSTEM 保护的目录 `output/playwright/formal-release-prep-20261227/public-cleanup-rehearsal` 内，使用官方 PyPI git-filter-repo 2.47.0，校验 wheel SHA256，独立 fresh mirror --no-local（不共享对象/无 alternates、未传 --force）。工具只重写隔离镜像 `sanitized-mirror.git`，主动移除本地 origin，无任何远程。旧 Supabase anon JWT 与项目标识只在受限临时映射文件内精确替换（值不输出），映射文件执行后删除；所有历史剔除 reference/ui-design、reference/1.0_view、.playwright-cli、旧 Supabase .temp 及两份历史测试 CSV。不要把隔离副本当成正式源码或直接推送。

实际验证（rehearsal-result.json）：
- 317 → 317 commits；原 5 refs 全部映射到可达新 commit，所有分支 tip 除明确排除路径与精确替换外无其他变化；61 个唯一历史路径清理，现存匹配路径 0。
- 全部对象（含 blob/commit/tag）扫描 4378 个，无旧标识/JWT 匹配，无超过扫描上限对象；git fsck exit0，镜像 remote 为空。原 HEAD、所有 refs、Git status 和 1086 个当前非忽略文件 SHA256 基线前后完全一致；仅本记录在验证完成后追加。
- 对未提交的当前工作树创建独立 `public-worktree-preview`（1045 个普通文件，41 个参考文件按范围排除；898 个 flutter/frontend/server 文件逐字节相同，gitlinks 本身保留在镜像，预览不递归复制子模块）。源代码路径扫描无被移除目录的引用，只有 3 个文档路径提及；离线 catalog 生成一致、catalog 测试2/2、release plan 9/9、native config 静态检查0（snapshot-checks-result.json）。未重新做完整真实设备/后端运行，已有原始 9102 证据保持独立。
- 真实 GitHub CLI 仍 PRIVATE，0 releases，远端未修改。原工程本地全部参考资源保留。隔离演练只证明针对当前历史/工作树的方法有效；正式公开时必须先备份和审核当时最新 refs 与工作树，合法许可、剩余资源/隐私、生产配置检查，并由用户明确批准远端历史替换与可见性；不擅自删除历史、分支或提交。未公开、未发版、未推送。

后续必要步骤：明确许可和公开范围（剩余图像/第三方来源审查），将正式发布的最新提交纳入独立清理演练，用户批准迁移方案后才替换远端历史并公开/发布。既有一键构建、签名恢复、9102 GitHub/Shorebird 本地验收不需重复初始化。

### 公开候选最终复核

用户确认将当前源码整理提交并清理三个分支的历史后公开，暂不发布 APK 或补丁。最终隔离复制保留317个既有提交、去除64条参考/生成/未引用示例媒体及旧临时路径，精确替换旧项目标识和历史匿名密钥，并将已验证属同一账号的个人提交邮箱转为 GitHub noreply，保留作者名称。清理镜像对象扫描零命中、fsck通过，源工程已独立备份。当前源码预览895个产品文件一致；仅三份新增 Dart 文本由 CRLF 统一为 LF（内容不变），原生静态检查及11项Python测试通过，隔离候选Flutter四文件49项测试全部通过。GitHub公开后仍需正式版本、生产 API、实际 GitHub Release 与 ARM64 验收，不发布离线候选。

### 22:16 源码公开完成（未发行安装包）

用户明确批准公开当前源码。原仓库重写后旧提交仍可直接访问，故按用户再次确认的方案保留旧仓库为私有归档，以原仓库名称创建独立干净仓库。已复核匿名访问 [HeyPet 源码](https://github.com/yancongya/hay-pet) 与 main、README 均为 HTTP 200；此前旧提交及私有归档匿名 HTTP 404。清理后的完整历史和当前源码已推送，原三分支旧 tip 独立保存在私有归档与受保护本地备份。Windows 正式工作树已同步，保留本地未公开参考资料，不再跟踪这些资料。GitHub 公开的是源码，并未发布 APK、Shorebird 补丁或 Docker 服务；Release 数仍为0。正式发布所需实际服务端、ARM64 实机与首发审核留待后续。仓库当前未指定新的开源许可证。
