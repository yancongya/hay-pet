<template>
  <div class="media-display" :class="{ 'compact': compact, 'loading': loading }">
    <!-- 图片显示 -->
    <div v-if="mediaType === 'image'" class="image-container">
      <img
        :src="displayUrl"
        :alt="media.name || '图片'"
        :class="imageClass"
        @load="handleImageLoad"
        @error="handleImageError"
        @click="handleClick"
      />
      
      <!-- 图片信息覆盖层 -->
      <div v-if="showOverlay && !compact" class="image-overlay">
        <div class="overlay-content">
          <div class="media-info">
            <span class="media-name">{{ media.name }}</span>
            <span class="media-size">{{ formatFileSize(media.size) }}</span>
          </div>
          <div class="media-actions">
            <el-button circle size="small" @click.stop="handlePreview">
              <el-icon><View /></el-icon>
            </el-button>
            <el-button circle size="small" @click.stop="handleDownload">
              <el-icon><Download /></el-icon>
            </el-button>
          </div>
        </div>
      </div>
    </div>

    <!-- 视频显示 -->
    <div v-else-if="mediaType === 'video'" class="video-container">
      <!-- 视频缩略图模式 -->
      <div class="video-thumbnail" @click="handleVideoClick">
        <img
          :src="thumbnailUrl"
          :alt="media.name || '视频'"
          class="thumbnail-image"
          @load="handleImageLoad"
          @error="handleThumbnailError"
        />

        <!-- 播放按钮覆盖层 -->
        <div class="play-overlay">
          <el-icon class="play-button">
            <VideoPlay />
          </el-icon>
          <div v-if="media.duration" class="duration-badge">
            {{ formatDuration(media.duration) }}
          </div>
        </div>

        <!-- 视频信息 -->
        <div v-if="showOverlay && !compact" class="video-info-overlay">
          <div class="video-meta">
            <span class="video-name">{{ media.name }}</span>
            <div class="video-details">
              <span class="video-duration">{{ formatDuration(media.duration) }}</span>
              <span class="video-resolution">{{ media.resolution }}</span>
              <span class="video-size">{{ formatFileSize(media.size) }}</span>
            </div>
          </div>
          <div class="video-actions">
            <el-button circle size="small" @click.stop="handleVideoPreview">
              <el-icon><VideoPlay /></el-icon>
            </el-button>
            <el-button circle size="small" @click.stop="handleDownload">
              <el-icon><Download /></el-icon>
            </el-button>
          </div>
        </div>
      </div>
    </div>

    <!-- 加载状态 -->
    <div v-if="loading" class="loading-state">
      <el-icon class="loading-icon"><Loading /></el-icon>
      <span v-if="!compact" class="loading-text">加载中...</span>
    </div>

    <!-- 错误状态 -->
    <div v-if="error" class="error-state">
      <el-icon class="error-icon"><Warning /></el-icon>
      <span v-if="!compact" class="error-text">{{ error }}</span>
      <el-button v-if="!compact" size="small" @click="retry">重试</el-button>
    </div>

    <!-- 媒体类型标识 -->
    <div v-if="showTypeIndicator" class="media-type-indicator">
      <el-icon>
        <Picture v-if="mediaType === 'image'" />
        <VideoPlay v-else-if="mediaType === 'video'" />
        <Document v-else />
      </el-icon>
      <span class="type-text">{{ mediaTypeText }}</span>
    </div>
  </div>
</template>

<script setup>
import { ref, computed, watch, onMounted } from 'vue'
import { ElMessage } from 'element-plus'
import {
  View, Download, VideoPlay, Loading, Warning,
  Picture, Document
} from '@element-plus/icons-vue'
import { compatibilityAdapter } from '@/services/storage/CompatibilityAdapter.js'

const props = defineProps({
  // 媒体对象
  media: {
    type: Object,
    required: true
  },
  // 紧凑模式
  compact: {
    type: Boolean,
    default: false
  },
  // 是否显示覆盖层
  showOverlay: {
    type: Boolean,
    default: true
  },
  // 是否显示类型指示器
  showTypeIndicator: {
    type: Boolean,
    default: false
  },
  // 图片CSS类
  imageClass: {
    type: String,
    default: 'media-image'
  },
  // 视频播放器选项
  playerOptions: {
    type: Object,
    default: () => ({})
  },
  // 是否可点击
  clickable: {
    type: Boolean,
    default: true
  }
})

const emit = defineEmits([
  'click',
  'preview',
  'download',
  'video-play',
  'video-stop',
  'load',
  'error'
])

// 响应式数据
const loading = ref(true)
const error = ref('')
const displayUrl = ref('')
const thumbnailUrl = ref('')

// 计算属性
const mediaType = computed(() => {
  return props.media.media_type || 'image'
})

const mediaTypeText = computed(() => {
  const types = {
    'image': '图片',
    'video': '视频'
  }
  return types[mediaType.value] || '未知'
})

const videoMetadata = computed(() => {
  if (mediaType.value !== 'video') return {}
  
  return {
    duration: props.media.duration || 0,
    resolution: props.media.resolution || 'unknown',
    codec: props.media.codec || 'unknown',
    hasAudio: props.media.has_audio || false,
    fileSize: props.media.size || 0
  }
})

// 监听器
watch(() => props.media, (newMedia) => {
  if (newMedia) {
    loadMedia()
  }
}, { immediate: true })

// 生命周期
onMounted(() => {
  loadMedia()
})

