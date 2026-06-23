<template>
  <teleport to="body">
    <div
      v-if="visible"
      class="video-preview-modal"
      :class="{ 'fade-in': visible }"
      @click="handleBackdropClick"
      @keydown.esc="close"
      tabindex="0"
    >
      <!-- 背景遮罩 -->
      <div class="modal-backdrop"></div>

      <!-- 主要内容区域 -->
      <div class="modal-content" @click.stop>
        <!-- 顶部工具栏 -->
        <div class="modal-toolbar">
          <div class="toolbar-left">
            <div class="video-info">
              <h3 class="video-title">{{ currentVideo?.name || '视频播放' }}</h3>
              <div class="video-meta">
                <span v-if="currentVideo?.duration" class="meta-item">
                  {{ formatDuration(currentVideo.duration) }}
                </span>
                <span v-if="currentVideo?.resolution" class="meta-item">
                  {{ currentVideo.resolution }}
                </span>
                <span v-if="currentVideo?.size" class="meta-item">
                  {{ formatFileSize(currentVideo.size) }}
                </span>
              </div>
            </div>
          </div>

          <div class="toolbar-right">
            <!-- 导航按钮 -->
            <div v-if="showNavigation" class="navigation-buttons">
              <el-button
                circle
                size="large"
                :disabled="!hasPrevious"
                @click="previous"
                class="nav-btn"
              >
                <el-icon><ArrowLeft /></el-icon>
              </el-button>
              <span class="nav-indicator">{{ currentIndex + 1 }} / {{ totalCount }}</span>
              <el-button
                circle
                size="large"
                :disabled="!hasNext"
                @click="next"
                class="nav-btn"
              >
                <el-icon><ArrowRight /></el-icon>
              </el-button>
            </div>

            <!-- 关闭按钮 -->
            <el-button
              circle
              size="large"
              @click="close"
              class="close-btn"
            >
              <el-icon><Close /></el-icon>
            </el-button>
          </div>
        </div>

        <!-- 视频播放区域 -->
        <div class="video-container" ref="videoContainer">
          <div class="video-wrapper" :style="videoWrapperStyle">
            <VideoPlayer
              v-if="currentVideoUrl"
              ref="videoPlayerRef"
              :src="currentVideoUrl"
              :poster="currentThumbnailUrl"
              :metadata="videoMetadata"
              :show-info="false"
              :options="playerOptions"
              :width="'100%'"
              :height="'100%'"
              @ready="handlePlayerReady"
              @play="handlePlay"
              @pause="handlePause"
              @ended="handleEnded"
              @error="handleError"
              @fullscreenchange="handleFullscreenChange"
            />
            
            <!-- 加载状态 -->
            <div v-if="loading" class="loading-overlay">
              <el-icon class="loading-icon"><Loading /></el-icon>
              <span class="loading-text">正在加载视频...</span>
            </div>

            <!-- 错误状态 -->
            <div v-if="error" class="error-overlay">
              <el-icon class="error-icon"><Warning /></el-icon>
              <span class="error-text">{{ error }}</span>
              <el-button @click="retry" size="small">重试</el-button>
            </div>
          </div>
        </div>

        <!-- 底部信息面板（可选） -->
        <div v-if="showDetails && currentVideo" class="details-panel">
          <div class="details-content">
            <div class="detail-item" v-if="currentVideo.caption">
              <span class="detail-label">描述：</span>
              <span class="detail-value">{{ currentVideo.caption }}</span>
            </div>
            <div class="detail-item" v-if="currentVideo.created_at">
              <span class="detail-label">上传时间：</span>
              <span class="detail-value">{{ formatDate(currentVideo.created_at) }}</span>
            </div>
            <div class="detail-item" v-if="currentVideo.codec">
              <span class="detail-label">编码格式：</span>
              <span class="detail-value">{{ currentVideo.codec }}</span>
            </div>
          </div>
        </div>
      </div>
    </div>
  </teleport>
</template>

