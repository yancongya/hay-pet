<template>
  <div class="data-consistency-panel">
    <el-card class="consistency-card">
      <template #header>
        <div class="card-header">
          <span>🔧 数据一致性检查</span>
          <el-button 
            type="primary" 
            size="small" 
            @click="startCheck"
            :loading="checking"
            :disabled="checking"
          >
            {{ checking ? '检查中...' : '开始检查' }}
          </el-button>
        </div>
      </template>

      <div class="panel-content">
        <!-- 检查说明 -->
        <div class="check-description">
          <el-alert
            title="数据一致性检查"
            type="info"
            :closable="false"
            show-icon
          >
            <template #default>
              <p>此工具将检查数据库中的存储记录与实际文件存储状态是否一致，包括：</p>
              <ul>
                <li>存储类型标识是否正确（123云盘 vs Supabase）</li>
                <li>存储路径是否与实际文件位置匹配</li>
                <li>文件ID是否有效</li>
              </ul>
            </template>
          </el-alert>
        </div>

        <!-- 检查选项 -->
        <div class="check-options" v-if="!checking && !checkCompleted">
          <el-checkbox v-model="autoFix">
            自动修复发现的问题
          </el-checkbox>
          <el-checkbox v-model="backupBeforeFix">
            修复前备份数据
          </el-checkbox>
        </div>

        <!-- 进度显示 -->
        <div v-if="checking" class="progress-section">
          <div class="progress-info">
            <span>正在检查: {{ currentPhoto }}</span>
            <span>{{ progress.current }} / {{ progress.total }}</span>
          </div>
          <el-progress 
            :percentage="progress.percentage" 
            :stroke-width="8"
            status="active"
          />
          <div class="progress-stats">
            <span>已检查: {{ results.totalChecked }}</span>
            <span>发现问题: {{ results.inconsistentRecords.length }}</span>
            <span>已修复: {{ results.fixedRecords.length }}</span>
            <span>错误: {{ results.errors.length }}</span>
          </div>
        </div>

        <!-- 检查结果 -->
        <div v-if="checkCompleted" class="results-section">
          <el-alert
            :title="`检查完成！共检查 ${results.totalChecked} 条记录`"
            :type="results.inconsistentRecords.length === 0 ? 'success' : 'warning'"
            :closable="false"
            show-icon
          >
            <template #default>
              <div class="result-summary">
                <p v-if="results.inconsistentRecords.length === 0">
                  🎉 所有数据都是一致的，没有发现问题！
                </p>
                <p v-else>
                  发现 {{ results.inconsistentRecords.length }} 条不一致的记录
                  <span v-if="results.fixedRecords.length > 0">
                    ，已自动修复 {{ results.fixedRecords.length }} 条
                  </span>
                </p>
              </div>
            </template>
          </el-alert>

          <!-- 不一致记录列表 -->
          <div v-if="results.inconsistentRecords.length > 0" class="inconsistent-records">
            <h4>发现的问题：</h4>
            <el-table :data="results.inconsistentRecords" stripe>
              <el-table-column prop="photoName" label="照片名称" width="200" />
              <el-table-column prop="currentStorageType" label="当前存储类型" width="120" />
              <el-table-column label="问题描述" min-width="300">
                <template #default="{ row }">
                  <div class="issues-list">
                    <div v-for="issue in row.issues" :key="issue.type" class="issue-item">
                      <el-tag :type="getIssueTagType(issue.type)" size="small">
                        {{ getIssueTypeLabel(issue.type) }}
                      </el-tag>
                      <span class="issue-desc">{{ issue.description }}</span>
                    </div>
                  </div>
                </template>
              </el-table-column>
              <el-table-column label="操作" width="120">
                <template #default="{ row }">
                  <el-button 
                    type="primary" 
                    size="small"
                    @click="fixSingleRecord(row)"
                    :loading="fixingRecords.includes(row.photoId)"
                  >
                    修复
                  </el-button>
                </template>
              </el-table-column>
            </el-table>
          </div>

          <!-- 已修复记录列表 -->
          <div v-if="results.fixedRecords.length > 0" class="fixed-records">
            <h4>已修复的记录：</h4>
            <el-table :data="results.fixedRecords" stripe>
              <el-table-column prop="photoName" label="照片名称" width="200" />
              <el-table-column label="修复内容" min-width="300">
                <template #default="{ row }">
                  <div class="updates-list">
                    <div v-for="(value, key) in row.updates" :key="key" class="update-item">
                      <el-tag type="success" size="small">{{ key }}</el-tag>
                      <span class="update-value">{{ value }}</span>
                    </div>
                  </div>
                </template>
              </el-table-column>
            </el-table>
          </div>

          <!-- 错误列表 -->
          <div v-if="results.errors.length > 0" class="error-records">
            <h4>处理错误：</h4>
            <el-table :data="results.errors" stripe>
              <el-table-column prop="photoName" label="照片名称" width="200" />
              <el-table-column prop="error" label="错误信息" min-width="300" />
            </el-table>
          </div>

          <!-- 操作按钮 -->
          <div class="action-buttons">
            <el-button @click="resetCheck">重新检查</el-button>
            <el-button 
              type="success" 
              @click="exportResults"
              v-if="results.inconsistentRecords.length > 0"
            >
              导出结果
            </el-button>
          </div>
        </div>
      </div>
    </el-card>
  </div>
