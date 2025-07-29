<template>
  <div class="migration-monitor">
    <el-card class="monitor-card" shadow="hover">
      <template #header>
        <div class="card-header">
          <el-icon class="header-icon"><Monitor /></el-icon>
          <div class="card-text-content">
            <span class="card-title">迁移状态监控</span>
            <span class="card-subtitle">实时跟踪迁移进度和状态</span>
          </div>
          <el-button size="small" @click="refreshData" :loading="loading">
            <el-icon><Refresh /></el-icon>
            刷新
          </el-button>
        </div>
      </template>

      <!-- 总体状态 -->
      <div class="overall-status">
        <div class="status-grid">
          <div class="status-item" :class="getStatusClass('completed')">
            <div class="status-icon">✓</div>
            <div class="status-info">
              <div class="status-count">{{ statusCounts.completed }}</div>
              <div class="status-label">已完成</div>
            </div>
          </div>
          
          <div class="status-item" :class="getStatusClass('in_progress')">
            <div class="status-icon">⟳</div>
            <div class="status-info">
              <div class="status-count">{{ statusCounts.in_progress }}</div>
              <div class="status-label">进行中</div>
            </div>
          </div>
          
          <div class="status-item" :class="getStatusClass('pending')">
            <div class="status-icon">⏳</div>
            <div class="status-info">
              <div class="status-count">{{ statusCounts.pending }}</div>
              <div class="status-label">待处理</div>
            </div>
          </div>
          
          <div class="status-item" :class="getStatusClass('failed')">
            <div class="status-icon">✗</div>
            <div class="status-info">
              <div class="status-count">{{ statusCounts.failed }}</div>
              <div class="status-label">失败</div>
            </div>
          </div>
        </div>
      </div>

      <!-- 迁移日志 -->
      <div class="migration-logs">
        <div class="logs-header">
          <h4>迁移日志</h4>
          <div class="logs-filters">
            <el-select v-model="logFilter" size="small" @change="loadLogs">
              <el-option label="全部" value="all" />
              <el-option label="进行中" value="pending" />
              <el-option label="已完成" value="completed" />
              <el-option label="失败" value="failed" />
            </el-select>
          </div>
        </div>

        <el-table 
          :data="logs" 
          v-loading="logsLoading"
          size="small"
          max-height="400"
        >
          <el-table-column prop="photo_id" label="照片ID" width="100">
            <template #default="{ row }">
              <el-text size="small" type="info">{{ row.photo_id.slice(-8) }}</el-text>
            </template>
          </el-table-column>
          
          <el-table-column prop="from_storage" label="源存储" width="80" />
          <el-table-column prop="to_storage" label="目标存储" width="80" />
          
          <el-table-column prop="status" label="状态" width="100">
            <template #default="{ row }">
              <el-tag :type="getStatusTagType(row.status)" size="small">
                {{ getStatusText(row.status) }}
              </el-tag>
            </template>
          </el-table-column>
          
          <el-table-column prop="started_at" label="开始时间" width="150">
            <template #default="{ row }">
              <el-text size="small">{{ formatDateTime(row.started_at) }}</el-text>
            </template>
          </el-table-column>
          
          <el-table-column prop="completed_at" label="完成时间" width="150">
            <template #default="{ row }">
              <el-text size="small" v-if="row.completed_at">
                {{ formatDateTime(row.completed_at) }}
              </el-text>
              <el-text size="small" type="info" v-else>-</el-text>
            </template>
          </el-table-column>
          
          <el-table-column prop="error_message" label="错误信息" min-width="200">
            <template #default="{ row }">
              <el-text size="small" type="danger" v-if="row.error_message">
                {{ row.error_message }}
              </el-text>
              <el-text size="small" type="info" v-else>-</el-text>
            </template>
          </el-table-column>

          <el-table-column label="操作" width="100">
            <template #default="{ row }">
              <el-button 
                size="small" 
                type="primary" 
                link
                @click="retryMigration(row)"
                v-if="row.status === 'failed'"
              >
                重试
              </el-button>
            </template>
          </el-table-column>
        </el-table>

        <div class="logs-pagination" v-if="pagination.total > 0">
          <el-pagination
            v-model:current-page="pagination.page"
            v-model:page-size="pagination.size"
            :total="pagination.total"
            :page-sizes="[10, 20, 50]"
            layout="total, sizes, prev, pager, next"
            @current-change="loadLogs"
            @size-change="loadLogs"
            size="small"
          />
        </div>
      </div>

      <!-- 性能统计 -->
      <div class="performance-stats" v-if="performanceStats">
        <h4>性能统计</h4>
        <div class="stats-grid">
          <div class="stat-card">
            <div class="stat-title">平均处理时间</div>
            <div class="stat-value">{{ performanceStats.avgProcessTime }}s</div>
          </div>
          <div class="stat-card">
            <div class="stat-title">成功率</div>
            <div class="stat-value">{{ performanceStats.successRate }}%</div>
          </div>
          <div class="stat-card">
            <div class="stat-title">总处理量</div>
            <div class="stat-value">{{ performanceStats.totalProcessed }}</div>
          </div>
          <div class="stat-card">
            <div class="stat-title">数据传输量</div>
            <div class="stat-value">{{ performanceStats.totalDataSize }}</div>
          </div>
        </div>
      </div>
    </el-card>
  </div>
