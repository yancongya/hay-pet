# Hay!Pet Mobile (Flutter)

Hay!Pet 2.0 移动端应用，使用 Flutter 开发。

## 技术栈

- **框架**: Flutter 3.x
- **状态管理**: Riverpod
- **路由**: go_router
- **网络请求**: http
- **图表**: fl_chart
- **本地存储**: shared_preferences

## 开发环境

### 1. 安装 Flutter SDK

```bash
# Windows
# 下载 Flutter SDK: https://docs.flutter.dev/get-started/install/windows

# Mac
brew install flutter
```

### 2. 安装依赖

```bash
cd flutter
flutter pub get
```

### 3. 运行应用

```bash
# Android 模拟器
flutter run -d android

# iOS 模拟器 (需要 Mac)
flutter run -d ios

# Web 浏览器
flutter run -d chrome

# Windows 桌面
flutter run -d windows
```

### 4. 热更新

修改代码后自动热更新，无需重新编译。

## 项目结构

```
flutter/
├── lib/
│   ├── main.dart          # 入口
│   ├── app.dart           # App 配置
│   ├── api/               # API 客户端
│   │   └── client.dart
│   ├── models/            # 数据模型
│   │   └── pet.dart
│   ├── providers/         # 状态管理
│   ├── screens/           # 页面
│   │   └── home/
│   ├── widgets/           # 组件
│   ├── utils/             # 工具函数
│   └── theme/             # 主题配置
│       └── theme.dart
├── pubspec.yaml           # 依赖配置
└── README.md
```

## API 配置

默认连接本地后端: `http://localhost:8080/api/v1`

修改 `lib/api/client.dart` 中的 `baseUrl` 可以切换到其他环境。

## 构建

```bash
# Android APK
flutter build apk

# iOS
flutter build ios

# Web
flutter build web

# Windows
flutter build windows
```
