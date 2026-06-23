<template>
  <div class="migration-panel migration-standard">
    <el-card>
      <template #header>
        <div class="card-header">
          <span>💰 花费记录图片迁移工具</span>
          <el-tag :type="migrationStatusType">{{ migrationStatusText }}</el-tag>
        </div>
      </template>

      <!-- 迁移状态 -->
      <div class="migration-status">
        <el-progress
          :percentage="migrationProgress"
          :status="migrationStatus"
          :stroke-width="8"
        />
        <p class="progress-text">{{ migrationMessage }}</p>
      </div>

      <!-- 迁移阶段控制 -->
      <div class="migration-phases">
        <h4>迁移阶段</h4>
        <el-steps :active="currentPhase" finish-status="success" align-center>
          <el-step title="数据扫描" description="扫描花费记录图片" />
          <el-step title="图片下载" description="从Supabase下载图片" />
          <el-step title="S3上传" description="上传到缤纷云S3" />
          <el-step title="完整性验证" description="验证迁移结果" />
        </el-steps>
      </div>

      <!-- 阶段控制按钮 -->
      <div class="migration-controls">
        <el-button
          type="primary"
          @click="startPhase1"
          :disabled="!isDatabaseReady || isMigrating || currentPhase > 0"
          :loading="isMigrating && currentPhase === 0"
        >
          阶段1: 扫描数据
        </el-button>

        <el-button
          type="primary"
          @click="startPhase2"
          :disabled="!isDatabaseReady || isMigrating || currentPhase !== 1"
          :loading="isMigrating && currentPhase === 1"
        >
          阶段2: 下载图片
        </el-button>

        <el-button
          type="primary"
          @click="startPhase3"
          :disabled="!isDatabaseReady || isMigrating || currentPhase !== 2"
          :loading="isMigrating && currentPhase === 2"
        >
          阶段3: S3上传
        </el-button>

        <el-button
          type="primary"
          @click="startPhase4"
          :disabled="!isDatabaseReady || isMigrating || currentPhase !== 3"
          :loading="isMigrating && currentPhase === 3"
        >
          阶段4: 数据库更新
        </el-button>

        <el-button
          @click="pauseMigration"
          :disabled="!isMigrating"
        >
          暂停当前阶段
        </el-button>

        <el-button
          @click="resetMigration"
          :disabled="isMigrating"
          type="warning"
        >
          重置迁移
        </el-button>

        <el-button
          type="danger"
          @click="batchMigrate"
          :disabled="!isDatabaseReady || isMigrating"
          :loading="isBatchMigrating"
        >
          一键迁移
        </el-button>
      </div>

      <!-- 数据库状态检查 -->
      <div class="database-status" v-if="migrationStats">
        <el-alert
          v-if="!migrationStats.databaseReady"
          title="数据库未准备就绪"
          type="error"
          description="检测到数据库结构未更新，请先在Supabase SQL编辑器中执行迁移脚本：hay-pet-front/database/migrations/add_storage_fields_to_expense_records.sql"
          :closable="false"
          show-icon
          style="margin-bottom: 16px;"
        />
        <el-alert
          v-else
          title="数据库已准备就绪"
          type="success"
          description="数据库结构检查通过，可以开始迁移操作。"
          :closable="false"
          show-icon
          style="margin-bottom: 16px;"
        />
      </div>

      <!-- 迁移统计 -->
      <div class="migration-stats" v-if="migrationStats">
        <el-row :gutter="20">
          <el-col :span="6">
            <el-statistic title="总记录数" :value="migrationStats.total" />
          </el-col>
          <el-col :span="6">
            <el-statistic title="已完成" :value="migrationStats.completed" />
          </el-col>
          <el-col :span="6">
            <el-statistic title="失败" :value="migrationStats.failed" />
          </el-col>
          <el-col :span="6">
            <el-statistic title="待处理" :value="migrationStats.pending" />
          </el-col>
        </el-row>
      </div>

      <!-- 迁移日志 -->
      <div class="migration-logs" v-if="migrationLogs.length > 0">
        <el-collapse>
          <el-collapse-item title="迁移日志" name="logs">
            <div class="log-container">
              <div
                v-for="(log, index) in migrationLogs"
                :key="index"
                :class="['log-item', `log-${log.level}`]"
              >
                <span class="log-time">{{ log.time }}</span>
                <span class="log-message">{{ log.message }}</span>
              </div>
            </div>
            <div class="log-actions">
              <el-button size="small" @click="clearLogs">清空日志</el-button>
            </div>
          </el-collapse-item>
        </el-collapse>
      </div>
    </el-card>
  </div>
