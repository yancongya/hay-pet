# R2-Explorer 快速部署指南

## 🎯 方案选择

基于我的研究，**R2-Explorer** 是目前最成熟的基于CloudFlare R2的文件管理器：

- ✅ **402 stars**，活跃维护
- ✅ **Google Drive风格界面**
- ✅ **完整功能**：拖拽上传、文件预览、文件夹管理
- ✅ **基于Vue.js**，与您的项目技术栈一致
- ✅ **完全基于R2**，无需额外服务

## 🚀 三种部署方式

### 方式一：GitHub Action一键部署（推荐）

#### 1. Fork项目
1. 访问 https://github.com/G4brym/R2-Explorer
2. 点击右上角 "Fork" 按钮
3. Fork到您的GitHub账号

#### 2. 配置GitHub Secrets
在Fork的仓库中：
1. 进入 Settings > Secrets and variables > Actions
2. 添加以下Secrets：

```
CLOUDFLARE_API_TOKEN=your-cloudflare-api-token
CLOUDFLARE_ACCOUNT_ID=your-cloudflare-account-id
```

**获取API Token**：
1. 访问 https://dash.cloudflare.com/profile/api-tokens
2. 点击 "Create Token"
3. 使用 "Custom token" 模板
4. 权限设置：
   - Account: Cloudflare Workers:Edit
   - Zone: Zone:Read
   - Account: Account:Read

**获取Account ID**：
1. 访问 https://dash.cloudflare.com
2. 在右侧边栏可以看到 Account ID

#### 3. 运行部署
1. 在Fork的仓库中，进入 Actions 标签
2. 选择 "Deploy to Cloudflare" 工作流
3. 点击 "Run workflow"
4. 等待部署完成

### 方式二：本地部署

#### 1. 克隆项目
```bash
git clone https://github.com/G4brym/R2-Explorer.git
cd R2-Explorer
```

#### 2. 安装依赖
```bash
npm install
```

#### 3. 配置环境
```bash
# 复制环境变量模板
cp .env.example .env

# 编辑.env文件
nano .env
```

填入以下内容：
```env
CLOUDFLARE_ACCOUNT_ID=your-account-id
CLOUDFLARE_API_TOKEN=your-api-token
```

#### 4. 部署
```bash
npm run deploy
```

### 方式三：使用模板仓库

1. 访问 https://github.com/G4brym/R2-Explorer/tree/main/template
2. 点击 "Use this template"
3. 创建新仓库
4. 按照README配置和部署

## 🔧 部署后配置

### 1. 访问管理界面

部署成功后，您会获得一个URL，类似：
`https://r2-explorer.your-subdomain.workers.dev`

### 2. 配置存储桶

1. 访问部署的URL
2. 首次访问会要求配置存储桶
3. 输入您的R2存储桶名称：`hay-pet-openlist`

### 3. 设置认证（可选）

R2-Explorer支持多种认证方式：

#### 基础认证
在Workers环境变量中设置：
```
BASIC_AUTH_USER=admin
BASIC_AUTH_PASS=your-password
```

#### CloudFlare Access
配置CloudFlare Access规则来保护您的文件管理器。

## 🔗 集成到Vue项目

### 1. 创建服务类

```javascript
// src/services/R2ExplorerService.js
export class R2ExplorerService {
  constructor(baseUrl) {
    this.baseUrl = baseUrl.replace(/\/$/, '')
  }

  async listFiles(path = '/') {
    const response = await fetch(`${this.baseUrl}/api/files`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ path })
    })
    
    if (!response.ok) {
      throw new Error(`HTTP ${response.status}: ${response.statusText}`)
    }
    
    return await response.json()
  }

  async uploadFile(file, path = '/') {
    const formData = new FormData()
    formData.append('file', file)
    formData.append('path', path)

    const response = await fetch(`${this.baseUrl}/api/upload`, {
      method: 'POST',
      body: formData
    })
    
    if (!response.ok) {
      throw new Error(`Upload failed: ${response.statusText}`)
    }
    
    return await response.json()
  }

  async deleteFile(path) {
    const response = await fetch(`${this.baseUrl}/api/delete`, {
      method: 'DELETE',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ path })
    })
    
    if (!response.ok) {
      throw new Error(`Delete failed: ${response.statusText}`)
    }
    
    return await response.json()
  }

  async createFolder(path, name) {
    const response = await fetch(`${this.baseUrl}/api/folder`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ path, name })
    })
    
    if (!response.ok) {
      throw new Error(`Create folder failed: ${response.statusText}`)
    }
    
    return await response.json()
  }

  getFileUrl(path) {
    return `${this.baseUrl}/api/download?path=${encodeURIComponent(path)}`
  }

  getPreviewUrl(path) {
    return `${this.baseUrl}/api/preview?path=${encodeURIComponent(path)}`
  }
}
```