</template>

<script setup>
import { ref, reactive } from 'vue'
import { ElMessage, ElMessageBox } from 'element-plus'
import { dataConsistencyChecker } from '@/services/storage/DataConsistencyChecker.js'

// 响应式数据
const checking = ref(false)
const checkCompleted = ref(false)
const autoFix = ref(true)
const backupBeforeFix = ref(false)
const currentPhoto = ref('')
const fixingRecords = ref([])

const progress = reactive({
  current: 0,
  total: 0,
  percentage: 0
})

const results = reactive({
  totalChecked: 0,
  inconsistentRecords: [],
  fixedRecords: [],
  errors: []
})

// 开始检查
const startCheck = async () => {
  try {
    await ElMessageBox.confirm(
      '数据一致性检查可能需要较长时间，确定要开始吗？',
      '确认检查',
      { type: 'warning' }
    )

    checking.value = true
    checkCompleted.value = false
    resetResults()

    // 设置回调函数
    dataConsistencyChecker.onProgress = (progressInfo) => {
      progress.current = progressInfo.current
      progress.total = progressInfo.total
      progress.percentage = Math.round(progressInfo.progress)
      currentPhoto.value = progressInfo.currentPhoto
      
      // 更新结果
      const currentResults = dataConsistencyChecker.getResults()
      Object.assign(results, currentResults)
    }

    dataConsistencyChecker.onComplete = (finalResults) => {
      Object.assign(results, finalResults)
      checking.value = false
      checkCompleted.value = true
      ElMessage.success('数据一致性检查完成')
    }

    dataConsistencyChecker.onError = (error) => {
      checking.value = false
      ElMessage.error(`检查失败: ${error.message}`)
    }

    // 开始检查
    await dataConsistencyChecker.startCheck({ autoFix: autoFix.value })
  } catch (error) {
    if (error !== 'cancel') {
      console.error('启动检查失败:', error)
      ElMessage.error('启动检查失败')
    }
  }
}

// 修复单条记录
const fixSingleRecord = async (record) => {
  try {
    fixingRecords.value.push(record.photoId)
    
    // 这里需要实现单条记录的修复逻辑
    await dataConsistencyChecker.fixPhotoRecord(
      { id: record.photoId, name: record.photoName },
      record.issues
    )
    
    ElMessage.success(`已修复记录: ${record.photoName}`)
    
    // 从不一致记录中移除，添加到已修复记录
    const index = results.inconsistentRecords.findIndex(r => r.photoId === record.photoId)
    if (index > -1) {
      results.inconsistentRecords.splice(index, 1)
      results.fixedRecords.push({
        photoId: record.photoId,
        photoName: record.photoName,
        updates: record.issues.reduce((acc, issue) => {
          if (issue.suggestedFix) acc.storage_type = issue.suggestedFix
          if (issue.suggestedPath) acc.storage_path = issue.suggestedPath
          return acc
        }, {})
      })
    }
  } catch (error) {
    console.error('修复记录失败:', error)
    ElMessage.error(`修复失败: ${error.message}`)
  } finally {
    const index = fixingRecords.value.indexOf(record.photoId)
    if (index > -1) {
      fixingRecords.value.splice(index, 1)
    }
  }
}

