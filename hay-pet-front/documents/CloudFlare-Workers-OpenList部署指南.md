# CloudFlare Workers OpenList 部署指南

## 项目概述

我已经为您创建了一个完整的基于CloudFlare Workers的OpenList实现，包含以下功能：

- 🗂️ 完整的文件管理API（兼容OpenList/Alist格式）
- 🔗 多存储支持（CloudFlare R2、OneDrive）
- 🔐 JWT认证系统
- 🌐 内置Web管理界面
- 📱 Vue.js集成服务

## 快速部署

### 第一步：准备环境

```bash
# 1. 安装Wrangler CLI（如果还没安装）
npm install -g wrangler

# 2. 登录CloudFlare
wrangler login

# 3. 进入项目目录
cd hay-pet-front/workers/openlist-api
```

### 第二步：自动部署（推荐）

```bash
# 给部署脚本执行权限
chmod +x deploy.sh

# 运行自动部署脚本
./deploy.sh
```

这个脚本会自动：
- 安装依赖
- 创建KV命名空间
- 创建R2存储桶
- 更新配置文件
- 部署到CloudFlare Workers

### 第三步：手动部署（可选）

如果自动部署失败，可以手动执行：

```bash
# 1. 安装依赖
npm install

# 2. 创建KV命名空间
wrangler kv:namespace create "OPENLIST_KV"
wrangler kv:namespace create "OPENLIST_KV" --preview

# 3. 创建R2存储桶
wrangler r2 bucket create hay-pet-openlist

# 4. 更新wrangler.toml中的KV命名空间ID

# 5. 部署
wrangler deploy
```

### 第四步：配置验证

部署成功后，您会得到一个Workers URL，类似：
`https://hay-pet-openlist-api.your-subdomain.workers.dev`

访问这个URL应该能看到OpenList的Web界面。

## 配置说明

### 1. 基础配置

编辑 `wrangler.toml` 文件：

```toml
[vars]
OPENLIST_DOMAIN = "https://your-worker-domain.workers.dev"  # 替换为实际的Workers域名
ADMIN_USERNAME = "admin"                                    # 管理员用户名
ADMIN_PASSWORD = "your-secure-password"                     # 请设置强密码
```

### 2. 自定义域名（可选）

如果您有自己的域名，可以配置自定义域名：

```toml
[env.production]
routes = [
  { pattern = "your-domain.com/api/openlist/*", zone_name = "your-domain.com" }
]
```

### 3. OneDrive存储配置（可选）

如果要使用OneDrive存储，需要：

1. 在Azure Portal注册应用
2. 获取client_id、client_secret、refresh_token
3. 通过Web界面添加OneDrive存储

## Vue项目集成

### 1. 使用OpenListService

```javascript
// 在Vue组件中使用
import { OpenListService } from '@/services/OpenListService'

// 初始化服务（替换为您的Workers域名）
const openListService = new OpenListService('https://your-worker-domain.workers.dev/api')

// 上传文件示例
const uploadPhoto = async (file, petId) => {
  try {
    const result = await openListService.uploadFile(file, `/pets/${petId}/`)
    console.log('上传成功:', result)
    return result
  } catch (error) {
    console.error('上传失败:', error)
    throw error
  }
}
```

### 2. 修改相册上传逻辑

在 `PhotoAlbumView.vue` 中集成：

```javascript
import { OpenListService } from '@/services/OpenListService'

const openListService = new OpenListService('https://your-worker-domain.workers.dev/api')

const uploadSinglePhoto = async (file, fileInfo) => {
  try {
    // 使用OpenList上传
    const uploadResult = await openListService.uploadFile(file, `/pets/${currentPetId.value}/`)
    
    // 保存到Supabase数据库
    const photoData = {
      pet_id: currentPetId.value,
      url: openListService.getFileUrl(`/pets/${currentPetId.value}/${file.name}`),
      name: fileInfo.caption || file.name,
      caption: fileInfo.caption,
      size: file.size,
      type: file.type,
      storage_path: `/pets/${currentPetId.value}/${file.name}`,
      storage_strategy: 'openlist',
      is_favorite: false
    }
    
    const { data, error } = await supabase
      .from('photos')
      .insert([photoData])
      .select()
    
    if (error) throw error
    return data[0]
    
  } catch (error) {
    console.error('Upload failed:', error)
    throw error
  }
}
```

