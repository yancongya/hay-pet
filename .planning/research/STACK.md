# 技术栈研究

## 后端技术栈

### FastAPI + SQLite + SQLAlchemy

**选择理由:**
- FastAPI: 高性能异步 Python 框架，自动 OpenAPI 文档
- SQLite: 零配置、单文件、WAL 模式支持高并发
- SQLAlchemy 2.0: 类型安全 ORM，支持异步
- Alembic: 数据库版本迁移

**BeeCount-Cloud 验证的配置:**
```python
# SQLite WAL 模式 + 性能优化
PRAGMA journal_mode=WAL
PRAGMA busy_timeout=5000
PRAGMA synchronous=NORMAL
PRAGMA foreign_keys=ON
PRAGMA cache_size=-64000
```

**依赖列表:**
```
fastapi
uvicorn[standard]
sqlalchemy[asyncio]
alembic
pydantic
pydantic-settings
python-jose[cryptography]
passlib[bcrypt]
python-multipart
aiofiles
```

### JWT 认证

**BeeCount-Cloud 模式:**
- access_token: 60 分钟过期
- refresh_token: 30 天过期，绑定设备
- 设备管理: 记录登录设备，支持强制下线
- PAT (Personal Access Token): 长期 token，供外部 API 使用

### 备份系统

**rclone + AES-256 加密:**
- 支持 S3/R2/WebDAV/Google Drive/OneDrive
- APScheduler cron 定时调度
- 备份文件为标准加密 ZIP
- 保留期自动清理

## 前端技术栈

### Vue 3 + Ant Design Vue 4.x

**Ant Design Vue 优势:**
- 企业级 UI 组件库
- 完善的 TypeScript 支持
- 丰富的组件 (60+)
- 良好的文档和社区
- Design Token 系统

**组件映射 (Element Plus → Ant Design Vue):**
| Element Plus | Ant Design Vue |
|---|---|
| el-button | a-button |
| el-input | a-input |
| el-select | a-select |
| el-table | a-table (columns 数组配置) |
| el-form | a-form (验证方式不同) |
| el-dialog | a-modal |
| el-card | a-card |
| el-tag | a-tag |
| el-upload | a-upload |
| el-message | message (API 方式) |

### 状态管理

**Pinia Composition API:**
```typescript
export const usePetStore = defineStore('pet', () => {
  const pets = ref<Pet[]>([])
  const currentPetId = ref<string | null>(null)
  
  const fetchPets = async () => { ... }
  const addPet = async (pet: Pet) => { ... }
  
  return { pets, currentPetId, fetchPets, addPet }
})
```

## 架构模式

### CQRS (Command Query Responsibility Segregation)

**BeeCount-Cloud 模式:**
- 写路径: 主表 (pets, weight_records, etc.)
- 读投影: 去范式化视图 (read_*_projection)
- 事件流: sync_changes 表

**优势:**
- 读写分离，查询性能优化
- 支持增量同步
- 事件溯源能力

### 多端同步

**BeeCount-Cloud 同步架构:**
1. 事件流 (sync_changes): append-only，记录所有变更
2. WebSocket: 实时推送到其他设备
3. 增量拉取: 基于 change_id 的增量同步
4. 冲突解决: Last-Write-Wins (LWW) + 设备 ID

**关键表:**
```sql
sync_changes (
  change_id BIGINT PRIMARY KEY AUTOINCREMENT,
  user_id UUID,
  entity_type VARCHAR(64),
  entity_id VARCHAR(255),
  action VARCHAR(16),  -- create/update/delete
  payload_json JSON,
  updated_at TIMESTAMPTZ,
  updated_by_device_id UUID
)
```

## 部署方案

### Docker 单容器

**BeeCount-Cloud Dockerfile 模式:**
```dockerfile
FROM python:3.11-slim
WORKDIR /app
COPY requirements.txt .
RUN pip install -r requirements.txt
COPY . .
# 构建前端
COPY frontend/dist /app/static
# 入口脚本: migrate + uvicorn
CMD ["sh", "-c", "alembic upgrade head && uvicorn server:app --host 0.0.0.0 --port 8080"]
```

**Docker Compose:**
```yaml
services:
  haypet:
    image: haypet:latest
    ports:
      - "8868:8080"
    volumes:
      - ./data:/data
    environment:
      - JWT_SECRET=your-secret-key
```
