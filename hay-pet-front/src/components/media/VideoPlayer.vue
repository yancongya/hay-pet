<template>
  <div class="video-player-container" :class="{ 'fullscreen': isFullscreen }">
    <!-- Video.js 播放器 -->
    <div ref="videoContainer" class="video-js-container">
      <video
        ref="videoElement"
        class="video-js vjs-default-skin"
        :poster="poster"
        preload="auto"
        :width="width"
        :height="height"
        data-setup="{}"
      >
        <p class="vjs-no-js">
          要查看此视频，请启用 JavaScript，并考虑升级到
          <a href="https://videojs.com/html5-video-support/" target="_blank">
            支持HTML5视频的网络浏览器
          </a>。
        </p>
      </video>
    </div>

    <!-- 自定义控制层 -->
    <div v-if="showCustomControls" class="custom-controls-overlay">
      <!-- 播放状态指示器 -->
      <div v-if="showPlayButton" class="play-indicator" @click="togglePlay">
        <el-icon class="play-icon">
          <VideoPlay v-if="!isPlaying" />
          <VideoPause v-else />
        </el-icon>
      </div>

      <!-- 加载指示器 -->
      <div v-if="isLoading" class="loading-indicator">
        <el-icon class="loading-icon"><Loading /></el-icon>
        <span class="loading-text">正在加载...</span>
      </div>

      <!-- 错误提示 -->
      <div v-if="error" class="error-indicator">
        <el-icon class="error-icon"><Warning /></el-icon>
        <span class="error-text">{{ error }}</span>
        <el-button size="small" @click="retry">重试</el-button>
      </div>
    </div>

    <!-- 视频信息面板 -->
    <div v-if="showInfo && videoInfo" class="video-info-panel" :class="{ 'collapsed': infoCollapsed }">
      <div class="info-header" @click="toggleInfo">
        <span class="info-title">视频信息</span>
        <el-icon class="toggle-icon" :class="{ 'rotated': infoCollapsed }">
          <ArrowDown />
        </el-icon>
      </div>
      <div class="info-content">
        <div class="info-item">
          <span class="label">时长:</span>
          <span class="value">{{ formatDuration(videoInfo.duration) }}</span>
        </div>
        <div class="info-item">
          <span class="label">分辨率:</span>
          <span class="value">{{ videoInfo.videoWidth }}×{{ videoInfo.videoHeight }}</span>
        </div>
        <div class="info-item" v-if="videoInfo.codec">
          <span class="label">编码:</span>
          <span class="value">{{ videoInfo.codec }}</span>
        </div>
        <div class="info-item" v-if="videoInfo.fileSize">
          <span class="label">大小:</span>
          <span class="value">{{ formatFileSize(videoInfo.fileSize) }}</span>
        </div>
        <div class="info-item">
          <span class="label">音频:</span>
          <span class="value">{{ videoInfo.hasAudio ? '有' : '无' }}</span>
        </div>
      </div>
    </div>
  </div>
</template>

<script setup>
import { ref, onMounted, onUnmounted, watch, nextTick } from 'vue'
import { ElMessage } from 'element-plus'
import { VideoPlay, VideoPause, Loading, Warning, ArrowDown } from '@element-plus/icons-vue'
import videojs from 'video.js'
import 'video.js/dist/video-js.css'
import '@videojs/themes/dist/sea/index.css'

const props = defineProps({
  // 视频源URL
  src: {
    type: String,
    required: true
  },
  // 海报图片
  poster: {
    type: String,
    default: ''
  },
  // 播放器尺寸
  width: {
    type: [String, Number],
    default: '100%'
  },
  height: {
    type: [String, Number],
    default: 'auto'
  },
  // 是否自动播放
  autoplay: {
    type: Boolean,
    default: false
  },
  // 是否静音
  muted: {
    type: Boolean,
    default: false
  },
  // 是否循环播放
  loop: {
    type: Boolean,
    default: false
  },
  // 是否显示自定义控制层
  showCustomControls: {
    type: Boolean,
    default: true
  },
  // 是否显示视频信息
  showInfo: {
    type: Boolean,
    default: false
  },
  // 视频元数据
  metadata: {
    type: Object,
    default: () => ({})
  },
  // 播放器选项
  options: {
    type: Object,
    default: () => ({})
  },
  // 是否自适应容器
  responsive: {
    type: Boolean,
    default: true
  },
  // 是否流体布局
  fluid: {
    type: Boolean,
    default: true
  }
})

const emit = defineEmits([
  'ready',
  'play',
  'pause',
  'ended',
  'timeupdate',
  'loadstart',
  'loadeddata',
  'error',
  'fullscreenchange'
])

// 响应式数据
const videoElement = ref(null)
const videoContainer = ref(null)
const player = ref(null)
const isPlaying = ref(false)
const isLoading = ref(false)
const isFullscreen = ref(false)
const showPlayButton = ref(true)
const error = ref('')
const infoCollapsed = ref(false)

