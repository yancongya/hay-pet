# CloudFlare 配置详细指南

## 第一步：注册CloudFlare账号

### 1. 访问CloudFlare官网
- 打开 https://www.cloudflare.com
- 点击右上角 "Sign Up" 注册账号
- 使用邮箱注册（建议使用常用邮箱）

### 2. 验证邮箱
- 查收验证邮件并点击验证链接
- 完成邮箱验证

## 第二步：安装和配置Wrangler CLI

### 1. 安装Node.js（如果还没安装）
```bash
# 检查是否已安装Node.js
node --version
npm --version

# 如果没有安装，请访问 https://nodejs.org 下载安装
```

### 2. 安装Wrangler CLI
```bash
# 全局安装Wrangler
npm install -g wrangler

# 验证安装
wrangler --version
```

### 3. 登录CloudFlare
```bash
# 登录CloudFlare账号
wrangler login
```

这会打开浏览器，要求您：
1. 登录CloudFlare账号
2. 授权Wrangler访问您的账号
3. 完成后回到终端

### 4. 验证登录状态
```bash
# 查看当前登录信息
wrangler whoami
```

应该显示您的邮箱和Account ID。

## 第三步：创建必要的CloudFlare资源

### 1. 创建KV命名空间
```bash
# 进入项目目录
cd hay-pet-front/workers/openlist-api

# 创建生产环境KV命名空间
wrangler kv:namespace create "OPENLIST_KV"

# 创建预览环境KV命名空间
wrangler kv:namespace create "OPENLIST_KV" --preview
```

执行后会显示类似信息：
```
🌀 Creating namespace with title "openlist-api-OPENLIST_KV"
✨ Success!
Add the following to your configuration file in your kv_namespaces array:
{ binding = "OPENLIST_KV", id = "abcd1234efgh5678" }
```

**记录这些ID，稍后需要用到！**

### 2. 创建R2存储桶
```bash
# 创建R2存储桶
wrangler r2 bucket create hay-pet-openlist
```

成功后会显示：
```
✨ Created bucket 'hay-pet-openlist'
```

### 3. 查看创建的资源
```bash
# 查看KV命名空间
wrangler kv:namespace list

# 查看R2存储桶
wrangler r2 bucket list
```

## 第四步：配置项目文件

### 1. 更新wrangler.toml配置
编辑 `workers/openlist-api/wrangler.toml` 文件：

```toml
name = "hay-pet-openlist-api"
main = "src/index.js"
compatibility_date = "2024-01-01"

# 更新KV命名空间ID（替换为第三步获得的实际ID）
[[kv_namespaces]]
binding = "OPENLIST_KV"
id = "abcd1234efgh5678"                    # 替换为实际的生产环境ID
preview_id = "preview1234abcd5678"         # 替换为实际的预览环境ID

# R2存储桶配置
[[r2_buckets]]
binding = "OPENLIST_R2"
bucket_name = "hay-pet-openlist"

# 环境变量配置
[vars]
OPENLIST_DOMAIN = "https://hay-pet-openlist-api.your-subdomain.workers.dev"  # 稍后更新
ADMIN_USERNAME = "admin"
ADMIN_PASSWORD = "your-secure-password-123"    # 请设置强密码
JWT_SECRET = "your-jwt-secret-key-456"         # 请设置随机密钥

# 开发环境配置
[env.development]
vars = { OPENLIST_DOMAIN = "http://localhost:8787" }

# 生产环境配置（如果有自定义域名）
[env.production]
# routes = [
#   { pattern = "your-domain.com/api/openlist/*", zone_name = "your-domain.com" }
# ]
```

### 2. 安装项目依赖
```bash
# 在workers/openlist-api目录下
npm install
```

## 第五步：部署Workers

### 1. 测试部署（开发环境）
```bash
# 启动开发服务器
npm run dev
# 或者
wrangler dev
```

这会在本地启动开发服务器，通常在 http://localhost:8787

### 2. 部署到生产环境
```bash
# 部署到CloudFlare Workers
npm run deploy
# 或者
wrangler deploy
```

