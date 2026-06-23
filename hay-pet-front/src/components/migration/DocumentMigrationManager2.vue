<template>
  <div class="document-migration-panel migration-standard">
    <el-card>
      <template #header>
        <div class="card-header">
          <span>📄 文档迁移管理2</span>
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
          <el-step title="文档扫描" description="扫描Supabase存储桶中的文档" />
          <el-step title="数据下载" description="下载文档数据并验证" />
          <el-step title="缤纷云上传" description="上传到缤纷云S3存储" />
          <el-step title="数据库更新" description="更新数据库存储路径" />
        </el-steps>
      </div>

      <!-- 阶段控制按钮 -->
      <div class="migration-controls">
        <el-button
          type="primary"
          @click="startPhase1"
          :disabled="isMigrating || currentPhase > 0"
          :loading="isMigrating && currentPhase === 0"
        >
          阶段1: 扫描文档
        </el-button>

        <el-button
          type="primary"
          @click="startPhase2"
          :disabled="isMigrating || currentPhase !== 1"
          :loading="isMigrating && currentPhase === 1"
        >
          阶段2: 下载数据
        </el-button>

        <el-button
          type="primary"
          @click="startPhase3"
          :disabled="isMigrating || currentPhase !== 2"
          :loading="isMigrating && currentPhase === 2"
        >
          阶段3: 缤纷云上传
        </el-button>

        <el-button
          type="primary"
          @click="startPhase4"
          :disabled="isMigrating || currentPhase !== 3"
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
          @click="forceStartPhase1"
          :disabled="isMigrating"
          type="danger"
          size="small"
        >
          强制迁移所有
        </el-button>
      </div>

      <!-- 迁移统计 -->
      <div class="migration-stats" v-if="migrationStats">
        <el-row :gutter="20">
          <el-col :span="6">
            <el-statistic title="总文档数" :value="migrationStats.total" />
          </el-col>
          <el-col :span="6">
            <el-statistic title="已完成" :value="migrationStats.completed" />
          </el-col>
          <el-col :span="6">
            <el-statistic title="失败" :value="migrationStats.failed" />
          </el-col>
          <el-col :span="6">
            <el-statistic title="总大小" :value="formatFileSize(migrationStats.totalSize || 0)" />
          </el-col>
        </el-row>
      </div>

      <!-- 文档存储状态查看 -->
      <div class="storage-status-section">
        <el-card class="storage-status-card" shadow="hover">
          <template #header>
            <div class="card-header">
              <span>📊 文档存储状态</span>
              <el-button type="primary" size="small" @click="loadDocumentRecords" :loading="loadingRecords">
                刷新记录
              </el-button>
            </div>
          </template>

          <div class="storage-info">
            <el-row :gutter="16">
              <el-col :span="24">
                <div class="info-item">
                  <span class="label">AI分析报告总数:</span>
                  <span class="value">{{ documentRecords.length }}</span>
                </div>
              </el-col>
            </el-row>
          </div>

          <div class="document-records" v-if="documentRecords.length > 0">
            <el-table :data="documentRecords" style="width: 100%;" max-height="400" size="small">
              <el-table-column prop="pet_name" label="宠物名称" width="120" />
              <el-table-column prop="report_date" label="报告日期" width="120">
                <template #default="scope">
                  {{ formatDate(scope.row.report_date) }}
                </template>
              </el-table-column>
              <el-table-column prop="created_at" label="创建时间" width="150">
                <template #default="scope">
                  {{ formatDateTime(scope.row.created_at) }}
                </template>
              </el-table-column>
              <el-table-column label="存储状态" width="100">
                <template #default="scope">
                  <el-tag
                    :type="getStorageStatusType(scope.row)"
                    size="small"
                  >
                    {{ getStorageStatusText(scope.row) }}
                  </el-tag>
                </template>
              </el-table-column>
              <el-table-column label="存储路径" min-width="200">
                <template #default="scope">
                  <span v-if="scope.row.storage_path" class="storage-path">
                    {{ scope.row.storage_path }}
                  </span>
                  <span v-else class="text-gray">未迁移</span>
                </template>
              </el-table-column>
              <el-table-column label="操作" width="180">
                <template #default="scope">
                  <el-button
                    type="primary"
                    size="small"
                    @click="previewDocument(scope.row)"
                  >
                    预览
                  </el-button>
                  <el-button
                    v-if="scope.row.storage_path && scope.row.storage_path.includes('/')"
                    type="success"
                    size="small"
                    @click="openDocumentLink(scope.row)"
                    :loading="loadingDocumentLink === scope.row.id"
                  >
                    打开链接
                  </el-button>
                </template>
              </el-table-column>
            </el-table>
          </div>

          <div v-else-if="!loadingRecords" class="no-records">
            <el-empty description="暂无AI分析报告" />
          </div>
        </el-card>
      </div>

      <!-- 迁移日志 -->
      <div class="migration-logs">
        <el-card shadow="hover">
          <template #header>
            <div class="card-header">
              <span>📋 迁移日志</span>
              <el-button size="small" @click="clearLogs">清空日志</el-button>
            </div>
          </template>
          <div class="logs-container">
            <div
              v-for="(log, index) in migrationLogs"
              :key="index"
              :class="['log-item', `log-${log.type}`]"
            >
              <span class="log-time">{{ log.time }}</span>
              <span class="log-message">{{ log.message }}</span>
            </div>
          </div>
        </el-card>
      </div>
    </el-card>
  </div>
