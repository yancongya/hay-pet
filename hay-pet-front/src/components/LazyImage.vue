<template>
  <div class="lazy-image-container" ref="containerRef">
    <!-- 占位符 -->
    <div 
      v-if="!loaded && !error" 
      class="image-placeholder"
      :style="placeholderStyle"
    >
      <div class="placeholder-content">
        <el-icon v-if="loading" class="is-loading"><Loading /></el-icon>
        <el-icon v-else><Picture /></el-icon>
        <span v-if="!loading" class="placeholder-text">{{ placeholderText }}</span>
      </div>
    </div>

    <!-- 缩略图（如果有） -->
    <img
      v-if="thumbnailUrl && !loaded && !error"
      :src="thumbnailUrl"
      class="thumbnail-image"
      :alt="alt"
      @load="handleThumbnailLoad"
      @error="handleThumbnailError"
    />

    <!-- 主图片 -->
    <transition name="fade" appear>
      <img
        v-if="shouldLoadImage"
        :src="imageUrl"
        :alt="alt"
        class="main-image"
        :class="{ 'loaded': loaded, 'error': error }"
        @load="handleImageLoad"
        @error="handleImageError"
        v-show="loaded"
      />
    </transition>

    <!-- 错误状态 -->
    <div v-if="error" class="image-error">
      <el-icon><Warning /></el-icon>
      <span>{{ errorText }}</span>
      <el-button size="small" @click="retry">重试</el-button>
    </div>

    <!-- 渐进式加载效果 -->
    <div 
      v-if="loading && progressiveLoading" 
      class="progressive-overlay"
      :style="{ opacity: progressOpacity }"
    ></div>
  </div>
</template>

<script setup>
import { ref, computed, onMounted, onUnmounted, watch } from 'vue'
import { Picture, Loading, Warning } from '@element-plus/icons-vue'

const props = defineProps({
  photo: {
    type: Object,
    required: true
  },
  loading: {
    type: Boolean,
    default: false
  },
  alt: {
    type: String,
    default: '宠物照片'
  },
  placeholderText: {
    type: String,
    default: '加载中...'
  },
  errorText: {
    type: String,
    default: '加载失败'
  },
  // 懒加载配置
  lazy: {
    type: Boolean,
    default: true
  },
  threshold: {
    type: Number,
    default: 0.1
  },
  rootMargin: {
    type: String,
    default: '50px'
  },
  // 渐进式加载
  progressiveLoading: {
    type: Boolean,
    default: true
  },
  // 缩略图URL
  thumbnailUrl: {
    type: String,
    default: null
  },
  // 图片尺寸
  width: {
    type: [Number, String],
    default: '100%'
  },
  height: {
    type: [Number, String],
    default: '200px'
  }
})

const emit = defineEmits(['load', 'error', 'visible'])

// 响应式数据
const containerRef = ref(null)
const loaded = ref(false)
const error = ref(false)
const visible = ref(false)
const shouldLoadImage = ref(false)
const thumbnailLoaded = ref(false)
const retryCount = ref(0)
const maxRetries = ref(3)
const progressOpacity = ref(1)

// 计算属性
const imageUrl = computed(() => {
  return props.photo.displayUrl || props.photo.url
})

const placeholderStyle = computed(() => ({
  width: typeof props.width === 'number' ? `${props.width}px` : props.width,
  height: typeof props.height === 'number' ? `${props.height}px` : props.height
}))

// 监听器
watch(() => props.photo, (newPhoto) => {
  if (newPhoto && newPhoto.id !== props.photo?.id) {
    resetState()
    checkVisibility()
  }
}, { deep: true })

watch(visible, (isVisible) => {
  if (isVisible && !shouldLoadImage.value && !error.value) {
    startImageLoad()
  }
})

// 生命周期
onMounted(() => {
  if (props.lazy) {
    setupIntersectionObserver()
  } else {
    visible.value = true
    shouldLoadImage.value = true
  }
})

onUnmounted(() => {
  cleanupObserver()
})

/**
 * 设置交叉观察器
 */
function setupIntersectionObserver() {
  if (!containerRef.value || !window.IntersectionObserver) {
    // 降级处理：直接加载图片
    visible.value = true
    shouldLoadImage.value = true
    return
  }

  const observer = new IntersectionObserver(
    (entries) => {
      entries.forEach((entry) => {
        if (entry.isIntersecting) {
          visible.value = true
          emit('visible', props.photo)
          
          // 停止观察，避免重复触发
          observer.unobserve(entry.target)
        }
      })
    },
    {
      threshold: props.threshold,
      rootMargin: props.rootMargin
    }
  )

  observer.observe(containerRef.value)
  containerRef.value._observer = observer
}

/**
 * 清理观察器
 */
function cleanupObserver() {
  if (containerRef.value?._observer) {
    containerRef.value._observer.disconnect()
  }
}

/**
 * 检查可见性
 */
function checkVisibility() {
  if (!props.lazy) {
    visible.value = true
    shouldLoadImage.value = true
  }
}

/**
 * 开始加载图片
 */
function startImageLoad() {
  if (!imageUrl.value) {
    error.value = true
    return
  }

  shouldLoadImage.value = true
  
  // 渐进式加载效果
  if (props.progressiveLoading) {
    startProgressiveLoading()
  }
}

/**
 * 开始渐进式加载效果
 */