</template>


/* 引入统一皮肤 */
import '@/styles/migration-standard.css'

<script setup>
import { ref, computed, onMounted, inject } from 'vue'
import { ElMessage, ElMessageBox } from 'element-plus'
import { ExpenseImageMigrationService } from '@/services/migration/ExpenseImageMigrationService.js'
import { usePetStore } from '@/stores/pet.ts'

const emit = defineEmits(['migration-complete', 'migration-error'])

const supabase = inject('supabase')
const petStore = usePetStore()

// 迁移状态
const migrationProgress = ref(0)
const migrationStatus = ref('normal')
const migrationMessage = ref('准备就绪')
const isMigrating = ref(false)
const isBatchMigrating = ref(false)
const isPaused = ref(false)
const migrationLogs = ref([])
const migrationStats = ref(null)
const migrationService = ref(null)
const currentPhase = ref(0) // 当前迁移阶段 0-4
const phaseData = ref({}) // 存储各阶段的数据

// 计算属性
const migrationStatusType = computed(() => {
  switch (migrationStatus.value) {
    case 'success': return 'success'
    case 'exception': return 'danger'
    default: return 'info'
  }
})

const migrationStatusText = computed(() => {
  if (isMigrating.value) {
    return isPaused.value ? '已暂停' : '迁移中'
  }
  switch (migrationStatus.value) {
    case 'success': return '迁移完成'
    case 'exception': return '迁移失败'
    default: return '待开始'
  }
})

const isDatabaseReady = computed(() => {
  return migrationStats.value?.databaseReady ?? false
})

// 初始化
onMounted(async () => {
  migrationService.value = new ExpenseImageMigrationService(supabase)

  // 设置回调函数
  migrationService.value.onProgress = (progress) => {
    migrationProgress.value = progress.percentage
    migrationMessage.value = progress.message
  }

  migrationService.value.onLog = (message, level) => {
    addLog(message, level)
  }

  migrationService.value.onStatsUpdate = (stats) => {
    migrationStats.value = stats
  }

  await loadMigrationStats()
})

// 加载迁移统计
const loadMigrationStats = async () => {
  try {
    const stats = await migrationService.value.getMigrationStats()
    migrationStats.value = stats
  } catch (error) {
    console.error('加载迁移统计失败:', error)
  }
}

// 添加日志
const addLog = (message, level = 'info') => {
  const log = {
    time: new Date().toLocaleTimeString(),
    message,
    level
  }
  migrationLogs.value.unshift(log)

  // 限制日志数量
  if (migrationLogs.value.length > 100) {
    migrationLogs.value = migrationLogs.value.slice(0, 100)
  }
}

// 清空日志
const clearLogs = () => {
  migrationLogs.value = []
}