</template>

<script setup>

/* 引入统一皮肤 */
import '@/styles/migration-standard.css'

import { ref, computed, inject, onMounted } from 'vue'
import { ElMessage, ElMessageBox } from 'element-plus'
import { BinfenCloudS3Storage } from '@/services/storage/BinfenCloudS3Storage.js'
import { getSettings } from '@/utils/settings.js'
import { MigrationStorageFacade, tryWithRetry, shouldRetryError } from '@/services/migration/MigrationStorageFacade.js'
import { isBinfenConfigured, testBinfenConnection } from '@/services/migration/ConfigReader.js'
import { formatElMessage, formatLogMessage, createErrorReport } from '@/services/migration/ErrorMessageFormatter.js'
import userFolderManager from '@/utils/userFolderManager.js'

const props = defineProps({
  petId: {
    type: String,
    required: false
  },
  petName: {
    type: String,
    required: false
  }
})

// 注入Supabase客户端
const supabase = inject('supabase')

// 响应式数据
const migrationProgress = ref(0)
const migrationStatus = ref('')
const migrationMessage = ref('准备就绪')
const isMigrating = ref(false)
const migrationLogs = ref([])
const migrationStats = ref(null)
const currentPhase = ref(0) // 当前迁移阶段 0-4
const phaseData = ref({}) // 存储各阶段的数据

// 文档记录相关
const documentRecords = ref([])
const loadingRecords = ref(false)
const loadingDocumentLink = ref(null)

// 存储服务
const binfenStorage = ref(null)
const migrationFacade = ref(null) // 新增：统一存储门面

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
    return '迁移中'
  }
  switch (migrationStatus.value) {
    case 'success': return '迁移完成'
    case 'exception': return '迁移失败'
    default: return '待开始'
  }
})