</template>

<script setup>
import { ref, onMounted, onUnmounted, inject } from 'vue'
import { ElMessage } from 'element-plus'
import { Monitor, Refresh } from '@element-plus/icons-vue'

const supabase = inject('supabase')

// 响应式数据
const loading = ref(false)
const logsLoading = ref(false)
const statusCounts = ref({
  completed: 0,
  in_progress: 0,
  pending: 0,
  failed: 0
})
const logs = ref([])
const logFilter = ref('all')
const pagination = ref({
  page: 1,
  size: 20,
  total: 0
})
const performanceStats = ref(null)

// 方法
const refreshData = async () => {
  loading.value = true
  try {
    await Promise.all([
      loadStatusCounts(),
      loadLogs(),
      loadPerformanceStats()
    ])
  } catch (error) {
    console.error('刷新数据失败:', error)
    ElMessage.error('刷新数据失败')
  } finally {
    loading.value = false
  }
}

const loadStatusCounts = async () => {
  try {
    const { data, error } = await supabase
      .from('photos')
      .select('migration_status')

    if (error) throw error

    const counts = {
      completed: 0,
      in_progress: 0,
      pending: 0,
      failed: 0
    }

    data.forEach(photo => {
      const status = photo.migration_status || 'pending'
      if (counts.hasOwnProperty(status)) {
        counts[status]++
      }
    })

    statusCounts.value = counts
  } catch (error) {
    console.error('加载状态统计失败:', error)
  }
}

const loadLogs = async () => {
  logsLoading.value = true
  try {
    let query = supabase
      .from('photo_migration_logs')
      .select('*', { count: 'exact' })
      .order('created_at', { ascending: false })
      .range(
        (pagination.value.page - 1) * pagination.value.size,
        pagination.value.page * pagination.value.size - 1
      )

    if (logFilter.value !== 'all') {
      query = query.eq('status', logFilter.value)
    }

    const { data, error, count } = await query

    if (error) throw error

    logs.value = data || []
    pagination.value.total = count || 0
  } catch (error) {
    console.error('加载迁移日志失败:', error)
    ElMessage.error('加载迁移日志失败')
  } finally {
    logsLoading.value = false
  }
}

const loadPerformanceStats = async () => {
  try {
    // 计算性能统计
    const { data: completedLogs, error } = await supabase
      .from('photo_migration_logs')
      .select('started_at, completed_at, status')
      .not('completed_at', 'is', null)

    if (error) throw error

    if (completedLogs.length > 0) {
      const processTimes = completedLogs.map(log => {
        const start = new Date(log.started_at)
        const end = new Date(log.completed_at)
        return (end - start) / 1000 // 转换为秒
      })

      const avgProcessTime = (processTimes.reduce((a, b) => a + b, 0) / processTimes.length).toFixed(2)
      const successCount = completedLogs.filter(log => log.status === 'completed').length
      const successRate = ((successCount / completedLogs.length) * 100).toFixed(1)

      // 获取数据传输量统计
      const { data: photos } = await supabase
        .from('photos')
        .select('size')
        .eq('migration_status', 'completed')

      const totalSize = photos?.reduce((total, photo) => total + (photo.size || 0), 0) || 0
      const totalDataSize = formatFileSize(totalSize)

      performanceStats.value = {
        avgProcessTime,
        successRate,
        totalProcessed: completedLogs.length,
        totalDataSize
      }
    }
  } catch (error) {
    console.error('加载性能统计失败:', error)
  }
}