function startProgressiveLoading() {
  const duration = 1000 // 1秒渐进效果
  const steps = 20
  const stepDuration = duration / steps
  let currentStep = 0

  const progressInterval = setInterval(() => {
    currentStep++
    progressOpacity.value = 1 - (currentStep / steps)
    
    if (currentStep >= steps || loaded.value) {
      clearInterval(progressInterval)
      progressOpacity.value = 0
    }
  }, stepDuration)
}

/**
 * 处理缩略图加载
 */
function handleThumbnailLoad() {
  thumbnailLoaded.value = true
}

/**
 * 处理缩略图错误
 */
function handleThumbnailError() {
  console.warn('缩略图加载失败:', props.thumbnailUrl)
}

/**
 * 处理图片加载成功
 */
function handleImageLoad() {
  loaded.value = true
  error.value = false
  retryCount.value = 0
  
  emit('load', props.photo)
  
  // 渐进式加载完成
  if (props.progressiveLoading) {
    progressOpacity.value = 0
  }
}

/**
 * 处理图片加载错误
 */
function handleImageError() {
  error.value = true
  loaded.value = false
  
  emit('error', props.photo)
  
  // 自动重试
  if (retryCount.value < maxRetries.value) {
    setTimeout(() => {
      retry()
    }, 1000 * Math.pow(2, retryCount.value)) // 指数退避
  }
}

/**
 * 重试加载
 */
function retry() {
  if (retryCount.value >= maxRetries.value) {
    return
  }
  
  retryCount.value++
  error.value = false
  loaded.value = false
  
  // 重新触发图片加载
  shouldLoadImage.value = false
  setTimeout(() => {
    shouldLoadImage.value = true
  }, 100)
}

/**
 * 重置状态
 */
function resetState() {
  loaded.value = false
  error.value = false
  visible.value = false
  shouldLoadImage.value = false
  thumbnailLoaded.value = false
  retryCount.value = 0
  progressOpacity.value = 1
}

/**
 * 预加载图片
 */
function preloadImage(url) {
  return new Promise((resolve, reject) => {
    const img = new Image()
    img.onload = () => resolve(img)
    img.onerror = reject
    img.src = url
  })
}

// 暴露方法给父组件
defineExpose({
  retry,
  resetState,
  preloadImage
})
</script>

<style scoped>
.lazy-image-container {
  position: relative;
  width: 100%;
  height: 100%;
  overflow: hidden;
  background-color: #f5f5f5;
}

.image-placeholder {
  display: flex;
  align-items: center;
  justify-content: center;
  width: 100%;
  height: 100%;
  background: linear-gradient(45deg, #f0f0f0 25%, transparent 25%),
              linear-gradient(-45deg, #f0f0f0 25%, transparent 25%),
              linear-gradient(45deg, transparent 75%, #f0f0f0 75%),
              linear-gradient(-45deg, transparent 75%, #f0f0f0 75%);
  background-size: 20px 20px;
  background-position: 0 0, 0 10px, 10px -10px, -10px 0px;
  animation: placeholder-shimmer 2s infinite linear;
}

.placeholder-content {
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 8px;
  color: #999;
  text-align: center;
}

.placeholder-text {
  font-size: 12px;
}

.thumbnail-image {
  position: absolute;
  top: 0;
  left: 0;
  width: 100%;
  height: 100%;
  object-fit: cover;
  filter: blur(5px);
  opacity: 0.7;
  z-index: 1;
}

.main-image {
  position: absolute;
  top: 0;
  left: 0;
  width: 100%;
  height: 100%;
  object-fit: cover;
  z-index: 2;
  transition: opacity 0.3s ease;
}

.main-image.loaded {
  opacity: 1;
}

.main-image.error {
  opacity: 0;
}

.image-error {
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  width: 100%;
  height: 100%;
  color: #f56c6c;
  text-align: center;
  gap: 8px;
  background-color: #fef0f0;
}

.progressive-overlay {
  position: absolute;
  top: 0;
  left: 0;
  width: 100%;
  height: 100%;
  background: linear-gradient(90deg, 
    rgba(255, 255, 255, 0) 0%, 
    rgba(255, 255, 255, 0.8) 50%, 
    rgba(255, 255, 255, 0) 100%);
  animation: progressive-sweep 1.5s ease-in-out infinite;
  z-index: 3;
  pointer-events: none;
}

/* 动画效果 */
.fade-enter-active,
.fade-leave-active {
  transition: opacity 0.3s ease;
}

.fade-enter-from,
.fade-leave-to {
  opacity: 0;
}

@keyframes placeholder-shimmer {
  0% {
    background-position: 0 0, 0 10px, 10px -10px, -10px 0px;
  }
  100% {
    background-position: 20px 0, 20px 10px, 30px -10px, 10px 0px;
  }
}

@keyframes progressive-sweep {
  0% {
    transform: translateX(-100%);
  }
  100% {
    transform: translateX(100%);
  }
}

/* 响应式设计 */
@media (max-width: 768px) {
  .placeholder-text {
    font-size: 11px;
  }
  
  .image-error {
    font-size: 12px;
  }
}

/* 深色模式支持 */
@media (prefers-color-scheme: dark) {
  .lazy-image-container {
    background-color: #2d2d2d;
  }
  
  .image-placeholder {
    background: linear-gradient(45deg, #3d3d3d 25%, transparent 25%),
                linear-gradient(-45deg, #3d3d3d 25%, transparent 25%),
                linear-gradient(45deg, transparent 75%, #3d3d3d 75%),
                linear-gradient(-45deg, transparent 75%, #3d3d3d 75%);
  }
  
  .placeholder-content {
    color: #ccc;
  }
  
  .image-error {
    background-color: #4a2c2c;
    color: #ff8a8a;
  }
}
</style>