### 2. 在相册组件中使用

```javascript
// 在PhotoAlbumView.vue中
import { R2ExplorerService } from '@/services/R2ExplorerService'

// 初始化服务（替换为您的R2-Explorer URL）
const r2Explorer = new R2ExplorerService('https://r2-explorer.your-subdomain.workers.dev')

const uploadSinglePhoto = async (file, fileInfo) => {
  try {
    // 使用R2-Explorer上传
    const uploadResult = await r2Explorer.uploadFile(file, `/pets/${currentPetId.value}/`)
    
    // 保存到Supabase数据库
    const photoData = {
      pet_id: currentPetId.value,
      url: r2Explorer.getFileUrl(uploadResult.path),
      name: fileInfo.caption || file.name,
      caption: fileInfo.caption,
      size: file.size,
      type: file.type,
      storage_path: uploadResult.path,
      storage_strategy: 'r2-explorer',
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

### 3. 添加文件管理页面

```vue
<!-- src/views/R2ExplorerView.vue -->
<template>
  <div class="r2-explorer-page">
    <PageHeaderBar 
      title="文件管理" 
      subtitle="基于R2-Explorer的专业文件管理系统"
    />

    <el-card class="explorer-card">
      <template #header>
        <div class="card-header">
          <span>R2-Explorer 文件管理器</span>
          <el-button 
            type="primary" 
            size="small"
            @click="openInNewTab"
          >
            在新窗口打开
          </el-button>
        </div>
      </template>
      
      <iframe 
        :src="explorerUrl"
        class="explorer-iframe"
        frameborder="0"
      />
    </el-card>
  </div>
</template>

<script setup>
import { ref } from 'vue'
import PageHeaderBar from '@/components/PageHeaderBar.vue'

const explorerUrl = ref('https://r2-explorer.your-subdomain.workers.dev')

const openInNewTab = () => {
  window.open(explorerUrl.value, '_blank')
}
</script>

<style scoped>
.r2-explorer-page {
  padding: 20px;
}

.explorer-card {
  height: 800px;
}

.explorer-iframe {
  width: 100%;
  height: 750px;
  border-radius: 4px;
}

.card-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
}
</style>
```

### 4. 添加路由

```javascript
// src/router/index.js
{
  path: '/r2-explorer',
  name: 'R2Explorer',
  component: () => import('@/views/R2ExplorerView.vue'),
  meta: {
    title: '文件管理',
    requiresAuth: true
  }
}
```

## 🎉 功能特性

部署完成后，您将获得：

### 核心功能
- ✅ **拖拽上传**：支持多文件同时上传
- ✅ **文件预览**：图片、PDF、文本文件在线预览
- ✅ **文件夹管理**：创建、删除、重命名文件夹
- ✅ **多部分上传**：支持大文件上传
- ✅ **右键菜单**：丰富的文件操作选项

### 高级功能
- ✅ **元数据编辑**：HTTP头和自定义元数据
- ✅ **邮件集成**：通过CloudFlare Email Routing处理邮件
- ✅ **访问控制**：基础认证和CloudFlare Access
- ✅ **响应式设计**：完美支持移动设备

## 💰 成本分析

**完全免费方案**：
- CloudFlare Workers：免费额度充足
- CloudFlare R2：10GB免费存储
- CloudFlare Pages：免费托管

**预计成本**：$0/月（基于免费额度）

## 🔧 下一步

1. **立即部署**：选择上述任一方式部署R2-Explorer
2. **配置存储**：连接到您的R2存储桶
3. **测试功能**：上传文件，测试预览功能
4. **集成项目**：在Vue项目中集成API调用
5. **自定义界面**：根据需要调整UI和功能

这个方案可以让您立即获得专业级的文件管理功能，完全基于CloudFlare生态系统！

您希望从哪个步骤开始？
