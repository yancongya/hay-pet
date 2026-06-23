<template>
  <div class="lazy-photo-grid" ref="containerRef">
    <!-- 虚拟滚动容器 -->
    <div 
      class="photo-grid-container"
      :style="{ height: `${containerHeight}px` }"
    >
      <!-- 可见区域的照片 -->
      <div
        v-for="photo in visiblePhotos"
        :key="photo.id"
        class="unified-photo-card"
        :class="{ 'selected': selectedPhotos.some(p => p.id === photo.id) }"
        :style="getPhotoStyle(photo)"
        @click="handlePhotoClick(photo)"
        @touchstart.passive="handleTouchStart($event, photo)"
      >
        <!-- 图片容器 -->
        <div class="photo-container">
          <LazyImage
            :photo="photo"
            :loading="loadingPhotos.has(photo.id)"
            @load="handlePhotoLoad(photo)"
            @error="handlePhotoError(photo)"
          />
          
          <!-- 选择状态 -->
          <div v-if="selectedPhotos.some(p => p.id === photo.id)" class="photo-selected">
            <el-icon><CircleCheck /></el-icon>
          </div>
          
          <!-- 加载状态 -->
          <div v-if="loadingPhotos.has(photo.id)" class="photo-loading">
            <el-icon class="is-loading"><Loading /></el-icon>
          </div>
        </div>
        
        <!-- 照片信息 -->
        <div class="photo-info" v-if="showPhotoInfo">
          <div class="photo-name">{{ photo.name || '未命名' }}</div>
          <div class="photo-date">{{ formatDate(photo.created_at) }}</div>
        </div>
      </div>
    </div>
    
    <!-- 加载更多指示器 -->
    <div v-if="hasMore && !loading" class="load-more-trigger" ref="loadMoreRef">
      <el-button @click="loadMore" :loading="loading">
        加载更多照片
      </el-button>
    </div>
    
    <!-- 全局加载状态 -->
    <div v-if="loading" class="global-loading">
      <el-icon class="is-loading"><Loading /></el-icon>
      <span>加载中...</span>
    </div>
  </div>
</template>

<script setup>
import { ref, computed, onMounted, onUnmounted, watch, nextTick } from 'vue'
import { CircleCheck, Loading } from '@element-plus/icons-vue'
import LazyImage from './LazyImage.vue'

const props = defineProps({
  photos: {
    type: Array,
    default: () => []
  },
  selectedPhotos: {
    type: Array,
    default: () => []
  },
  viewMode: {
    type: String,
    default: 'grid' // grid, waterfall, timeline
  },
  showPhotoInfo: {
    type: Boolean,
    default: true
  },
  pageSize: {
    type: Number,
    default: 20
  },
  preloadCount: {
    type: Number,
    default: 5
  }
})

const emit = defineEmits(['photo-click', 'photo-select', 'load-more', 'photos-loaded'])

// 响应式数据
const containerRef = ref(null)
const loadMoreRef = ref(null)
const visiblePhotos = ref([])
const loadingPhotos = ref(new Set())
const loading = ref(false)
const currentPage = ref(1)
const containerHeight = ref(0)
const photoPositions = ref(new Map())

// 虚拟滚动相关
const scrollTop = ref(0)
const viewportHeight = ref(0)
const itemHeight = ref(280) // 默认照片卡片高度
const buffer = ref(5) // 缓冲区项目数

// 计算属性
const hasMore = computed(() => {
  return visiblePhotos.value.length < props.photos.length
})

const totalPhotos = computed(() => props.photos.length)

// 监听器
watch(() => props.photos, (newPhotos) => {
  if (newPhotos.length > 0) {
    updateVisiblePhotos()
    calculateLayout()
  }
}, { immediate: true })

// 生命周期
onMounted(() => {
  initializeComponent()
  setupIntersectionObserver()
  setupScrollListener()
})

onUnmounted(() => {
  cleanupListeners()
})

/**
 * 初始化组件
 */
function initializeComponent() {
  updateViewportHeight()
  loadInitialPhotos()
  
  // 监听窗口大小变化
  window.addEventListener('resize', handleResize)
}

/**
 * 加载初始照片
 */
async function loadInitialPhotos() {
  loading.value = true
  
  try {
    const initialPhotos = props.photos.slice(0, props.pageSize)
    await loadPhotosWithLazyLoading(initialPhotos)
    
    visiblePhotos.value = initialPhotos
    currentPage.value = 1
    
    emit('photos-loaded', initialPhotos)
  } catch (error) {
    console.error('加载初始照片失败:', error)
  } finally {
    loading.value = false
  }
}

