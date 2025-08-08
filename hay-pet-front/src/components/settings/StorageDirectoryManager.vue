<template>
  <div class="storage-directory-manager">
    <el-card class="directory-info-card">
      <template #header>
        <div class="card-header">
          <span>📁 存储目录信息</span>
          <el-button 
            type="primary" 
            size="small" 
            @click="refreshDirectoryInfo"
            :loading="loading"
          >
            刷新
          </el-button>
        </div>
      </template>

      <div v-if="!directoryInfo" class="no-info">
        <el-empty description="暂无目录信息">
          <el-button type="primary" @click="refreshDirectoryInfo">
            获取目录信息
          </el-button>
        </el-empty>
      </div>

      <div v-else class="directory-stats">
        <!-- 统计信息 -->
        <div class="stats-grid">
          <div class="stat-item">
            <div class="stat-icon">📊</div>
            <div class="stat-content">
              <div class="stat-label">文件总数</div>
              <div class="stat-value">{{ directoryInfo.totalFiles }}</div>
            </div>
          </div>
          
          <div class="stat-item">
            <div class="stat-icon">💾</div>
            <div class="stat-content">
              <div class="stat-label">总大小</div>
              <div class="stat-value">{{ formatFileSize(directoryInfo.totalSize) }}</div>
            </div>
          </div>
          
          <div class="stat-item">
            <div class="stat-icon">🖼️</div>
            <div class="stat-content">
              <div class="stat-label">图片文件</div>
              <div class="stat-value">{{ directoryInfo.imageFiles }}</div>
            </div>
          </div>
          
          <div class="stat-item">
            <div class="stat-icon">📅</div>
            <div class="stat-content">
              <div class="stat-label">最后更新</div>
              <div class="stat-value">{{ formatDate(directoryInfo.lastModified) }}</div>
            </div>
          </div>
        </div>

        <!-- 文件类型分布 -->
        <div class="file-types" v-if="directoryInfo.fileTypes">
          <h4>文件类型分布</h4>
          <div class="type-list">
            <div 
              v-for="(count, type) in directoryInfo.fileTypes" 
              :key="type"
              class="type-item"
            >
              <span class="type-name">{{ type }}</span>
              <span class="type-count">{{ count }}</span>
            </div>
          </div>
        </div>

        <!-- 最近文件列表 -->
        <div class="recent-files" v-if="directoryInfo.recentFiles?.length">
          <div class="section-header">
            <h4>最近上传的文件</h4>
            <el-button
              link
              size="small"
              @click="showAllFiles"
            >
              查看全部
            </el-button>
          </div>
          <div class="file-list">
            <div
              v-for="file in directoryInfo.recentFiles"
              :key="file.fileID"
              class="file-item"
            >
              <div class="file-icon">
                <el-icon v-if="isImageFile(file.fileName)"><Picture /></el-icon>
                <el-icon v-else-if="isVideoFile(file.fileName)"><VideoPlay /></el-icon>
                <el-icon v-else><Document /></el-icon>
              </div>
              <div class="file-info">
                <div class="file-name">{{ file.fileName }}</div>
                <div class="file-meta">
                  {{ formatFileSize(file.size) }} • {{ formatDate(file.createTime) }}
                </div>
              </div>
              <div class="file-actions">
                <el-button
                  link
                  size="small"
                  @click="previewFile(file)"
                  v-if="isPreviewable(file.fileName)"
                >
                  预览
                </el-button>
                <el-button
                  link
                  size="small"
                  @click="copyFileUrl(file)"
                >
                  复制链接
                </el-button>
              </div>
            </div>
          </div>
        </div>

        <!-- 存储空间使用情况 -->
        <div class="storage-usage" v-if="directoryInfo">
          <h4>存储空间使用情况</h4>
          <div class="usage-chart">
            <el-progress
              type="circle"
              :percentage="getStorageUsagePercentage()"
              :width="120"
              :stroke-width="8"
            >
              <template #default="{ percentage }">
                <span class="percentage-value">{{ percentage }}%</span>
                <span class="usage-text">已使用</span>
              </template>
            </el-progress>
            <div class="usage-details">
              <div class="usage-item">
                <span class="usage-label">已使用空间:</span>
                <span class="usage-value">{{ formatFileSize(directoryInfo.totalSize) }}</span>
              </div>
              <div class="usage-item">
                <span class="usage-label">文件数量:</span>
                <span class="usage-value">{{ directoryInfo.totalFiles }} 个</span>
              </div>
              <div class="usage-item">
                <span class="usage-label">平均文件大小:</span>
                <span class="usage-value">{{ formatFileSize(directoryInfo.totalSize / directoryInfo.totalFiles) }}</span>
              </div>
            </div>
          </div>
        </div>
      </div>
    </el-card>

    <!-- 文件预览对话框 -->
    <el-dialog
      v-model="showPreview"
      :title="previewFileType === 'image' ? '图片预览' : '视频预览'"
      width="70%"
      center
    >
      <div class="file-preview">
        <!-- 图片预览 -->
        <div v-if="previewFileType === 'image'" class="image-preview">
          <img :src="previewUrl" alt="预览图片" style="max-width: 100%; height: auto;" />
        </div>
        <!-- 视频预览 -->
        <div v-else-if="previewFileType === 'video'" class="video-preview">
          <video 
            :src="previewUrl" 
            controls 
            style="max-width: 100%; height: auto;"
            preload="metadata"
          >
            您的浏览器不支持视频播放。
          </video>
        </div>
      </div>
    </el-dialog>

    <!-- 全部文件对话框 -->
    <el-dialog
      v-model="showAllFilesDialog"
      title="全部文件"
      width="80%"
      center
    >
      <div class="all-files-content">
        <el-table :data="allFiles" stripe max-height="500" v-loading="loadingAllFiles">
          <el-table-column label="文件名" min-width="200">
            <template #default="{ row }">
              <div class="file-name-cell">
                <el-icon v-if="isImageFile(row.fileName)"><Picture /></el-icon>
                <el-icon v-else-if="isVideoFile(row.fileName)"><VideoPlay /></el-icon>
                <el-icon v-else><Document /></el-icon>
                <span>{{ row.fileName }}</span>
              </div>
            </template>
          </el-table-column>
          <el-table-column label="大小" width="100">
            <template #default="{ row }">
              {{ formatFileSize(row.size) }}
            </template>
          </el-table-column>
          <el-table-column label="上传时间" width="150">
            <template #default="{ row }">
              {{ formatDate(row.createTime) }}
            </template>
          </el-table-column>
          <el-table-column label="操作" width="150">
            <template #default="{ row }">
              <el-button
                link
                size="small"
                @click="previewFile(row)"
                v-if="isPreviewable(row.fileName)"
              >
                预览
              </el-button>
              <el-button
                link
                size="small"
                @click="copyFileUrl(row)"
              >
                复制链接
              </el-button>
            </template>
          </el-table-column>
        </el-table>
      </div>
    </el-dialog>
  </div>
