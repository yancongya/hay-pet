<template>
  <div class="video-preview" :class="{ 'compact': compact }">
    <!-- 视频播放器 -->
    <div class="video-container" v-if="videoUrl">
      <video
        ref="videoRef"
        :src="videoUrl"
        :poster="thumbnailUrl"
        :controls="showControls"
        :muted="muted"
        :autoplay="autoplay"
        :loop="loop"
        :preload="preload"
        class="video-player"
        @loadedmetadata="handleLoadedMetadata"
        @timeupdate="handleTimeUpdate"
        @ended="handleEnded"
        @error="handleError"
      />
      
      <!-- 自定义控制层 -->
      <div v-if="!showControls && !compact" class="custom-controls">
        <div class="control-overlay" @click="togglePlay">
          <el-icon v-if="!isPlaying" class="play-icon"><VideoPlay /></el-icon>
        </div>
        
        <div class="control-bar">
          <el-button
            circle
            size="small"
            @click="togglePlay"
            class="control-btn"
          >
            <el-icon>
              <VideoPlay v-if="!isPlaying" />
              <VideoPause v-else />
            </el-icon>
          </el-button>
          
          <div class="progress-container">
            <el-slider
              v-model="currentTime"
              :max="duration"
              :show-tooltip="false"
              @change="seekTo"
              class="progress-slider"
            />
          </div>
          
          <span class="time-display">
            {{ formatTime(currentTime) }} / {{ formatTime(duration) }}
          </span>
          
          <el-button
            circle
            size="small"
            @click="toggleMute"
            class="control-btn"
          >
            <el-icon>
              <Mute v-if="isMuted" />
              <Microphone v-else />
            </el-icon>
          </el-button>
        </div>
      </div>
    </div>
    
    <!-- 视频信息 -->
    <div v-if="showInfo && metadata" class="video-info">
      <div class="info-row">
        <span class="info-label">时长:</span>
        <span class="info-value">{{ formatTime(metadata.duration) }}</span>
      </div>
      <div class="info-row">
        <span class="info-label">分辨率:</span>
        <span class="info-value">{{ metadata.resolution }}</span>
      </div>
      <div class="info-row" v-if="metadata.codec">
        <span class="info-label">编码:</span>
        <span class="info-value">{{ metadata.codec }}</span>
      </div>
      <div class="info-row">
        <span class="info-label">大小:</span>
        <span class="info-value">{{ formatFileSize(metadata.fileSize) }}</span>
      </div>
      <div class="info-row" v-if="metadata.hasAudio !== undefined">
        <span class="info-label">音频:</span>
        <span class="info-value">{{ metadata.hasAudio ? '有' : '无' }}</span>
      </div>
    </div>
    
    <!-- 错误状态 -->
    <div v-if="error" class="error-state">
      <el-icon class="error-icon"><Warning /></el-icon>
      <p class="error-message">{{ error }}</p>
    </div>
    
    <!-- 加载状态 -->
    <div v-if="loading" class="loading-state">
      <el-icon class="loading-icon"><Loading /></el-icon>
      <p class="loading-message">正在加载视频...</p>
    </div>
  </div>
</template>

<script setup>
import { ref, computed, watch, onMounted, onUnmounted } from 'vue'
import { VideoPlay, VideoPause, Mute, Microphone, Warning, Loading } from '@element-plus/icons-vue'

const props = defineProps({
  // 视频源
  videoUrl: {
    type: String,
    default: ''
  },
  // 缩略图
  thumbnailUrl: {
    type: String,
    default: ''
  },
  // 视频元数据
  metadata: {
    type: Object,
    default: () => ({})
  },
  // 显示原生控制器
  showControls: {
    type: Boolean,
    default: false
  },
  // 显示视频信息
  showInfo: {
    type: Boolean,
    default: true
  },
  // 紧凑模式
  compact: {
    type: Boolean,
    default: false
  },
  // 自动播放
  autoplay: {
    type: Boolean,
    default: false
  },
  // 循环播放
  loop: {
    type: Boolean,
    default: false
  },
  // 静音
  muted: {
    type: Boolean,
    default: true
  },
  // 预加载模式
  preload: {
    type: String,
    default: 'metadata',
    validator: (value) => ['none', 'metadata', 'auto'].includes(value)
  },
  // 最大宽度
  maxWidth: {
    type: String,
    default: '100%'
  },
  // 最大高度
  maxHeight: {
    type: String,
    default: '400px'
  }
})

const emit = defineEmits([
  'loaded',
  'play',
  'pause',
  'ended',
  'timeupdate',
  'error'
])

// 响应式数据
const videoRef = ref(null)
const isPlaying = ref(false)
const isMuted = ref(props.muted)
const currentTime = ref(0)
const duration = ref(0)
const loading = ref(false)
const error = ref('')

// 计算属性
const videoElement = computed(() => videoRef.value)

// 监听器
watch(() => props.videoUrl, (newUrl) => {
  if (newUrl) {
    loadVideo()
  }
})

watch(() => props.muted, (newMuted) => {
  isMuted.value = newMuted
  if (videoElement.value) {
    videoElement.value.muted = newMuted
  }
})

