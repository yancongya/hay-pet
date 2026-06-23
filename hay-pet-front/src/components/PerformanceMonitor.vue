<template>
  <div class="performance-monitor" v-if="showMonitor">
    <!-- 性能监控面板 -->
    <el-card class="monitor-card" shadow="hover">
      <template #header>
        <div class="card-header">
          <span class="card-title">📊 相册性能监控</span>
          <div class="header-actions">
            <el-button size="small" @click="refreshStats">刷新</el-button>
            <el-button size="small" @click="resetStats">重置</el-button>
            <el-button size="small" @click="toggleMonitor">
              {{ collapsed ? '展开' : '收起' }}
            </el-button>
          </div>
        </div>
      </template>

      <div v-if="!collapsed" class="monitor-content">
        <!-- 缓存性能 -->
        <div class="stats-section">
          <h4>🚀 缓存性能</h4>
          <div class="stats-grid">
            <div class="stat-item">
              <div class="stat-label">缓存命中率</div>
              <div class="stat-value" :class="getHitRateClass(cacheStats.totalHitRate)">
                {{ cacheStats.totalHitRate }}
              </div>
            </div>
            <div class="stat-item">
              <div class="stat-label">内存命中</div>
              <div class="stat-value">{{ cacheStats.memoryHitRate }}</div>
            </div>
            <div class="stat-item">
              <div class="stat-label">持久化命中</div>
              <div class="stat-value">{{ cacheStats.persistentHitRate }}</div>
            </div>
            <div class="stat-item">
              <div class="stat-label">缓存大小</div>
              <div class="stat-value">{{ cacheStats.cacheSize }}</div>
            </div>
          </div>
        </div>

        <!-- 网络请求统计 -->
        <div class="stats-section">
          <h4>🌐 网络请求</h4>
          <div class="stats-grid">
            <div class="stat-item">
              <div class="stat-label">URL请求</div>
              <div class="stat-value">{{ adapterStats.urlRequests }}</div>
            </div>
            <div class="stat-item">
              <div class="stat-label">批量请求</div>
              <div class="stat-value">{{ adapterStats.batchRequests }}</div>
            </div>
            <div class="stat-item">
              <div class="stat-label">错误次数</div>
              <div class="stat-value error">{{ adapterStats.errors }}</div>
            </div>
            <div class="stat-item">
              <div class="stat-label">请求命中率</div>
              <div class="stat-value" :class="getHitRateClass(adapterStats.hitRate)">
                {{ adapterStats.hitRate }}
              </div>
            </div>
          </div>
        </div>

        <!-- 元数据管理 -->
        <div class="stats-section">
          <h4>📋 元数据管理</h4>
          <div class="stats-grid">
            <div class="stat-item">
              <div class="stat-label">元数据请求</div>
              <div class="stat-value">{{ metadataStats.metadataRequests }}</div>
            </div>
            <div class="stat-item">
              <div class="stat-label">元数据命中率</div>
              <div class="stat-value" :class="getHitRateClass(metadataStats.metadataHitRate)">
                {{ metadataStats.metadataHitRate }}
              </div>
            </div>
            <div class="stat-item">
              <div class="stat-label">预加载请求</div>
              <div class="stat-value">{{ metadataStats.preloadRequests }}</div>
            </div>
            <div class="stat-item">
              <div class="stat-label">缓存大小</div>
              <div class="stat-value">{{ metadataStats.cacheSize }}</div>
            </div>
          </div>
        </div>

        <!-- 加载时间统计 -->
        <div class="stats-section">
          <h4>⏱️ 加载时间</h4>
          <div class="stats-grid">
            <div class="stat-item">
              <div class="stat-label">平均加载时间</div>
              <div class="stat-value">{{ loadingStats.averageTime }}ms</div>
            </div>
            <div class="stat-item">
              <div class="stat-label">最快加载</div>
              <div class="stat-value success">{{ loadingStats.minTime }}ms</div>
            </div>
            <div class="stat-item">
              <div class="stat-label">最慢加载</div>
              <div class="stat-value warning">{{ loadingStats.maxTime }}ms</div>
            </div>
            <div class="stat-item">
              <div class="stat-label">总加载次数</div>
              <div class="stat-value">{{ loadingStats.totalLoads }}</div>
            </div>
          </div>
        </div>

        <!-- 优化建议 -->
        <div class="stats-section" v-if="suggestions.length > 0">
          <h4>💡 优化建议</h4>
          <div class="suggestions">
            <div 
              v-for="(suggestion, index) in suggestions" 
              :key="index"
              class="suggestion-item"
              :class="suggestion.type"
            >
              <el-icon>
                <Warning v-if="suggestion.type === 'warning'" />
                <InfoFilled v-else />
              </el-icon>
              <span>{{ suggestion.message }}</span>
            </div>
          </div>
        </div>
      </div>
    </el-card>

    <!-- 浮动监控按钮 -->
    <div class="floating-monitor" v-if="!showMonitor">
      <el-button 
        type="primary" 
        circle 
        @click="showMonitor = true"
        :title="'缓存命中率: ' + cacheStats.totalHitRate"
      >
        📊
      </el-button>
    </div>
  </div>
