# Hay!Pet 2.0

宠物成长记录与智能分析应用 — 从零重构版

## 核心价值

为宠物主人提供**一站式宠物健康管理平台**，集成档案管理、数据追踪、AI 智能分析、多端同步和数据安全保障。

## 愿景

打造一个**自托管、隐私优先、功能完整**的宠物管理解决方案，参照 BeeCount-Cloud 的成熟架构，实现：
- 数据完全自主掌控
- 多端实时同步
- 多重备份保障
- AI 驱动的健康洞察

## 技术架构

### 后端 (Python/FastAPI)
- **框架**: FastAPI + Uvicorn
- **数据库**: SQLite (WAL 模式) / PostgreSQL (生产可选)
- **ORM**: SQLAlchemy 2.0 + Alembic 迁移
- **认证**: JWT (access_token + refresh_token)
- **同步**: WebSocket 实时推送
- **备份**: rclone 多远端 + AES-256 加密

### 前端 (Vue 3)
- **框架**: Vue 3 + Vite + TypeScript
- **UI 库**: Ant Design Vue 4.x
- **状态管理**: Pinia
- **图表**: ECharts + Chart.js
- **HTTP**: Axios

### 部署
- **容器化**: Docker + Docker Compose
- **单容器**: 后端 + 前端静态文件一体化
- **数据持久化**: 单个 volume 挂载

## 核心功能模块

### 1. 用户系统
- 注册/登录/登出
- 设备管理 (查看/强制下线)
- 用户偏好设置
- 2FA 双因素认证 (可选)

### 2. 宠物档案
- 宠物 CRUD (姓名/类型/品种/生日/性别/头像/备注)
- 多宠物支持
- 宠物切换

### 3. 数据追踪
- **体重记录**: 记录/图表/趋势分析
- **健康事件**: 疫苗/驱虫/体检/疾病/用药/手术
- **花费记录**: 分类记账/统计/预算
- **提醒事项**: 定时提醒/优先级/完成状态

### 4. 媒体管理
- 照片/视频上传
- 相册浏览 (网格/瀑布流/时间线)
- 图片裁剪
- 存储路径管理

### 5. AI 智能分析
- 健康趋势预测
- 体重异常检测
- 行为模式识别
- 饮食建议生成
- MCP Server (LLM 自然语言交互)

### 6. 数据同步
- WebSocket 实时推送
- 增量同步 (基于 change_id)
- 冲突解决 (LWW + 设备 ID)
- 离线优先策略

### 7. 数据备份
- rclone 多远端支持 (S3/R2/WebDAV/Google Drive)
- AES-256 加密备份
- 定时自动备份 (APScheduler cron)
- 备份历史管理
- 一键恢复

### 8. 数据导入导出
- CSV 导入 (支持支付宝/微信账单)
- JSON 完整数据导入导出
- 数据验证与冲突处理

## API 设计

| 路由组 | 端点 | 说明 |
|---|---|---|
| `/api/v1/auth` | POST /register, /login, /refresh, /logout | 认证 |
| `/api/v1/pets` | GET /, POST /, PATCH /:id, DELETE /:id | 宠物 CRUD |
| `/api/v1/weight` | GET /:pet_id, POST /, PATCH /:id, DELETE /:id | 体重记录 |
| `/api/v1/events` | GET /:pet_id, POST /, PATCH /:id, DELETE /:id | 健康事件 |
| `/api/v1/expenses` | GET /:pet_id, POST /, PATCH /:id, DELETE /:id | 花费记录 |
| `/api/v1/reminders` | GET /:pet_id, POST /, PATCH /:id, DELETE /:id | 提醒事项 |
| `/api/v1/photos` | GET /:pet_id, POST /upload, DELETE /:id | 照片管理 |
| `/api/v1/backup` | GET /schedules, POST /run, GET /history | 备份管理 |
| `/api/v1/ai` | POST /analyze, POST /summary | AI 分析 |
| `/api/v1/sync` | GET /pull, POST /push | 多端同步 |
| `/api/v1/profile` | GET /me, PATCH /me | 用户偏好 |
| `/api/v1/import` | POST /csv, POST /json | 数据导入 |

## 数据库表结构

| 表名 | 用途 | 核心字段 |
|---|---|---|
| `users` | 用户认证 | id, email, password_hash, is_admin |
| `user_profiles` | 用户偏好 | user_id, display_name, avatar_url, ai_config_json |
| `pets` | 宠物档案 | id, user_id, name, type, species, birth_date, gender |
| `weight_records` | 体重记录 | id, pet_id, weight, date, notes |
| `event_records` | 健康事件 | id, pet_id, date, record_type, description |
| `record_types` | 事件类型 | id, value, label, color, is_system |
| `expense_records` | 花费记录 | id, pet_id, category, amount, date |
| `expense_categories` | 花费分类 | id, user_id, name, icon, color |
| `reminders` | 提醒事项 | id, pet_id, title, due_date, priority, is_completed |
| `photos` | 照片 | id, pet_id, url, storage_path |
| `sync_changes` | 同步事件流 | change_id, user_id, entity_type, action, payload_json |
| `backup_*` | 备份系统 | (参照 BeeCount-Cloud) |

## 参考资源

| 路径 | 用途 |
|---|---|
| `reference/BeeCount-Cloud/` | 后端架构、同步系统、备份系统参考 |
| `reference/hay-pet-v1/` | 旧版 Hay!Pet 代码 (Vue 3 + Element Plus + Supabase) |
| `reference/honeycomb/` | Skills/Plugins 结构参考 |
| `reference/ui-design/` | UI 设计素材 |

## 项目结构

```
hay!pet/
├── server/                       # FastAPI 后端
│   ├── src/
│   │   ├── models.py
│   │   ├── database.py
│   │   ├── config.py
│   │   ├── security.py
│   │   ├── main.py
│   │   ├── routers/
│   │   └── services/
│   ├── alembic/
│   ├── tests/
│   ├── server.py
│   ├── requirements.txt
│   └── Makefile
│
├── frontend/                     # Vue 3 前端
│   ├── src/
│   │   ├── api/
│   │   ├── stores/
│   │   ├── views/
│   │   ├── components/
│   │   ├── composables/
│   │   ├── router/
│   │   ├── styles/
│   │   ├── types/
│   │   └── utils/
│   ├── package.json
│   └── vite.config.ts
│
├── reference/                    # 参考代码 (git 排除)
├── .claude-plugin/
├── skills/
├── docs/
├── docker-compose.yml
├── Makefile
├── AGENTS.md
├── CLAUDE.md
└── .env.example
```

## 约束

- 单容器部署，零外部依赖 (SQLite)
- 数据不离开用户服务器
- 无广告、无订阅、无第三方追踪
- 中文优先，支持国际化扩展
