# Hay!Pet 2.0 完全重构计划

## 总体架构

参照 BeeCount-Cloud，采用 **单仓双端** 模式：

```
hay!pet/                          # 根目录
├── server/                       # Python/FastAPI 后端（新建）
│   ├── src/
│   │   ├── models.py             # SQLAlchemy 数据模型
│   │   ├── database.py           # 数据库连接（SQLite + WAL）
│   │   ├── config.py             # Pydantic 配置管理
│   │   ├── security.py           # JWT 认证 + 密码哈希
│   │   ├── main.py               # FastAPI 入口
│   │   ├── routers/              # API 路由
│   │   │   ├── auth.py           # 注册/登录/刷新token
│   │   │   ├── pets.py           # 宠物 CRUD
│   │   │   ├── weight.py         # 体重记录
│   │   │   ├── events.py         # 健康事件
│   │   │   ├── expenses.py       # 花费记录
│   │   │   ├── reminders.py      # 提醒事项
│   │   │   ├── photos.py         # 照片管理
│   │   │   ├── sync.py           # 多端同步
│   │   │   ├── backup.py         # 备份管理
│   │   │   ├── ai.py             # AI 分析接口
│   │   │   ├── profile.py        # 用户偏好
│   │   │   ├── import_data.py    # 数据导入
│   │   │   └── admin.py          # 管理后台
│   │   ├── services/             # 业务逻辑
│   │   │   ├── backup/           # 备份服务（rclone + AES-256）
│   │   │   ├── ai/               # AI 分析服务
│   │   │   └── sync/             # 同步服务
│   │   └── projection.py         # 读投影（CQRS）
│   ├── alembic/                  # 数据库迁移
│   ├── tests/                    # pytest 测试
│   ├── server.py                 # uvicorn 入口
│   ├── requirements.txt          # Python 依赖
│   ├── Makefile                  # 开发命令
│   └── Dockerfile                # 容器化
│
├── frontend/                     # Vue 3 前端（新建）
│   ├── src/
│   │   ├── api/                  # API 客户端层
│   │   │   ├── client.ts         # axios/fetch 封装
│   │   │   ├── auth.ts           # 认证 API
│   │   │   ├── pets.ts           # 宠物 API
│   │   │   ├── records.ts        # 记录 API
│   │   │   └── backup.ts         # 备份 API
│   │   ├── stores/               # Pinia 状态管理
│   │   │   ├── auth.ts           # 认证状态
│   │   │   ├── pet.ts            # 宠物状态
│   │   │   ├── dashboard.ts      # 仪表盘配置
│   │   │   └── settings.ts       # 设置状态
│   │   ├── views/                # 页面组件
│   │   │   ├── HomeView.vue
│   │   │   ├── PetProfileView.vue
│   │   │   ├── WeightTrackingView.vue
│   │   │   ├── ExpenseTrackingView.vue
│   │   │   ├── PhotoAlbumView.vue
│   │   │   ├── EventRecordsView.vue
│   │   │   ├── RemindersView.vue
│   │   │   ├── AiSummaryView.vue
│   │   │   ├── SettingsView.vue
│   │   │   └── LoginView.vue
│   │   ├── components/           # 通用组件
│   │   │   ├── dashboard/        # 仪表盘卡片
│   │   │   ├── common/           # 通用组件
│   │   │   ├── pet/              # 宠物相关
│   │   │   ├── ai/               # AI 相关
│   │   │   └── media/            # 媒体相关
│   │   ├── composables/          # 组合式函数
│   │   ├── router/               # 路由配置
│   │   ├── styles/               # 样式系统
│   │   │   ├── tokens.css        # Design Tokens
│   │   │   ├── ant-theme.css     # Ant Design 主题覆盖
│   │   │   └── global.css        # 全局样式
│   │   ├── types/                # TypeScript 类型
│   │   ├── utils/                # 工具函数
│   │   ├── App.vue
│   │   └── main.ts
│   ├── package.json
│   ├── vite.config.ts
│   ├── tsconfig.json
│   └── index.html
│
├── reference/                    # 参考代码（git 排除）
│   ├── BeeCount-Cloud/           # BeeCount 后端参考
│   ├── BeeCount/                 # BeeCount 移动端参考
│   ├── honeycomb/                # Skills/Plugins 参考
│   └── hay-pet-v1/               # 旧版 Hay!Pet 代码 ← 新增
│
├── .claude-plugin/               # Claude Code 插件
│   └── marketplace.json
├── skills/                       # AI Skills
│   └── haypet-dev/
│       └── SKILL.md
├── docs/                         # 文档
│   ├── DEPLOYMENT.md
│   ├── SYNC_ARCHITECTURE.md
│   └── MIGRATION.md
├── docker-compose.yml            # Docker 部署
├── .gitignore                    # Git 排除规则
├── .env.example                  # 环境变量模板
├── AGENTS.md                     # AI 助手指引
├── CLAUDE.md                     # Claude Code 指引
└── Makefile                      # 根目录命令
```

## 第一阶段：项目初始化

