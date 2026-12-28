# R1 自建服务端多实例验收

## R1 23:27 首轮回归与真实多实例证据

- Windows Flutter 相关回归 146/146，之后 AI Chat 16/16（旧测试显式等待真实会话初始化；增加 A/B 账号聊天持久空间测试）。静态全量 analyze 0。Windows 全量 r2 3921 passed / 11 skipped / 6 failures，六项既有 Windows errno1314 符号链接创建限制原名一致，未降低 Windows 权限；Linux 最新源码定向补验进行中。全量运行之后最后增加「未连接服务端时不向默认主机发送 AI 请求」，仅对应受控 AI/endpoint/credentials 定向回归与 analyze 再验证中。首次全量 3918/11/8，额外两项旧 AI 单测缺少会话就绪前提；没有隐藏失败。
- Docker 真实 `docker run` 两独立实例 A/B Web HTTP200、capabilities APIv1；客户端 A/B 同名真实 QA 注册、不同测试宠物，切回 A 正常认证与原记录/本地 namespace 保留。首次 Flutter widget 测试 binding 拦截真实请求 HTTP400，改为普通真实 HTTP smoke test，r2 通过，专用容器已删除（r1-real-two-instances-r2-result.json）。
- Docker Compose 真实两独立项目：18103/18104，独立数据目录，JWT_SECRET 留空触发既有 BeeCount 式 bootstrap 自动生成。密钥 SHA 对比不同（不输出密钥或 digest），重启 A 后保持原密钥，Web HTTP200/APIv1；清理两个专用容器/网络/数据目录（compose-two-instance-result.json exit0 cleanup=true）。非生产部署。
- Android 打包入口 ApiBaseUrl 可省略，PlanOnly 不含个人服务地址，正式 GitHub URL 保留。物理手机 ADB 未连接，后续真实 ARM64 才能完成 R2。按当前验证后的源码构建本地严格签名候选，不上传、不公开发行。

## R1 23:32 验收补充

- 最终 AI/媒体/端点测试 23/23，通过针对性静态检查（`r1-last-focused-result.json`、`r1-last-analyze-result.json` 均 exit 0）。全量 Windows 3921 通过、11 跳过、6 项仅链接创建权限受限；六项使用 Linux 容器、最新源码与完整资产复测，实际 6/6 通过，容器已移除（`r1-linux-six-r3-result.json`）。未修改 Windows 权限。前两次 Linux 启动未形成测试结果（PATH/缺少配置资产），不计入通过。
- R3 开始执行正式 2.0.0+1 本地签名候选构建，无默认服务器地址、不上传、不发布；R2 物理 ARM64 仍未接入。
## 23:37 真实签名 APK 及 Android 界面验收

- 正式包 2.0.0+1，包名 io.github.yancongya.heypet；86,802,975 B，SHA-256 `63785a7b943115eeec1ee80bdcc8f699a8daceac2d6263057b862990f50ddfff`，签名证书 SHA-256 `87322b3f36c6a406616d6f2e2dfcc8f8ae0a21579068e9cbb3cc101a03eac844`。aapt 核对版本、`arm64-v8a` / `armeabi-v7a` / `x86_64`，实际签名验证成功。候选 `output/release-candidates/android-2.0.0-1-20261227-233035/`，保存 APK、android-direct-manifest.json、Shorebird 离线导出。无预置 API 地址，无上传/发布。
- 真正 x86_64 Android 模拟器安装该份签名 APK，默认离线、保存现实未连接的两个保留测试域名、自动补全 api/v1、A→B→A、重启后两地址与 A 选择持久化；AndroidRuntime 无 fatal，APK SHA 不变，模拟器专属目录已清理。`output/playwright/r1-server-endpoints-20261227/native-r1-endpoints/result.json` 为 success=true / cleanup=true / apkHashVerified=true；截图 02-default-offline.png、05-switch-a.png、06-restart-persistence.png。真实 HTTP 的双 Docker 登录及数据隔离另见前节，并非模拟器访问测试域名。
- R1 约定功能及本地验收完成。R3 本地候选准备完成但不等于发布；R2 实际 ARM64 手机尚未连接，需实机完成后再作正式发行决定。D1 保持后续专项。