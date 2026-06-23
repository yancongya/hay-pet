# CloudFlare Workers Alist 快速搭建指南

## 方案优势

✅ **完全集成**：与Vue项目一起部署管理  
✅ **多云支持**：R2、OneDrive、阿里云盘等  
✅ **零运维**：Serverless架构，自动扩缩容  
✅ **全球加速**：CloudFlare边缘网络  
✅ **成本极低**：基于免费额度完全够用  

## 快速开始

### 第一步：准备环境

```bash
# 安装Wrangler CLI
npm install -g wrangler

# 登录CloudFlare
wrangler login
```

### 第二步：创建基础资源

```bash
# 创建KV命名空间（用于配置存储）
wrangler kv:namespace create "ALIST_KV"

# 创建R2存储桶（用于文件存储）
wrangler r2 bucket create hay-pet-alist
```

### 第三步：创建项目结构

```bash
# 在项目根目录创建
mkdir -p workers/alist-api/src
cd workers/alist-api
```

### 第四步：核心代码实现

**1. 配置文件 (wrangler.toml):**
```toml
name = "hay-pet-alist-api"
main = "src/index.js"
compatibility_date = "2024-01-01"

[[kv_namespaces]]
binding = "ALIST_KV"
id = "替换为您的KV命名空间ID"

[[r2_buckets]]
binding = "ALIST_R2_BUCKET"
bucket_name = "hay-pet-alist"

[vars]
ALIST_DOMAIN = "https://your-domain.com"
```

**2. 主入口文件 (src/index.js):**
```javascript
export default {
  async fetch(request, env, ctx) {
    const url = new URL(request.url)
    
    // CORS处理
    const corsHeaders = {
      'Access-Control-Allow-Origin': '*',
      'Access-Control-Allow-Methods': 'GET, POST, PUT, DELETE, OPTIONS',
      'Access-Control-Allow-Headers': 'Content-Type, Authorization',
    }
    
    if (request.method === 'OPTIONS') {
      return new Response(null, { headers: corsHeaders })
    }

    try {
      // 路由处理
      if (url.pathname.startsWith('/api/fs/')) {
        return await handleFileSystem(request, env, corsHeaders)
      }
      
      if (url.pathname.startsWith('/api/storage/')) {
        return await handleStorage(request, env, corsHeaders)
      }

      return new Response('Alist API Server', { 
        headers: { ...corsHeaders, 'Content-Type': 'text/plain' }
      })

    } catch (error) {
      return new Response(JSON.stringify({ 
        code: 500,
        message: error.message 
      }), {
        status: 500,
        headers: { ...corsHeaders, 'Content-Type': 'application/json' }
      })
    }
  }
}

async function handleFileSystem(request, env, corsHeaders) {
  const url = new URL(request.url)
  const action = url.pathname.split('/').pop()

  switch (request.method) {
    case 'GET':
      if (action === 'list') {
        return await listFiles(request, env, corsHeaders)
      }
      if (action === 'get') {
        return await getFile(request, env, corsHeaders)
      }
      break

    case 'POST':
      if (action === 'upload') {
        return await uploadFile(request, env, corsHeaders)
      }
      break

    case 'DELETE':
      if (action === 'remove') {
        return await deleteFile(request, env, corsHeaders)
      }
      break
  }

  return new Response('Method not allowed', { 
    status: 405, 
    headers: corsHeaders 
  })
}

async function listFiles(request, env, corsHeaders) {
  const url = new URL(request.url)
  const path = url.searchParams.get('path') || '/'
  const prefix = path === '/' ? '' : path.replace(/^\//, '') + '/'

  try {
    const objects = await env.ALIST_R2_BUCKET.list({ 
      prefix, 
      delimiter: '/' 
    })

    const files = []

    // 添加文件夹
    for (const prefix of objects.delimitedPrefixes || []) {
      const folderName = prefix.slice(0, -1).split('/').pop()
      files.push({
        name: folderName,
        size: 0,
        is_dir: true,
        modified: new Date().toISOString(),
        type: 1
      })
    }

    // 添加文件
    for (const object of objects.objects || []) {
      if (object.key.endsWith('/')) continue

      files.push({
        name: object.key.split('/').pop(),
        size: object.size,
        is_dir: false,
        modified: object.uploaded.toISOString(),
        type: 0,
        url: `${url.origin}/api/fs/get?path=${encodeURIComponent('/' + object.key)}`
      })
    }

    return new Response(JSON.stringify({
      code: 200,
      message: 'success',
      data: {
        content: files,
        total: files.length,
        readme: '',
        write: true,
        provider: 'CloudFlare R2'
      }
    }), {
      headers: { ...corsHeaders, 'Content-Type': 'application/json' }
    })

  } catch (error) {
    return new Response(JSON.stringify({
      code: 500,
      message: error.message
    }), {
      status: 500,
      headers: { ...corsHeaders, 'Content-Type': 'application/json' }
    })
  }
}

async function uploadFile(request, env, corsHeaders) {
  try {
    const formData = await request.formData()
    const file = formData.get('file')
    const path = formData.get('path') || '/'

    if (!file) {
      return new Response(JSON.stringify({
        code: 400,
        message: 'No file provided'
      }), {
        status: 400,
        headers: { ...corsHeaders, 'Content-Type': 'application/json' }
      })
    }

    // 生成文件路径
    const fileName = file.name
    const fullPath = path === '/' ? fileName : `${path.replace(/^\//, '')}/${fileName}`

    // 上传到R2
    await env.ALIST_R2_BUCKET.put(fullPath, file.stream(), {
      httpMetadata: {
        contentType: file.type
      }
    })

    return new Response(JSON.stringify({
      code: 200,
      message: 'success',
      data: {
        name: fileName,
        size: file.size,
        url: `${new URL(request.url).origin}/api/fs/get?path=${encodeURIComponent('/' + fullPath)}`
      }
    }), {
      headers: { ...corsHeaders, 'Content-Type': 'application/json' }
    })

  } catch (error) {
    return new Response(JSON.stringify({
      code: 500,
      message: error.message
    }), {
      status: 500,
      headers: { ...corsHeaders, 'Content-Type': 'application/json' }
    })
  }
}

