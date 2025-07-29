<template>
  <div class="duplicate-cleanup-panel">
    <el-card class="cleanup-card">
      <template #header>
        <div class="card-header">
          <span>🧹 重复文件清理</span>
          <el-button 
            type="primary" 
            size="small" 
            @click="startScan"
            :loading="scanning"
            :disabled="scanning"
          >
            {{ scanning ? '扫描中...' : '开始扫描' }}
          </el-button>
        </div>
      </template>

      <div class="panel-content">
        <!-- 扫描说明 -->
        <div class="scan-description">
          <el-alert
            title="重复文件清理工具"
            type="info"
            :closable="false"
            show-icon
          >
            <template #default>
              <p>此工具将扫描123云盘中的重复文件并提供清理选项：</p>
              <ul>
                <li>基于文件MD5值检测重复文件</li>
                <li>保留最新的文件，删除旧的重复文件</li>
                <li>将根目录中的文件迁移到指定文件夹</li>
                <li>显示可节省的存储空间</li>
              </ul>
            </template>
          </el-alert>
        </div>

        <!-- 扫描选项 -->
        <div class="scan-options" v-if="!scanning && !scanCompleted">
          <div class="option-group">
            <h4>清理选项</h4>
            <el-checkbox v-model="cleanDuplicates">
              自动清理重复文件
            </el-checkbox>
            <el-checkbox v-model="migrateRootFiles">
              迁移根目录文件到指定文件夹
            </el-checkbox>
          </div>
          
          <div class="target-folder" v-if="migrateRootFiles">
            <el-form-item label="目标文件夹ID:">
              <el-input 
                v-model="targetFolderId" 
                placeholder="请输入目标文件夹ID"
                style="width: 200px;"
              />
              <el-button 
                type="text" 
                @click="useCurrentFolderId"
                style="margin-left: 8px;"
              >
                使用当前配置的文件夹ID
              </el-button>
            </el-form-item>
          </div>
        </div>

        <!-- 进度显示 -->
        <div v-if="scanning" class="progress-section">
          <div class="progress-info">
            <span v-if="progress.operation === 'scanning'">正在扫描文件...</span>
            <span v-else-if="progress.operation === 'cleaning'">正在清理重复文件...</span>
            <span v-else-if="progress.operation === 'migrating'">正在迁移文件...</span>
            <span>{{ progress.current }} / {{ progress.total }}</span>
          </div>
          <el-progress 
            :percentage="progress.percentage" 
            :stroke-width="8"
            status="active"
          />
        </div>

        <!-- 扫描结果 -->
        <div v-if="scanCompleted" class="results-section">
          <!-- 统计信息 -->
          <div class="statistics">
            <el-row :gutter="16">
              <el-col :span="6">
                <el-statistic title="总文件数" :value="statistics.totalFiles" />
              </el-col>
              <el-col :span="6">
                <el-statistic title="重复文件组" :value="statistics.duplicateGroups" />
              </el-col>
              <el-col :span="6">
                <el-statistic title="重复文件数" :value="statistics.totalDuplicates" />
              </el-col>
              <el-col :span="6">
                <el-statistic 
                  title="可节省空间" 
                  :value="formatFileSize(statistics.spaceSavings)" 
                  suffix=""
                />
              </el-col>
            </el-row>
          </div>

          <!-- 操作结果 -->
          <div v-if="statistics.cleanedFiles > 0 || statistics.migratedFiles > 0" class="operation-results">
            <el-alert
              :title="`操作完成！已清理 ${statistics.cleanedFiles} 个重复文件，迁移 ${statistics.migratedFiles} 个文件`"
              type="success"
              :closable="false"
              show-icon
            />
          </div>

          <!-- 重复文件组列表 -->
          <div v-if="results.duplicateGroups.length > 0" class="duplicate-groups">
            <h4>发现的重复文件组：</h4>
            <el-table :data="results.duplicateGroups" stripe max-height="400">
              <el-table-column label="文件信息" min-width="300">
                <template #default="{ row }">
                  <div class="file-group-info">
                    <div class="group-header">
                      <span class="file-name">{{ row.files[0].fileName }}</span>
                      <el-tag type="warning" size="small">
                        {{ row.files.length }} 个重复
                      </el-tag>
                    </div>
                    <div class="group-details">
                      <span>大小: {{ formatFileSize(row.files[0].size) }}</span>
                      <span>MD5: {{ row.md5.substring(0, 8) }}...</span>
                    </div>
                  </div>
                </template>
              </el-table-column>
              <el-table-column label="文件位置" min-width="200">
                <template #default="{ row }">
                  <div class="file-locations">
                    <div v-for="file in row.files" :key="file.fileID" class="location-item">
                      <el-tag :type="file.parentFileID === 0 ? 'danger' : 'info'" size="small">
                        {{ file.parentFileID === 0 ? '根目录' : `文件夹 ${file.parentFileID}` }}
                      </el-tag>
                      <span class="create-time">{{ formatDate(file.createTime) }}</span>
                    </div>
                  </div>
                </template>
              </el-table-column>
              <el-table-column label="可节省空间" width="120">
                <template #default="{ row }">
                  {{ formatFileSize((row.files.length - 1) * row.files[0].size) }}
                </template>
              </el-table-column>
              <el-table-column label="操作" width="120">
                <template #default="{ row }">
                  <el-button 
                    type="danger" 
                    size="small"
                    @click="cleanSingleGroup(row)"
                    :loading="cleaningGroups.includes(row.md5)"
                  >
                    清理
                  </el-button>
                </template>
              </el-table-column>
            </el-table>
          </div>

          <!-- 已清理文件列表 -->
          <div v-if="results.cleanedFiles.length > 0" class="cleaned-files">
            <h4>已清理的文件：</h4>
            <el-table :data="results.cleanedFiles" stripe max-height="300">
              <el-table-column prop="fileName" label="文件名" />
              <el-table-column label="大小" width="100">
                <template #default="{ row }">
                  {{ formatFileSize(row.size) }}
                </template>
              </el-table-column>
              <el-table-column prop="reason" label="清理原因" width="100" />
            </el-table>
          </div>

          <!-- 已迁移文件列表 -->
          <div v-if="results.migratedFiles.length > 0" class="migrated-files">
            <h4>已迁移的文件：</h4>
            <el-table :data="results.migratedFiles" stripe max-height="300">
              <el-table-column prop="fileName" label="文件名" />
              <el-table-column label="迁移路径" min-width="200">
                <template #default="{ row }">
                  从 {{ row.fromParent === 0 ? '根目录' : `文件夹 ${row.fromParent}` }} 
                  到 {{ row.toParent === 0 ? '根目录' : `文件夹 ${row.toParent}` }}
                </template>
              </el-table-column>
            </el-table>
          </div>

          <!-- 错误列表 -->
          <div v-if="results.errors.length > 0" class="error-list">
            <h4>处理错误：</h4>
            <el-table :data="results.errors" stripe max-height="300">
              <el-table-column prop="fileName" label="文件名" />
              <el-table-column prop="operation" label="操作" width="100" />
              <el-table-column prop="error" label="错误信息" min-width="300" />
            </el-table>
          </div>

          <!-- 操作按钮 -->
          <div class="action-buttons">
            <el-button @click="resetScan">重新扫描</el-button>
            <el-button 
              type="success" 
              @click="exportResults"
              v-if="results.duplicateGroups.length > 0"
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
import { ref, reactive, computed } from 'vue'
import { ElMessage, ElMessageBox } from 'element-plus'
import { duplicateFileManager } from '@/services/storage/DuplicateFileManager.js'
import { globalSettings } from '@/utils/settings.js'
import dayjs from 'dayjs'

