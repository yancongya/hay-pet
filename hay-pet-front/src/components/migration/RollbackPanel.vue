<template>
  <div class="rollback-panel">
    <el-card class="rollback-card" shadow="hover">
      <template #header>
        <div class="card-header">
          <el-icon class="header-icon"><Back /></el-icon>
          <div class="card-text-content">
            <span class="card-title">迁移回滚</span>
            <span class="card-subtitle">安全地回滚迁移操作，恢复到原始状态</span>
          </div>
        </div>
      </template>

      <!-- 回滚统计 -->
      <div class="rollback-stats" v-if="stats">
        <div class="stats-grid">
          <div class="stat-item">
            <div class="stat-value">{{ stats.canRollback }}</div>
            <div class="stat-label">可回滚</div>
          </div>
          <div class="stat-item">
            <div class="stat-value">{{ stats.rolledBack }}</div>
            <div class="stat-label">已回滚</div>
          </div>
        </div>
      </div>

      <!-- 回滚配置 -->
      <div class="rollback-config" v-if="!rollbackManager.isRunning">
        <el-form :model="rollbackForm" label-width="120px" size="small">
          <el-form-item label="回滚范围">
            <el-radio-group v-model="rollbackForm.scope">
              <el-radio value="all">全部图片</el-radio>
              <el-radio value="pet">指定宠物</el-radio>
            </el-radio-group>
          </el-form-item>
          
          <el-form-item label="选择宠物" v-if="rollbackForm.scope === 'pet'">
            <el-select v-model="rollbackForm.petIds" multiple placeholder="选择要回滚的宠物">
              <el-option
                v-for="pet in pets"
                :key="pet.id"
                :label="pet.name"
                :value="pet.id"
              />
            </el-select>
          </el-form-item>

          <el-form-item label="源存储">
            <el-select v-model="rollbackForm.fromStorage">
              <el-option label="123云盘" value="123pan" />
            </el-select>
          </el-form-item>

          <el-form-item label="目标存储">
            <el-select v-model="rollbackForm.toStorage">
              <el-option label="Supabase" value="supabase" />
            </el-select>
          </el-form-item>

          <el-form-item label="删除源文件">
            <el-switch 
              v-model="rollbackForm.deleteFromSource"
              active-text="是"
              inactive-text="否"
            />
            <span class="form-tip">回滚完成后是否删除123云盘中的文件</span>
          </el-form-item>
        </el-form>

        <div class="rollback-actions">
          <el-button type="warning" @click="startRollback" :loading="starting">
            <el-icon><Back /></el-icon>
            开始回滚
          </el-button>
          <el-button @click="refreshStats">
            <el-icon><Refresh /></el-icon>
            刷新统计
          </el-button>
        </div>
      </div>

      <!-- 回滚进度 -->
      <div class="rollback-progress" v-if="rollbackManager.isRunning || progress">
        <div class="progress-header">
          <h4>回滚进度</h4>
          <el-button 
            type="danger" 
            size="small" 
            @click="stopRollback"
            v-if="rollbackManager.isRunning"
          >
            停止回滚
          </el-button>
        </div>

        <div class="progress-info">
          <div class="progress-stats">
            <span>图片: {{ progress?.processedCount || 0 }} / {{ progress?.totalCount || 0 }}</span>
            <span>成功: {{ progress?.successCount || 0 }}</span>
            <span>失败: {{ progress?.errorCount || 0 }}</span>
          </div>
          
          <el-progress 
            :percentage="Math.round(progress?.progress || 0)"
            :status="rollbackManager.isRunning ? 'active' : 'success'"
            :stroke-width="8"
          />
        </div>

        <!-- 错误列表 -->
        <div class="error-list" v-if="errors.length > 0">
          <h5>回滚错误</h5>
          <el-scrollbar max-height="200px">
            <div class="error-item" v-for="error in errors" :key="error.photoId">
              <span class="error-photo">{{ error.photoName }}</span>
              <span class="error-message">{{ error.error }}</span>
            </div>
          </el-scrollbar>
        </div>
      </div>

      <!-- 回滚结果 -->
      <div class="rollback-result" v-if="result">
        <el-alert
          :title="result.success ? '回滚完成' : '回滚失败'"
          :type="result.success ? 'success' : 'error'"
          :description="result.message"
          show-icon
          :closable="false"
        />
      </div>

      <!-- 快速回滚操作 -->
      <div class="quick-rollback" v-if="!rollbackManager.isRunning">
        <el-divider content-position="left">快速操作</el-divider>
        
        <div class="quick-actions">
          <el-button 
            type="info" 
            size="small"
            @click="quickRollbackFailed"
            :loading="quickLoading"
          >
            回滚失败的迁移
          </el-button>
          
          <el-button 
            type="warning" 
            size="small"
            @click="resetMigrationStatus"
            :loading="resetLoading"
          >
            重置迁移状态
          </el-button>
        </div>
      </div>
    </el-card>
  </div>
