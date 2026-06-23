# CloudFlare Workers Alist 实现方案

## 方案概述

使用CloudFlare Workers构建一个类似Alist的文件管理系统，支持多种云盘存储，完全集成到您的Vue.js项目中。

## 核心优势

1. **完全Serverless**：无需维护服务器，自动扩缩容
2. **全球分布**：CloudFlare边缘网络，访问速度快
3. **项目集成**：与Vue项目一起部署管理
4. **多云支持**：支持R2、OneDrive、阿里云盘等多种存储
5. **零运维成本**：基于CloudFlare免费额度

## 架构设计

```
┌─────────────────┐    ┌──────────────────┐    ┌─────────────────┐
│   Vue.js App   │───▶│  Workers Alist   │───▶│   Cloud Storage │
│                │    │                  │    │                 │
│ - 相册管理      │    │ - API Gateway    │    │ - CloudFlare R2 │
│ - 图片上传      │    │ - 存储适配器      │    │ - OneDrive      │
│ - 文件浏览      │    │ - 认证管理        │    │ - 阿里云盘       │
└─────────────────┘    └──────────────────┘    └─────────────────┘
                              │
                       ┌──────────────────┐
                       │  Workers KV      │
                       │ - 配置存储        │
                       │ - 用户认证        │
                       │ - 缓存数据        │
                       └──────────────────┘
```

## 项目结构

```
hay-pet-front/
├── src/                          # Vue前端代码
├── workers/
│   ├── alist-api/               # Alist API服务
│   │   ├── src/
│   │   │   ├── index.js         # 主入口
│   │   │   ├── storage/         # 存储适配器
│   │   │   │   ├── r2.js
│   │   │   │   ├── onedrive.js
│   │   │   │   └── aliyun.js
│   │   │   ├── auth/            # 认证模块
│   │   │   └── utils/           # 工具函数
│   │   └── wrangler.toml
│   └── alist-web/               # Web管理界面
│       ├── src/
│       │   ├── index.html
│       │   ├── app.js
│       │   └── style.css
│       └── wrangler.toml
└── alist-config/                # 配置文件
    └── storage-config.json
```

## 核心功能实现

### 1. 主API入口 (workers/alist-api/src/index.js)

```javascript
import { StorageManager } from './storage/manager.js'
import { AuthManager } from './auth/manager.js'
import { handleCORS } from './utils/cors.js'

export default {
  async fetch(request, env, ctx) {
    // CORS处理
    if (request.method === 'OPTIONS') {
      return handleCORS()
    }

    const url = new URL(request.url)
    const path = url.pathname

    try {
      // 认证检查
      const authManager = new AuthManager(env.ALIST_KV)
      const isAuthenticated = await authManager.verify(request)

      // 路由处理
      if (path.startsWith('/api/fs/')) {
        return await handleFileSystem(request, env, isAuthenticated)
      }
      
      if (path.startsWith('/api/auth/')) {
        return await handleAuth(request, env, authManager)
      }
      
      if (path.startsWith('/api/storage/')) {
        return await handleStorage(request, env, isAuthenticated)
      }

      return new Response('Not Found', { status: 404 })

    } catch (error) {
      return new Response(JSON.stringify({ 
        error: error.message 
      }), {
        status: 500,
        headers: { 'Content-Type': 'application/json' }
      })
    }
  }
}

async function handleFileSystem(request, env, isAuthenticated) {
  if (!isAuthenticated) {
    return new Response('Unauthorized', { status: 401 })
  }

  const url = new URL(request.url)
  const action = url.pathname.split('/').pop()
  const storageManager = new StorageManager(env)

  switch (request.method) {
    case 'GET':
      if (action === 'list') {
        return await storageManager.listFiles(url.searchParams.get('path') || '/')
      }
      if (action === 'get') {
        return await storageManager.getFile(url.searchParams.get('path'))
      }
      break

    case 'POST':
      if (action === 'upload') {
        return await storageManager.uploadFile(request)
      }
      if (action === 'mkdir') {
        return await storageManager.createFolder(request)
      }
      break

    case 'DELETE':
      if (action === 'remove') {
        return await storageManager.deleteFile(request)
      }
      break

    case 'PUT':
      if (action === 'rename') {
        return await storageManager.renameFile(request)
      }
      break
  }

  return new Response('Method not allowed', { status: 405 })
}
```

### 2. 存储管理器 (workers/alist-api/src/storage/manager.js)