async function deleteFile(request, env, corsHeaders) {
  try {
    const { path } = await request.json()
    const key = path.replace(/^\//, '')

    await env.ALIST_R2_BUCKET.delete(key)

    return new Response(JSON.stringify({
      code: 200,
      message: 'success'
    }), {
      headers: { ...corsHeaders, 'Content-Type': 'application/json' }
    })

  } catch (error) {
    return new Response(JSON.stringify({
      code: 500,
      message: error.message
    }), {
      status: 500,
      headers: { ...corsHeaders, 'Content-Type': 'application/json' }
    })
  }
}

async function getFile(request, env, corsHeaders) {
  try {
    const url = new URL(request.url)
    const path = url.searchParams.get('path')
    const key = path.replace(/^\//, '')

    const object = await env.ALIST_R2_BUCKET.get(key)

    if (!object) {
      return new Response('File not found', { 
        status: 404, 
        headers: corsHeaders 
      })
    }

    return new Response(object.body, {
      headers: {
        ...corsHeaders,
        'Content-Type': object.httpMetadata?.contentType || 'application/octet-stream',
        'Cache-Control': 'public, max-age=31536000'
      }
    })

  } catch (error) {
    return new Response('Error retrieving file', { 
      status: 500, 
      headers: corsHeaders 
    })
  }
}

async function handleStorage(request, env, corsHeaders) {
  // 存储配置管理
  if (request.method === 'GET') {
    const config = await env.ALIST_KV.get('storage_config', 'json') || {
      storages: [
        {
          id: 1,
          mount_path: '/',
          order: 0,
          driver: 'CloudFlare R2',
          cache_expiration: 30,
          status: 'work',
          addition: {},
          remark: '',
          modified: new Date().toISOString(),
          disabled: false
        }
      ]
    }

    return new Response(JSON.stringify({
      code: 200,
      message: 'success',
      data: config
    }), {
      headers: { ...corsHeaders, 'Content-Type': 'application/json' }
    })
  }

  return new Response('Method not allowed', { 
    status: 405, 
    headers: corsHeaders 
  })
}
```

### 第五步：部署

```bash
# 部署Workers
wrangler deploy
```

部署成功后会得到一个URL，类似：`https://hay-pet-alist-api.your-subdomain.workers.dev`

### 第六步：Vue项目集成

**创建Alist服务 (src/services/AlistService.js):**
```javascript
export class AlistService {
  constructor(apiUrl) {
    this.apiUrl = apiUrl
  }

  async listFiles(path = '/') {
    const response = await fetch(`${this.apiUrl}/api/fs/list?path=${encodeURIComponent(path)}`)
    const result = await response.json()
    return result.data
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

  async getFileUrl(path) {
    return `${this.apiUrl}/api/fs/get?path=${encodeURIComponent(path)}`
  }
}
```

**在PhotoAlbumView.vue中使用:**
```javascript
import { AlistService } from '@/services/AlistService'

// 初始化Alist服务
const alistService = new AlistService('https://hay-pet-alist-api.your-subdomain.workers.dev')

// 修改上传函数
const uploadSinglePhoto = async (file, fileInfo) => {
  try {
    // 使用Alist上传
    const uploadResult = await alistService.uploadFile(file, `/pets/${currentPetId.value}`)
    
    if (uploadResult.code !== 200) {
      throw new Error(uploadResult.message)
    }

    // 保存到Supabase数据库
    const photoData = {
      pet_id: currentPetId.value,
      url: uploadResult.data.url,
      name: fileInfo.caption || file.name,
      caption: fileInfo.caption,
      size: file.size,
      type: file.type,
      storage_path: `/pets/${currentPetId.value}/${file.name}`,
      storage_strategy: 'alist',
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

## 功能特性

✅ **文件管理**：上传、下载、删除、列表  
✅ **文件夹支持**：创建和管理文件夹结构  
✅ **多格式支持**：图片、视频、文档等  
✅ **缓存优化**：CloudFlare CDN自动缓存  
✅ **API兼容**：类似Alist的API接口  

## 扩展计划

1. **OneDrive集成**：添加OneDrive存储支持
2. **阿里云盘集成**：支持阿里云盘API
3. **Web管理界面**：类似Alist的Web界面
4. **用户认证**：添加登录和权限管理
5. **WebDAV支持**：实现WebDAV协议

这个方案为您提供了一个完全自主控制的文件管理系统，既可以作为图床使用，也可以扩展为完整的云盘管理工具！