<script setup>
import { ref, computed, watch, nextTick, onMounted, onUnmounted } from 'vue'
import { ElMessage } from 'element-plus'
import { 
  Close, ArrowLeft, ArrowRight, Loading, Warning 
} from '@element-plus/icons-vue'
import VideoPlayer from './VideoPlayer.vue'
import { compatibilityAdapter } from '@/services/storage/CompatibilityAdapter.js'

const props = defineProps({
  // 是否显示模态框
  visible: {
    type: Boolean,
    default: false
  },
  // 当前视频
  video: {
    type: Object,
    default: null
  },
  // 视频列表（用于导航）
  videos: {
    type: Array,
    default: () => []
  },
  // 当前索引
  index: {
    type: Number,
    default: 0
  },
  // 是否显示导航
  showNavigation: {
    type: Boolean,
    default: true
  },
  // 是否显示详细信息
  showDetails: {
    type: Boolean,
    default: false
  },
  // 播放器选项
  playerOptions: {
    type: Object,
    default: () => ({
      controls: true,
      responsive: true,
      fluid: false, // 在模态框中不使用fluid模式
      playbackRates: [0.5, 1, 1.25, 1.5, 2],
      autoplay: false
    })
  }
})

const emit = defineEmits([
  'close',
  'change',
  'play',
  'pause',
  'ended'
])

// 响应式数据
const videoContainer = ref(null)
const videoPlayerRef = ref(null)
const loading = ref(false)
const error = ref('')
const currentVideoUrl = ref('')
const currentThumbnailUrl = ref('')

// 计算属性
const currentVideo = computed(() => {
  if (props.videos.length > 0 && props.index >= 0 && props.index < props.videos.length) {
    return props.videos[props.index]
  }
  return props.video
})

const currentIndex = computed(() => props.index)
const totalCount = computed(() => props.videos.length)

const hasPrevious = computed(() => {
  return props.videos.length > 1 && props.index > 0
})

const hasNext = computed(() => {
  return props.videos.length > 1 && props.index < props.videos.length - 1
})

const videoMetadata = computed(() => {
  if (!currentVideo.value) return {}
  
  return {
    duration: currentVideo.value.duration || 0,
    resolution: currentVideo.value.resolution || 'unknown',
    codec: currentVideo.value.codec || 'unknown',
    hasAudio: currentVideo.value.has_audio || false,
    fileSize: currentVideo.value.size || 0
  }
})

// 计算视频容器样式，实现自适应
const videoWrapperStyle = computed(() => {
  if (!currentVideo.value || !currentVideo.value.resolution) {
    return {
      width: '100%',
      height: '70vh',
      maxHeight: '800px'
    }
  }

  // 解析分辨率
  const resolution = currentVideo.value.resolution
  const [width, height] = resolution.split('×').map(Number)
  
  if (width && height) {
    const aspectRatio = width / height
    
    // 计算合适的尺寸
    const maxWidth = window.innerWidth * 0.9
    const maxHeight = window.innerHeight * 0.7
    
    let finalWidth = Math.min(width, maxWidth)
    let finalHeight = finalWidth / aspectRatio
    
    if (finalHeight > maxHeight) {
      finalHeight = maxHeight
      finalWidth = finalHeight * aspectRatio
    }
    
    return {
      width: `${finalWidth}px`,
      height: `${finalHeight}px`,
      maxWidth: '90vw',
      maxHeight: '70vh'
    }
  }
  
  return {
    width: '100%',
    height: '70vh',
    maxHeight: '800px'
  }
})

// 监听器
watch(() => props.visible, (newVisible) => {
  if (newVisible) {
    loadCurrentVideo()
    // 聚焦模态框以支持键盘事件
    nextTick(() => {
      const modal = document.querySelector('.video-preview-modal')
      if (modal) {
        modal.focus()
      }
    })
  } else {
    // 清理播放器状态
    if (videoPlayerRef.value) {
      videoPlayerRef.value.pause()
    }
  }
})

watch(() => currentVideo.value, () => {
  if (props.visible && currentVideo.value) {
    loadCurrentVideo()
  }
})