```javascript
import { R2Storage } from './r2.js'
import { OneDriveStorage } from './onedrive.js'
import { AliyunStorage } from './aliyun.js'

export class StorageManager {
  constructor(env) {
    this.env = env
    this.storages = new Map()
    this.initStorages()
  }

  async initStorages() {
    // 从KV读取存储配置
    const config = await this.env.ALIST_KV.get('storage_config', 'json') || {}

    // 初始化各种存储
    if (config.r2?.enabled) {
      this.storages.set('r2', new R2Storage(this.env, config.r2))
    }

    if (config.onedrive?.enabled) {
      this.storages.set('onedrive', new OneDriveStorage(config.onedrive))
    }

    if (config.aliyun?.enabled) {
      this.storages.set('aliyun', new AliyunStorage(config.aliyun))
    }

    // 设置默认存储
    this.defaultStorage = config.default || 'r2'
  }

  getStorage(name) {
    return this.storages.get(name || this.defaultStorage)
  }

  async listFiles(path, storageName) {
    const storage = this.getStorage(storageName)
    if (!storage) {
      throw new Error('Storage not found')
    }

    const files = await storage.list(path)
    
    return new Response(JSON.stringify({
      code: 200,
      message: 'success',
      data: {
        content: files,
        total: files.length,
        readme: '',
        write: true,
        provider: storage.name
      }
    }), {
      headers: { 'Content-Type': 'application/json' }
    })
  }

  async uploadFile(request) {
    const formData = await request.formData()
    const file = formData.get('file')
    const path = formData.get('path') || '/'
    const storageName = formData.get('storage')

    const storage = this.getStorage(storageName)
    if (!storage) {
      throw new Error('Storage not found')
    }

    const result = await storage.upload(file, path)

    return new Response(JSON.stringify({
      code: 200,
      message: 'success',
      data: result
    }), {
      headers: { 'Content-Type': 'application/json' }
    })
  }

  async deleteFile(request) {
    const { path, storage: storageName } = await request.json()
    
    const storage = this.getStorage(storageName)
    if (!storage) {
      throw new Error('Storage not found')
    }

    await storage.delete(path)

    return new Response(JSON.stringify({
      code: 200,
      message: 'success'
    }), {
      headers: { 'Content-Type': 'application/json' }
    })
  }

  async getFile(path, storageName) {
    const storage = this.getStorage(storageName)
    if (!storage) {
      throw new Error('Storage not found')
    }

    return await storage.get(path)
  }
}
```

### 3. R2存储适配器 (workers/alist-api/src/storage/r2.js)