</template>

<script setup>
import { ref, onMounted } from 'vue'
import { ElMessage } from 'element-plus'
import { Picture, Document, VideoPlay } from '@element-plus/icons-vue'
import { CloudPan123Client } from '@/services/storage/CloudPan123Client.js'
import { globalSettings } from '@/utils/settings.js'
import { extractFileName, safeGetFileExtension, safeIsImageFile, safeIsVideoFile, isPreviewableFile, debugFileList } from '@/utils/file-name-debug.js'
import dayjs from 'dayjs'

// 响应式数据
const loading = ref(false)
const directoryInfo = ref(null)
const showPreview = ref(false)
const previewUrl = ref('')
const previewFileType = ref('') // 'image' 或 'video'
const showAllFilesDialog = ref(false)
const allFiles = ref([])
const loadingAllFiles = ref(false)

// 获取目录信息
const refreshDirectoryInfo = async () => {
  loading.value = true
  
  try {
    const config = globalSettings.storage?.cloudPan123
    if (!config?.clientId || !config?.clientSecret) {
      ElMessage.warning('请先配置123云盘API凭证')
      return
    }

    const client = new CloudPan123Client(config)
    
    // 获取文件列表
    const parentFileID = config.basePath || 0
    const fileList = await client.listFiles('/', { 
      parentFileID, 
      limit: 1000,
      orderBy: 'createTime',
      orderDirection: 'desc'
    })

    if (fileList?.data?.fileList) {
      const files = fileList.data.fileList.filter(item => item.type === 0) // 只统计文件
      console.log('获取到文件列表:', files.length, '个文件')

      // 调试文件列表数据结构
      debugFileList(files)

      // 计算统计信息
      const stats = {
        totalFiles: files.length,
        totalSize: files.reduce((sum, file) => sum + (file.size || 0), 0),
        imageFiles: files.filter(file => {
          const fileName = extractFileName(file)
          return safeIsImageFile(fileName)
        }).length,
        lastModified: files.length > 0 ? files[0].createTime : null,
        fileTypes: {},
        recentFiles: files.slice(0, 10) // 最近10个文件
      }

      // 统计文件类型
      files.forEach(file => {
        const fileName = extractFileName(file)
        const ext = safeGetFileExtension(fileName)
        stats.fileTypes[ext] = (stats.fileTypes[ext] || 0) + 1
      })

      directoryInfo.value = stats
      ElMessage.success('目录信息获取成功')
    } else {
      ElMessage.warning('无法获取目录信息')
    }
  } catch (error) {
    console.error('获取目录信息失败:', error)
    ElMessage.error(`获取目录信息失败: ${error.message}`)
  } finally {
    loading.value = false
  }
}