// 生命周期
onMounted(() => {
  document.addEventListener('keydown', handleKeydown)
})

onUnmounted(() => {
  document.removeEventListener('keydown', handleKeydown)
})

// 方法
const loadCurrentVideo = async () => {
  if (!currentVideo.value) return

  loading.value = true
  error.value = ''

  try {
    // 获取视频URL和缩略图URL
    const [videoUrl, thumbnailUrl] = await Promise.all([
      compatibilityAdapter.getVideoUrl(currentVideo.value),
      compatibilityAdapter.getVideoThumbnailUrl(currentVideo.value)
    ])

    currentVideoUrl.value = videoUrl
    currentThumbnailUrl.value = thumbnailUrl
    
    loading.value = false
  } catch (err) {
    loading.value = false
    error.value = '视频加载失败'
    console.error('视频加载失败:', err)
  }
}

const close = () => {
  emit('close')
}

const previous = () => {
  if (hasPrevious.value) {
    emit('change', props.index - 1)
  }
}

const next = () => {
  if (hasNext.value) {
    emit('change', props.index + 1)
  }
}

const retry = () => {
  loadCurrentVideo()
}

const handleBackdropClick = (event) => {
  // 只有点击背景时才关闭
  if (event.target.classList.contains('video-preview-modal')) {
    close()
  }
}

const handleKeydown = (event) => {
  if (!props.visible) return

  switch (event.key) {
    case 'Escape':
      close()
      break
    case 'ArrowLeft':
      if (hasPrevious.value) {
        previous()
      }
      break
    case 'ArrowRight':
      if (hasNext.value) {
        next()
      }
      break
    case ' ':
      // 空格键播放/暂停
      event.preventDefault()
      if (videoPlayerRef.value) {
        const player = videoPlayerRef.value.getPlayer()
        if (player) {
          if (player.paused()) {
            player.play()
          } else {
            player.pause()
          }
        }
      }
      break
  }
}

// 播放器事件处理
const handlePlayerReady = (player) => {
  console.log('视频播放器就绪')
}

const handlePlay = () => {
  emit('play', currentVideo.value)
}

const handlePause = () => {
  emit('pause', currentVideo.value)
}

const handleEnded = () => {
  emit('ended', currentVideo.value)
  
  // 自动播放下一个视频
  if (hasNext.value) {
    setTimeout(() => {
      next()
    }, 1000)
  }
}

const handleError = (error) => {
  console.error('视频播放错误:', error)
  ElMessage.error('视频播放失败')
}

const handleFullscreenChange = (isFullscreen) => {
  // 处理全屏状态变化
  console.log('全屏状态:', isFullscreen)
}

// 工具函数
const formatDuration = (seconds) => {
  if (!seconds) return '00:00'
  
  const hours = Math.floor(seconds / 3600)
  const minutes = Math.floor((seconds % 3600) / 60)
  const secs = Math.floor(seconds % 60)
  
  if (hours > 0) {
    return `${hours}:${minutes.toString().padStart(2, '0')}:${secs.toString().padStart(2, '0')}`
  }
  
  return `${minutes.toString().padStart(2, '0')}:${secs.toString().padStart(2, '0')}`
}

const formatFileSize = (bytes) => {
  if (!bytes) return '0 B'
  
  const k = 1024
  const sizes = ['B', 'KB', 'MB', 'GB']
  const i = Math.floor(Math.log(bytes) / Math.log(k))
  
  return parseFloat((bytes / Math.pow(k, i)).toFixed(2)) + ' ' + sizes[i]
}

const formatDate = (dateString) => {
  return new Date(dateString).toLocaleString('zh-CN')
}

// 暴露方法
defineExpose({
  loadCurrentVideo,
  close,
  previous,
  next
})
</script>

<style scoped>
.video-preview-modal {
  position: fixed;
  top: 0;
  left: 0;
  right: 0;
  bottom: 0;
  z-index: 9999;
  display: flex;
  align-items: center;
  justify-content: center;
  outline: none;
  opacity: 0;
  transition: opacity 0.3s ease;
}