</template>

<script setup>
import { ref, onMounted, inject } from 'vue'
import { ElMessage, ElMessageBox } from 'element-plus'
import { Back, Refresh } from '@element-plus/icons-vue'
import { rollbackManager } from '@/services/migration/RollbackManager.js'

const supabase = inject('supabase')

// 响应式数据
const stats = ref(null)
const pets = ref([])
const starting = ref(false)
const quickLoading = ref(false)
const resetLoading = ref(false)
const progress = ref(null)
const result = ref(null)
const errors = ref([])

const rollbackForm = ref({
  scope: 'all',
  petIds: [],
  fromStorage: '123pan',
  toStorage: 'supabase',
  deleteFromSource: false
})

// 设置回调函数
rollbackManager.onProgress = (progressData) => {
  progress.value = progressData
}

rollbackManager.onComplete = (resultData) => {
  result.value = {
    success: true,
    message: `回滚完成！成功: ${resultData.successCount}, 失败: ${resultData.errorCount}`
  }
  errors.value = resultData.errors || []
  refreshStats()
}

rollbackManager.onError = (error) => {
  result.value = {
    success: false,
    message: `回滚失败: ${error.message}`
  }
  ElMessage.error('回滚过程中发生错误')
}

// 方法
const refreshStats = async () => {
  try {
    stats.value = await rollbackManager.getRollbackStats()
  } catch (error) {
    console.error('获取回滚统计失败:', error)
    ElMessage.error('获取回滚统计失败')
  }
}

const loadPets = async () => {
  try {
    const { data, error } = await supabase
      .from('pets')
      .select('id, name')
      .order('name')

    if (error) throw error
    pets.value = data || []
  } catch (error) {
    console.error('加载宠物列表失败:', error)
  }
}

const startRollback = async () => {
  try {
    await ElMessageBox.confirm(
      '确定要开始回滚吗？此操作将把图片从123云盘迁移回Supabase存储。',
      '确认回滚',
      { type: 'warning' }
    )

    starting.value = true
    result.value = null
    errors.value = []

    const options = {
      fromStorage: rollbackForm.value.fromStorage,
      toStorage: rollbackForm.value.toStorage,
      deleteFromSource: rollbackForm.value.deleteFromSource
    }

    if (rollbackForm.value.scope === 'pet') {
      options.petIds = rollbackForm.value.petIds
    }

    await rollbackManager.startRollback(options)

  } catch (error) {
    if (error !== 'cancel') {
      console.error('启动回滚失败:', error)
      ElMessage.error('启动回滚失败')
    }
  } finally {
    starting.value = false
  }
}

const stopRollback = async () => {
  try {
    await ElMessageBox.confirm('确定要停止回滚吗？', '确认停止', { type: 'warning' })
    rollbackManager.stopRollback()
    ElMessage.info('回滚已停止')
  } catch (error) {
    // 用户取消
  }
}

