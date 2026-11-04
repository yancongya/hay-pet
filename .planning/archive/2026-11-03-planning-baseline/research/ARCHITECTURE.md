# 架构研究

## 后端架构

### FastAPI 项目结构

```
server/
├── src/
│   ├── __init__.py
│   ├── models.py           # SQLAlchemy 模型
│   ├── database.py         # 数据库连接
│   ├── config.py           # Pydantic 配置
│   ├── security.py         # JWT + 密码哈希
│   ├── main.py             # FastAPI 入口
│   ├── routers/            # API 路由
│   │   ├── __init__.py
│   │   ├── auth.py         # 认证
│   │   ├── pets.py         # 宠物
│   │   ├── weight.py       # 体重
│   │   ├── events.py       # 事件
│   │   ├── expenses.py     # 花费
│   │   ├── reminders.py    # 提醒
│   │   ├── photos.py       # 照片
│   │   ├── backup.py       # 备份
│   │   ├── ai.py           # AI
│   │   ├── sync.py         # 同步
│   │   ├── profile.py      # 用户偏好
│   │   └── admin.py        # 管理
│   ├── services/           # 业务逻辑
│   │   ├── backup/
│   │   ├── ai/
│   │   └── sync/
│   └── projection.py       # 读投影
├── alembic/                # 数据库迁移
├── tests/                  # 测试
├── server.py               # uvicorn 入口
├── requirements.txt
└── Makefile
```

### 数据库模型设计

**参照 BeeCount-Cloud models.py:**

```python
from datetime import datetime, timezone
from uuid import uuid4
from sqlalchemy import String, DateTime, Boolean, Text, Float, ForeignKey, JSON
from sqlalchemy.orm import Mapped, mapped_column, relationship
from .database import Base

def utcnow() -> datetime:
    return datetime.now(timezone.utc)

class User(Base):
    __tablename__ = "users"
    
    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=lambda: str(uuid4()))
    email: Mapped[str] = mapped_column(String(255), unique=True, index=True)
    password_hash: Mapped[str] = mapped_column(String(255))
    is_admin: Mapped[bool] = mapped_column(Boolean, default=False)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow)

class Pet(Base):
    __tablename__ = "pets"
    
    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=lambda: str(uuid4()))
    user_id: Mapped[str] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    name: Mapped[str] = mapped_column(String(50))
    type: Mapped[str] = mapped_column(String(50))  # 猫/狗/鸟/鱼
    species: Mapped[str | None] = mapped_column(String(100), nullable=True)
    birth_date: Mapped[str | None] = mapped_column(String(10), nullable=True)
    gender: Mapped[str] = mapped_column(String(10), default="unknown")
    avatar_url: Mapped[str | None] = mapped_column(Text, nullable=True)
    notes: Mapped[str | None] = mapped_column(Text, nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow)
    updated_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow)
```

### JWT 认证流程

```
1. 用户登录 → 验证密码 → 生成 access_token + refresh_token
2. 前端存储 access_token (内存) + refresh_token (localStorage)
3. API 请求携带 Authorization: Bearer <access_token>
4. Token 过期 → 用 refresh_token 获取新 access_token
5. Refresh token 过期 → 重新登录
```

## 前端架构

### Vue 3 + Ant Design Vue 项目结构

```
frontend/
├── src/
│   ├── api/                # API 客户端
│   │   ├── client.ts       # Axios 封装
│   │   ├── auth.ts
│   │   ├── pets.ts
│   │   ├── weight.ts
│   │   └── ...
│   ├── stores/             # Pinia 状态
│   │   ├── auth.ts
│   │   ├── pet.ts
│   │   └── settings.ts
│   ├── views/              # 页面
│   │   ├── HomeView.vue
│   │   ├── LoginView.vue
│   │   ├── PetProfileView.vue
│   │   └── ...
│   ├── components/         # 组件
│   │   ├── common/
│   │   ├── dashboard/
│   │   └── ...
│   ├── composables/        # 组合式函数
│   ├── router/             # 路由
│   ├── styles/             # 样式
│   │   ├── tokens.css      # Design Tokens
│   │   └── global.css
│   ├── types/              # TypeScript 类型
│   ├── utils/              # 工具函数
│   ├── App.vue
│   └── main.ts
├── package.json
├── vite.config.ts
└── tsconfig.json
```

### API 客户端封装

```typescript
// api/client.ts
import axios from 'axios'

const client = axios.create({
  baseURL: '/api/v1',
  timeout: 10000,
})

// 请求拦截器: 添加 token
client.interceptors.request.use((config) => {
  const token = localStorage.getItem('access_token')
  if (token) {
    config.headers.Authorization = `Bearer ${token}`
  }
  return config
})

// 响应拦截器: 处理 401
client.interceptors.response.use(
  (response) => response,
  async (error) => {
    if (error.response?.status === 401) {
      // 尝试刷新 token
      const refreshed = await refreshToken()
      if (refreshed) {
        return client.request(error.config)
      }
      // 跳转登录
      window.location.href = '/login'
    }
    return Promise.reject(error)
  }
)

export default client
```

## 同步架构

### 事件流设计

```sql
-- 同步事件表
CREATE TABLE sync_changes (
  change_id INTEGER PRIMARY KEY AUTOINCREMENT,
  user_id TEXT NOT NULL,
  entity_type TEXT NOT NULL,  -- 'pet', 'weight_record', 'event_record', etc.
  entity_id TEXT NOT NULL,
  action TEXT NOT NULL,       -- 'create', 'update', 'delete'
  payload_json TEXT NOT NULL,
  updated_at TIMESTAMP NOT NULL,
  updated_by_device_id TEXT
);

-- 同步游标表
CREATE TABLE sync_cursors (
  user_id TEXT NOT NULL,
  device_id TEXT NOT NULL,
  last_cursor INTEGER NOT NULL DEFAULT 0,
  updated_at TIMESTAMP NOT NULL,
  PRIMARY KEY (user_id, device_id)
);
```

### WebSocket 消息格式

```json
{
  "type": "sync",
  "changes": [
    {
      "change_id": 123,
      "entity_type": "pet",
      "entity_id": "uuid-xxx",
      "action": "update",
      "payload": { "name": "小白" }
    }
  ]
}
```

## 备份架构

### rclone 配置

```ini
# rclone.conf
[s3]
type = s3
provider = AWS
access_key_id = xxx
secret_access_key = xxx
region = us-east-1

[crypt]
type = crypt
remote = s3:my-bucket/backups
password = xxx
password2 = xxx
```

### 备份流程

```
1. 打包 SQLite 数据库 + 附件 → tar.gz
2. AES-256 加密 → encrypted.zip
3. rclone 推送到多个远端
4. 记录备份历史
5. 清理过期备份
```