// 响应式数据
const scanning = ref(false)
const scanCompleted = ref(false)
const cleanDuplicates = ref(false)
const migrateRootFiles = ref(true)
const targetFolderId = ref('')
const cleaningGroups = ref([])

const progress = reactive({
  operation: 'scanning',
  current: 0,
  total: 0,
  percentage: 0
})

const results = reactive({
  totalFiles: 0,
  duplicateGroups: [],
  cleanedFiles: [],
  migratedFiles: [],
  errors: []
})

// 计算属性
const statistics = computed(() => duplicateFileManager.getStatistics())

// 开始扫描
const startScan = async () => {
  try {
    const config = globalSettings.storage?.cloudPan123
    if (!config?.clientId || !config?.clientSecret) {
      ElMessage.warning('请先配置123云盘API凭证')
      return
    }

    await ElMessageBox.confirm(
      '扫描和清理可能需要较长时间，确定要开始吗？',
      '确认操作',
      { type: 'warning' }
    )

    scanning.value = true
    scanCompleted.value = false
    resetResults()

    // 设置回调函数
    duplicateFileManager.onProgress = (progressInfo) => {
      progress.operation = progressInfo.operation
      progress.current = progressInfo.current
      progress.total = progressInfo.total
      progress.percentage = Math.round(progressInfo.progress)
      
      // 更新结果
      const currentResults = duplicateFileManager.getResults()
      Object.assign(results, currentResults)
    }

    duplicateFileManager.onComplete = (finalResults) => {
      Object.assign(results, finalResults)
      scanning.value = false
      scanCompleted.value = true
      ElMessage.success('扫描和清理完成')
    }

    duplicateFileManager.onError = (error) => {
      scanning.value = false
      ElMessage.error(`操作失败: ${error.message}`)
    }

    // 开始扫描和清理
    await duplicateFileManager.startCleanup({
      cleanDuplicates: cleanDuplicates.value,
      migrateRootFiles: migrateRootFiles.value,
      targetFolderId: targetFolderId.value ? parseInt(targetFolderId.value) : null
    })
  } catch (error) {
    if (error !== 'cancel') {
      console.error('启动扫描失败:', error)
      ElMessage.error('启动扫描失败')
    }
  }
}