const retryMigration = async (logEntry) => {
  try {
    // 重置照片的迁移状态
    const { error } = await supabase
      .from('photos')
      .update({ migration_status: 'pending' })
      .eq('id', logEntry.photo_id)

    if (error) throw error

    ElMessage.success('已重置为待迁移状态，可重新开始迁移')
    await refreshData()
  } catch (error) {
    console.error('重试迁移失败:', error)
    ElMessage.error('重试迁移失败')
  }
}

// 辅助函数
const getStatusClass = (status) => {
  const classes = {
    completed: 'status-success',
    in_progress: 'status-warning',
    pending: 'status-info',
    failed: 'status-danger'
  }
  return classes[status] || ''
}

const getStatusTagType = (status) => {
  const types = {
    completed: 'success',
    in_progress: 'warning',
    pending: 'info',
    failed: 'danger'
  }
  return types[status] || 'info'
}

const getStatusText = (status) => {
  const texts = {
    completed: '已完成',
    in_progress: '进行中',
    pending: '待处理',
    failed: '失败'
  }
  return texts[status] || status
}

const formatDateTime = (dateString) => {
  if (!dateString) return '-'
  return new Date(dateString).toLocaleString('zh-CN')
}

const formatFileSize = (bytes) => {
  if (bytes === 0) return '0 B'
  const k = 1024
  const sizes = ['B', 'KB', 'MB', 'GB']
  const i = Math.floor(Math.log(bytes) / Math.log(k))
  return parseFloat((bytes / Math.pow(k, i)).toFixed(2)) + ' ' + sizes[i]
}

// 生命周期
onMounted(() => {
  refreshData()
  
  // 设置自动刷新
  const interval = setInterval(refreshData, 30000) // 30秒刷新一次
  
  // 组件卸载时清除定时器
  onUnmounted(() => {
    clearInterval(interval)
  })
})
</script>

<style scoped>
.migration-monitor {
  max-width: 1200px;
  margin: 0 auto;
}

.monitor-card {
  margin-bottom: 20px;
}

.card-header {
  display: flex;
  align-items: center;
  justify-content: space-between;
}

.header-icon {
  font-size: 20px;
  color: var(--el-color-primary);
}

.card-text-content {
  display: flex;
  flex-direction: column;
  flex: 1;
  margin-left: 12px;
}

.card-title {
  font-size: 16px;
  font-weight: 600;
  color: var(--el-text-color-primary);
}

.card-subtitle {
  font-size: 12px;
  color: var(--el-text-color-regular);
  margin-top: 2px;
}

.overall-status {
  margin-bottom: 32px;
}

.status-grid {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(200px, 1fr));
  gap: 16px;
}

.status-item {
  display: flex;
  align-items: center;
  padding: 20px;
  border-radius: 12px;
  border: 2px solid transparent;
  transition: all 0.3s ease;
}

.status-item.status-success {
  background: linear-gradient(135deg, #f0f9ff 0%, #e0f2fe 100%);
  border-color: var(--el-color-success);
}

.status-item.status-warning {
  background: linear-gradient(135deg, #fffbeb 0%, #fef3c7 100%);
  border-color: var(--el-color-warning);
}

.status-item.status-info {
  background: linear-gradient(135deg, #f8fafc 0%, #e2e8f0 100%);
  border-color: var(--el-color-info);
}

.status-item.status-danger {
  background: linear-gradient(135deg, #fef2f2 0%, #fecaca 100%);
  border-color: var(--el-color-danger);
}

.status-icon {
  font-size: 24px;
  font-weight: bold;
  margin-right: 16px;
}

.status-count {
  font-size: 28px;
  font-weight: 700;
  color: var(--el-text-color-primary);
}

.status-label {
  font-size: 14px;
  color: var(--el-text-color-regular);
  margin-top: 4px;
}

.migration-logs {
  margin-bottom: 32px;
}

.logs-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
  margin-bottom: 16px;
}

.logs-pagination {
  margin-top: 16px;
  display: flex;
  justify-content: center;
}

.performance-stats h4 {
  margin-bottom: 16px;
}

.stats-grid {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(200px, 1fr));
  gap: 16px;
}

.stat-card {
  padding: 16px;
  background: var(--el-fill-color-lighter);
  border-radius: 8px;
  text-align: center;
}

.stat-title {
  font-size: 12px;
  color: var(--el-text-color-regular);
  margin-bottom: 8px;
}

.stat-value {
  font-size: 20px;
  font-weight: 600;
  color: var(--el-color-primary);
}
</style>
