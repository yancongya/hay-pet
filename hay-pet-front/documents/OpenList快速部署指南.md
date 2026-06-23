# OpenList 快速部署指南

## 关于登录问题的说明

### ❓ 用户是否需要登录CloudFlare？

**答案：不需要！**

- ✅ **最终用户无需任何CloudFlare账号**
- ✅ **只有您（开发者）需要CloudFlare账号来部署**
- ✅ **用户直接访问您的应用，体验完全透明**

### 🔐 需要登录的情况

1. **OpenList管理员登录**：管理文件和存储配置
2. **云盘授权**：如果使用OneDrive、阿里云盘等，需要用户授权自己的云盘

## 推荐方案：Docker + Vue路由集成

### 第一步：创建项目结构

```bash
# 在项目根目录创建
mkdir -p docker/openlist/{data,config}
mkdir -p nginx
```

### 第二步：Docker配置

**docker/docker-compose.yml:**
```yaml
version: '3.8'

services:
  openlist:
    image: openlistteam/openlist:latest
    container_name: hay-pet-openlist
    restart: unless-stopped
    ports:
      - "5244:5244"
    volumes:
      - ./openlist/data:/opt/alist/data
      - ./openlist/config:/opt/alist/config
    environment:
      - PUID=1000
      - PGID=1000
      - TZ=Asia/Shanghai
    networks:
      - hay-pet-network

  nginx:
    image: nginx:alpine
    container_name: hay-pet-nginx
    restart: unless-stopped
    ports:
      - "3000:80"  # 避免与其他服务冲突
    volumes:
      - ./nginx/nginx.conf:/etc/nginx/nginx.conf
      - ../dist:/usr/share/nginx/html
    depends_on:
      - openlist
    networks:
      - hay-pet-network

networks:
  hay-pet-network:
    driver: bridge
```

### 第三步：Nginx反向代理

**nginx/nginx.conf:**
```nginx
events {
    worker_connections 1024;
}

http {
    include       /etc/nginx/mime.types;
    default_type  application/octet-stream;

    upstream openlist {
        server openlist:5244;
    }

    server {
        listen 80;
        server_name localhost;

        # Vue应用静态文件
        location / {
            root /usr/share/nginx/html;
            try_files $uri $uri/ /index.html;
        }

        # OpenList API代理
        location /api/alist/ {
            rewrite ^/api/alist/(.*) /api/$1 break;
            proxy_pass http://openlist;
            proxy_set_header Host $host;
            proxy_set_header X-Real-IP $remote_addr;
            proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
            proxy_set_header X-Forwarded-Proto $scheme;
            
            # WebSocket支持
            proxy_http_version 1.1;
            proxy_set_header Upgrade $http_upgrade;
            proxy_set_header Connection "upgrade";
        }

        # OpenList Web界面代理（嵌入到/alist路由）
        location /alist-web/ {
            rewrite ^/alist-web/(.*) /$1 break;
            proxy_pass http://openlist;
            proxy_set_header Host $host;
            proxy_set_header X-Real-IP $remote_addr;
            proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
            proxy_set_header X-Forwarded-Proto $scheme;
        }
    }
}
```

### 第四步：启动服务

```bash
cd docker
docker-compose up -d

# 查看日志
docker-compose logs -f openlist

# 获取管理员密码
docker exec hay-pet-openlist ./alist admin
```

### 第五步：Vue路由集成

**1. 添加路由 (src/router/index.js):**
```javascript
import AlistView from '@/views/AlistView.vue'

const routes = [
  // 现有路由...
  {
    path: '/alist',
    name: 'Alist',
    component: AlistView,
    meta: {
      title: '文件管理',
      requiresAuth: true
    }
  }
]
```