// 计算属性
const videoInfo = ref({
  duration: 0,
  videoWidth: 0,
  videoHeight: 0,
  codec: '',
  fileSize: 0,
  hasAudio: false,
  ...props.metadata
})

// 监听器
watch(() => props.src, (newSrc) => {
  if (player.value && newSrc) {
    loadVideo(newSrc)
  }
})

// 生命周期
onMounted(async () => {
  await nextTick()
  initializePlayer()
})

onUnmounted(() => {
  if (player.value) {
    player.value.dispose()
  }
})

// 方法
const initializePlayer = () => {
  if (!videoElement.value) return

  const defaultOptions = {
    controls: true,
    responsive: props.responsive,
    fluid: props.fluid,
    playbackRates: [0.5, 1, 1.25, 1.5, 2],
    plugins: {},
    html5: {
      vhs: {
        overrideNative: true
      }
    },
    // 改进的响应式配置
    breakpoints: {
      tiny: 300,
      xsmall: 400,
      small: 500,
      medium: 600,
      large: 700,
      xlarge: 800,
      huge: 900
    }
  }

  const playerOptions = {
    ...defaultOptions,
    ...props.options,
    autoplay: props.autoplay,
    muted: props.muted,
    loop: props.loop
  }

  try {
    player.value = videojs(videoElement.value, playerOptions)
    
    // 设置主题
    player.value.addClass('vjs-theme-sea')
    
    setupEventListeners()
    
    if (props.src) {
      loadVideo(props.src)
    }
  } catch (err) {
    console.error('Video.js 初始化失败:', err)
    error.value = '播放器初始化失败'
  }
}

const setupEventListeners = () => {
  if (!player.value) return

  // 播放器就绪
  player.value.ready(() => {
    console.log('Video.js 播放器就绪')
    emit('ready', player.value)
  })

  // 播放事件
  player.value.on('play', () => {
    isPlaying.value = true
    showPlayButton.value = false
    emit('play')
  })

  // 暂停事件
  player.value.on('pause', () => {
    isPlaying.value = false
    showPlayButton.value = true
    emit('pause')
  })

  // 结束事件
  player.value.on('ended', () => {
    isPlaying.value = false
    showPlayButton.value = true
    emit('ended')
  })

  // 时间更新
  player.value.on('timeupdate', () => {
    emit('timeupdate', {
      currentTime: player.value.currentTime(),
      duration: player.value.duration()
    })
  })

  // 加载开始
  player.value.on('loadstart', () => {
    isLoading.value = true
    error.value = ''
    emit('loadstart')
  })

  // 数据加载完成
  player.value.on('loadeddata', () => {
    isLoading.value = false
    updateVideoInfo()
    emit('loadeddata')
  })

  // 元数据加载完成
  player.value.on('loadedmetadata', () => {
    updateVideoInfo()
  })

  // 错误处理
  player.value.on('error', (event) => {
    isLoading.value = false
    const playerError = player.value.error()
    error.value = getErrorMessage(playerError)
    console.error('Video.js 播放错误:', playerError)
    emit('error', playerError)
  })

  // 全屏变化
  player.value.on('fullscreenchange', () => {
    isFullscreen.value = player.value.isFullscreen()
    emit('fullscreenchange', isFullscreen.value)
  })
}

const loadVideo = (src) => {
  if (!player.value) return

  try {
    player.value.src({
      src: src,
      type: getVideoType(src)
    })
    
    error.value = ''
    isLoading.value = true
  } catch (err) {
    console.error('视频加载失败:', err)
    error.value = '视频加载失败'
  }
}

const getVideoType = (src) => {
  const extension = src.split('.').pop().toLowerCase()
  const typeMap = {
    'mp4': 'video/mp4',
    'webm': 'video/webm',
    'ogg': 'video/ogg',
    'mov': 'video/quicktime',
    'avi': 'video/x-msvideo',
    'm3u8': 'application/x-mpegURL',
    'mpd': 'application/dash+xml'
  }
  return typeMap[extension] || 'video/mp4'
}

const getErrorMessage = (error) => {
  if (!error) return '未知错误'
  
  const errorMessages = {
    1: '视频加载被中止',
    2: '网络错误导致视频下载失败',
    3: '视频解码失败',
    4: '不支持的视频格式'
  }
  
  return errorMessages[error.code] || `播放错误 (${error.code}): ${error.message}`
}

const updateVideoInfo = () => {
  if (!player.value) return

  const tech = player.value.tech()
  if (tech && tech.el_) {
    videoInfo.value = {
      ...videoInfo.value,
      duration: player.value.duration() || 0,
      videoWidth: tech.el_.videoWidth || 0,
      videoHeight: tech.el_.videoHeight || 0
    }
  }
}

const togglePlay = () => {
  if (!player.value) return

  if (isPlaying.value) {
    player.value.pause()
  } else {
    player.value.play()
  }
}

