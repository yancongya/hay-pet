<template>
  <div class="storage-test-view">
    <el-card class="test-card">
      <template #header>
        <div class="card-header">
          <h2>🔧 存储策略测试</h2>
        </div>
      </template>

      <!-- 存储策略状态 -->
      <div class="section">
        <h3>存储策略状态</h3>
        <el-table :data="strategyStatus" style="width: 100%">
          <el-table-column prop="name" label="策略名称" width="120" />
          <el-table-column prop="registered" label="已注册" width="80">
            <template #default="scope">
              <el-tag :type="scope.row.registered ? 'success' : 'danger'">
                {{ scope.row.registered ? '是' : '否' }}
              </el-tag>
            </template>
          </el-table-column>
          <el-table-column prop="configured" label="已配置" width="80">
            <template #default="scope">
              <el-tag :type="scope.row.configured ? 'success' : 'warning'">
                {{ scope.row.configured ? '是' : '否' }}
              </el-tag>
            </template>
          </el-table-column>
          <el-table-column prop="isDefault" label="默认策略" width="80">
            <template #default="scope">
              <el-tag v-if="scope.row.isDefault" type="primary">是</el-tag>
              <span v-else>-</span>
            </template>
          </el-table-column>
          <el-table-column label="操作">
            <template #default="scope">
              <el-button 
                size="small" 
                @click="testStrategy(scope.row.name)"
                :loading="testingStrategy === scope.row.name"
              >
                测试连接
              </el-button>
              <el-button 
                v-if="!scope.row.registered && scope.row.name === '123pan'"
                size="small" 
                type="primary"
                @click="forceRegister123pan"
              >
                强制注册
              </el-button>
            </template>
          </el-table-column>
        </el-table>
      </div>

      <!-- 测试结果 -->
      <div class="section" v-if="testResults.length > 0">
        <h3>测试结果</h3>
        <el-timeline>
          <el-timeline-item
            v-for="result in testResults"
            :key="result.id"
            :type="result.success ? 'success' : 'danger'"
            :timestamp="result.timestamp"
          >
            <div class="test-result">
              <h4>{{ result.strategy }} - {{ result.test }}</h4>
              <p :class="result.success ? 'success-text' : 'error-text'">
                {{ result.message }}
              </p>
              <pre v-if="result.details" class="details">{{ result.details }}</pre>
            </div>
          </el-timeline-item>
        </el-timeline>
      </div>

      <!-- 照片状态检查 -->
      <div class="section">
        <h3>照片状态检查</h3>
        <div class="photo-stats" v-if="photoStats">
          <el-row :gutter="16">
            <el-col :span="6">
              <el-card class="stat-card">
                <div class="stat-number">{{ photoStats.total }}</div>
                <div class="stat-label">总照片数</div>
              </el-card>
            </el-col>
            <el-col :span="6">
              <el-card class="stat-card">
                <div class="stat-number">{{ photoStats.supabase }}</div>
                <div class="stat-label">Supabase存储</div>
              </el-card>
            </el-col>
            <el-col :span="6">
              <el-card class="stat-card">
                <div class="stat-number">{{ photoStats.cloudPan123 }}</div>
                <div class="stat-label">123云盘存储</div>
              </el-card>
            </el-col>
            <el-col :span="6">
              <el-card class="stat-card">
                <div class="stat-number">{{ photoStats.canMigrate }}</div>
                <div class="stat-label">可迁移照片</div>
              </el-card>
            </el-col>
          </el-row>

          <div class="migration-status-breakdown" style="margin-top: 16px;">
            <h4>迁移状态分布</h4>
            <el-table :data="migrationStatusData" size="small">
              <el-table-column prop="status" label="状态" width="120" />
              <el-table-column prop="count" label="数量" width="80" />
              <el-table-column prop="description" label="说明" />
            </el-table>
          </div>
        </div>

        <div class="photo-actions" style="margin-top: 16px;">
          <el-button @click="checkPhotoStatus" :loading="checkingPhotos">检查照片状态</el-button>
          <el-button
            type="warning"
            @click="resetMigrationStatus"
            :loading="resettingStatus"
            v-if="photoStats && photoStats.canMigrate === 0"
          >
            重置迁移状态
          </el-button>
        </div>
      </div>

      <!-- 操作按钮 -->
      <div class="actions">
        <el-button @click="refreshStatus">刷新状态</el-button>
        <el-button @click="testAllStrategies" :loading="testingAll">测试所有策略</el-button>
        <el-button @click="clearResults">清除结果</el-button>
      </div>
    </el-card>
  </div>