### 1.1 Git 分支与目录准备

```bash
# 创建重构分支
git checkout -b refactor/v2

# 复制现有代码到 reference 目录
cp -r hay-pet-front reference/hay-pet-v1

# 创建根目录 .gitignore，排除 reference
echo "reference/" >> .gitignore
```

### 1.2 后端初始化

```bash
mkdir server
cd server

# Python 虚拟环境
python -m venv .venv
source .venv/bin/activate  # Windows: .venv\Scripts\activate

# 依赖
pip install fastapi uvicorn sqlalchemy alembic pydantic pydantic-settings
pip install python-jose[cryptography] passlib[bcrypt]
pip install python-multipart aiofiles
pip freeze > requirements.txt
```

### 1.3 前端初始化

```bash
npm create vite@latest frontend -- --template vue-ts
cd frontend

# Ant Design Vue + 相关依赖
npm install ant-design-vue @ant-design/icons-vue
npm install pinia vue-router@4 axios dayjs
npm install echarts vue-echarts chart.js vue-chartjs
npm install @vueuse/core @vueuse/integrations
npm install sass

# 开发依赖
npm install -D vitest @vue/test-utils jsdom
```

## 第二阶段：后端核心（FastAPI + SQLite）

### 2.1 数据库模型设计

参照 BeeCount-Cloud 的 `models.py`，设计 Hay!Pet 专用模型：

| 表名 | 字段 | 说明 |
|---|---|---|
| `users` | id, email, password_hash, is_admin, created_at | 用户认证 |
| `user_profiles` | user_id, display_name, avatar_url, theme, ai_config_json, primary_currency | 用户偏好 |
| `pets` | id, user_id, name, type, species, birth_date, gender, avatar_url, notes, created_at | 宠物档案 |
| `weight_records` | id, pet_id, weight, date, notes, created_at | 体重记录 |
| `event_records` | id, pet_id, date, record_type, description, next_due_date, created_at | 健康事件 |
| `record_types` | id, value, label, color, is_system | 事件类型 |
| `expense_records` | id, pet_id, category, amount, currency, date, description, created_at | 花费记录 |
| `expense_categories` | id, user_id, name, icon, color, sort_order | 花费分类 |
| `reminders` | id, pet_id, title, notes, due_date, priority, is_completed, created_at | 提醒事项 |
| `photos` | id, pet_id, url, name, size, type, storage_path, created_at | 照片 |
| `sync_changes` | change_id, user_id, entity_type, entity_id, action, payload_json, updated_at | 同步事件流 |
| `backup_*` | (参照 BeeCount) | 备份系统 |

### 2.2 API 路由设计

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

### 2.3 关键特性

参照 BeeCount-Cloud 实现：
- **JWT 认证**：access_token (60min) + refresh_token (30天)
- **设备管理**：记录登录设备，支持强制下线
- **SQLite WAL 模式**：高并发读写不阻塞
- **Alembic 迁移**：版本化数据库变更
- **CORS 配置**：前后端分离开发

## 第三阶段：前端重构（Vue 3 + Ant Design Vue）

### 3.1 Design Tokens 系统

创建统一的设计令牌：

```css
/* styles/tokens.css */
:root {
  /* 色彩系统 */
  --color-primary: #1677ff;
  --color-success: #52c41a;
  --color-warning: #faad14;
  --color-error: #ff4d4f;
  
  /* 宠物主题色 */
  --color-cat: #ff9c6e;
  --color-dog: #69b1ff;
  --color-bird: #b7eb8f;
  --color-fish: #87e8de;
  
  /* 间距 */
  --space-xs: 4px;
  --space-sm: 8px;
  --space-md: 16px;
  --space-lg: 24px;
  --space-xl: 32px;
  
  /* 圆角 */
  --radius-sm: 4px;
  --radius-md: 8px;
  --radius-lg: 12px;
  --radius-full: 9999px;
  
  /* 字体 */
  --font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, 'PingFang SC', 'Microsoft YaHei';
  --font-size-xs: 12px;
  --font-size-sm: 14px;
  --font-size-md: 16px;
  --font-size-lg: 20px;
  --font-size-xl: 24px;
  --font-size-2xl: 32px;
  
  /* 阴影 */
  --shadow-sm: 0 1px 2px rgba(0,0,0,0.05);
  --shadow-md: 0 4px 6px rgba(0,0,0,0.07);
  --shadow-lg: 0 10px 15px rgba(0,0,0,0.1);
  
  /* 动画 */
  --transition-fast: 0.15s ease;
  --transition-normal: 0.3s ease;
  --transition-slow: 0.5s ease;
}
```

### 3.2 Ant Design Vue 主题定制

```ts
// main.ts
import { createApp } from 'vue'
import Antd from 'ant-design-vue'
import 'ant-design-vue/dist/reset.css'
import './styles/tokens.css'

const app = createApp(App)
app.use(Antd)
```

### 3.3 组件映射表（EP → Ant Design Vue）