```javascript
export class R2Storage {
  constructor(env, config) {
    this.env = env
    this.config = config
    this.name = 'CloudFlare R2'
    this.bucket = env.ALIST_R2_BUCKET
  }

  async list(path) {
    const prefix = path === '/' ? '' : path.replace(/^\//, '') + '/'
    
    const objects = await this.bucket.list({ prefix, delimiter: '/' })
    
    const files = []

    // 添加文件夹
    for (const prefix of objects.delimitedPrefixes || []) {
      files.push({
        name: prefix.slice(0, -1).split('/').pop(),
        size: 0,
        is_dir: true,
        modified: new Date().toISOString(),
        type: 1
      })
    }

    // 添加文件
    for (const object of objects.objects || []) {
      if (object.key.endsWith('/')) continue // 跳过文件夹标记

      files.push({
        name: object.key.split('/').pop(),
        size: object.size,
        is_dir: false,
        modified: object.uploaded.toISOString(),
        type: 0,
        url: `${this.config.domain}/image/${object.key}`
      })
    }

    return files
  }

  async upload(file, path) {
    const fileName = file.name
    const fullPath = path === '/' ? fileName : `${path.replace(/^\//, '')}/${fileName}`

    await this.bucket.put(fullPath, file.stream(), {
      httpMetadata: {
        contentType: file.type
      }
    })

    return {
      name: fileName,
      size: file.size,
      url: `${this.config.domain}/image/${fullPath}`
    }
  }

  async delete(path) {
    const key = path.replace(/^\//, '')
    await this.bucket.delete(key)
  }

  async get(path) {
    const key = path.replace(/^\//, '')
    const object = await this.bucket.get(key)

    if (!object) {
      return new Response('File not found', { status: 404 })
    }

    return new Response(object.body, {
      headers: {
        'Content-Type': object.httpMetadata?.contentType || 'application/octet-stream',
        'Cache-Control': 'public, max-age=31536000'
      }
    })
  }
}
```

### 4. OneDrive存储适配器 (workers/alist-api/src/storage/onedrive.js)

```javascript
export class OneDriveStorage {
  constructor(config) {
    this.config = config
    this.name = 'OneDrive'
    this.baseUrl = 'https://graph.microsoft.com/v1.0'
  }

  async getAccessToken() {
    // 实现OAuth2刷新令牌逻辑
    const response = await fetch('https://login.microsoftonline.com/common/oauth2/v2.0/token', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/x-www-form-urlencoded'
      },
      body: new URLSearchParams({
        client_id: this.config.clientId,
        client_secret: this.config.clientSecret,
        refresh_token: this.config.refreshToken,
        grant_type: 'refresh_token',
        scope: 'Files.ReadWrite.All'
      })
    })

    const data = await response.json()
    return data.access_token
  }

  async list(path) {
    const token = await this.getAccessToken()
    const encodedPath = encodeURIComponent(path === '/' ? '' : path)
    
    const response = await fetch(`${this.baseUrl}/me/drive/root:${encodedPath}:/children`, {
      headers: {
        'Authorization': `Bearer ${token}`
      }
    })

    const data = await response.json()
    
    return (data.value || []).map(item => ({
      name: item.name,
      size: item.size || 0,
      is_dir: !!item.folder,
      modified: item.lastModifiedDateTime,
      type: item.folder ? 1 : 0,
      url: item.folder ? null : item['@microsoft.graph.downloadUrl']
    }))
  }

  async upload(file, path) {
    const token = await this.getAccessToken()
    const fileName = file.name
    const fullPath = path === '/' ? fileName : `${path}/${fileName}`
    const encodedPath = encodeURIComponent(fullPath)

    const response = await fetch(`${this.baseUrl}/me/drive/root:${encodedPath}:/content`, {
      method: 'PUT',
      headers: {
        'Authorization': `Bearer ${token}`,
        'Content-Type': file.type
      },
      body: file.stream()
    })

    const data = await response.json()
    
    return {
      name: fileName,
      size: file.size,
      url: data['@microsoft.graph.downloadUrl']
    }
  }

  async delete(path) {
    const token = await this.getAccessToken()
    const encodedPath = encodeURIComponent(path)

    await fetch(`${this.baseUrl}/me/drive/root:${encodedPath}`, {
      method: 'DELETE',
      headers: {
        'Authorization': `Bearer ${token}`
      }
    })
  }

  async get(path) {
    const token = await this.getAccessToken()
    const encodedPath = encodeURIComponent(path)

    const response = await fetch(`${this.baseUrl}/me/drive/root:${encodedPath}:/content`, {
      headers: {
        'Authorization': `Bearer ${token}`
      }
    })

    return response
  }
}
```

## 配置文件示例

**workers/alist-api/wrangler.toml:**
```toml
name = "hay-pet-alist-api"
main = "src/index.js"
compatibility_date = "2024-01-01"

[[kv_namespaces]]
binding = "ALIST_KV"
id = "your-kv-namespace-id"

[[r2_buckets]]
binding = "ALIST_R2_BUCKET"
bucket_name = "hay-pet-alist"

[vars]
ALIST_DOMAIN = "https://your-domain.com"
```

## 部署步骤

1. **创建KV命名空间**
```bash
wrangler kv:namespace create "ALIST_KV"
```

2. **创建R2存储桶**
```bash
wrangler r2 bucket create hay-pet-alist
```

3. **部署API服务**
```bash
cd workers/alist-api
wrangler deploy
```

4. **配置存储**
```bash
# 上传存储配置到KV
wrangler kv:key put --binding=ALIST_KV "storage_config" '{"default":"r2","r2":{"enabled":true,"domain":"https://your-api-domain.com"}}'
```

## 与Vue项目集成

在Vue项目中可以直接调用这个Alist API：

```javascript
// src/services/AlistService.js
export class AlistService {
  constructor(apiUrl) {
    this.apiUrl = apiUrl
  }

  async listFiles(path = '/') {
    const response = await fetch(`${this.apiUrl}/api/fs/list?path=${encodeURIComponent(path)}`)
    return await response.json()
  }

  async uploadFile(file, path = '/') {
    const formData = new FormData()
    formData.append('file', file)
    formData.append('path', path)

    const response = await fetch(`${this.apiUrl}/api/fs/upload`, {
      method: 'POST',
      body: formData
    })
    return await response.json()
  }

  async deleteFile(path) {
    const response = await fetch(`${this.apiUrl}/api/fs/remove`, {
      method: 'DELETE',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ path })
    })
    return await response.json()
  }
}
```

这个方案为您提供了一个完全自主控制的、基于CloudFlare Workers的文件管理系统，既可以独立使用，也可以完美集成到您的Vue项目中。