// 添加日志
const addLog = (message, type = 'info') => {
  const log = {
    time: new Date().toLocaleTimeString(),
    message,
    type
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

// 初始化存储服务（使用统一接口）
const initStorageService = () => {
  try {
    // 检查配置完整性（使用统一配置读取器）
    if (!isBinfenConfigured()) {
      throw new Error('缤纷云S3配置不完整')
    }

    // 创建统一存储门面
    migrationFacade.value = new MigrationStorageFacade()

    // 保持向后兼容：仍然创建原有的存储实例
    const settings = getSettings()
    const binfenS3Config = settings.storage?.binfenS3
    binfenStorage.value = new BinfenCloudS3Storage(binfenS3Config)

    addLog('存储服务初始化成功（使用统一接口）', 'success')
    return true
  } catch (error) {
    addLog(`存储服务初始化失败: ${error.message}`, 'error')
    return false
  }
}

// 格式化文件大小
const formatFileSize = (bytes) => {
  if (bytes === 0) return '0 B'
  const k = 1024
  const sizes = ['B', 'KB', 'MB', 'GB']
  const i = Math.floor(Math.log(bytes) / Math.log(k))
  return parseFloat((bytes / Math.pow(k, i)).toFixed(2)) + ' ' + sizes[i]
}

// 格式化日期
const formatDate = (dateString) => {
  if (!dateString) return '-'
  return new Date(dateString).toLocaleDateString()
}

// 格式化日期时间
const formatDateTime = (dateString) => {
  if (!dateString) return '-'
  return new Date(dateString).toLocaleString()
}

// 获取存储状态类型
const getStorageStatusType = (document) => {
  if (!document.storage_path) return 'warning'

  // 检查是否是正确的缤纷云路径格式：用户邮箱/宠物名称/documents/文件名
  if (document.storage_path.includes('/documents/') &&
      document.storage_path.includes('@') &&
      !document.storage_path.startsWith('documents/')) {
    return 'success' // 正确的缤纷云路径
  }

  // 检查是否是错误的缤纷云路径格式：documents/用户邮箱/宠物名称/文件名
  if (document.storage_path.startsWith('documents/')) {
    return 'warning' // 错误的缤纷云路径，需要重新迁移
  }

  // 检查是否是虚拟路径
  if (document.storage_path.includes('@') && document.storage_path.includes('ai-reports/')) {
    return 'warning' // 虚拟路径，需要迁移
  }

  return 'info' // Supabase或其他
}

// 获取存储状态文本
const getStorageStatusText = (document) => {
  if (!document.storage_path) return '未迁移'

  // 检查是否是正确的缤纷云路径格式
  if (document.storage_path.includes('/documents/') &&
      document.storage_path.includes('@') &&
      !document.storage_path.startsWith('documents/')) {
    return '缤纷云✓'
  }

  // 检查是否是错误的缤纷云路径格式
  if (document.storage_path.startsWith('documents/')) {
    return '缤纷云(路径错误)'
  }

  // 检查是否是虚拟路径
  if (document.storage_path.includes('@') && document.storage_path.includes('ai-reports/')) {
    return '虚拟路径'
  }

  return 'Supabase'
}

// 阶段1: 扫描文档
const startPhase1 = async () => {
  try {
    await ElMessageBox.confirm(
      '阶段1将扫描数据库中的AI分析报告，识别需要迁移的文档。确定要继续吗？',
      '确认开始阶段1',
      {
        type: 'warning',
        confirmButtonText: '开始扫描',
        cancelButtonText: '取消'
      }
    )

    isMigrating.value = true
    migrationStatus.value = ''
    migrationMessage.value = '正在扫描文档...'
    addLog('开始阶段1: 文档扫描', 'info')

    // 获取AI分析报告列表
    let query = supabase.from('ai_analysis_reports').select('*')
    if (props.petId) {
      query = query.eq('pet_id', props.petId)
    }
    const { data: reports, error } = await query

    if (error) throw error

    addLog(`找到 ${reports.length} 个AI分析报告`, 'info')

    // 过滤需要迁移的文档（Supabase存储或虚拟路径）
    const documentsToMigrate = []
    for (const report of reports) {
      // 添加详细的调试信息
      addLog(`检查文档: ${report.pet_name} - ${report.report_date}`, 'info')
      addLog(`  存储路径: ${report.storage_path || '无'}`, 'info')
      addLog(`  迁移状态: ${report.migration_status || '无'}`, 'info')
      addLog(`  有内容: ${report.analysis_content ? '是' : '否'}`, 'info')

      // 检查是否需要迁移
      const hasContent = !!report.analysis_content
      const hasNoStoragePath = !report.storage_path
      const hasVirtualPath = report.storage_path && report.storage_path.includes('@') && report.storage_path.includes('ai-reports/')
      const hasWrongBinfenPath = report.storage_path && report.storage_path.startsWith('documents/') // 错误的缤纷云路径格式
      const hasCorrectBinfenPath = report.storage_path && report.storage_path.includes('/documents/') && report.storage_path.includes('@') && !report.storage_path.startsWith('documents/')
      const notCompleted = report.migration_status !== 'completed'

      const needsMigration = hasContent && (
        hasNoStoragePath ||
        hasVirtualPath ||
        hasWrongBinfenPath ||
        notCompleted
      ) && !hasCorrectBinfenPath // 如果已经是正确的缤纷云路径，就不需要迁移

      addLog(`  需要迁移: ${needsMigration ? '是' : '否'}`, needsMigration ? 'success' : 'info')

      if (needsMigration) {
        documentsToMigrate.push(report)
        const pathInfo = report.storage_path ? `(当前路径: ${report.storage_path})` : '(无存储路径)'
        addLog(`✓ 发现需要迁移的文档: ${report.pet_name} - ${report.report_date} ${pathInfo}`, 'success')
      }
    }

    // 保存阶段1数据
    phaseData.value.phase1 = {
      allReports: reports,
      documentsToMigrate: documentsToMigrate
    }

    currentPhase.value = 1
    migrationProgress.value = 100
    migrationMessage.value = `扫描完成，发现 ${documentsToMigrate.length} 个需要迁移的文档`
    addLog(`阶段1完成: 发现 ${documentsToMigrate.length} 个需要迁移的文档`, 'success')

    // 更新统计信息
    migrationStats.value = {
      total: documentsToMigrate.length,
      completed: 0,
      failed: 0,
      totalSize: documentsToMigrate.reduce((sum, doc) => sum + (doc.analysis_content?.length || 0), 0)
    }

  } catch (error) {
    console.error('阶段1失败:', error)
    addLog(`阶段1失败: ${error.message}`, 'error')
    migrationStatus.value = 'exception'
    ElMessage.error('文档扫描失败: ' + error.message)
  } finally {
    isMigrating.value = false
  }
}

// 强制迁移所有文档（阶段1变体）
const forceStartPhase1 = async () => {
  try {
    await ElMessageBox.confirm(
      '此操作将强制迁移所有AI分析报告，不管当前迁移状态如何。确定要继续吗？',
      '确认强制迁移',
      {
        type: 'error',
        confirmButtonText: '强制迁移',
        cancelButtonText: '取消'
      }
    )

    isMigrating.value = true
    migrationStatus.value = ''
    migrationMessage.value = '正在扫描所有文档...'
    addLog('开始强制迁移: 扫描所有文档', 'warning')

    // 获取AI分析报告列表
    let query = supabase.from('ai_analysis_reports').select('*')
    if (props.petId) {
      query = query.eq('pet_id', props.petId)
    }
    const { data: reports, error } = await query

    if (error) throw error

    addLog(`找到 ${reports.length} 个AI分析报告`, 'info')

    // 强制迁移所有有内容的文档
    const documentsToMigrate = reports.filter(report => report.analysis_content)

    for (const report of documentsToMigrate) {
      const pathInfo = report.storage_path ? `(当前路径: ${report.storage_path})` : '(无存储路径)'
      addLog(`✓ 强制迁移文档: ${report.pet_name} - ${report.report_date} ${pathInfo}`, 'warning')
    }

    // 保存阶段1数据
    phaseData.value.phase1 = {
      allReports: reports,
      documentsToMigrate: documentsToMigrate
    }

    currentPhase.value = 1
    migrationProgress.value = 100
    migrationMessage.value = `强制扫描完成，将迁移 ${documentsToMigrate.length} 个文档`
    addLog(`强制扫描完成: 将迁移 ${documentsToMigrate.length} 个文档`, 'warning')

    // 更新统计信息
    migrationStats.value = {
      total: documentsToMigrate.length,
      completed: 0,
      failed: 0,
      totalSize: documentsToMigrate.reduce((sum, doc) => sum + (doc.analysis_content?.length || 0), 0)
    }

  } catch (error) {
    console.error('强制扫描失败:', error)
    addLog(`强制扫描失败: ${error.message}`, 'error')
    migrationStatus.value = 'exception'
    ElMessage.error('强制扫描失败: ' + error.message)
  } finally {
    isMigrating.value = false
  }
}

// 阶段2: 数据下载
const startPhase2 = async () => {
  try {
    if (!phaseData.value.phase1) {
      ElMessage.error('请先完成阶段1')
      return
    }

    await ElMessageBox.confirm(
      '阶段2将下载文档数据并进行验证。确定要继续吗？',
      '确认开始阶段2',
      {
        type: 'warning',
        confirmButtonText: '开始下载',
        cancelButtonText: '取消'
      }
    )

    isMigrating.value = true
    migrationStatus.value = ''
    migrationMessage.value = '正在下载文档数据...'
    addLog('开始阶段2: 数据下载', 'info')

    const documentsToMigrate = phaseData.value.phase1.documentsToMigrate
    const downloadedDocuments = []

    for (let i = 0; i < documentsToMigrate.length; i++) {
      const document = documentsToMigrate[i]
      try {
        addLog(`正在处理: ${document.pet_name} - ${document.report_date}`, 'info')

        // 文档数据已经在数据库中，直接标记为已下载
        downloadedDocuments.push({
          ...document,
          downloaded: true,
          fileContent: document.analysis_content,
          fileSize: document.analysis_content?.length || 0
        })

        // 更新进度
        migrationProgress.value = Math.round(((i + 1) / documentsToMigrate.length) * 100)
        migrationMessage.value = `已处理 ${i + 1}/${documentsToMigrate.length} 个文档`

      } catch (error) {
        addLog(`处理失败: ${document.pet_name} - ${error.message}`, 'error')
        downloadedDocuments.push({
          ...document,
          downloaded: false,
          error: error.message
        })
      }
    }

    // 保存阶段2数据
    phaseData.value.phase2 = {
      downloadedDocuments: downloadedDocuments
    }

    currentPhase.value = 2
    migrationProgress.value = 100
    migrationMessage.value = `数据下载完成，成功处理 ${downloadedDocuments.filter(d => d.downloaded).length} 个文档`
    addLog(`阶段2完成: 成功处理 ${downloadedDocuments.filter(d => d.downloaded).length} 个文档`, 'success')

  } catch (error) {
    console.error('阶段2失败:', error)
    addLog(`阶段2失败: ${error.message}`, 'error')
    migrationStatus.value = 'exception'
    ElMessage.error('数据下载失败: ' + error.message)
  } finally {
    isMigrating.value = false
  }
}

// 阶段3: 缤纷云上传
const startPhase3 = async () => {
  try {
    if (!phaseData.value.phase2) {
      ElMessage.error('请先完成阶段2')
      return
    }

    // 初始化存储服务
    if (!initStorageService()) {
      ElMessage.error('缤纷云S3存储服务初始化失败，请检查配置')
      return
    }

    await ElMessageBox.confirm(
      '阶段3将把文档上传到缤纷云S3存储。确定要继续吗？',
      '确认开始阶段3',
      {
        type: 'warning',
        confirmButtonText: '开始上传',
        cancelButtonText: '取消'
      }
    )

    isMigrating.value = true
    migrationStatus.value = ''
    migrationMessage.value = '正在上传到缤纷云...'
    addLog('开始阶段3: 缤纷云上传', 'info')

    const downloadedDocuments = phaseData.value.phase2.downloadedDocuments.filter(d => d.downloaded)
    const uploadResults = []

    // 获取用户邮箱用于路径生成
    const { data: { user } } = await supabase.auth.getUser()
    const userEmail = user?.email || 'unknown@example.com'

    addLog(`当前用户邮箱: ${userEmail}`, 'info')
    addLog(`用户文件夹管理器状态: ${userFolderManager ? (userFolderManager.isEnabled() ? '已启用' : '未启用') : '未初始化'}`, 'info')

    for (let i = 0; i < downloadedDocuments.length; i++) {
      const document = downloadedDocuments[i]
      try {
        addLog(`正在上传: ${document.pet_name} - ${document.report_date}`, 'info')

        // 生成文件名和路径 - 参考照片迁移的路径结构
        const fileName = `report_${document.report_date || 'unknown'}_${document.pet_name || 'unknown'}_${document.id}.md`

        // 强制使用正确的路径格式：用户邮箱/宠物名称/documents/文件名
        const petName = document.pet_name || 'unknown'
        let s3Key = `${userEmail}/${petName}/documents/${fileName}`

        addLog(`强制使用正确路径格式: ${s3Key}`, 'info')

        // 对路径中的目录部分进行编码，保留原始文件名
        const pathParts = s3Key.split('/')
        const encodedParts = pathParts.map((part, index) => {
          // 最后一个部分是文件名，保留原始文件名
          if (index === pathParts.length - 1) {
            return part
          }
          // 其他部分是目录名，需要编码中文字符
          return encodeURIComponent(part)
        })
        s3Key = encodedParts.join('/')

        addLog(`编码后的S3路径: ${s3Key}`, 'info')

        // 创建文件内容
        const fileContent = new Blob([document.fileContent], { type: 'text/markdown' })

        // 使用统一存储门面进行上传（带重试机制）
        const uploadResult = await tryWithRetry(
          () => migrationFacade.value.upload(fileContent, s3Key),
          {
            retries: 2, // 最多重试2次
            baseDelay: 1000,
            retryOn: shouldRetryError
          }
        )

        if (!uploadResult.success) {
          throw new Error(`[${uploadResult.errorCode}] ${uploadResult.message}`)
        }

        // 获取访问URL（使用统一接口）
        const urlResult = await migrationFacade.value.getUrl(uploadResult.data.key)
        const newUrl = urlResult.success ? urlResult.data.url : `${getSettings().storage.binfenS3.endpoint}/${getSettings().storage.binfenS3.bucket}/${s3Key}`

        uploadResults.push({
          ...document,
          uploaded: true,
          newUrl: newUrl,
          newPath: uploadResult.data.key, // 使用统一返回结构
          etag: uploadResult.meta?.etag || null,
          strategy: uploadResult.meta?.strategy || 'unknown'
        })

        addLog(`上传成功: ${s3Key}`, 'success')

        // 更新进度
        migrationProgress.value = Math.round(((i + 1) / downloadedDocuments.length) * 100)
        migrationMessage.value = `已上传 ${i + 1}/${downloadedDocuments.length} 个文档`

      } catch (error) {
        const errorReport = createErrorReport(error, `上传文档: ${document.pet_name}`)
        addLog(errorReport.logMessage, 'error')
        uploadResults.push({
          ...document,
          uploaded: false,
          error: errorReport.userMessage
        })
      }
    }

    // 保存阶段3数据
    phaseData.value.phase3 = {
      uploadResults: uploadResults
    }

    currentPhase.value = 3
    migrationProgress.value = 100
    migrationMessage.value = `上传完成，成功上传 ${uploadResults.filter(r => r.uploaded).length} 个文档`
    addLog(`阶段3完成: 成功上传 ${uploadResults.filter(r => r.uploaded).length} 个文档`, 'success')

  } catch (error) {
    console.error('阶段3失败:', error)
    addLog(`阶段3失败: ${error.message}`, 'error')
    migrationStatus.value = 'exception'
    ElMessage.error('缤纷云上传失败: ' + error.message)
  } finally {
    isMigrating.value = false
  }
}

// 阶段4: 数据库更新
const startPhase4 = async () => {
  try {
    if (!phaseData.value.phase3) {
      ElMessage.error('请先完成阶段3')
      return
    }

    await ElMessageBox.confirm(
      '阶段4将更新数据库中的文档存储路径。确定要继续吗？',
      '确认开始阶段4',
      {
        type: 'warning',
        confirmButtonText: '开始更新',
        cancelButtonText: '取消'
      }
    )

    isMigrating.value = true
    migrationStatus.value = ''
    migrationMessage.value = '正在更新数据库...'
    addLog('开始阶段4: 数据库更新', 'info')

    const uploadedDocuments = phaseData.value.phase3.uploadResults.filter(r => r.uploaded)
    const updateResults = []

    for (let i = 0; i < uploadedDocuments.length; i++) {
      const document = uploadedDocuments[i]
      try {
        addLog(`正在更新数据库: ${document.pet_name} - ${document.report_date}`, 'info')

        const { error } = await supabase
          .from('ai_analysis_reports')
          .update({
            storage_path: document.newPath, // 使用真实的缤纷云S3路径
            storage_type: 'binfen',
            migration_status: 'completed',
            migrated_at: new Date().toISOString()
          })
          .eq('id', document.id)

        if (error) throw error

        updateResults.push({
          ...document,
          updated: true
        })

        addLog(`数据库更新成功: ${document.newPath}`, 'success')

        // 更新进度
        migrationProgress.value = Math.round(((i + 1) / uploadedDocuments.length) * 100)
        migrationMessage.value = `已更新 ${i + 1}/${uploadedDocuments.length} 条记录`

      } catch (error) {
        addLog(`数据库更新失败: ${document.pet_name} - ${error.message}`, 'error')
        updateResults.push({
          ...document,
          updated: false,
          error: error.message
        })
      }
    }

    // 保存阶段4数据
    phaseData.value.phase4 = {
      updateResults: updateResults
    }

    currentPhase.value = 4
    migrationProgress.value = 100
    migrationStatus.value = 'success'
    migrationMessage.value = `迁移完成！成功更新 ${updateResults.filter(r => r.updated).length} 条记录`
    addLog(`阶段4完成: 成功更新 ${updateResults.filter(r => r.updated).length} 条记录`, 'success')

    // 更新统计信息
    if (migrationStats.value) {
      migrationStats.value.completed = updateResults.filter(r => r.updated).length
      migrationStats.value.failed = updateResults.length - migrationStats.value.completed
    }

    // 刷新文档记录
    await loadDocumentRecords()

  } catch (error) {
    console.error('阶段4失败:', error)
    addLog(`阶段4失败: ${error.message}`, 'error')
    migrationStatus.value = 'exception'
    ElMessage.error('数据库更新失败: ' + error.message)
  } finally {
    isMigrating.value = false
  }
}

// 重置迁移
const resetMigration = () => {
  currentPhase.value = 0
  migrationProgress.value = 0
  migrationStatus.value = ''
  migrationMessage.value = '准备就绪'
  phaseData.value = {}
  migrationStats.value = null
  addLog('迁移已重置', 'info')
}

// 加载文档记录
const loadDocumentRecords = async () => {
  try {
    loadingRecords.value = true

    // 获取AI分析报告列表
    let query = supabase.from('ai_analysis_reports').select('*').order('created_at', { ascending: false })
    if (props.petId) {
      query = query.eq('pet_id', props.petId)
    }
    const { data: reports, error } = await query

    if (error) {
      throw error
    }

    documentRecords.value = reports || []
    addLog(`加载了 ${reports?.length || 0} 条AI分析报告`, 'info')

  } catch (error) {
    console.error('加载文档记录失败:', error)
    addLog('加载文档记录失败: ' + error.message, 'error')
  } finally {
    loadingRecords.value = false
  }
}

// 预览文档
const previewDocument = (document) => {
  ElMessageBox.alert(
    document.analysis_content || '无内容',
    `AI分析报告 - ${document.pet_name} (${formatDate(document.report_date)})`,
    {
      confirmButtonText: '关闭',
      customClass: 'document-preview-dialog'
    }
  )
}

// 打开文档链接
const openDocumentLink = async (document) => {
  if (!document.storage_path) {
    ElMessage.warning('文档尚未迁移，无法获取链接')
    return
  }

  try {
    loadingDocumentLink.value = document.id
    addLog(`正在获取文档链接: ${document.pet_name} - ${formatDate(document.report_date)}`, 'info')

    let documentUrl = null

    // 检查是否是缤纷云S3存储路径（包括正确和错误的格式）
    const isBinfenPath = document.storage_path.startsWith('documents/') ||
                        (document.storage_path.includes('/documents/') && document.storage_path.includes('@'))

    if (isBinfenPath) {
      // 缤纷云S3存储路径
      if (!migrationFacade.value) {
        if (!initStorageService()) {
          throw new Error('存储服务初始化失败')
        }
      }

      // 使用统一存储门面获取下载URL
      const urlResult = await migrationFacade.value.getUrl(document.storage_path)
      if (urlResult.success) {
        documentUrl = urlResult.data.url
        addLog(`获取缤纷云文档链接成功`, 'success')
      } else {
        const errorReport = createErrorReport(`[${urlResult.errorCode}] ${urlResult.message}`, '获取文档链接')
        throw new Error(errorReport.logMessage)
      }
    } else {
      // Supabase存储路径或虚拟路径
      const { data, error } = await supabase.storage
        .from('pet-media')
        .createSignedUrl(document.storage_path, 3600) // 1小时有效期

      if (error) {
        throw new Error(`获取Supabase链接失败: ${error.message}`)
      }

      documentUrl = data.signedUrl
      addLog(`获取Supabase文档链接成功`, 'success')
    }

    if (documentUrl) {
      // 在新窗口中打开文档链接
      window.open(documentUrl, '_blank')
      ElMessage.success('文档链接已在新窗口中打开')
    } else {
      throw new Error('无法获取有效的文档链接')
    }

  } catch (error) {
    console.error('获取文档链接失败:', error)
    addLog(`获取文档链接失败: ${error.message}`, 'error')
    ElMessage.error(`获取文档链接失败: ${error.message}`)
  } finally {
    loadingDocumentLink.value = null
  }
}

// 组件挂载时初始化
onMounted(() => {
  loadDocumentRecords()
})
</script>

<style scoped>
.document-migration-panel {
  margin-bottom: 20px;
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
  text-align: center;
  margin-top: 10px;
  color: #666;
}

.migration-phases {
  margin-bottom: 20px;
}

.migration-controls {
  display: flex;
  gap: 10px;
  margin-bottom: 20px;
  flex-wrap: wrap;
}

.migration-stats {
  margin-bottom: 20px;
  padding: 20px;
  background-color: #f5f5f5;
  border-radius: 8px;
}

.storage-status-section {
  margin-bottom: 20px;
}

.info-item {
  display: flex;
  align-items: center;
  gap: 8px;
}

.label {
  font-weight: 500;
  color: #666;
}

.value {
  font-weight: 600;
  color: #333;
}

.storage-path {
  font-family: 'Courier New', monospace;
  font-size: 12px;
  color: #666;
  word-break: break-all;
  background-color: #f5f5f5;
  padding: 2px 4px;
  border-radius: 3px;
}

.text-gray {
  color: #999;
}

.no-records {
  padding: 20px;
  text-align: center;
}

.migration-logs {
  margin-top: 20px;
}

.logs-container {
  max-height: 300px;
  overflow-y: auto;
  background-color: #f8f9fa;
  border-radius: 4px;
  padding: 10px;
}

.log-item {
  display: flex;
  gap: 10px;
  margin-bottom: 5px;
  font-size: 12px;
  line-height: 1.4;
}

.log-time {
  color: #666;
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

/* 文档预览对话框样式 */
:deep(.document-preview-dialog) {
  width: 80%;
  max-width: 800px;
}

:deep(.document-preview-dialog .el-message-box__content) {
  max-height: 500px;
  overflow-y: auto;
  white-space: pre-wrap;
  font-family: 'Courier New', monospace;
  font-size: 14px;
  line-height: 1.6;
  text-align: left;
}
</style>