| Element Plus | Ant Design Vue | 说明 |
|---|---|---|
| `el-button` | `a-button` | 按钮 |
| `el-input` | `a-input` / `a-textarea` | 输入框 |
| `el-select` | `a-select` | 下拉选择 |
| `el-date-picker` | `a-date-picker` | 日期选择 |
| `el-table` | `a-table` | 表格（列配置方式不同） |
| `el-form` | `a-form` | 表单（验证方式不同） |
| `el-dialog` | `a-modal` | 对话框 |
| `el-card` | `a-card` | 卡片 |
| `el-tag` | `a-tag` | 标签 |
| `el-upload` | `a-upload` | 上传 |
| `el-progress` | `a-progress` | 进度条 |
| `el-skeleton` | `a-skeleton` | 骨架屏 |
| `el-empty` | `a-empty` | 空状态 |
| `el-tabs` | `a-tabs` | 标签页 |
| `el-menu` | `a-menu` | 菜单 |
| `el-tooltip` | `a-tooltip` | 提示 |
| `el-popover` | `a-popover` | 弹出框 |
| `el-message` | `message` | 消息提示（API 方式） |
| `el-notification` | `notification` | 通知 |
| `elMessageBox` | `Modal.confirm` | 确认对话框 |

### 3.4 视图重写计划

| 阶段 | 视图 | 优先级 | 预估工时 |
|---|---|---|---|
| P0 | LoginView + 路由守卫 | 最高 | 0.5天 |
| P0 | HomeView (Dashboard) | 最高 | 1天 |
| P1 | PetProfileView | 高 | 1.5天 |
| P1 | WeightTrackingView | 高 | 2天 |
| P2 | ExpenseTrackingView | 中 | 2天 |
| P2 | EventRecordsView | 中 | 1.5天 |
| P2 | RemindersView | 中 | 1.5天 |
| P3 | PhotoAlbumView | 中 | 2天 |
| P3 | AiSummaryView | 低 | 1天 |
| P3 | SettingsView | 低 | 1.5天 |

## 第四阶段：同步与备份系统

### 4.1 多端同步（参照 BeeCount）

- **事件流**：`sync_changes` 表记录所有变更
- **WebSocket**：实时推送变更到其他设备
- **冲突解决**：Last-Write-Wins (LWW) + 设备 ID
- **增量同步**：基于 `change_id` 的增量拉取

### 4.2 数据备份（参照 BeeCount）

- **rclone 多远端**：支持 S3/R2/WebDAV/Google Drive
- **AES-256 加密**：备份文件加密存储
- **定时任务**：APScheduler cron 调度
- **保留策略**：自动清理过期备份

### 4.3 数据导入导出

- **CSV 导入**：支持支付宝/微信账单格式
- **JSON 导入导出**：完整数据备份
- **数据验证**：导入时校验数据完整性

## 第五阶段：AI 集成

### 5.1 AI 分析接口

参照 BeeCount 的 AI 模块，但针对宠物场景：

| 功能 | 说明 |
|---|---|
| 健康趋势分析 | 基于体重/事件数据的健康趋势预测 |
| 行为模式识别 | 基于事件记录的行为分析 |
| 饮食建议 | 基于花费/体重的饮食建议 |
| 异常检测 | 体重异常波动、健康事件异常等 |

### 5.2 MCP Server

参照 BeeCount 实现 MCP Server，支持：
- 自然语言查询宠物数据
- AI 生成报告
- 智能提醒

## 第六阶段：Skills & Plugins

### 6.1 Claude Code 插件

```
.claude-plugin/
└── marketplace.json    # 插件市场配置
```

### 6.2 Skills

```
skills/
└── haypet-dev/
    └── SKILL.md        # Hay!Pet 开发规范 Skill
```

## 执行顺序

```
Phase 1: 项目初始化 + 后端骨架     → 新分支、目录结构、FastAPI 入口
Phase 2: 后端核心 API              → Auth + Pets + Weight + Events
Phase 3: 前端骨架                  → Vue 3 + Ant Design Vue + 路由
Phase 4: 前端核心页面              → Login + Home + PetProfile + Weight
Phase 5: 后端扩展 API              → Expenses + Reminders + Photos
Phase 6: 前端扩展页面              → 剩余页面重写
Phase 7: 同步与备份                → WebSocket + rclone 备份
Phase 8: AI 集成                   → 分析接口 + MCP Server
Phase 9: Skills & Plugins          → Claude Code 插件
Phase 10: 测试与部署               → 单元测试 + Docker + 文档
```

## 风险与注意事项

1. **Ant Design Vue 表格差异**：EP 的 `el-table-column` 是 slot 方式，Ant Design 的 `a-table` 用 `columns` 数组配置，需要完全重写
2. **表单验证差异**：两者的表单验证 API 不同，需要逐个适配
3. **图标系统替换**：87 个文件的 EP 图标需要全部替换为 `@ant-design/icons-vue`
4. **样式隔离**：Ant Design Vue 的样式可能与现有自定义样式冲突，需要仔细调试
5. **数据迁移**：旧版 Supabase 数据需要迁移到新 SQLite 数据库
