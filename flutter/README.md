# Hay!Pet Flutter 客户端

本目录包含 Flutter 应用、Drift 本地数据库、providers、repositories、页面、原生工程及 Flutter 测试。数据模式和同步契约以 [`../docs/flutter/DATA_CONTRACT.md`](../docs/flutter/DATA_CONTRACT.md) 为准，验收平台边界见 [`../docs/flutter/TESTING_PLATFORMS.md`](../docs/flutter/TESTING_PLATFORMS.md)。

## 依赖与运行

```bash
flutter pub get
flutter analyze
```

从 `flutter/` 目录启动 Flutter Web，连接本地 FastAPI 并使用真实账号模式：

```bash
flutter run -d web-server --web-port 5190 --web-hostname 127.0.0.1 --dart-define=HAYPET_DEMO_PREVIEW=false
```

Windows 用户也可以从仓库根目录运行 PowerShell 实时预览脚本：

```powershell
powershell -ExecutionPolicy Bypass -File scripts/flutter-dev.ps1 -Port 5190 -RealData
```

该 `.ps1` 启动器依赖 Windows Flutter SDK 的 `flutter.bat`，不适用于 macOS/Linux。视觉 demo 需显式传入 `--dart-define=HAYPET_DEMO_PREVIEW=true` 或使用 Windows 启动器的 `-Demo`；demo 不能证明真实账号或同步功能。

运行 Flutter 测试时从仓库根目录使用共享包装器，它会检查 native asset hook 的假成功输出：

```bash
bash scripts/run-flutter-test.sh
```

## 目录

```text
lib/api/             HTTP 客户端
lib/database/        Drift schema 与数据库
lib/models/          领域模型
lib/providers/       Riverpod 状态与依赖注入
lib/repositories/    本地、远端及同步仓储
lib/screens/         页面与流程
lib/widgets/         可复用界面组件
test/                单元和组件测试
integration_test/    原生集成测试
android/、ios/       平台工程与权限配置
```

Android/iOS 设备能力必须通过对应模拟器或真机验证；Flutter Web 预览不能代替原生测试。