.video-preview-modal.fade-in {
  opacity: 1;
}

.modal-backdrop {
  position: absolute;
  top: 0;
  left: 0;
  right: 0;
  bottom: 0;
  background: rgba(0, 0, 0, 0.9);
}

.modal-content {
  position: relative;
  display: flex;
  flex-direction: column;
  max-width: 95vw;
  max-height: 95vh;
  background: #1a1a1a;
  border-radius: 8px;
  overflow: hidden;
  box-shadow: 0 20px 60px rgba(0, 0, 0, 0.5);
}

.modal-toolbar {
  display: flex;
  justify-content: space-between;
  align-items: center;
  padding: 16px 20px;
  background: rgba(0, 0, 0, 0.8);
  color: white;
  border-bottom: 1px solid rgba(255, 255, 255, 0.1);
}

.toolbar-left {
  flex: 1;
}

.video-info {
  max-width: 400px;
}

.video-title {
  margin: 0 0 4px 0;
  font-size: 18px;
  font-weight: 600;
  color: white;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.video-meta {
  display: flex;
  gap: 16px;
  font-size: 14px;
  color: #ccc;
}

.meta-item {
  display: flex;
  align-items: center;
}

.toolbar-right {
  display: flex;
  align-items: center;
  gap: 16px;
}

.navigation-buttons {
  display: flex;
  align-items: center;
  gap: 12px;
}

.nav-indicator {
  font-size: 14px;
  color: #ccc;
  min-width: 60px;
  text-align: center;
}

.nav-btn,
.close-btn {
  background: rgba(255, 255, 255, 0.1);
  border: 1px solid rgba(255, 255, 255, 0.2);
  color: white;
}

.nav-btn:hover,
.close-btn:hover {
  background: rgba(255, 255, 255, 0.2);
  border-color: rgba(255, 255, 255, 0.3);
}

.nav-btn:disabled {
  opacity: 0.5;
  cursor: not-allowed;
}

.video-container {
  flex: 1;
  display: flex;
  align-items: center;
  justify-content: center;
  padding: 20px;
  background: #000;
}

.video-wrapper {
  position: relative;
  background: #000;
  border-radius: 4px;
  overflow: hidden;
}

.loading-overlay,
.error-overlay {
  position: absolute;
  top: 0;
  left: 0;
  right: 0;
  bottom: 0;
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  background: rgba(0, 0, 0, 0.8);
  color: white;
  z-index: 10;
}

.loading-icon {
  font-size: 32px;
  animation: spin 1s linear infinite;
  margin-bottom: 12px;
}

.error-icon {
  font-size: 32px;
  color: #f56c6c;
  margin-bottom: 12px;
}

.loading-text,
.error-text {
  font-size: 16px;
  margin-bottom: 12px;
}

.details-panel {
  padding: 16px 20px;
  background: rgba(0, 0, 0, 0.8);
  border-top: 1px solid rgba(255, 255, 255, 0.1);
  color: white;
}

.details-content {
  display: flex;
  flex-wrap: wrap;
  gap: 20px;
}

.detail-item {
  display: flex;
  align-items: center;
  font-size: 14px;
}

.detail-label {
  color: #ccc;
  margin-right: 8px;
}

.detail-value {
  color: white;
}

@keyframes spin {
  from { transform: rotate(0deg); }
  to { transform: rotate(360deg); }
}

/* 响应式设计 */
@media (max-width: 768px) {
  .modal-content {
    max-width: 100vw;
    max-height: 100vh;
    border-radius: 0;
  }

  .modal-toolbar {
    padding: 12px 16px;
  }

  .video-title {
    font-size: 16px;
  }

  .video-meta {
    gap: 12px;
    font-size: 12px;
  }

  .navigation-buttons {
    gap: 8px;
  }

  .nav-indicator {
    font-size: 12px;
    min-width: 50px;
  }

  .video-container {
    padding: 10px;
  }

  .details-panel {
    padding: 12px 16px;
  }

  .details-content {
    flex-direction: column;
    gap: 8px;
  }
}
</style>