// 预览文件
const previewFile = async (file) => {
  try {
    const config = globalSettings.storage?.cloudPan123
    const client = new CloudPan123Client(config)
    const fileName = extractFileName(file)

    // 检查文件类型
    if (safeIsImageFile(fileName)) {
      previewFileType.value = 'image'
    } else if (safeIsVideoFile(fileName)) {
      previewFileType.value = 'video'
    } else {
      ElMessage.warning('该文件类型不支持预览')
      return
    }

    // 获取文件的下载链接
    const downloadUrl = file.downloadUrl || await client.getFileDownloadUrl(file.fileID)
    previewUrl.value = downloadUrl
    showPreview.value = true
  } catch (error) {
    console.error('获取预览链接失败:', error)
    ElMessage.error('无法预览该文件')
  }
}

// 复制文件链接
const copyFileUrl = async (file) => {
  try {
    const config = globalSettings.storage?.cloudPan123
    const client = new CloudPan123Client(config)

    // 获取文件的下载链接
    const downloadUrl = file.downloadUrl || await client.getFileDownloadUrl(file.fileID)

    // 复制到剪贴板
    await navigator.clipboard.writeText(downloadUrl)
    ElMessage.success('文件链接已复制到剪贴板')
  } catch (error) {
    console.error('复制链接失败:', error)
    ElMessage.error('复制链接失败')
  }
}

// 显示全部文件
const showAllFiles = async () => {
  try {
    loadingAllFiles.value = true
    showAllFilesDialog.value = true

    const config = globalSettings.storage?.cloudPan123
    if (!config?.clientId || !config?.clientSecret) {
      ElMessage.warning('请先配置123云盘API凭证')
      return
    }

    const client = new CloudPan123Client(config)

    // 获取所有文件
    const parentFileID = config.basePath || 0
    const fileList = await client.listFiles('/', {
      parentFileID,
      limit: 1000,
      orderBy: 'createTime',
      orderDirection: 'desc'
    })

    if (fileList?.data?.fileList) {
      allFiles.value = fileList.data.fileList.filter(item => item.type === 0) // 只显示文件
    }
  } catch (error) {
    console.error('获取全部文件失败:', error)
    ElMessage.error('获取全部文件失败')
  } finally {
    loadingAllFiles.value = false
  }
}

// 获取存储空间使用百分比
const getStorageUsagePercentage = () => {
  if (!directoryInfo.value) return 0

  // 假设总空间为10GB（可以根据实际情况调整）
  const totalSpace = 10 * 1024 * 1024 * 1024 // 10GB
  const usedSpace = directoryInfo.value.totalSize

  return Math.min(Math.round((usedSpace / totalSpace) * 100), 100)
}

// 文件类型检查函数
const isImageFile = (fileName) => {
  return safeIsImageFile(fileName)
}

const isVideoFile = (fileName) => {
  return safeIsVideoFile(fileName)
}

const isPreviewable = (fileName) => {
  return isPreviewableFile(fileName)
}

const formatFileSize = (bytes) => {
  if (!bytes) return '0 B'
  const k = 1024
  const sizes = ['B', 'KB', 'MB', 'GB']
  const i = Math.floor(Math.log(bytes) / Math.log(k))
  return parseFloat((bytes / Math.pow(k, i)).toFixed(2)) + ' ' + sizes[i]
}