/**
 * 懒加载照片
 */
async function loadPhotosWithLazyLoading(photos) {
  const loadPromises = photos.map(async (photo) => {
    if (!photo.displayUrl) {
      loadingPhotos.value.add(photo.id)
      
      try {
        // 这里会触发CompatibilityAdapter的优化缓存逻辑
        const url = await getPhotoUrl(photo)
        photo.displayUrl = url
      } catch (error) {
        console.error(`加载照片 ${photo.id} 失败:`, error)
      } finally {
        loadingPhotos.value.delete(photo.id)
      }
    }
  })
  
  await Promise.all(loadPromises)
}

/**
 * 加载更多照片
 */
async function loadMore() {
  if (loading.value || !hasMore.value) return
  
  loading.value = true
  
  try {
    const startIndex = currentPage.value * props.pageSize
    const endIndex = Math.min(startIndex + props.pageSize, props.photos.length)
    const newPhotos = props.photos.slice(startIndex, endIndex)
    
    await loadPhotosWithLazyLoading(newPhotos)
    
    visiblePhotos.value.push(...newPhotos)
    currentPage.value++
    
    emit('photos-loaded', newPhotos)
    
    // 预加载下一批照片的URL
    preloadNextBatch()
    
  } catch (error) {
    console.error('加载更多照片失败:', error)
  } finally {
    loading.value = false
  }
}

/**
 * 预加载下一批照片
 */
function preloadNextBatch() {
  if (!hasMore.value) return
  
  const nextStartIndex = currentPage.value * props.pageSize
  const nextEndIndex = Math.min(nextStartIndex + props.preloadCount, props.photos.length)
  const nextPhotos = props.photos.slice(nextStartIndex, nextEndIndex)
  
  // 异步预加载，不阻塞主流程
  setTimeout(async () => {
    try {
      await loadPhotosWithLazyLoading(nextPhotos)
    } catch (error) {
      console.warn('预加载照片失败:', error)
    }
  }, 500)
}

/**
 * 更新可见照片
 */
function updateVisiblePhotos() {
  if (props.viewMode === 'grid') {
    updateGridVisiblePhotos()
  } else if (props.viewMode === 'waterfall') {
    updateWaterfallVisiblePhotos()
  }
}

/**
 * 网格模式更新可见照片
 */
function updateGridVisiblePhotos() {
  const startIndex = Math.max(0, Math.floor(scrollTop.value / itemHeight.value) - buffer.value)
  const endIndex = Math.min(
    visiblePhotos.value.length,
    Math.ceil((scrollTop.value + viewportHeight.value) / itemHeight.value) + buffer.value
  )
  
  // 这里可以实现更精细的虚拟滚动逻辑
}

/**
 * 瀑布流模式更新可见照片
 */
function updateWaterfallVisiblePhotos() {
  // 瀑布流的虚拟滚动实现
  // 基于照片位置信息计算可见区域
}

/**
 * 计算布局
 */
function calculateLayout() {
  nextTick(() => {
    if (props.viewMode === 'grid') {
      calculateGridLayout()
    } else if (props.viewMode === 'waterfall') {
      calculateWaterfallLayout()
    }
  })
}

/**
 * 计算网格布局
 */
function calculateGridLayout() {
  const container = containerRef.value
  if (!container) return
  
  const containerWidth = container.clientWidth
  const itemWidth = 280 // 照片卡片宽度
  const gap = 16 // 间距
  const columns = Math.floor((containerWidth + gap) / (itemWidth + gap))
  
  let totalHeight = 0
  const columnHeights = new Array(columns).fill(0)
  
  visiblePhotos.value.forEach((photo, index) => {
    const column = index % columns
    const x = column * (itemWidth + gap)
    const y = columnHeights[column]
    
    photoPositions.value.set(photo.id, { x, y, width: itemWidth, height: itemHeight.value })
    columnHeights[column] += itemHeight.value + gap
    totalHeight = Math.max(totalHeight, columnHeights[column])
  })
  
  containerHeight.value = totalHeight
}

/**
 * 计算瀑布流布局
 */
function calculateWaterfallLayout() {
  // 瀑布流布局计算逻辑
  // 基于图片实际尺寸计算位置
}

/**
 * 获取照片样式
 */
