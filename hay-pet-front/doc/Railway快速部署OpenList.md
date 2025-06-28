# Railway 快速部署 OpenList

## 🚀 一键部署方案

Railway是一个现代化的云平台，可以一键部署Docker应用，非常适合部署OpenList。

## 部署步骤

### 第一步：准备Railway账号

1. **访问Railway**: https://railway.app
2. **注册账号**: 使用GitHub账号登录（推荐）
3. **验证邮箱**: 完成邮箱验证

### 第二步：一键部署OpenList

#### 方法一：使用模板部署（推荐）

1. **点击部署按钮**:
   [![Deploy on Railway](https://railway.app/button.svg)](https://railway.app/template/openlist)

2. **配置项目**:
   - 项目名称: `hay-pet-openlist`
   - 选择GitHub仓库（可选）

3. **等待部署完成**:
   - 通常需要3-5分钟
   - 部署完成后会获得一个公网URL

#### 方法二：手动部署

1. **创建新项目**:
   - 登录Railway Dashboard
   - 点击 "New Project"
   - 选择 "Deploy from GitHub repo"

2. **选择OpenList仓库**:
   - 搜索 "OpenListTeam/OpenList"
   - 或者fork到自己的GitHub后选择

3. **配置环境变量**:
   ```
   PORT=5244
   PUID=1000
   PGID=1000
   TZ=Asia/Shanghai
   ```

4. **部署设置**:
   - 构建命令: 自动检测
   - 启动命令: 自动检测
   - 端口: 5244

### 第三步：获取部署信息

部署完成后，您会获得：
- **公网URL**: 类似 `https://hay-pet-openlist-production.up.railway.app`
- **管理员密码**: 在部署日志中查看

### 第四步：初始配置OpenList

1. **访问OpenList**:
   打开Railway提供的URL

2. **获取管理员密码**:
   - 在Railway Dashboard中点击项目
   - 查看 "Deployments" 标签
   - 在日志中找到管理员密码

3. **登录并配置**:
   - 使用admin账号和密码登录
   - 添加存储（阿里云盘、OneDrive等）
   - 配置基本设置

### 第五步：更新Workers代理

现在更新我们的CloudFlare Workers，让它代理到Railway部署的OpenList：

```javascript
// 更新workers/openlist-api/src/index.js中的后端URL
const BACKEND_URL = 'https://hay-pet-openlist-production.up.railway.app'
```

或者创建一个新的代理Workers：
