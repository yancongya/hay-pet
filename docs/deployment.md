# 部署指南

## 1. Docker 部署（推荐）

### 1.1 默认 SQLite 方案

```bash
# 构建并启动
docker compose up -d --build

# 查看日志
docker compose logs -f haypet

# 查看管理员凭证
docker compose logs haypet | grep -A 10 "管理员"
```

- 数据目录: `./data:/data`
- 默认端口: `5180:8080`
- 数据库: `sqlite:////data/haypet.db`

### 1.2 PostgreSQL 方案

```bash
# 使用 PostgreSQL overlay
docker compose -f docker-compose.yml -f docker-compose.postgres.yml up -d --build
```

### 1.3 升级

```bash
# 拉取最新代码
git pull

# 重新构建并启动
docker compose up -d --build
```

## 2. 健康检查

| 端点 | 用途 |
|------|------|
| `GET /healthz` | 存活探针 |
| `GET /ready` | 就绪探针（检查 DB） |

```bash
# 检查存活
curl http://localhost:5180/healthz

# 检查就绪
curl http://localhost:5180/ready
```

## 3. 环境变量

| 变量 | 默认值 | 说明 |
|------|--------|------|
| `DATABASE_URL` | `sqlite:///./haypet.db` | 数据库连接串 |
| `JWT_SECRET` | 自动生成 | JWT 签名密钥 |
| `CORS_ORIGINS` | `["http://localhost:5180"]` | CORS 允许源 |
| `REGISTRATION_ENABLED` | `true` | 开放注册 |
| `TZ` | `Asia/Shanghai` | 时区 |

## 4. 数据备份

### SQLite 备份

```bash
# 在线备份（无需停服）
sqlite3 data/haypet.db ".backup data/backups/haypet-$(date +%Y%m%d).db"
```

### 恢复

```bash
# 停止服务
docker compose down

# 恢复数据库
cp data/backups/haypet-20260628.db data/haypet.db

# 重启服务
docker compose up -d
```

## 5. 反向代理

建议在前面套一层 Nginx/Caddy 做 HTTPS + 域名。

### Nginx 配置示例

```nginx
server {
    listen 80;
    server_name your-domain.com;
    return 301 https://$server_name$request_uri;
}

server {
    listen 443 ssl http2;
    server_name your-domain.com;

    ssl_certificate /path/to/cert.pem;
    ssl_certificate_key /path/to/key.pem;

    location / {
        proxy_pass http://localhost:5180;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }
}
```

## 6. 安全建议

1. **修改 JWT_SECRET**: 使用随机 32+ 字节字符串
2. **关闭注册**: 生产环境设置 `REGISTRATION_ENABLED=false`
3. **配置 CORS**: 设置为你的域名
4. **启用 HTTPS**: 使用反向代理
5. **定期备份**: 配置自动备份脚本