// 使用当前配置的文件夹ID
const useCurrentFolderId = () => {
  const config = globalSettings.storage?.cloudPan123
  if (config?.basePath) {
    targetFolderId.value = config.basePath
  } else {
    ElMessage.warning('当前配置中没有设置文件夹ID')
  }
}

// 清理单个重复文件组
const cleanSingleGroup = async (group) => {
  try {
    await ElMessageBox.confirm(
      `确定要清理这组重复文件吗？将保留最新的文件，删除其他 ${group.files.length - 1} 个重复文件。`,
      '确认清理',
      { type: 'warning' }
    )

    cleaningGroups.value.push(group.md5)
    
    // 这里需要实现单组清理逻辑
    await duplicateFileManager.cleanDuplicateFiles([group])
    
    ElMessage.success('重复文件清理完成')
    
    // 从列表中移除已清理的组
    const index = results.duplicateGroups.findIndex(g => g.md5 === group.md5)
    if (index > -1) {
      results.duplicateGroups.splice(index, 1)
    }
  } catch (error) {
    if (error !== 'cancel') {
      console.error('清理失败:', error)
      ElMessage.error(`清理失败: ${error.message}`)
    }
  } finally {
    const index = cleaningGroups.value.indexOf(group.md5)
    if (index > -1) {
      cleaningGroups.value.splice(index, 1)
    }
  }
}

// 重置扫描
const resetScan = () => {
  scanning.value = false
  scanCompleted.value = false
  resetResults()
  duplicateFileManager.resetResults()
}

// 重置结果
const resetResults = () => {
  progress.operation = 'scanning'
  progress.current = 0
  progress.total = 0
  progress.percentage = 0
  
  results.totalFiles = 0
  results.duplicateGroups = []
  results.cleanedFiles = []
  results.migratedFiles = []
  results.errors = []
}

// 导出结果
const exportResults = () => {
  const data = {
    scanTime: new Date().toISOString(),
    statistics: statistics.value,
    duplicateGroups: results.duplicateGroups,
    cleanedFiles: results.cleanedFiles,
    migratedFiles: results.migratedFiles,
    errors: results.errors
  }

  const blob = new Blob([JSON.stringify(data, null, 2)], { type: 'application/json' })
  const url = URL.createObjectURL(blob)
  const a = document.createElement('a')
  a.href = url
  a.download = `duplicate-cleanup-${new Date().toISOString().split('T')[0]}.json`
  a.click()
  URL.revokeObjectURL(url)
}

// 工具函数
const formatFileSize = (bytes) => {
  if (!bytes) return '0 B'
  const k = 1024
  const sizes = ['B', 'KB', 'MB', 'GB']
  const i = Math.floor(Math.log(bytes) / Math.log(k))
  return parseFloat((bytes / Math.pow(k, i)).toFixed(2)) + ' ' + sizes[i]
}

const formatDate = (dateStr) => {
  if (!dateStr) return '未知'
  return dayjs(dateStr).format('MM-DD HH:mm')
}
</script>

<style scoped>
.duplicate-cleanup-panel {
  margin-top: 20px;
}

.cleanup-card {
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

.scan-description {
  margin-bottom: 20px;
}

.scan-description ul {
  margin: 8px 0 0 20px;
  padding: 0;
}

.scan-description li {
  margin: 4px 0;
}

.scan-options {
  margin: 20px 0;
}

.option-group h4 {
  margin: 0 0 12px 0;
  font-size: 14px;
  color: #495057;
}

.option-group .el-checkbox {
  display: block;
  margin: 8px 0;
}

.target-folder {
  margin-top: 16px;
  padding: 16px;
  background: #f8f9fa;
  border-radius: 6px;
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

.results-section {
  margin-top: 20px;
}

.statistics {
  margin-bottom: 20px;
  padding: 16px;
  background: #f8f9fa;
  border-radius: 6px;
}

.operation-results {
  margin: 20px 0;
}

.duplicate-groups,
.cleaned-files,
.migrated-files,
.error-list {
  margin-top: 20px;
}

.duplicate-groups h4,
.cleaned-files h4,
.migrated-files h4,
.error-list h4 {
  margin: 0 0 12px 0;
  font-size: 14px;
  color: #495057;
}

.file-group-info {
  display: flex;
  flex-direction: column;
  gap: 4px;
}

.group-header {
  display: flex;
  align-items: center;
  gap: 8px;
}

.file-name {
  font-weight: 500;
  color: #212529;
}

.group-details {
  display: flex;
  gap: 16px;
  font-size: 12px;
  color: #6c757d;
}

.file-locations {
  display: flex;
  flex-direction: column;
  gap: 4px;
}

.location-item {
  display: flex;
  align-items: center;
  gap: 8px;
}

.create-time {
  font-size: 12px;
  color: #6c757d;
}

.action-buttons {
  margin-top: 20px;
  display: flex;
  gap: 12px;
}

@media (max-width: 768px) {
  .statistics .el-col {
    margin-bottom: 16px;
  }
  
  .action-buttons {
    flex-direction: column;
  }
}
</style>