</template>

<script setup>
import { ref, onMounted, inject, computed } from 'vue'
import { ElMessage, ElMessageBox } from 'element-plus'
import { storageManager } from '@/services/storage/StorageManager.js'
import CloudPan123Storage from '@/services/storage/CloudPan123Storage.js'
import { globalSettings } from '@/utils/settings.js'

const supabase = inject('supabase')

// 响应式数据
const strategyStatus = ref([])
const testResults = ref([])
const testingStrategy = ref(null)
const testingAll = ref(false)
const photoStats = ref(null)
const checkingPhotos = ref(false)
const resettingStatus = ref(false)

// 计算属性
const migrationStatusData = computed(() => {
  if (!photoStats.value) return []

  return [
    { status: 'pending', count: photoStats.value.pending, description: '待迁移' },
    { status: 'completed', count: photoStats.value.completed, description: '已完成' },
    { status: 'failed', count: photoStats.value.failed, description: '迁移失败' },
    { status: 'in_progress', count: photoStats.value.in_progress, description: '迁移中' }
  ]
})

// 方法
const refreshStatus = () => {
  const availableStrategies = storageManager.getAvailableStrategies()
  const defaultStrategy = storageManager.getDefaultStrategy()
  const strategyStats = storageManager.getStrategyStats()
  
  const allStrategies = ['supabase', '123pan']
  
  strategyStatus.value = allStrategies.map(name => ({
    name,
    registered: availableStrategies.includes(name),
    configured: strategyStats[name]?.isConfigured || false,
    isDefault: name === defaultStrategy
  }))
  
  console.log('策略状态更新:', strategyStatus.value)
}

const testStrategy = async (strategyName) => {
  testingStrategy.value = strategyName
  
  try {
    const result = await storageManager.testConnection(strategyName)
    
    addTestResult(strategyName, '连接测试', result.success, result.message || '测试完成', result)
    
    if (result.success) {
      ElMessage.success(`${strategyName} 连接测试成功`)
    } else {
      ElMessage.error(`${strategyName} 连接测试失败`)
    }
  } catch (error) {
    addTestResult(strategyName, '连接测试', false, error.message, { error: error.stack })
    ElMessage.error(`${strategyName} 连接测试失败: ${error.message}`)
  } finally {
    testingStrategy.value = null
  }
}

const forceRegister123pan = () => {
  try {
    // 创建一个基本的123pan配置用于测试
    const testConfig = {
      clientId: 'test-client-id',
      clientSecret: 'test-client-secret',
      baseUrl: 'https://open-api.123pan.com',
      basePath: '',
      enabled: true,
      maxFileSize: 50 * 1024 * 1024,
      allowedTypes: ['image/jpeg', 'image/png', 'image/gif', 'image/webp']
    }
    
    // 如果全局设置中有123pan配置，使用它
    const globalConfig = globalSettings.storage?.cloudPan123
    if (globalConfig?.clientId && globalConfig?.clientSecret) {
      Object.assign(testConfig, globalConfig)
    }
    
    // 强制注册123pan策略
    const cloudPan123Storage = new CloudPan123Storage(testConfig)
    storageManager.registerStrategy('123pan', cloudPan123Storage)
    
    addTestResult('123pan', '强制注册', true, '123pan策略已强制注册')
    ElMessage.success('123pan策略强制注册成功')
    
    refreshStatus()
  } catch (error) {
    addTestResult('123pan', '强制注册', false, error.message)
    ElMessage.error(`强制注册失败: ${error.message}`)
  }
}

const testAllStrategies = async () => {
  testingAll.value = true
  
  try {
    const results = await storageManager.testAllConnections()
    
    for (const [strategyName, result] of Object.entries(results)) {
      addTestResult(strategyName, '批量测试', result.success, result.message || '测试完成', result)
    }
    
    ElMessage.success('所有策略测试完成')
  } catch (error) {
    ElMessage.error(`批量测试失败: ${error.message}`)
  } finally {
    testingAll.value = false
  }
}

const addTestResult = (strategy, test, success, message, details = null) => {
  testResults.value.unshift({
    id: Date.now(),
    strategy,
    test,
    success,
    message,
    details: details ? JSON.stringify(details, null, 2) : null,
    timestamp: new Date().toLocaleString()
  })
}