const quickRollbackFailed = async () => {
  try {
    await ElMessageBox.confirm(
      '这将回滚所有迁移失败的图片，确定继续吗？',
      '快速回滚',
      { type: 'warning' }
    )

    quickLoading.value = true

    // 获取失败的照片ID
    const { data, error } = await supabase
      .from('photos')
      .select('id')
      .eq('migration_status', 'failed')

    if (error) throw error

    if (data.length === 0) {
      ElMessage.info('没有失败的迁移记录')
      return
    }

    const photoIds = data.map(p => p.id)
    const count = await rollbackManager.batchRollbackToSupabase(photoIds)
    
    ElMessage.success(`已重置 ${count} 张图片的迁移状态`)
    await refreshStats()

  } catch (error) {
    if (error !== 'cancel') {
      console.error('快速回滚失败:', error)
      ElMessage.error('快速回滚失败')
    }
  } finally {
    quickLoading.value = false
  }
}

const resetMigrationStatus = async () => {
  try {
    await ElMessageBox.confirm(
      '这将重置所有图片的迁移状态为待处理，确定继续吗？',
      '重置状态',
      { type: 'warning' }
    )

    resetLoading.value = true

    const { error } = await supabase
      .from('photos')
      .update({ 
        migration_status: 'pending',
        migrated_at: null
      })
      .neq('migration_status', 'pending')

    if (error) throw error

    ElMessage.success('迁移状态已重置')
    await refreshStats()

  } catch (error) {
    if (error !== 'cancel') {
      console.error('重置状态失败:', error)
      ElMessage.error('重置状态失败')
    }
  } finally {
    resetLoading.value = false
  }
}

// 生命周期
onMounted(() => {
  refreshStats()
  loadPets()
})
</script>

<style scoped>
.rollback-panel {
  max-width: 800px;
  margin: 0 auto;
}

.rollback-card {
  margin-bottom: 20px;
}

.card-header {
  display: flex;
  align-items: center;
  gap: 12px;
}

.header-icon {
  font-size: 20px;
  color: var(--el-color-warning);
}

.card-text-content {
  display: flex;
  flex-direction: column;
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

.rollback-stats {
  margin-bottom: 24px;
}

.stats-grid {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(120px, 1fr));
  gap: 16px;
}

.stat-item {
  text-align: center;
  padding: 16px;
  background: var(--el-fill-color-lighter);
  border-radius: 8px;
}

.stat-value {
  font-size: 24px;
  font-weight: 600;
  color: var(--el-color-warning);
}

.stat-label {
  font-size: 12px;
  color: var(--el-text-color-regular);
  margin-top: 4px;
}

.rollback-config {
  margin-bottom: 24px;
}

.form-tip {
  font-size: 12px;
  color: var(--el-text-color-regular);
  margin-left: 8px;
}

.rollback-actions {
  display: flex;
  gap: 12px;
  justify-content: center;
  margin-top: 24px;
}

.rollback-progress {
  margin-bottom: 24px;
}

.progress-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
  margin-bottom: 16px;
}

.progress-info {
  margin-bottom: 16px;
}

.progress-stats {
  display: flex;
  justify-content: space-between;
  margin-bottom: 8px;
  font-size: 14px;
  color: var(--el-text-color-regular);
}

.error-list {
  margin-top: 16px;
}

.error-list h5 {
  margin-bottom: 8px;
  color: var(--el-color-danger);
}

.error-item {
  display: flex;
  justify-content: space-between;
  padding: 8px;
  border-bottom: 1px solid var(--el-border-color-lighter);
}

.error-photo {
  font-weight: 500;
}

.error-message {
  color: var(--el-color-danger);
  font-size: 12px;
}

.quick-rollback {
  margin-top: 24px;
}

.quick-actions {
  display: flex;
  gap: 12px;
  justify-content: center;
}
</style>