function getPhotoStyle(photo) {
  const position = photoPositions.value.get(photo.id)
  if (!position) return {}
  
  return {
    position: 'absolute',
    left: `${position.x}px`,
    top: `${position.y}px`,
    width: `${position.width}px`,
    height: `${position.height}px`
  }
}

/**
 * 设置交叉观察器
 */
function setupIntersectionObserver() {
  if (!loadMoreRef.value) return
  
  const observer = new IntersectionObserver(
    (entries) => {
      entries.forEach((entry) => {
        if (entry.isIntersecting && hasMore.value && !loading.value) {
          loadMore()
        }
      })
    },
    { threshold: 0.1 }
  )
  
  observer.observe(loadMoreRef.value)
  
  // 保存observer引用以便清理
  containerRef.value._observer = observer
}

/**
 * 设置滚动监听
 */
function setupScrollListener() {
  const handleScroll = () => {
    scrollTop.value = window.pageYOffset || document.documentElement.scrollTop
    updateVisiblePhotos()
  }
  
  window.addEventListener('scroll', handleScroll, { passive: true })
  containerRef.value._scrollHandler = handleScroll
}

/**
 * 清理监听器
 */
function cleanupListeners() {
  window.removeEventListener('resize', handleResize)
  
  if (containerRef.value?._observer) {
    containerRef.value._observer.disconnect()
  }
  
  if (containerRef.value?._scrollHandler) {
    window.removeEventListener('scroll', containerRef.value._scrollHandler)
  }
}

/**
 * 处理窗口大小变化
 */
function handleResize() {
  updateViewportHeight()
  calculateLayout()
}

/**
 * 更新视口高度
 */
function updateViewportHeight() {
  viewportHeight.value = window.innerHeight
}

/**
 * 事件处理
 */
function handlePhotoClick(photo) {
  emit('photo-click', photo)
}

function handleTouchStart(event, photo) {
  // 触摸事件处理
  emit('photo-select', photo)
}

function handlePhotoLoad(photo) {
  loadingPhotos.value.delete(photo.id)
}

function handlePhotoError(photo) {
  loadingPhotos.value.delete(photo.id)
  console.error(`照片 ${photo.id} 加载失败`)
}

/**
 * 格式化日期
 */
function formatDate(dateString) {
  if (!dateString) return ''
  const date = new Date(dateString)
  return date.toLocaleDateString('zh-CN')
}

/**
 * 获取照片URL（模拟）
 */
async function getPhotoUrl(photo) {
  // 这里应该调用CompatibilityAdapter的getPhotoUrl方法
  // 为了演示，这里返回模拟URL
  return photo.url || photo.displayUrl
}
</script>

<style scoped>
.lazy-photo-grid {
  width: 100%;
  position: relative;
}

.photo-grid-container {
  position: relative;
  width: 100%;
}

.unified-photo-card {
  border-radius: 12px;
  overflow: hidden;
  background: #fff;
  box-shadow: 0 2px 8px rgba(0, 0, 0, 0.1);
  transition: all 0.3s ease;
  cursor: pointer;
}

.unified-photo-card:hover {
  transform: translateY(-2px);
  box-shadow: 0 4px 16px rgba(0, 0, 0, 0.15);
}

.unified-photo-card.selected {
  border: 2px solid #409EFF;
  box-shadow: 0 0 0 2px rgba(64, 158, 255, 0.2);
}

.photo-container {
  position: relative;
  width: 100%;
  height: 200px;
  overflow: hidden;
}

.photo-selected {
  position: absolute;
  top: 8px;
  right: 8px;
  color: #409EFF;
  font-size: 20px;
  background: rgba(255, 255, 255, 0.9);
  border-radius: 50%;
  padding: 4px;
}

.photo-loading {
  position: absolute;
  top: 50%;
  left: 50%;
  transform: translate(-50%, -50%);
  color: #409EFF;
  font-size: 24px;
}

.photo-info {
  padding: 12px;
  border-top: 1px solid #f0f0f0;
}

.photo-name {
  font-weight: 500;
  color: #333;
  margin-bottom: 4px;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.photo-date {
  font-size: 12px;
  color: #999;
}

.load-more-trigger {
  text-align: center;
  padding: 20px;
}

.global-loading {
  display: flex;
  align-items: center;
  justify-content: center;
  padding: 20px;
  color: #666;
  gap: 8px;
}

/* 响应式设计 */
@media (max-width: 768px) {
  .unified-photo-card {
    margin-bottom: 16px;
  }
  
  .photo-container {
    height: 160px;
  }
}
</style>
