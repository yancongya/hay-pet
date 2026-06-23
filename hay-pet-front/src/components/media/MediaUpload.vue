<template>
  <div class="media-upload">
    <!-- 文件选择器 -->
    <el-upload
      ref="uploadRef"
      v-model:file-list="fileList"
      :auto-upload="false"
      :multiple="multiple"
      :accept="acceptTypes"
      :on-change="handleFileChange"
      :on-remove="handleFileRemove"
      :on-exceed="handleExceed"
      :limit="limit"
      :show-file-list="false"
      :drag="drag"
      class="media-uploader"
    >
      <div class="upload-area" :class="{ 'drag-active': isDragActive }">
        <el-icon class="upload-icon"><Plus /></el-icon>
        <div class="upload-text">
          <p class="upload-title">{{ uploadTitle }}</p>
          <p class="upload-hint">{{ uploadHint }}</p>
        </div>
      </div>
    </el-upload>

    <!-- 文件列表 -->
    <div v-if="processedFiles.length > 0" class="file-list">
      <div class="list-header">
        <h4 class="list-title">
          已选择文件 ({{ processedFiles.length }})
        </h4>
        <el-button
          size="small"
          type="danger"
          @click="clearAll"
          :disabled="uploading"
        >
          清空
        </el-button>
      </div>

      <div class="file-items">
        <div
          v-for="(file, index) in processedFiles"
          :key="file.uid"
          class="file-item"
          :class="{ 'uploading': file.uploading, 'error': file.error }"
        >
          <!-- 文件预览 -->
          <div class="file-preview">
            <img
              v-if="file.mediaType === 'image' && file.previewUrl"
              :src="file.previewUrl"
              :alt="file.name"
              class="preview-image"
            />
            <video
              v-else-if="file.mediaType === 'video' && file.previewUrl"
              :src="file.previewUrl"
              :poster="file.thumbnailUrl"
              class="preview-video"
              muted
              preload="metadata"
            />
            <div v-else class="preview-placeholder">
              <el-icon class="placeholder-icon">
                <Picture v-if="file.mediaType === 'image'" />
                <VideoPlay v-else-if="file.mediaType === 'video'" />
                <Document v-else />
              </el-icon>
            </div>
          </div>

          <!-- 文件信息 -->
          <div class="file-info">
            <div class="file-name" :title="file.name">{{ file.name }}</div>
            <div class="file-meta">
              <span class="file-size">{{ formatFileSize(file.size) }}</span>
              <span class="file-type">{{ file.mediaType }}</span>
              <span v-if="file.metadata?.duration" class="file-duration">
                {{ formatDuration(file.metadata.duration) }}
              </span>
              <span v-if="file.metadata?.resolution" class="file-resolution">
                {{ file.metadata.resolution }}
              </span>
            </div>
            
            <!-- 处理状态 -->
            <div v-if="file.processing" class="processing-status">
              <el-icon class="processing-icon"><Loading /></el-icon>
              <span>处理中...</span>
            </div>
            
            <!-- 上传进度 -->
            <div v-if="file.uploading" class="upload-progress">
              <el-progress
                :percentage="file.progress"
                :status="file.error ? 'exception' : ''"
                :stroke-width="4"
                :show-text="false"
              />
              <span class="progress-text">{{ file.progress }}%</span>
            </div>
            
            <!-- 错误信息 -->
            <div v-if="file.error" class="error-info">
              <el-icon class="error-icon"><Warning /></el-icon>
              <span class="error-text">{{ file.error }}</span>
            </div>
          </div>

          <!-- 操作按钮 -->
          <div class="file-actions">
            <el-button
              v-if="file.error && !file.uploading"
              size="small"
              type="primary"
              @click="retryFile(file)"
            >
              重试
            </el-button>
            <el-button
              size="small"
              type="danger"
              @click="removeFile(file)"
              :disabled="file.uploading"
            >
              删除
            </el-button>
          </div>
        </div>
      </div>
    </div>

    <!-- 上传控制 -->
    <div v-if="processedFiles.length > 0" class="upload-controls">
      <el-button
        type="primary"
        size="large"
        @click="startUpload"
        :loading="uploading"
        :disabled="!hasValidFiles"
      >
        {{ uploading ? '上传中...' : `上传 ${validFileCount} 个文件` }}
      </el-button>
      
      <!-- 整体进度 -->
      <div v-if="uploading" class="overall-progress">
        <div class="progress-info">
          <span>{{ uploadedCount }}/{{ totalCount }} 已完成</span>
          <span>{{ Math.round(overallProgress) }}%</span>
        </div>
        <el-progress
          :percentage="overallProgress"
          :stroke-width="6"
          :show-text="false"
        />
      </div>
    </div>
  </div>
</template>

<script setup>
import { ref, computed, watch } from 'vue'
import { ElMessage } from 'element-plus'
import { Plus, Picture, VideoPlay, Document, Loading, Warning } from '@element-plus/icons-vue'
import { processMediaFile } from '@/services/media/MediaProcessingService.js'
import { isImageFile, isVideoFile, getMediaType } from '@/utils/mediaValidator.js'