// 阶段1: 数据扫描
const startPhase1 = async () => {
  try {
    await ElMessageBox.confirm(
      '阶段1将扫描数据库中的花费记录图片，确定要继续吗？',
      '确认开始阶段1',
      {
        type: 'warning',
        confirmButtonText: '开始扫描',
        cancelButtonText: '取消'
      }
    )

    isMigrating.value = true
    migrationStatus.value = ''
    migrationMessage.value = '正在扫描花费记录...'
    addLog('开始阶段1: 数据扫描', 'info')

    const result = await migrationService.value.startPhase1()

    if (result.success) {
      phaseData.value.phase1 = result.data
      currentPhase.value = 1
      migrationStatus.value = 'success'
      addLog(`阶段1完成: 找到 ${result.data.length} 条需要迁移的记录`, 'success')
      ElMessage.success('阶段1完成：数据扫描成功')
    } else {
      throw new Error(result.message || '阶段1失败')
    }
  } catch (error) {
    handleMigrationError(error)
  } finally {
    isMigrating.value = false
    await loadMigrationStats()
  }
}

// 阶段2: 图片下载
const startPhase2 = async () => {
  try {
    if (!phaseData.value.phase1 || phaseData.value.phase1.length === 0) {
      ElMessage.warning('请先完成阶段1：数据扫描')
      return
    }

    await ElMessageBox.confirm(
      '阶段2将从Supabase下载所有图片数据，这可能需要一些时间。确定要继续吗？',
      '确认开始阶段2',
      {
        type: 'warning',
        confirmButtonText: '开始下载',
        cancelButtonText: '取消'
      }
    )

    isMigrating.value = true
    migrationStatus.value = ''
    addLog('开始阶段2: 图片下载', 'info')

    const result = await migrationService.value.startPhase2(phaseData.value.phase1)

    if (result.success) {
      phaseData.value.phase2 = result.data
      currentPhase.value = 2
      migrationStatus.value = 'success'
      addLog('阶段2完成: 图片下载成功', 'success')
      ElMessage.success('阶段2完成：图片下载成功')
    } else {
      throw new Error(result.message || '阶段2失败')
    }
  } catch (error) {
    handleMigrationError(error)
  } finally {
    isMigrating.value = false
    await loadMigrationStats()
  }
}

// 阶段3: S3上传
const startPhase3 = async () => {
  try {
    if (!phaseData.value.phase2) {
      ElMessage.warning('请先完成阶段2：图片下载')
      return
    }

    await ElMessageBox.confirm(
      '阶段3将把图片上传到缤纷云S3存储，确定要继续吗？',
      '确认开始阶段3',
      {
        type: 'warning',
        confirmButtonText: '开始上传',
        cancelButtonText: '取消'
      }
    )

    isMigrating.value = true
    migrationStatus.value = ''
    addLog('开始阶段3: S3上传', 'info')

    const result = await migrationService.value.startPhase3(phaseData.value.phase2)

    if (result.success) {
      phaseData.value.phase3 = result.data
      currentPhase.value = 3
      migrationStatus.value = 'success'
      addLog('阶段3完成: S3上传成功', 'success')
      ElMessage.success('阶段3完成：S3上传成功')
    } else {
      throw new Error(result.message || '阶段3失败')
    }
  } catch (error) {
    handleMigrationError(error)
  } finally {
    isMigrating.value = false
    await loadMigrationStats()
  }
}

// 阶段4: 数据库更新
const startPhase4 = async () => {
  try {
    if (!phaseData.value.phase3) {
      ElMessage.warning('请先完成阶段3：S3上传')
      return
    }

    await ElMessageBox.confirm(
      '阶段4将更新数据库记录，完成迁移流程。确定要继续吗？',
      '确认开始阶段4',
      {
        type: 'warning',
        confirmButtonText: '开始更新',
        cancelButtonText: '取消'
      }
    )

    isMigrating.value = true
    migrationStatus.value = ''
    addLog('开始阶段4: 数据库更新', 'info')

    const result = await migrationService.value.startPhase4(phaseData.value.phase3)

    if (result.success) {
      phaseData.value.phase4 = result.data
      currentPhase.value = 4
      migrationStatus.value = 'success'
      addLog('阶段4完成: 迁移流程完成', 'success')
      ElMessage.success('迁移完成！所有阶段已成功执行')
      emit('migration-complete', result)
    } else {
      throw new Error(result.message || '阶段4失败')
    }
  } catch (error) {
    handleMigrationError(error)
  } finally {
    isMigrating.value = false
    await loadMigrationStats()
  }
}

