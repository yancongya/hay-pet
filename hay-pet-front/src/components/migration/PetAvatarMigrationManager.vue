<template>
  <div class="pet-avatar-migration-manager">
    <el-card class="migration-card">
      <template #header>
        <div class="card-header">
          <span>🐾 宠物头像迁移</span>
          <el-button 
            type="primary" 
            size="small" 
            @click="refreshPendingList"
            :loading="loading"
          >
            刷新
          </el-button>
        </div>
      </template>

      <!-- 迁移状态概览 -->
      <div class="migration-overview">
        <el-row :gutter="16">
          <el-col :span="6">
            <el-statistic title="待迁移" :value="pendingCount" />
          </el-col>
          <el-col :span="6">
            <el-statistic title="已完成" :value="completedCount" />
          </el-col>
          <el-col :span="6">
            <el-statistic title="失败" :value="failedCount" />
          </el-col>
          <el-col :span="6">
            <el-statistic title="总计" :value="totalCount" />
          </el-col>
        </el-row>
      </div>

      <!-- 操作按钮 -->
      <div class="action-buttons">
        <el-button
          type="success"
          @click="startMigration"
          :loading="migrating"
          :disabled="pendingCount === 0"
        >
          <el-icon><Upload /></el-icon>
          开始迁移 ({{ pendingCount }})
        </el-button>
        
        <el-button
          type="warning"
          @click="resetFailedMigrations"
          :disabled="failedCount === 0"
        >
          <el-icon><RefreshRight /></el-icon>
          重置失败项
        </el-button>
      </div>

      <!-- 进度条 -->
      <div v-if="migrating" class="progress-section">
        <el-progress 
          :percentage="progress.percentage" 
          :status="progress.percentage === 100 ? 'success' : ''"
        />
        <p class="progress-text">{{ progress.message }}</p>
      </div>

      <!-- 待迁移列表 -->
      <div v-if="pendingAvatars.length > 0" class="pending-list">
        <h4>待迁移头像列表</h4>
        <el-table :data="pendingAvatars" size="small">
          <el-table-column prop="name" label="宠物名称" width="120" />
          <el-table-column prop="avatar_url" label="当前头像" width="200">
            <template #default="{ row }">
              <el-image
                :src="row.avatar_url"
                :preview-src-list="[row.avatar_url]"
                fit="cover"
                style="width: 40px; height: 40px; border-radius: 50%;"
              />
            </template>
          </el-table-column>
          <el-table-column prop="migration_status" label="状态" width="100">
            <template #default="{ row }">
              <el-tag 
                :type="getStatusTagType(row.migration_status)"
                size="small"
              >
                {{ getStatusText(row.migration_status) }}
              </el-tag>
            </template>
          </el-table-column>
          <el-table-column prop="created_at" label="创建时间" width="150">
            <template #default="{ row }">
              {{ formatDate(row.created_at) }}
            </template>
          </el-table-column>
          <el-table-column label="操作" width="120">
            <template #default="{ row }">
              <el-button
                type="primary"
                size="small"
                @click="migrateSingle(row)"
                :loading="migrating"
              >
                迁移
              </el-button>
            </template>
          </el-table-column>
        </el-table>
      </div>

      <!-- 日志区域 -->
      <div class="log-section">
        <h4>迁移日志</h4>
        <div class="log-container">
          <div
            v-for="(log, index) in logs"
            :key="index"
            :class="['log-entry', `log-${log.type}`]"
          >
            <span class="log-time">{{ log.timestamp }}</span>
            <span class="log-message">{{ log.message }}</span>
          </div>
        </div>
      </div>
    </el-card>
  </div>
</template>

<script setup>
import { ref, onMounted, computed } from 'vue'
import { ElMessage, ElMessageBox } from 'element-plus'
import { Upload, RefreshRight } from '@element-plus/icons-vue'
import PetAvatarMigrationService from '@/services/migration/PetAvatarMigrationService.js'
import { useStorageManager } from '@/composables/useStorageManager.js'

// 响应式数据
const loading = ref(false)
const migrating = ref(false)
const pendingAvatars = ref([])
const completedAvatars = ref([])
const failedAvatars = ref([])
const logs = ref([])
const progress = ref({ percentage: 0, message: '' })

// 存储管理器
const { storageManager } = useStorageManager()

// 迁移服务实例
let migrationService = null

// 计算属性
const pendingCount = computed(() => pendingAvatars.value.length)
const completedCount = computed(() => completedAvatars.value.length)
const failedCount = computed(() => failedAvatars.value.length)
const totalCount = computed(() => pendingCount.value + completedCount.value + failedCount.value)

// 初始化
onMounted(async () => {
  await initializeMigrationService()
  await refreshPendingList()
})

/**
 * 初始化迁移服务
 */
async function initializeMigrationService() {
  try {
    migrationService = new PetAvatarMigrationService({
      storageManager: storageManager.value,
      onProgress: updateProgress,
      onLog: addLog
    })

    const result = await migrationService.initialize()
    if (!result.success) {
      throw new Error(result.error)
    }
  } catch (error) {
    ElMessage.error(`初始化迁移服务失败: ${error.message}`)
    console.error('初始化迁移服务失败:', error)
  }
}

/**
 * 刷新待迁移列表
 */