成功后会显示：
```
✨ Success! Uploaded 1 files (x.xx sec)
✨ Deployment complete! Take a flight over to https://hay-pet-openlist-api.your-subdomain.workers.dev to see your worker in action.
```

### 3. 更新域名配置
复制部署成功后显示的URL，更新 `wrangler.toml` 中的 `OPENLIST_DOMAIN`：

```toml
[vars]
OPENLIST_DOMAIN = "https://hay-pet-openlist-api.your-subdomain.workers.dev"
```

然后重新部署：
```bash
wrangler deploy
```

## 第六步：验证部署

### 1. 访问Web界面
打开浏览器，访问您的Workers URL：
`https://hay-pet-openlist-api.your-subdomain.workers.dev`

应该能看到OpenList的Web管理界面。

### 2. 测试API
```bash
# 测试健康检查
curl https://hay-pet-openlist-api.your-subdomain.workers.dev/api/ping

# 测试登录
curl -X POST https://hay-pet-openlist-api.your-subdomain.workers.dev/api/auth/login \
  -H "Content-Type: application/json" \
  -d '{"username":"admin","password":"your-secure-password-123"}'
```

### 3. 测试文件上传
在Web界面中：
1. 拖拽一个文件到上传区域
2. 检查是否上传成功
3. 查看文件列表

## 第七步：CloudFlare Dashboard配置

### 1. 访问CloudFlare Dashboard
- 登录 https://dash.cloudflare.com
- 选择您的账号

### 2. 查看Workers
- 点击左侧菜单 "Workers & Pages"
- 应该能看到 "hay-pet-openlist-api" Workers

### 3. 查看KV存储
- 点击左侧菜单 "KV"
- 应该能看到 "OPENLIST_KV" 命名空间

### 4. 查看R2存储
- 点击左侧菜单 "R2 Object Storage"
- 应该能看到 "hay-pet-openlist" 存储桶

### 5. 监控使用情况
- 在Workers页面可以查看请求数量
- 在R2页面可以查看存储使用量

## 第八步：安全配置

### 1. 设置强密码
确保在 `wrangler.toml` 中设置了强密码：
```toml
[vars]
ADMIN_PASSWORD = "YourVerySecurePassword123!@#"
JWT_SECRET = "YourRandomJWTSecret456$%^"
```

### 2. 限制访问（可选）
如果需要限制访问，可以在Workers代码中添加IP白名单等逻辑。

### 3. 定期更新
定期更新Wrangler CLI和依赖：
```bash
npm update -g wrangler
npm update
```

## 常见问题解决

### 1. 登录失败
```bash
# 清除登录状态重新登录
wrangler logout
wrangler login
```

### 2. KV命名空间ID错误
```bash
# 查看所有KV命名空间
wrangler kv:namespace list

# 复制正确的ID到wrangler.toml
```

### 3. R2存储桶不存在
```bash
# 查看所有R2存储桶
wrangler r2 bucket list

# 如果不存在，重新创建
wrangler r2 bucket create hay-pet-openlist
```

### 4. 部署失败
```bash
# 查看详细错误信息
wrangler deploy --verbose

# 检查配置文件语法
wrangler validate
```

### 5. 查看运行日志
```bash
# 实时查看Workers日志
wrangler tail
```

## 费用说明

### CloudFlare免费额度
- **Workers**: 每天100,000次请求
- **R2存储**: 10GB免费存储
- **KV存储**: 每天100,000次读取，1,000次写入
- **带宽**: 无限制

### 超出免费额度的费用
- **Workers**: $0.50/百万次请求
- **R2存储**: $0.015/GB/月
- **KV存储**: $0.50/百万次读取

对于个人项目，免费额度通常完全够用。

## 下一步

配置完成后，您可以：

1. **测试功能**：在Web界面测试文件上传下载
2. **集成Vue项目**：使用OpenListService集成到相册功能
3. **配置OneDrive**：如需要，可添加OneDrive存储
4. **自定义域名**：如有域名，可配置自定义域名

现在您的CloudFlare Workers OpenList已经配置完成！🎉