</template>

<script setup>
import { ref, computed, onMounted, onUnmounted } from 'vue'
import { Warning, InfoFilled } from '@element-plus/icons-vue'
import { compatibilityAdapter } from '@/services/storage/CompatibilityAdapter.js'
import { photoMetadataManager } from '@/services/metadata/PhotoMetadataManager.js'
import { enhancedCacheManager } from '@/services/cache/EnhancedCacheManager.js'

const props = defineProps({
  visible: {
    type: Boolean,
    default: false
  },
  autoRefresh: {
    type: Boolean,
    default: true
  },
  refreshInterval: {
    type: Number,
    default: 5000 // 5秒
  }
})

// 响应式数据
const showMonitor = ref(props.visible)
const collapsed = ref(false)
const cacheStats = ref({})
const adapterStats = ref({})
const metadataStats = ref({})
const loadingStats = ref({
  averageTime: 0,
  minTime: 0,
  maxTime: 0,
  totalLoads: 0,
  loadTimes: []
})

// 自动刷新定时器
let refreshTimer = null

// 计算属性
const suggestions = computed(() => {
  const suggestions = []
  
  // 缓存命中率建议
  const hitRate = parseFloat(cacheStats.value.totalHitRate || '0')
  if (hitRate < 50) {
    suggestions.push({
      type: 'warning',
      message: '缓存命中率较低，建议检查缓存配置或增加预加载'
    })
  } else if (hitRate > 90) {
    suggestions.push({
      type: 'success',
      message: '缓存命中率优秀，性能表现良好'
    })
  }
  
  // 错误率建议
  const errorRate = adapterStats.value.errors || 0
  if (errorRate > 10) {
    suggestions.push({
      type: 'warning',
      message: '网络请求错误较多，建议检查网络连接或存储配置'
    })
  }
  
  // 加载时间建议
  const avgTime = loadingStats.value.averageTime || 0
  if (avgTime > 2000) {
    suggestions.push({
      type: 'warning',
      message: '平均加载时间较长，建议优化图片大小或启用更多缓存'
    })
  }
  
  return suggestions
})

// 生命周期
onMounted(() => {
  refreshStats()
  
  if (props.autoRefresh) {
    startAutoRefresh()
  }
})

onUnmounted(() => {
  stopAutoRefresh()
})

/**
 * 刷新统计数据
 */
function refreshStats() {
  try {
    // 获取缓存统计
    cacheStats.value = enhancedCacheManager.getStats()
    
    // 获取适配器统计
    adapterStats.value = compatibilityAdapter.getStats()
    
    // 获取元数据管理器统计
    metadataStats.value = photoMetadataManager.getStats()
    
    // 更新加载时间统计
    updateLoadingStats()
    
  } catch (error) {
    console.warn('获取性能统计失败:', error)
  }
}

/**
 * 重置统计数据
 */
async function resetStats() {
  try {
    await enhancedCacheManager.clear()
    compatibilityAdapter.resetStats()
    await photoMetadataManager.clearAllCache()
    
    loadingStats.value = {
      averageTime: 0,
      minTime: 0,
      maxTime: 0,
      totalLoads: 0,
      loadTimes: []
    }
    
    refreshStats()
    
  } catch (error) {
    console.error('重置统计失败:', error)
  }
}

/**
 * 更新加载时间统计
 */