// 方法
const loadMedia = async () => {
  if (!props.media) return

  loading.value = true
  error.value = ''

  try {
    // 获取媒体文件URL
    displayUrl.value = await compatibilityAdapter.getMediaUrl(props.media)
    
    // 如果是视频，获取缩略图URL
    if (mediaType.value === 'video') {
      thumbnailUrl.value = await compatibilityAdapter.getVideoThumbnailUrl(props.media)
    }

    loading.value = false
    emit('load', props.media)
  } catch (err) {
    loading.value = false
    error.value = '加载失败'
    console.error('媒体加载失败:', err)
    emit('error', err)
  }
}

const handleImageLoad = () => {
  loading.value = false
}

const handleImageError = () => {
  loading.value = false
  error.value = '图片加载失败'
}

const handleThumbnailError = () => {
  // 缩略图加载失败，使用默认图标
  thumbnailUrl.value = ''
}

const handleClick = () => {
  if (props.clickable) {
    emit('click', props.media)
  }
}

const handlePreview = () => {
  emit('preview', props.media)
}

const handleVideoClick = () => {
  if (props.clickable) {
    emit('video-play', props.media)
  }
}

const handleVideoPreview = () => {
  emit('video-play', props.media)
}

const handleDownload = () => {
  emit('download', props.media)
}

const retry = () => {
  loadMedia()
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
  loadMedia,
  retry
})
</script>

<style scoped>
.media-display {
  position: relative;
  width: 100%;
  border-radius: 8px;
  overflow: hidden;
  background: #f5f7fa;
  transition: all 0.3s ease;
}

.media-display:hover {
  box-shadow: 0 4px 12px rgba(0, 0, 0, 0.1);
}

.media-display.compact {
  border-radius: 4px;
}

.media-display.loading {
  background: #f0f2f5;
}

.image-container,
.video-container {
  position: relative;
  width: 100%;
  height: 100%;
}

.media-image,
.thumbnail-image {
  width: 100%;
  height: 100%;
  object-fit: cover;
  display: block;
  transition: transform 0.3s ease;
}

.media-image:hover,
.thumbnail-image:hover {
  transform: scale(1.02);
}

.video-thumbnail {
  position: relative;
  cursor: pointer;
  width: 100%;
  height: 100%;
}

.play-overlay {
  position: absolute;
  top: 0;
  left: 0;
  right: 0;
  bottom: 0;
  display: flex;
  align-items: center;
  justify-content: center;
  background: rgba(0, 0, 0, 0.3);
  opacity: 0;
  transition: opacity 0.3s ease;
}

.video-thumbnail:hover .play-overlay {
  opacity: 1;
}

.play-button {
  font-size: 48px;
  color: white;
  background: rgba(0, 0, 0, 0.6);
  border-radius: 50%;
  padding: 16px;
  transition: all 0.3s ease;
}

.play-button:hover {
  background: rgba(0, 0, 0, 0.8);
  transform: scale(1.1);
}

.duration-badge {
  position: absolute;
  bottom: 8px;
  right: 8px;
  background: rgba(0, 0, 0, 0.8);
  color: white;
  padding: 4px 8px;
  border-radius: 4px;
  font-size: 12px;
}

.image-overlay,
.video-info-overlay {
  position: absolute;
  bottom: 0;
  left: 0;
  right: 0;
  background: linear-gradient(transparent, rgba(0, 0, 0, 0.8));
  color: white;
  padding: 16px;
  opacity: 0;
  transition: opacity 0.3s ease;
}

.media-display:hover .image-overlay,
.media-display:hover .video-info-overlay {
  opacity: 1;
}

.overlay-content {
  display: flex;
  justify-content: space-between;
  align-items: flex-end;
}

.media-info,
.video-meta {
  flex: 1;
}

.media-name,
.video-name {
  display: block;
  font-size: 14px;
  font-weight: 500;
  margin-bottom: 4px;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.media-size {
  font-size: 12px;
  opacity: 0.8;
}

.video-details {
  display: flex;
  gap: 8px;
  font-size: 12px;
  opacity: 0.8;
}

.media-actions,
.video-actions {
  display: flex;
  gap: 8px;
}



.loading-state,
.error-state {
  position: absolute;
  top: 0;
  left: 0;
  right: 0;
  bottom: 0;
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  background: rgba(245, 247, 250, 0.9);
  color: #606266;
}

.loading-icon {
  font-size: 24px;
  animation: spin 1s linear infinite;
  margin-bottom: 8px;
}

.error-icon {
  font-size: 24px;
  color: #f56c6c;
  margin-bottom: 8px;
}

.loading-text,
.error-text {
  font-size: 14px;
  margin-bottom: 8px;
}

.media-type-indicator {
  position: absolute;
  top: 8px;
  left: 8px;
  background: rgba(0, 0, 0, 0.6);
  color: white;
  padding: 4px 8px;
  border-radius: 4px;
  font-size: 12px;
  display: flex;
  align-items: center;
  gap: 4px;
}

.type-text {
  font-size: 12px;
}

.compact .image-overlay,
.compact .video-info-overlay,
.compact .media-type-indicator {
  display: none;
}

.compact .duration-badge {
  bottom: 4px;
  right: 4px;
  padding: 2px 4px;
  font-size: 10px;
}

@keyframes spin {
  from { transform: rotate(0deg); }
  to { transform: rotate(360deg); }
}
</style>