// 生命周期
onMounted(() => {
  if (props.videoUrl) {
    loadVideo()
  }
})

onUnmounted(() => {
  if (videoElement.value) {
    videoElement.value.pause()
  }
})

// 方法
const loadVideo = () => {
  loading.value = true
  error.value = ''
  
  if (videoElement.value) {
    videoElement.value.load()
  }
}

const togglePlay = () => {
  if (!videoElement.value) return
  
  if (isPlaying.value) {
    videoElement.value.pause()
  } else {
    videoElement.value.play()
  }
}

const toggleMute = () => {
  if (!videoElement.value) return
  
  isMuted.value = !isMuted.value
  videoElement.value.muted = isMuted.value
}

const seekTo = (time) => {
  if (!videoElement.value) return
  
  videoElement.value.currentTime = time
}

const formatTime = (seconds) => {
  if (!seconds || seconds < 0) return '00:00'
  
  const hours = Math.floor(seconds / 3600)
  const minutes = Math.floor((seconds % 3600) / 60)
  const secs = Math.floor(seconds % 60)
  
  if (hours > 0) {
    return `${hours.toString().padStart(2, '0')}:${minutes.toString().padStart(2, '0')}:${secs.toString().padStart(2, '0')}`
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

// 事件处理
const handleLoadedMetadata = () => {
  loading.value = false
  
  if (videoElement.value) {
    duration.value = videoElement.value.duration || 0
    emit('loaded', {
      duration: duration.value,
      videoWidth: videoElement.value.videoWidth,
      videoHeight: videoElement.value.videoHeight
    })
  }
}

const handleTimeUpdate = () => {
  if (videoElement.value) {
    currentTime.value = videoElement.value.currentTime
    isPlaying.value = !videoElement.value.paused
    
    emit('timeupdate', {
      currentTime: currentTime.value,
      duration: duration.value
    })
  }
}

const handleEnded = () => {
  isPlaying.value = false
  emit('ended')
}

const handleError = (event) => {
  loading.value = false
  error.value = '视频加载失败'
  
  console.error('视频播放错误:', event)
  emit('error', event)
}

// 暴露方法给父组件
defineExpose({
  play: () => videoElement.value?.play(),
  pause: () => videoElement.value?.pause(),
  seekTo,
  togglePlay,
  toggleMute,
  getCurrentTime: () => currentTime.value,
  getDuration: () => duration.value,
  isPlaying: () => isPlaying.value
})
</script>

<style scoped>
.video-preview {
  position: relative;
  background: #000;
  border-radius: 8px;
  overflow: hidden;
}

.video-container {
  position: relative;
  width: 100%;
  max-width: v-bind(maxWidth);
  max-height: v-bind(maxHeight);
}

.video-player {
  width: 100%;
  height: auto;
  display: block;
}

.custom-controls {
  position: absolute;
  bottom: 0;
  left: 0;
  right: 0;
  background: linear-gradient(transparent, rgba(0, 0, 0, 0.7));
  opacity: 0;
  transition: opacity 0.3s ease;
}

.video-container:hover .custom-controls {
  opacity: 1;
}

.control-overlay {
  position: absolute;
  top: 0;
  left: 0;
  right: 0;
  bottom: 0;
  display: flex;
  align-items: center;
  justify-content: center;
  cursor: pointer;
}

.play-icon {
  font-size: 48px;
  color: white;
  opacity: 0.8;
  transition: opacity 0.3s ease;
}

.play-icon:hover {
  opacity: 1;
}

.control-bar {
  display: flex;
  align-items: center;
  padding: 12px 16px;
  gap: 12px;
}

.control-btn {
  background: rgba(255, 255, 255, 0.2);
  border: none;
  color: white;
}

.control-btn:hover {
  background: rgba(255, 255, 255, 0.3);
}

.progress-container {
  flex: 1;
}

.progress-slider {
  --el-slider-main-bg-color: #409eff;
  --el-slider-runway-bg-color: rgba(255, 255, 255, 0.3);
}

.time-display {
  color: white;
  font-size: 12px;
  min-width: 80px;
  text-align: center;
}

.video-info {
  padding: 12px;
  background: #f8f9fa;
  border-top: 1px solid #e9ecef;
}

.info-row {
  display: flex;
  justify-content: space-between;
  margin-bottom: 4px;
  font-size: 14px;
}

.info-row:last-child {
  margin-bottom: 0;
}

.info-label {
  color: #6c757d;
  font-weight: 500;
}

.info-value {
  color: #495057;
}

.error-state,
.loading-state {
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  padding: 40px 20px;
  color: #6c757d;
}

.error-icon,
.loading-icon {
  font-size: 32px;
  margin-bottom: 12px;
}

.error-icon {
  color: #dc3545;
}

.loading-icon {
  color: #007bff;
  animation: spin 1s linear infinite;
}

.error-message,
.loading-message {
  margin: 0;
  font-size: 14px;
}

.compact {
  max-width: 200px;
}

.compact .video-info {
  padding: 8px;
}

.compact .info-row {
  font-size: 12px;
}

@keyframes spin {
  from { transform: rotate(0deg); }
  to { transform: rotate(360deg); }
}
</style>