// 暂停迁移
const pauseMigration = () => {
  migrationService.value.pauseMigration()
  isPaused.value = true
  addLog('迁移已暂停', 'warning')
  ElMessage.info('迁移已暂停')
}

// 重置迁移
const resetMigration = async () => {
  try {
    await ElMessageBox.confirm(
      '确定要重置迁移状态吗？这将清除所有阶段数据。',
      '确认重置',
      {
        type: 'warning',
        confirmButtonText: '确定重置',
        cancelButtonText: '取消'
      }
    )

    migrationService.value.resetMigration()
    currentPhase.value = 0
    phaseData.value = {}
    migrationStatus.value = 'normal'
    migrationProgress.value = 0
    migrationMessage.value = '准备就绪'
    isPaused.value = false

    addLog('迁移状态已重置', 'info')
    ElMessage.success('迁移状态已重置')
    await loadMigrationStats()
  } catch (error) {
    // 用户取消操作
  }
}

// 一键迁移
const batchMigrate = async () => {
  try {
    await ElMessageBox.confirm(
      '一键迁移将自动执行所有阶段，这可能需要较长时间。确定要继续吗？',
      '确认一键迁移',
      {
        type: 'warning',
        confirmButtonText: '开始迁移',
        cancelButtonText: '取消'
      }
    )

    isBatchMigrating.value = true
    addLog('开始一键迁移', 'info')

    const result = await migrationService.value.batchMigrateExpenseImages(null, 10)

    if (result.success) {
      currentPhase.value = 4
      migrationStatus.value = 'success'
      addLog(`一键迁移完成: ${result.message}`, 'success')
      ElMessage.success(`一键迁移完成: ${result.message}`)
      emit('migration-complete', result)
    } else {
      throw new Error(result.message || '一键迁移失败')
    }
  } catch (error) {
    handleMigrationError(error)
  } finally {
    isBatchMigrating.value = false
    await loadMigrationStats()
  }
}

// 错误处理
const handleMigrationError = (error) => {
  console.error('迁移错误:', error)
  migrationStatus.value = 'exception'
  isMigrating.value = false
  isBatchMigrating.value = false
  addLog(`迁移失败: ${error.message}`, 'error')
  ElMessage.error(`迁移失败: ${error.message}`)
  emit('migration-error', error)
}
</script>

<style scoped>
.migration-panel {
  width: 100%;
}

.card-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
}

.migration-status {
  margin-bottom: 20px;
}

.progress-text {
  margin-top: 8px;
  color: #666;
  font-size: 14px;
}

.migration-phases {
  margin-bottom: 20px;
}

.migration-phases h4 {
  margin-bottom: 16px;
  color: #333;
}

.migration-controls {
  margin-bottom: 20px;
  display: flex;
  flex-wrap: wrap;
  gap: 8px;
}

.migration-stats {
  margin-bottom: 20px;
  padding: 16px;
  background-color: #f8f9fa;
  border-radius: 6px;
}

.migration-logs {
  margin-top: 20px;
}

.log-container {
  max-height: 300px;
  overflow-y: auto;
  background-color: #f8f9fa;
  padding: 12px;
  border-radius: 4px;
  font-family: 'Courier New', monospace;
  font-size: 12px;
}

.log-item {
  display: flex;
  margin-bottom: 4px;
  padding: 2px 0;
}

.log-time {
  color: #666;
  margin-right: 8px;
  min-width: 80px;
}

.log-message {
  flex: 1;
}

.log-info .log-message {
  color: #333;
}

.log-success .log-message {
  color: #67c23a;
}

.log-warning .log-message {
  color: #e6a23c;
}

.log-error .log-message {
  color: #f56c6c;
}

.log-actions {
  margin-top: 8px;
  text-align: right;
}
</style>