const formatDate = (dateStr) => {
  if (!dateStr) return '未知'
  return dayjs(dateStr).format('YYYY-MM-DD HH:mm')
}

// 组件挂载时获取信息
onMounted(() => {
  const config = globalSettings.storage?.cloudPan123
  if (config?.clientId && config?.clientSecret) {
    refreshDirectoryInfo()
  }
})
</script>

<style scoped>
.storage-directory-manager {
  margin-top: 20px;
}

.directory-info-card {
  border-radius: 8px;
}

.card-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
  font-weight: 600;
}

.no-info {
  text-align: center;
  padding: 40px 0;
}

.stats-grid {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(200px, 1fr));
  gap: 16px;
  margin-bottom: 24px;
}

.stat-item {
  display: flex;
  align-items: center;
  padding: 16px;
  background: #f8f9fa;
  border-radius: 8px;
  border: 1px solid #e9ecef;
}

.stat-icon {
  font-size: 24px;
  margin-right: 12px;
}

.stat-content {
  flex: 1;
}

.stat-label {
  font-size: 12px;
  color: #6c757d;
  margin-bottom: 4px;
}

.stat-value {
  font-size: 18px;
  font-weight: 600;
  color: #212529;
}

.file-types, .recent-files, .storage-usage {
  margin-top: 24px;
}

.file-types h4, .recent-files h4, .storage-usage h4 {
  margin: 0 0 12px 0;
  font-size: 14px;
  color: #495057;
}

.section-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
  margin-bottom: 12px;
}

.section-header h4 {
  margin: 0;
}

.type-list {
  display: flex;
  flex-wrap: wrap;
  gap: 8px;
}

.type-item {
  display: flex;
  align-items: center;
  padding: 4px 8px;
  background: #e9ecef;
  border-radius: 4px;
  font-size: 12px;
}

.type-name {
  margin-right: 8px;
  color: #495057;
}

.type-count {
  background: #6c757d;
  color: white;
  padding: 2px 6px;
  border-radius: 10px;
  font-size: 10px;
}

.file-list {
  max-height: 300px;
  overflow-y: auto;
}

.file-item {
  display: flex;
  align-items: center;
  padding: 8px 0;
  border-bottom: 1px solid #e9ecef;
}

.file-item:last-child {
  border-bottom: none;
}

.file-icon {
  margin-right: 12px;
  color: #6c757d;
}

.file-info {
  flex: 1;
}

.file-name {
  font-size: 14px;
  color: #212529;
  margin-bottom: 2px;
}

.file-meta {
  font-size: 12px;
  color: #6c757d;
}

.file-actions {
  margin-left: 12px;
}

.file-preview {
  text-align: center;
}

.image-preview {
  text-align: center;
}

.video-preview {
  text-align: center;
}

.video-preview video {
  border-radius: 8px;
  box-shadow: 0 2px 12px rgba(0, 0, 0, 0.1);
}

.storage-usage {
  padding: 16px;
  background: #f8f9fa;
  border-radius: 8px;
  border: 1px solid #e9ecef;
}

.usage-chart {
  display: flex;
  align-items: center;
  gap: 24px;
}

.percentage-value {
  display: block;
  font-size: 16px;
  font-weight: 600;
  color: #409EFF;
}

.usage-text {
  display: block;
  font-size: 12px;
  color: #666;
  margin-top: 4px;
}

.usage-details {
  flex: 1;
  display: flex;
  flex-direction: column;
  gap: 8px;
}

.usage-item {
  display: flex;
  justify-content: space-between;
  align-items: center;
  padding: 8px 0;
  border-bottom: 1px solid #e9ecef;
}

.usage-item:last-child {
  border-bottom: none;
}

.usage-label {
  font-size: 14px;
  color: #666;
}

.usage-value {
  font-size: 14px;
  font-weight: 500;
  color: #333;
}

.all-files-content {
  max-height: 500px;
}

.file-name-cell {
  display: flex;
  align-items: center;
  gap: 8px;
}

@media (max-width: 768px) {
  .stats-grid {
    grid-template-columns: 1fr;
  }

  .file-item {
    flex-direction: column;
    align-items: flex-start;
  }

  .file-actions {
    margin-left: 0;
    margin-top: 8px;
  }

  .usage-chart {
    flex-direction: column;
    text-align: center;
  }

  .usage-details {
    width: 100%;
    margin-top: 16px;
  }
}
</style>