### 3. 添加/alist路由（可选）

如果您想在Vue项目中添加OpenList管理页面：

```javascript
// router/index.js
{
  path: '/alist',
  name: 'OpenList',
  component: () => import('@/views/OpenListView.vue'),
  meta: {
    title: '文件管理',
    requiresAuth: true
  }
}
```

## 功能特性

### 1. Web界面功能

- ✅ 文件浏览和导航
- ✅ 拖拽上传
- ✅ 文件下载和预览
- ✅ 文件删除
- ✅ 面包屑导航

### 2. API功能

- ✅ 文件列表：`POST /api/fs/list`
- ✅ 文件上传：`PUT /api/fs/put`
- ✅ 文件下载：`GET /api/fs/get`
- ✅ 文件删除：`POST /api/fs/remove`
- ✅ 存储管理：`/api/admin/storage/*`
- ✅ 系统设置：`/api/admin/setting/*`

### 3. 存储支持

- ✅ CloudFlare R2（默认）
- ✅ OneDrive（需要配置）
- 🔄 更多存储正在开发中

## 使用示例

### 1. 基本文件操作

```javascript
const openList = new OpenListService('https://your-worker-domain.workers.dev/api')

// 登录
await openList.login('admin', 'your-password')

// 列出文件
const files = await openList.listFiles('/pets/')

// 上传文件
const result = await openList.uploadFile(file, '/pets/pet-1/')

// 删除文件
await openList.deleteFile('/pets/pet-1/photo.jpg')
```

### 2. 批量操作

```javascript
// 批量上传
const results = await openList.batchUpload(files, '/pets/pet-1/', (progress) => {
  console.log(`上传进度: ${progress.completed}/${progress.total}`)
})

// 批量删除
const deleteResults = await openList.deleteMultipleFiles([
  '/pets/pet-1/photo1.jpg',
  '/pets/pet-1/photo2.jpg'
])
```

## 成本分析

### CloudFlare免费额度

- **Workers**: 每天100,000次请求
- **R2存储**: 10GB免费存储
- **KV存储**: 每天100,000次读取，1,000次写入

对于个人宠物相册项目，这些免费额度完全够用。

## 故障排除

### 1. 部署失败

```bash
# 检查Wrangler版本
wrangler --version

# 检查登录状态
wrangler whoami

# 查看详细错误
wrangler deploy --verbose
```

### 2. KV命名空间问题

```bash
# 列出所有KV命名空间
wrangler kv:namespace list

# 检查KV内容
wrangler kv:key list --binding=OPENLIST_KV
```

### 3. R2存储问题

```bash
# 列出所有R2存储桶
wrangler r2 bucket list

# 检查存储桶内容
wrangler r2 object list hay-pet-openlist
```

### 4. 查看运行日志

```bash
# 实时查看日志
wrangler tail

# 或者在package.json中运行
npm run tail
```

## 安全建议

1. **修改默认密码**：务必修改`ADMIN_PASSWORD`
2. **使用强密码**：建议使用随机生成的强密码
3. **定期更新**：定期更新依赖和配置
4. **监控使用**：通过CloudFlare Dashboard监控使用情况

## 下一步

1. ✅ 部署基础OpenList系统
2. 🔄 配置OneDrive存储（可选）
3. 🔄 集成到Vue相册功能
4. 🔄 添加更多存储支持
5. 🔄 优化Web界面

现在您可以开始部署了！有任何问题请随时询问。