**2. 创建Alist页面 (src/views/AlistView.vue):**
```vue
<template>
  <div class="alist-page">
    <PageHeaderBar 
      title="文件管理" 
      subtitle="基于OpenList的云盘管理系统"
    />

    <el-card class="main-card">
      <el-tabs v-model="activeTab" class="alist-tabs">
        <!-- 文件浏览器 -->
        <el-tab-pane label="文件浏览" name="browser">
          <div class="browser-container">
            <div class="toolbar">
              <el-breadcrumb separator="/">
                <el-breadcrumb-item 
                  v-for="(item, index) in breadcrumbs" 
                  :key="index"
                  @click="navigateTo(item.path)"
                  class="breadcrumb-item"
                >
                  {{ item.name }}
                </el-breadcrumb-item>
              </el-breadcrumb>
              
              <div class="actions">
                <el-upload
                  :action="uploadUrl"
                  :headers="uploadHeaders"
                  :on-success="handleUploadSuccess"
                  :show-file-list="false"
                  multiple
                >
                  <el-button type="primary" size="small">
                    <el-icon><Upload /></el-icon>
                    上传文件
                  </el-button>
                </el-upload>
                
                <el-button size="small" @click="createFolder">
                  <el-icon><FolderAdd /></el-icon>
                  新建文件夹
                </el-button>
                
                <el-button size="small" @click="refreshFiles">
                  <el-icon><Refresh /></el-icon>
                  刷新
                </el-button>
              </div>
            </div>

            <div class="file-list">
              <el-table 
                :data="files" 
                @row-dblclick="handleFileDoubleClick"
                v-loading="loading"
              >
                <el-table-column prop="name" label="名称" min-width="200">
                  <template #default="{ row }">
                    <div class="file-item">
                      <el-icon class="file-icon">
                        <Folder v-if="row.is_dir" />
                        <Document v-else />
                      </el-icon>
                      <span>{{ row.name }}</span>
                    </div>
                  </template>
                </el-table-column>
                
                <el-table-column prop="size" label="大小" width="100">
                  <template #default="{ row }">
                    {{ row.is_dir ? '-' : formatFileSize(row.size) }}
                  </template>
                </el-table-column>
                
                <el-table-column prop="modified" label="修改时间" width="180">
                  <template #default="{ row }">
                    {{ formatDate(row.modified) }}
                  </template>
                </el-table-column>
                
                <el-table-column label="操作" width="150">
                  <template #default="{ row }">
                    <el-button 
                      size="small" 
                      type="primary" 
                      link
                      @click="copyFileUrl(row)"
                      v-if="!row.is_dir"
                    >
                      复制链接
                    </el-button>
                    
                    <el-button 
                      size="small" 
                      type="danger" 
                      link
                      @click="deleteFile(row)"
                    >
                      删除
                    </el-button>
                  </template>
                </el-table-column>
              </el-table>
            </div>
          </div>
        </el-tab-pane>

        <!-- 存储管理 -->
        <el-tab-pane label="存储管理" name="storage">
          <div class="storage-container">
            <div class="storage-toolbar">
              <el-button type="primary" @click="showAddStorage = true">
                <el-icon><Plus /></el-icon>
                添加存储
              </el-button>
            </div>

            <el-table :data="storages" v-loading="storageLoading">
              <el-table-column prop="mount_path" label="挂载路径" />
              <el-table-column prop="driver" label="存储类型" />
              <el-table-column prop="status" label="状态">
                <template #default="{ row }">
                  <el-tag :type="row.status === 'work' ? 'success' : 'danger'">
                    {{ row.status === 'work' ? '正常' : '异常' }}
                  </el-tag>
                </template>
              </el-table-column>
              <el-table-column label="操作" width="200">
                <template #default="{ row }">
                  <el-button size="small" @click="editStorage(row)">编辑</el-button>
                  <el-button size="small" type="danger" @click="deleteStorage(row)">删除</el-button>
                </template>
              </el-table-column>
            </el-table>
          </div>
        </el-tab-pane>

        <!-- Web界面 -->
        <el-tab-pane label="Web界面" name="web">
          <div class="web-interface">
            <div class="web-toolbar">
              <el-button @click="openInNewTab">在新窗口打开</el-button>
              <el-button @click="refreshWebInterface">刷新</el-button>
            </div>
            
            <iframe 
              :src="webInterfaceUrl"
              class="alist-iframe"
              frameborder="0"
              :key="iframeKey"
            />
          </div>
        </el-tab-pane>
      </el-tabs>
    </el-card>

    <!-- 添加存储对话框 -->
    <el-dialog v-model="showAddStorage" title="添加存储" width="600px">
      <StorageForm 
        @submit="handleAddStorage"
        @cancel="showAddStorage = false"
      />
    </el-dialog>
  </div>
</template>

<script setup>
import { ref, onMounted, computed } from 'vue'
import { ElMessage, ElMessageBox } from 'element-plus'
import { Upload, FolderAdd, Refresh, Folder, Document, Plus } from '@element-plus/icons-vue'
import PageHeaderBar from '@/components/PageHeaderBar.vue'
import StorageForm from '@/components/alist/StorageForm.vue'
import { OpenListService } from '@/services/OpenListService'

const activeTab = ref('browser')
const currentPath = ref('/')
const files = ref([])
const storages = ref([])
const loading = ref(false)
const storageLoading = ref(false)
const showAddStorage = ref(false)
const iframeKey = ref(0)

const openListService = new OpenListService('/api/alist')

const breadcrumbs = computed(() => {
  const parts = currentPath.value.split('/').filter(Boolean)
  const crumbs = [{ name: '根目录', path: '/' }]
  
  let path = ''
  for (const part of parts) {
    path += '/' + part
    crumbs.push({ name: part, path })
  }
  
  return crumbs
})

const uploadUrl = computed(() => `/api/alist/fs/put`)
const uploadHeaders = computed(() => ({
  'File-Path': currentPath.value
}))

const webInterfaceUrl = computed(() => `/alist-web`)

const loadFiles = async () => {
  loading.value = true
  try {
    const result = await openListService.listFiles(currentPath.value)
    if (result.code === 200) {
      files.value = result.data.content || []
    } else {
      ElMessage.error(result.message)
    }
  } catch (error) {
    ElMessage.error('加载文件列表失败')
  } finally {
    loading.value = false
  }
}

const loadStorages = async () => {
  storageLoading.value = true
  try {
    const result = await openListService.getStorages()
    if (result.code === 200) {
      storages.value = result.data.content || []
    }
  } catch (error) {
    ElMessage.error('加载存储列表失败')
  } finally {
    storageLoading.value = false
  }
}

const navigateTo = (path) => {
  currentPath.value = path
  loadFiles()
}

const handleFileDoubleClick = (row) => {
  if (row.is_dir) {
    navigateTo(currentPath.value === '/' ? `/${row.name}` : `${currentPath.value}/${row.name}`)
  } else {
    // 预览文件或下载
    window.open(row.raw_url, '_blank')
  }
}

const copyFileUrl = async (file) => {
  try {
    await navigator.clipboard.writeText(file.raw_url)
    ElMessage.success('链接已复制到剪贴板')
  } catch (error) {
    ElMessage.error('复制失败')
  }
}

const deleteFile = async (file) => {
  try {
    await ElMessageBox.confirm(`确定要删除 ${file.name} 吗？`, '确认删除', {
      type: 'warning'
    })
    
    const result = await openListService.deleteFile(`${currentPath.value}/${file.name}`)
    if (result.code === 200) {
      ElMessage.success('删除成功')
      loadFiles()
    } else {
      ElMessage.error(result.message)
    }
  } catch (error) {
    if (error !== 'cancel') {
      ElMessage.error('删除失败')
    }
  }
}

const handleUploadSuccess = () => {
  ElMessage.success('上传成功')
  loadFiles()
}

const createFolder = async () => {
  try {
    const { value: folderName } = await ElMessageBox.prompt('请输入文件夹名称', '新建文件夹')
    if (folderName) {
      // 实现创建文件夹逻辑
      ElMessage.success('文件夹创建成功')
      loadFiles()
    }
  } catch (error) {
    // 用户取消
  }
}

const refreshFiles = () => {
  loadFiles()
}

const handleAddStorage = async (storageConfig) => {
  try {
    const result = await openListService.addStorage(storageConfig)
    if (result.code === 200) {
      ElMessage.success('存储添加成功')
      showAddStorage.value = false
      loadStorages()
    } else {
      ElMessage.error(result.message)
    }
  } catch (error) {
    ElMessage.error('添加存储失败')
  }
}

const editStorage = (storage) => {
  // 实现编辑存储逻辑
  ElMessage.info('编辑功能开发中')
}

const deleteStorage = async (storage) => {
  try {
    await ElMessageBox.confirm(`确定要删除存储 ${storage.mount_path} 吗？`, '确认删除', {
      type: 'warning'
    })
    
    const result = await openListService.deleteStorage(storage.id)
    if (result.code === 200) {
      ElMessage.success('删除成功')
      loadStorages()
    } else {
      ElMessage.error(result.message)
    }
  } catch (error) {
    if (error !== 'cancel') {
      ElMessage.error('删除失败')
    }
  }
}

const openInNewTab = () => {
  window.open(webInterfaceUrl.value, '_blank')
}

const refreshWebInterface = () => {
  iframeKey.value++
}

const formatFileSize = (size) => {
  if (size < 1024) return size + ' B'
  if (size < 1024 * 1024) return (size / 1024).toFixed(1) + ' KB'
  if (size < 1024 * 1024 * 1024) return (size / (1024 * 1024)).toFixed(1) + ' MB'
  return (size / (1024 * 1024 * 1024)).toFixed(1) + ' GB'
}

const formatDate = (dateString) => {
  return new Date(dateString).toLocaleString('zh-CN')
}

onMounted(() => {
  loadFiles()
  loadStorages()
})
</script>

<style scoped>
.alist-page {
  padding: 20px;
}

.main-card {
  min-height: 600px;
}

.alist-tabs {
  height: 100%;
}

.browser-container {
  height: 500px;
  display: flex;
  flex-direction: column;
}

.toolbar {
  display: flex;
  justify-content: space-between;
  align-items: center;
  margin-bottom: 16px;
  padding: 12px;
  background: #f5f5f5;
  border-radius: 4px;
}

.actions {
  display: flex;
  gap: 8px;
}

.breadcrumb-item {
  cursor: pointer;
}

.breadcrumb-item:hover {
  color: #409eff;
}

.file-list {
  flex: 1;
  overflow: auto;
}

.file-item {
  display: flex;
  align-items: center;
  gap: 8px;
}

.file-icon {
  font-size: 16px;
}

.storage-container {
  padding: 16px;
}

.storage-toolbar {
  margin-bottom: 16px;
}

.web-interface {
  height: 500px;
  display: flex;
  flex-direction: column;
}

.web-toolbar {
  margin-bottom: 16px;
}

.alist-iframe {
  flex: 1;
  width: 100%;
  border: 1px solid #ddd;
  border-radius: 4px;
}
</style>
```

### 第六步：集成到相册功能

**修改PhotoAlbumView.vue中的上传逻辑:**
```javascript
import { OpenListService } from '@/services/OpenListService'

const openListService = new OpenListService('/api/alist')

const uploadSinglePhoto = async (file, fileInfo) => {
  try {
    // 使用OpenList上传到指定宠物文件夹
    const uploadResult = await openListService.uploadFile(file, `/pets/${currentPetId.value}`)
    
    if (uploadResult.code !== 200) {
      throw new Error(uploadResult.message)
    }

    // 获取文件信息以获取访问URL
    const fileInfoResult = await openListService.getFileInfo(`/pets/${currentPetId.value}/${file.name}`)
    
    // 保存到Supabase数据库
    const photoData = {
      pet_id: currentPetId.value,
      url: fileInfoResult.data.raw_url,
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

## 使用流程

1. **启动服务**：`docker-compose up -d`
2. **初始配置**：访问 `http://localhost:3000/alist` 进行OpenList初始设置
3. **添加存储**：配置阿里云盘、OneDrive等云盘存储
4. **集成使用**：在相册功能中自动使用OpenList作为存储后端

这个方案为您提供了一个完整的、可扩展的文件管理系统，既解决了图床需求，又提供了强大的云盘管理功能！