// 重置检查
const resetCheck = () => {
  checking.value = false
  checkCompleted.value = false
  resetResults()
  dataConsistencyChecker.reset()
}

// 重置结果
const resetResults = () => {
  progress.current = 0
  progress.total = 0
  progress.percentage = 0
  currentPhoto.value = ''
  
  results.totalChecked = 0
  results.inconsistentRecords = []
  results.fixedRecords = []
  results.errors = []
}

// 导出结果
const exportResults = () => {
  const data = {
    checkTime: new Date().toISOString(),
    summary: {
      totalChecked: results.totalChecked,
      inconsistentCount: results.inconsistentRecords.length,
      fixedCount: results.fixedRecords.length,
      errorCount: results.errors.length
    },
    inconsistentRecords: results.inconsistentRecords,
    fixedRecords: results.fixedRecords,
    errors: results.errors
  }

  const blob = new Blob([JSON.stringify(data, null, 2)], { type: 'application/json' })
  const url = URL.createObjectURL(blob)
  const a = document.createElement('a')
  a.href = url
  a.download = `data-consistency-check-${new Date().toISOString().split('T')[0]}.json`
  a.click()
  URL.revokeObjectURL(url)
}

// 工具函数
const getIssueTagType = (type) => {
  switch (type) {
    case 'storage_type_mismatch': return 'danger'
    case 'path_mismatch': return 'warning'
    default: return 'info'
  }
}

const getIssueTypeLabel = (type) => {
  switch (type) {
    case 'storage_type_mismatch': return '存储类型错误'
    case 'path_mismatch': return '路径错误'
    default: return '未知问题'
  }
}
</script>

<style scoped>
.data-consistency-panel {
  margin-top: 20px;
}

.consistency-card {
  border-radius: 8px;
}

.card-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
  font-weight: 600;
}

.panel-content {
  space-y: 20px;
}

.check-description {
  margin-bottom: 20px;
}

.check-description ul {
  margin: 8px 0 0 20px;
  padding: 0;
}

.check-description li {
  margin: 4px 0;
}

.check-options {
  margin: 20px 0;
  display: flex;
  flex-direction: column;
  gap: 8px;
}

.progress-section {
  margin: 20px 0;
}

.progress-info {
  display: flex;
  justify-content: space-between;
  margin-bottom: 8px;
  font-size: 14px;
  color: #666;
}

.progress-stats {
  display: flex;
  justify-content: space-around;
  margin-top: 8px;
  font-size: 12px;
  color: #888;
}

.results-section {
  margin-top: 20px;
}

.result-summary {
  margin: 0;
}

.inconsistent-records,
.fixed-records,
.error-records {
  margin-top: 20px;
}

.inconsistent-records h4,
.fixed-records h4,
.error-records h4 {
  margin: 0 0 12px 0;
  font-size: 14px;
  color: #495057;
}

.issues-list,
.updates-list {
  display: flex;
  flex-direction: column;
  gap: 4px;
}

.issue-item,
.update-item {
  display: flex;
  align-items: center;
  gap: 8px;
}

.issue-desc,
.update-value {
  font-size: 12px;
  color: #666;
}

.action-buttons {
  margin-top: 20px;
  display: flex;
  gap: 12px;
}

@media (max-width: 768px) {
  .progress-stats {
    flex-direction: column;
    align-items: center;
    gap: 4px;
  }
  
  .action-buttons {
    flex-direction: column;
  }
}
</style>