function updateLoadingStats() {
  // 这里可以从性能API或其他地方获取加载时间数据
  // 暂时使用模拟数据
  const times = loadingStats.value.loadTimes
  if (times.length > 0) {
    const sum = times.reduce((a, b) => a + b, 0)
    loadingStats.value.averageTime = Math.round(sum / times.length)
    loadingStats.value.minTime = Math.min(...times)
    loadingStats.value.maxTime = Math.max(...times)
    loadingStats.value.totalLoads = times.length
  }
}

/**
 * 记录加载时间
 */
function recordLoadTime(time) {
  loadingStats.value.loadTimes.push(time)
  
  // 限制记录数量
  if (loadingStats.value.loadTimes.length > 100) {
    loadingStats.value.loadTimes.shift()
  }
  
  updateLoadingStats()
}

/**
 * 获取命中率样式类
 */
function getHitRateClass(hitRate) {
  const rate = parseFloat(hitRate || '0')
  if (rate >= 80) return 'success'
  if (rate >= 60) return 'warning'
  return 'error'
}

/**
 * 切换监控面板
 */
function toggleMonitor() {
  collapsed.value = !collapsed.value
}

/**
 * 开始自动刷新
 */
function startAutoRefresh() {
  if (refreshTimer) return
  
  refreshTimer = setInterval(() => {
    refreshStats()
  }, props.refreshInterval)
}

/**
 * 停止自动刷新
 */
function stopAutoRefresh() {
  if (refreshTimer) {
    clearInterval(refreshTimer)
    refreshTimer = null
  }
}

// 暴露方法给父组件
defineExpose({
  refreshStats,
  resetStats,
  recordLoadTime,
  getStats: () => ({
    cache: cacheStats.value,
    adapter: adapterStats.value,
    metadata: metadataStats.value,
    loading: loadingStats.value
  })
})
</script>

<style scoped>
.performance-monitor {
  position: fixed;
  top: 20px;
  right: 20px;
  z-index: 1000;
  max-width: 400px;
}

.monitor-card {
  background: rgba(255, 255, 255, 0.95);
  backdrop-filter: blur(10px);
}

.card-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
}

.card-title {
  font-weight: 600;
  color: #333;
}

.header-actions {
  display: flex;
  gap: 8px;
}

.monitor-content {
  max-height: 70vh;
  overflow-y: auto;
}

.stats-section {
  margin-bottom: 20px;
}

.stats-section h4 {
  margin: 0 0 12px 0;
  color: #666;
  font-size: 14px;
  font-weight: 600;
}

.stats-grid {
  display: grid;
  grid-template-columns: repeat(2, 1fr);
  gap: 12px;
}

.stat-item {
  background: #f8f9fa;
  padding: 12px;
  border-radius: 8px;
  text-align: center;
}

.stat-label {
  font-size: 12px;
  color: #666;
  margin-bottom: 4px;
}

.stat-value {
  font-size: 16px;
  font-weight: 600;
  color: #333;
}

.stat-value.success {
  color: #67c23a;
}

.stat-value.warning {
  color: #e6a23c;
}

.stat-value.error {
  color: #f56c6c;
}

.suggestions {
  display: flex;
  flex-direction: column;
  gap: 8px;
}

.suggestion-item {
  display: flex;
  align-items: center;
  gap: 8px;
  padding: 8px 12px;
  border-radius: 6px;
  font-size: 13px;
}

.suggestion-item.warning {
  background: #fdf6ec;
  color: #e6a23c;
}

.suggestion-item.success {
  background: #f0f9ff;
  color: #67c23a;
}

.floating-monitor {
  position: fixed;
  bottom: 20px;
  right: 20px;
  z-index: 999;
}

/* 响应式设计 */
@media (max-width: 768px) {
  .performance-monitor {
    position: relative;
    top: auto;
    right: auto;
    max-width: 100%;
    margin: 16px;
  }
  
  .stats-grid {
    grid-template-columns: 1fr;
  }
}

/* 深色模式支持 */
@media (prefers-color-scheme: dark) {
  .monitor-card {
    background: rgba(30, 30, 30, 0.95);
  }
  
  .card-title {
    color: #fff;
  }
  
  .stat-item {
    background: #2d2d2d;
  }
  
  .stat-label {
    color: #ccc;
  }
  
  .stat-value {
    color: #fff;
  }
}
</style>