const clearResults = () => {
  testResults.value = []
}

const checkPhotoStatus = async () => {
  checkingPhotos.value = true

  try {
    // 获取所有照片的状态信息
    const { data: photos, error } = await supabase
      .from('photos')
      .select('storage_type, migration_status')

    if (error) throw error

    const stats = {
      total: photos.length,
      supabase: photos.filter(p => p.storage_type === 'supabase').length,
      cloudPan123: photos.filter(p => p.storage_type === '123pan').length,
      pending: photos.filter(p => p.migration_status === 'pending').length,
      completed: photos.filter(p => p.migration_status === 'completed').length,
      failed: photos.filter(p => p.migration_status === 'failed').length,
      in_progress: photos.filter(p => p.migration_status === 'in_progress').length
    }

    // 计算可迁移的照片数量（Supabase存储且状态为pending或failed）
    stats.canMigrate = photos.filter(p =>
      p.storage_type === 'supabase' &&
      ['pending', 'failed'].includes(p.migration_status)
    ).length

    photoStats.value = stats

    addTestResult('系统', '照片状态检查', true, `检查完成，共${stats.total}张照片，可迁移${stats.canMigrate}张`, stats)

    if (stats.canMigrate === 0) {
      ElMessage.warning('没有可迁移的照片，可能需要重置迁移状态')
    } else {
      ElMessage.success(`找到${stats.canMigrate}张可迁移的照片`)
    }

  } catch (error) {
    console.error('检查照片状态失败:', error)
    addTestResult('系统', '照片状态检查', false, error.message)
    ElMessage.error('检查照片状态失败')
  } finally {
    checkingPhotos.value = false
  }
}

const resetMigrationStatus = async () => {
  try {
    await ElMessageBox.confirm(
      '这将重置所有Supabase存储照片的迁移状态为"待迁移"，确定继续吗？',
      '重置迁移状态',
      { type: 'warning' }
    )

    resettingStatus.value = true

    // 重置所有Supabase存储照片的迁移状态
    const { data, error } = await supabase
      .from('photos')
      .update({
        migration_status: 'pending',
        migrated_at: null
      })
      .eq('storage_type', 'supabase')
      .select('id')

    if (error) throw error

    const resetCount = data?.length || 0

    addTestResult('系统', '重置迁移状态', true, `已重置${resetCount}张照片的迁移状态`)
    ElMessage.success(`已重置${resetCount}张照片的迁移状态`)

    // 重新检查状态
    await checkPhotoStatus()

  } catch (error) {
    if (error !== 'cancel') {
      console.error('重置迁移状态失败:', error)
      addTestResult('系统', '重置迁移状态', false, error.message)
      ElMessage.error('重置迁移状态失败')
    }
  } finally {
    resettingStatus.value = false
  }
}

// 生命周期
onMounted(() => {
  refreshStatus()
  checkPhotoStatus()
})
</script>

<style scoped>
.storage-test-view {
  max-width: 1000px;
  margin: 0 auto;
  padding: 20px;
}

.test-card {
  margin-bottom: 20px;
}

.card-header {
  display: flex;
  align-items: center;
  gap: 12px;
}

.section {
  margin-bottom: 30px;
}

.section h3 {
  margin-bottom: 15px;
  color: var(--el-text-color-primary);
}

.test-result h4 {
  margin: 0 0 8px 0;
  color: var(--el-text-color-primary);
}

.success-text {
  color: var(--el-color-success);
  margin: 0;
}

.error-text {
  color: var(--el-color-danger);
  margin: 0;
}

.details {
  background: var(--el-fill-color-light);
  padding: 10px;
  border-radius: 4px;
  font-size: 12px;
  margin-top: 8px;
  overflow-x: auto;
}

.actions {
  display: flex;
  gap: 12px;
  flex-wrap: wrap;
}

.photo-stats .stat-card {
  text-align: center;
  padding: 16px;
}

.stat-number {
  font-size: 24px;
  font-weight: bold;
  color: var(--el-color-primary);
  margin-bottom: 4px;
}

.stat-label {
  font-size: 12px;
  color: var(--el-text-color-secondary);
}

.migration-status-breakdown h4 {
  margin: 0 0 12px 0;
  color: var(--el-text-color-primary);
}

.photo-actions {
  display: flex;
  gap: 12px;
  flex-wrap: wrap;
}
</style>