const toggleInfo = () => {
  infoCollapsed.value = !infoCollapsed.value
}

const retry = () => {
  if (props.src) {
    loadVideo(props.src)
  }
}

// 工具函数
const formatDuration = (seconds) => {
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

// 暴露方法给父组件
defineExpose({
  play: () => player.value?.play(),
  pause: () => player.value?.pause(),
  stop: () => {
    player.value?.pause()
    player.value?.currentTime(0)
  },
  seek: (time) => player.value?.currentTime(time),
  volume: (vol) => {
    if (vol !== undefined) {
      player.value?.volume(vol)
    }
    return player.value?.volume()
  },
  mute: (muted) => {
    if (muted !== undefined) {
      player.value?.muted(muted)
    }
    return player.value?.muted()
  },
  fullscreen: () => player.value?.requestFullscreen(),
  exitFullscreen: () => player.value?.exitFullscreen(),
  getCurrentTime: () => player.value?.currentTime(),
  getDuration: () => player.value?.duration(),
  getPlayer: () => player.value
})
</script>

<style scoped>
.video-player-container {
  position: relative;
  width: 100%;
  background: #000;
  border-radius: 8px;
  overflow: hidden;
}

.video-js-container {
  position: relative;
  width: 100%;
}

.video-js {
  width: 100%;
  height: auto;
}

.custom-controls-overlay {
  position: absolute;
  top: 0;
  left: 0;
  right: 0;
  bottom: 0;
  pointer-events: none;
  z-index: 10;
}

.play-indicator {
  position: absolute;
  top: 50%;
  left: 50%;
  transform: translate(-50%, -50%);
  pointer-events: auto;
  cursor: pointer;
  background: rgba(0, 0, 0, 0.7);
  border-radius: 50%;
  width: 80px;
  height: 80px;
  display: flex;
  align-items: center;
  justify-content: center;
  transition: all 0.3s ease;
}

.play-indicator:hover {
  background: rgba(0, 0, 0, 0.8);
  transform: translate(-50%, -50%) scale(1.1);
}

.play-icon {
  font-size: 32px;
  color: white;
}

.loading-indicator,
.error-indicator {
  position: absolute;
  top: 50%;
  left: 50%;
  transform: translate(-50%, -50%);
  background: rgba(0, 0, 0, 0.8);
  color: white;
  padding: 20px;
  border-radius: 8px;
  text-align: center;
  pointer-events: auto;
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
  display: block;
  margin-bottom: 8px;
  font-size: 14px;
}

.video-info-panel {
  position: absolute;
  top: 10px;
  right: 10px;
  background: rgba(0, 0, 0, 0.8);
  color: white;
  border-radius: 6px;
  min-width: 200px;
  z-index: 15;
  transition: all 0.3s ease;
}

.video-info-panel.collapsed .info-content {
  display: none;
}

.info-header {
  padding: 8px 12px;
  cursor: pointer;
  display: flex;
  justify-content: space-between;
  align-items: center;
  border-bottom: 1px solid rgba(255, 255, 255, 0.2);
}

.info-title {
  font-size: 14px;
  font-weight: 500;
}

.toggle-icon {
  transition: transform 0.3s ease;
}

.toggle-icon.rotated {
  transform: rotate(180deg);
}

.info-content {
  padding: 8px 12px;
}

.info-item {
  display: flex;
  justify-content: space-between;
  margin-bottom: 4px;
  font-size: 12px;
}

.info-item:last-child {
  margin-bottom: 0;
}

.info-item .label {
  color: #ccc;
}

.info-item .value {
  color: white;
  font-weight: 500;
}

.fullscreen {
  position: fixed;
  top: 0;
  left: 0;
  width: 100vw;
  height: 100vh;
  z-index: 9999;
}

@keyframes spin {
  from { transform: rotate(0deg); }
  to { transform: rotate(360deg); }
}

/* Video.js 主题定制 */
:deep(.video-js.vjs-theme-sea) {
  --vjs-theme-sea--primary: #409eff;
  --vjs-theme-sea--secondary: #67c23a;
}

:deep(.video-js .vjs-big-play-button) {
  background: rgba(64, 158, 255, 0.8);
  border: none;
  border-radius: 50%;
  width: 80px;
  height: 80px;
  line-height: 80px;
  font-size: 32px;
  top: 50%;
  left: 50%;
  transform: translate(-50%, -50%);
}

:deep(.video-js .vjs-big-play-button:hover) {
  background: rgba(64, 158, 255, 1);
}

:deep(.video-js .vjs-control-bar) {
  background: linear-gradient(transparent, rgba(0, 0, 0, 0.8));
}

:deep(.video-js .vjs-progress-control .vjs-progress-holder) {
  height: 6px;
}

:deep(.video-js .vjs-play-progress) {
  background: #409eff;
}
</style>