const props = defineProps({
  // 是否支持多选
  multiple: {
    type: Boolean,
    default: true
  },
  // 文件数量限制
  limit: {
    type: Number,
    default: 10
  },
  // 是否支持拖拽
  drag: {
    type: Boolean,
    default: true
  },
  // 支持的媒体类型
  mediaTypes: {
    type: Array,
    default: () => ['image', 'video']
  },
  // 自动处理文件
  autoProcess: {
    type: Boolean,
    default: true
  },
  // 生成缩略图
  generateThumbnails: {
    type: Boolean,
    default: true
  }
})

const emit = defineEmits([
  'files-selected',
  'file-processed',
  'upload-start',
  'upload-progress',
  'upload-complete',
  'upload-error'
])

// 响应式数据
const uploadRef = ref(null)
const fileList = ref([])
const processedFiles = ref([])
const uploading = ref(false)
const isDragActive = ref(false)

// 计算属性
const acceptTypes = computed(() => {
  const types = []
  if (props.mediaTypes.includes('image')) {
    types.push('image/*')
  }
  if (props.mediaTypes.includes('video')) {
    types.push('video/*')
  }
  return types.join(',')
})

const uploadTitle = computed(() => {
  if (props.mediaTypes.includes('image') && props.mediaTypes.includes('video')) {
    return '选择图片或视频文件'
  } else if (props.mediaTypes.includes('video')) {
    return '选择视频文件'
  } else {
    return '选择图片文件'
  }
})

const uploadHint = computed(() => {
  const formats = []
  if (props.mediaTypes.includes('image')) {
    formats.push('图片 (JPG, PNG, WebP)')
  }
  if (props.mediaTypes.includes('video')) {
    formats.push('视频 (MP4, WebM, MOV)')
  }
  return `支持 ${formats.join(' 和 ')}，${props.multiple ? `最多 ${props.limit} 个文件` : '单个文件'}`
})

const validFileCount = computed(() => {
  return processedFiles.value.filter(file => !file.error).length
})

const hasValidFiles = computed(() => {
  return validFileCount.value > 0 && !uploading.value
})

const totalCount = computed(() => processedFiles.value.length)

const uploadedCount = computed(() => {
  return processedFiles.value.filter(file => file.uploaded).length
})

const overallProgress = computed(() => {
  if (totalCount.value === 0) return 0
  
  const totalProgress = processedFiles.value.reduce((sum, file) => {
    return sum + (file.progress || 0)
  }, 0)
  
  return totalProgress / totalCount.value
})

// 方法
const handleFileChange = async (file, fileListParam) => {
  fileList.value = fileListParam
  
  if (file.raw && props.autoProcess) {
    await processFile(file)
  }
  
  emit('files-selected', processedFiles.value)
}

const handleFileRemove = (file, fileListParam) => {
  fileList.value = fileListParam
  
  // 从处理列表中移除
  const index = processedFiles.value.findIndex(f => f.uid === file.uid)
  if (index > -1) {
    const removedFile = processedFiles.value[index]
    // 清理预览URL
    if (removedFile.previewUrl) {
      URL.revokeObjectURL(removedFile.previewUrl)
    }
    processedFiles.value.splice(index, 1)
  }
}

const handleExceed = (files, fileListParam) => {
  ElMessage.warning(`最多只能选择 ${props.limit} 个文件`)
}

const processFile = async (file) => {
  const fileData = {
    uid: file.uid,
    name: file.name,
    size: file.size,
    type: file.type,
    raw: file.raw,
    mediaType: getMediaType(file.raw),
    processing: true,
    uploading: false,
    uploaded: false,
    progress: 0,
    error: null,
    metadata: null,
    previewUrl: null,
    thumbnailUrl: null
  }

  // 添加到处理列表
  processedFiles.value.push(fileData)

  try {
    // 创建预览URL
    fileData.previewUrl = URL.createObjectURL(file.raw)

    // 处理媒体文件
    const result = await processMediaFile(file.raw, {
      generateThumbnails: props.generateThumbnails
    })

    // 更新文件数据
    fileData.metadata = result.metadata
    fileData.processing = false

    // 设置缩略图
    if (result.thumbnails && result.thumbnails.length > 0) {
      const thumbnail = result.thumbnails.find(t => t.size === 'medium') || result.thumbnails[0]
      fileData.thumbnailUrl = thumbnail.dataUrl
    }

    emit('file-processed', fileData)
  } catch (error) {
    console.error('文件处理失败:', error)
    fileData.processing = false
    fileData.error = error.message
  }
}

const removeFile = (file) => {
  const index = processedFiles.value.findIndex(f => f.uid === file.uid)
  if (index > -1) {
    // 清理预览URL
    if (file.previewUrl) {
      URL.revokeObjectURL(file.previewUrl)
    }
    processedFiles.value.splice(index, 1)
  }

  // 同时从Element Plus的文件列表中移除
  const uploadIndex = fileList.value.findIndex(f => f.uid === file.uid)
  if (uploadIndex > -1) {
    fileList.value.splice(uploadIndex, 1)
  }
}

