# Hay!Pet 2.0

宠物成长记录与智能分析平台

## 功能特性

- 🐦 专注鹦鹉宠物管理（支持 12 种鹦鹉品种）
- 📊 数据洞察与趋势分析
- 📸 照片/视频管理
- 🤖 AI 智能助手（支持 MCP 协议）
- 📱 响应式设计，支持手机端
- 🌙 暗色模式
- 🌐 中英文国际化

## 快速开始

### Docker 部署（推荐）

```bash
# 1. 克隆项目
git clone https://github.com/your-repo/haypet-2.0.git
cd haypet-2.0

# 2. 启动
docker compose up -d

# 3. 查看管理员凭证
docker compose logs haypet | grep -A 10 "管理员"

# 4. 访问 http://localhost:5180
```

### 本地开发

**后端**
```bash
cd server
make setup      # 创建 venv + 安装依赖
make migrate    # 运行数据库迁移
make dev        # 启动开发服务器 (端口 8080)
```

**前端**
```bash
cd frontend
npm install     # 安装依赖
npm run dev     # 启动 Vite 开发服务器 (端口 5180)
```

## 技术栈

| 层 | 选型 |
|---|------|
| 后端 | FastAPI + SQLAlchemy + Alembic |
| 数据库 | SQLite (WAL) / PostgreSQL (可选) |
| 前端 | Vue 3 + Vite + TypeScript |
| UI | Ant Design Vue 4.x |
| 图标 | Lucide Vue |
| 状态管理 | Pinia |
| 国际化 | vue-i18n |

## 项目结构

```
hay!pet/
├── server/              # FastAPI 后端
│   ├── src/
│   │   ├── api/         # API 路由
│   │   ├── models.py    # SQLAlchemy 模型
│   │   ├── config.py    # 配置
│   │   └── security.py  # JWT + 密码
│   ├── alembic/         # 数据库迁移
│   └── tests/           # 测试
├── frontend/            # Vue 3 前端
│   ├── src/
│   │   ├── api/         # API 客户端
│   │   ├── stores/      # Pinia 状态
│   │   ├── views/       # 页面组件
│   │   ├── components/  # 通用组件
│   │   └── config/      # 配置文件
│   └── package.json
├── Dockerfile           # Docker 构建
├── docker-compose.yml   # Docker Compose
└── docs/                # 文档
```

## 文档

- [部署指南](docs/deployment.md)
- [API 文档](docs/api.md)

## 许可证

MIT License