async function refreshPendingList() {
  if (!migrationService) return

  loading.value = true
  try {
    const result = await migrationService.getPendingAvatars()
    if (result.success) {
      // 按状态分类
      pendingAvatars.value = result.data.filter(pet => 
        !pet.migration_status || pet.migration_status === 'pending'
      )
      completedAvatars.value = result.data.filter(pet => 
        pet.migration_status === 'completed'
      )
      failedAvatars.value = result.data.filter(pet => 
        pet.migration_status === 'failed'
      )
    } else {
      ElMessage.error(`获取待迁移列表失败: ${result.error}`)
    }
  } catch (error) {
    ElMessage.error(`刷新列表失败: ${error.message}`)
  } finally {
    loading.value = false
  }
}

/**
 * 开始批量迁移
 */
async function startMigration() {
  if (!migrationService || pendingCount.value === 0) return

  try {
    await ElMessageBox.confirm(
      `确定要迁移 ${pendingCount.value} 个宠物头像吗？\n\n` +
      '迁移过程中请不要关闭页面。',
      '确认迁移',
      {
        confirmButtonText: '开始迁移',
        cancelButtonText: '取消',
        type: 'warning'
      }
    )

    migrating.value = true
    logs.value = [] // 清空日志

    const result = await migrationService.migrateAllAvatars()
    
    if (result.success) {
      ElMessage.success(`迁移完成！成功: ${result.migrated}, 失败: ${result.failed}`)
      await refreshPendingList()
    } else {
      ElMessage.error(`批量迁移失败: ${result.error}`)
    }
  } catch (error) {
    if (error !== 'cancel') {
      ElMessage.error(`迁移过程中出错: ${error.message}`)
    }
  } finally {
    migrating.value = false
    progress.value = { percentage: 0, message: '' }
  }
}

/**
 * 迁移单个头像
 */
async function migrateSingle(pet) {
  if (!migrationService) return

  migrating.value = true
  try {
    const result = await migrationService.migratePetAvatar(pet)
    
    if (result.success) {
      ElMessage.success(`${pet.name} 头像迁移成功`)
      await refreshPendingList()
    } else {
      ElMessage.error(`${pet.name} 头像迁移失败: ${result.error}`)
    }
  } catch (error) {
    ElMessage.error(`迁移失败: ${error.message}`)
  } finally {
    migrating.value = false
    progress.value = { percentage: 0, message: '' }
  }
}

/**
 * 重置失败的迁移
 */
async function resetFailedMigrations() {
  if (failedCount.value === 0) return

  try {
    await ElMessageBox.confirm(
      `确定要重置 ${failedCount.value} 个失败的迁移项吗？\n\n` +
      '重置后这些项目将重新标记为待迁移状态。',
      '确认重置',
      {
        confirmButtonText: '确定重置',
        cancelButtonText: '取消',
        type: 'warning'
      }
    )

    // 重置失败项的状态
    for (const pet of failedAvatars.value) {
      await migrationService.updateMigrationStatus(pet.id, 'pending')
    }

    ElMessage.success('失败项已重置为待迁移状态')
    await refreshPendingList()
  } catch (error) {
    if (error !== 'cancel') {
      ElMessage.error(`重置失败: ${error.message}`)
    }
  }
}

/**
 * 更新进度
 */
function updateProgress(progressData) {
  progress.value = progressData
}

/**
 * 添加日志
 */
function addLog(logEntry) {
  logs.value.unshift(logEntry)
  // 限制日志数量
  if (logs.value.length > 100) {
    logs.value = logs.value.slice(0, 100)
  }
}

/**
 * 获取状态标签类型
 */
function getStatusTagType(status) {
  switch (status) {
    case 'completed': return 'success'
    case 'failed': return 'danger'
    case 'in_progress': return 'warning'
    default: return 'info'
  }
}

/**
 * 获取状态文本
 */
function getStatusText(status) {
  switch (status) {
    case 'completed': return '已完成'
    case 'failed': return '失败'
    case 'in_progress': return '进行中'
    default: return '待迁移'
  }
}

/**
 * 格式化日期
 */
function formatDate(dateString) {
  if (!dateString) return '-'
  return new Date(dateString).toLocaleString('zh-CN')
}
</script>

<style scoped>
.pet-avatar-migration-manager {
  padding: 20px;
}

.migration-card {
  max-width: 1200px;
  margin: 0 auto;
}

.card-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
}

.migration-overview {
  margin-bottom: 20px;
  padding: 16px;
  background-color: #f5f7fa;
  border-radius: 8px;
}

.action-buttons {
  margin-bottom: 20px;
  display: flex;
  gap: 12px;
}

.progress-section {
  margin-bottom: 20px;
  padding: 16px;
  background-color: #f0f9ff;
  border-radius: 8px;
}

.progress-text {
  margin-top: 8px;
  color: #666;
  font-size: 14px;
}

.pending-list {
  margin-bottom: 20px;
}

.pending-list h4 {
  margin-bottom: 12px;
  color: #333;
}

.log-section h4 {
  margin-bottom: 12px;
  color: #333;
}

.log-container {
  max-height: 300px;
  overflow-y: auto;
  background-color: #f8f9fa;
  border-radius: 8px;
  padding: 12px;
}

.log-entry {
  display: flex;
  margin-bottom: 8px;
  font-size: 13px;
  line-height: 1.4;
}

.log-time {
  color: #666;
  margin-right: 12px;
  min-width: 80px;
}

.log-message {
  flex: 1;
}

.log-success .log-message {
  color: #67c23a;
}

.log-error .log-message {
  color: #f56c6c;
}

.log-warning .log-message {
  color: #e6a23c;
}

.log-info .log-message {
  color: #409eff;
}
</style>