const retryFile = async (file) => {
  file.error = null
  file.processing = true
  
  try {
    const result = await processMediaFile(file.raw, {
      generateThumbnails: props.generateThumbnails
    })
    
    file.metadata = result.metadata
    file.processing = false
    
    if (result.thumbnails && result.thumbnails.length > 0) {
      const thumbnail = result.thumbnails.find(t => t.size === 'medium') || result.thumbnails[0]
      file.thumbnailUrl = thumbnail.dataUrl
    }
  } catch (error) {
    file.processing = false
    file.error = error.message
  }
}

const clearAll = () => {
  // 清理所有预览URL
  processedFiles.value.forEach(file => {
    if (file.previewUrl) {
      URL.revokeObjectURL(file.previewUrl)
    }
  })
  
  processedFiles.value = []
  fileList.value = []
  uploadRef.value?.clearFiles()
}

const startUpload = () => {
  if (!hasValidFiles.value) return
  
  uploading.value = true
  emit('upload-start', processedFiles.value.filter(f => !f.error))
}

// 工具函数
const formatFileSize = (bytes) => {
  if (!bytes) return '0 B'
  const k = 1024
  const sizes = ['B', 'KB', 'MB', 'GB']
  const i = Math.floor(Math.log(bytes) / Math.log(k))
  return parseFloat((bytes / Math.pow(k, i)).toFixed(2)) + ' ' + sizes[i]
}

const formatDuration = (seconds) => {
  if (!seconds) return '00:00'
  const mins = Math.floor(seconds / 60)
  const secs = Math.floor(seconds % 60)
  return `${mins.toString().padStart(2, '0')}:${secs.toString().padStart(2, '0')}`
}

// 暴露方法
defineExpose({
  clearAll,
  startUpload,
  getValidFiles: () => processedFiles.value.filter(f => !f.error),
  getAllFiles: () => processedFiles.value
})
</script>

<style scoped>
.media-upload {
  width: 100%;
}

.upload-area {
  border: 2px dashed #d9d9d9;
  border-radius: 8px;
  padding: 40px 20px;
  text-align: center;
  background: #fafafa;
  transition: all 0.3s ease;
  cursor: pointer;
}

.upload-area:hover,
.upload-area.drag-active {
  border-color: #409eff;
  background: #f0f9ff;
}

.upload-icon {
  font-size: 48px;
  color: #c0c4cc;
  margin-bottom: 16px;
}

.upload-title {
  font-size: 16px;
  color: #606266;
  margin: 0 0 8px 0;
}

.upload-hint {
  font-size: 14px;
  color: #909399;
  margin: 0;
}

.file-list {
  margin-top: 20px;
}

.list-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
  margin-bottom: 16px;
}

.list-title {
  margin: 0;
  font-size: 16px;
  color: #303133;
}

.file-items {
  display: flex;
  flex-direction: column;
  gap: 12px;
}

.file-item {
  display: flex;
  align-items: center;
  padding: 12px;
  border: 1px solid #e4e7ed;
  border-radius: 8px;
  background: #fff;
  transition: all 0.3s ease;
}

.file-item.uploading {
  border-color: #409eff;
  background: #f0f9ff;
}

.file-item.error {
  border-color: #f56c6c;
  background: #fef0f0;
}

.file-preview {
  width: 60px;
  height: 60px;
  border-radius: 6px;
  overflow: hidden;
  background: #f5f7fa;
  display: flex;
  align-items: center;
  justify-content: center;
  margin-right: 12px;
  flex-shrink: 0;
}

.preview-image,
.preview-video {
  width: 100%;
  height: 100%;
  object-fit: cover;
}

.preview-placeholder {
  display: flex;
  align-items: center;
  justify-content: center;
  width: 100%;
  height: 100%;
}

.placeholder-icon {
  font-size: 24px;
  color: #c0c4cc;
}

.file-info {
  flex: 1;
  min-width: 0;
}

.file-name {
  font-size: 14px;
  font-weight: 500;
  color: #303133;
  margin-bottom: 4px;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.file-meta {
  display: flex;
  gap: 8px;
  font-size: 12px;
  color: #909399;
  margin-bottom: 4px;
}

.processing-status,
.error-info {
  display: flex;
  align-items: center;
  gap: 4px;
  font-size: 12px;
  margin-top: 4px;
}

.processing-status {
  color: #409eff;
}

.error-info {
  color: #f56c6c;
}

.processing-icon {
  animation: spin 1s linear infinite;
}

.upload-progress {
  display: flex;
  align-items: center;
  gap: 8px;
  margin-top: 4px;
}

.progress-text {
  font-size: 12px;
  color: #606266;
  min-width: 30px;
}

.file-actions {
  display: flex;
  gap: 8px;
  margin-left: 12px;
}

.upload-controls {
  margin-top: 20px;
  padding-top: 20px;
  border-top: 1px solid #e4e7ed;
}

.overall-progress {
  margin-top: 12px;
}

.progress-info {
  display: flex;
  justify-content: space-between;
  font-size: 14px;
  color: #606266;
  margin-bottom: 8px;
}

@keyframes spin {
  from { transform: rotate(0deg); }
  to { transform: rotate(360deg); }
}
</style>
