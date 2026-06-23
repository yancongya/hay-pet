# 陷阱与注意事项

## 后端陷阱

### 1. SQLite 并发问题

**问题:** 默认 journal_mode=DELETE + busy_timeout=0 在多 worker 下会报 "database is locked"

**解决:**
```python
@event.listens_for(engine, "connect")
def _sqlite_pragmas(dbapi_conn, _):
    cur = dbapi_conn.cursor()
    cur.execute("PRAGMA journal_mode=WAL")
    cur.execute("PRAGMA busy_timeout=5000")
    cur.execute("PRAGMA synchronous=NORMAL")
    cur.execute("PRAGMA foreign_keys=ON")
    cur.close()
```

### 2. JWT 密钥管理

**问题:** 开发环境使用弱密钥，生产环境忘记更换

**解决:**
- 启动时检查 JWT_SECRET 长度 (>= 32 字节)
- 生产环境强制要求非默认密钥
- 使用 `.env.local` 覆盖 `.env`

### 3. 数据库迁移顺序

**问题:** 多个 migration 文件顺序混乱导致数据丢失

**解决:**
- Alembic 自动按时间排序
- 每次迁移都测试回滚
- 不要修改已提交的 migration 文件

### 4. 密码哈希

**问题:** 使用弱哈希算法或明文存储密码

**解决:**
```python
from passlib.context import CryptContext

pwd_context = CryptContext(schemes=["bcrypt"], deprecated="auto")

def verify_password(plain_password: str, hashed_password: str) -> bool:
    return pwd_context.verify(plain_password, hashed_password)

def get_password_hash(password: str) -> str:
    return pwd_context.hash(password)
```

## 前端陷阱

### 1. Ant Design Vue 表格差异

**问题:** Element Plus 的 `el-table-column` 是 slot 方式，Ant Design 的 `a-table` 用 `columns` 数组

**Element Plus:**
```vue
<el-table :data="list">
  <el-table-column prop="name" label="姓名" />
  <el-table-column prop="age" label="年龄" />
</el-table>
```

**Ant Design Vue:**
```vue
<a-table :columns="columns" :data-source="list" />
```

```typescript
const columns = [
  { title: '姓名', dataIndex: 'name', key: 'name' },
  { title: '年龄', dataIndex: 'age', key: 'age' },
]
```

### 2. 表单验证差异

**问题:** 两者的表单验证 API 完全不同

**Element Plus:**
```vue
<el-form ref="formRef" :model="form" :rules="rules">
  <el-form-item prop="name">
    <el-input v-model="form.name" />
  </el-form-item>
</el-form>
```

**Ant Design Vue:**
```vue
<a-form :model="form" :rules="rules" ref="formRef">
  <a-form-item name="name">
    <a-input v-model:value="form.name" />
  </a-form-item>
</a-form>
```

### 3. 图标系统替换

**问题:** 87 个文件的 Element Plus 图标需要全部替换

**Element Plus:**
```vue
import { Edit, Delete } from '@element-plus/icons-vue'
```

**Ant Design Vue:**
```vue
import { EditOutlined, DeleteOutlined } from '@ant-design/icons-vue'
```

### 4. 消息提示差异

**问题:** 870+ 处 `ElMessage` 调用需要替换

**Element Plus:**
```typescript
import { ElMessage } from 'element-plus'
ElMessage.success('操作成功')
```

**Ant Design Vue:**
```typescript
import { message } from 'ant-design-vue'
message.success('操作成功')
```

## 同步陷阱

### 1. 冲突解决

**问题:** 多端同时修改同一数据导致冲突

**解决:**
- 使用 Last-Write-Wins (LWW) 策略
- 每条记录保存 `updated_at` 和 `updated_by_device_id`
- 同步时比较时间戳，保留最新修改

### 2. 增量同步游标

**问题:** 游标丢失或错误导致数据重复或丢失

**解决:**
- 游标存储在服务端 (sync_cursors 表)
- 每次同步后更新游标
- 断线重连后从上次游标继续

### 3. 离线修改队列

**问题:** 离线时的修改无法同步

**解决:**
- 前端维护离线修改队列
- 恢复网络后批量推送
- 使用 idempotency_key 防止重复

## 备份陷阱

### 1. rclone 配置安全

**问题:** rclone.conf 包含敏感凭证

**解决:**
- rclone.conf 权限设为 0600
- 使用 crypt 远端加密
- 不要将 rclone.conf 提交到 git

### 2. 备份文件大小

**问题:** 备份文件过大导致上传超时

**解决:**
- 压缩后分片上传
- 设置合理的超时时间
- 记录上传进度

### 3. 恢复隔离

**问题:** 恢复操作覆盖生产数据

**解决:**
- 恢复到隔离目录 (`data/restore/`)
- 用户手动确认后替换
- 保留原数据备份

## 部署陷阱

### 1. Docker volume 权限

**问题:** 容器内用户无权写入 volume

**解决:**
```dockerfile
RUN chown -R appuser:appuser /data
VOLUME ["/data"]
```

### 2. 时区问题

**问题:** 容器时区与用户时区不一致

**解决:**
```yaml
environment:
  - TZ=Asia/Shanghai
```

### 3. 数据持久化

**问题:** 容器重建丢失数据

**解决:**
```yaml
volumes:
  - ./data:/data
```
