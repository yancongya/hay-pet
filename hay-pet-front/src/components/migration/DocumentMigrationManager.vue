<template>
  <div class="migration-panel">
    <el-card>
      <template #header>
        <div class="card-header">
          <span>📄 文档迁移工具</span>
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
          <el-step title="文档扫描" description="扫描并分析文档数据" />
          <el-step title="数据备份" description="备份原始文档数据" />
          <el-step title="云端迁移" description="迁移到Supabase存储桶" />
          <el-step title="完整性验证" description="验证迁移结果" />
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
          阶段2: 备份数据
        </el-button>
        
        <el-button 
          type="primary" 
          @click="startPhase3"
          :disabled="isMigrating || currentPhase !== 2"
          :loading="isMigrating && currentPhase === 2"
        >
          阶段3: 云端迁移
        </el-button>
        
        <el-button 
          type="primary" 
          @click="startPhase4"
          :disabled="isMigrating || currentPhase !== 3"
          :loading="isMigrating && currentPhase === 3"
        >
          阶段4: 验证完整性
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
          @click="resetMigration"
          :disabled="isMigrating"
          type="warning"
        >
          重置迁移
        </el-button>

        <el-button
          @click="forceUpdateMigrationStatus"
          :disabled="isMigrating || updatingMigrationStatus"
          :loading="updatingMigrationStatus"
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
            <el-statistic :title="`总大小 (${formatFileSize(migrationStats.totalSize)})`" :value="migrationStats.totalSize || 0" />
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
              <el-table-column label="内容长度" width="100">
                <template #default="scope">
                  {{ scope.row.analysis_content ? scope.row.analysis_content.length : 0 }} 字符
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
              <el-table-column label="文档链接" width="120">
                <template #default="scope">
                  <el-button
                    v-if="scope.row.storage_path"
                    type="success"
                    size="small"
                    @click="openDocumentLink(scope.row)"
                    :loading="loadingDocumentLink === scope.row.id"
                  >
                    打开链接
                  </el-button>
                  <span v-else class="text-gray">-</span>
                </template>
              </el-table-column>
              <el-table-column label="操作" width="120">
                <template #default="scope">
                  <el-button
                    type="primary"
                    size="small"
                    @click="previewDocument(scope.row)"
                  >
                    预览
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
      
      <!-- 文档迁移功能总结 -->
      <div class="migration-summary-section">
        <h4>📋 文档迁移功能总结</h4>
        <el-collapse v-model="activeSections">
          <!-- 核心迁移方法 -->
          <el-collapse-item title="🔧 核心迁移方法" name="core-methods">
            <div class="method-item">
              <h5>migrateDocuments()</h5>
              <p><strong>功能：</strong>批量文档迁移的主控制方法</p>
              <p><strong>主要流程：</strong></p>
              <ol>
                <li>扫描AI分析报告文档</li>
                <li>备份原始数据到本地</li>
                <li>上传到Supabase存储桶</li>
                <li>更新数据库记录</li>
                <li>验证迁移完整性</li>
              </ol>
            </div>
            
            <div class="method-item">
              <h5>migrateSingleDocument(documentId)</h5>
              <p><strong>功能：</strong>单个文档迁移的核心方法</p>
              <p><strong>参数：</strong></p>
              <ul>
                <li>documentId: 文档ID（AI分析报告ID）</li>
              </ul>
              <p><strong>主要流程：</strong></p>
              <ol>
                <li>获取文档内容和元数据</li>
                <li>生成标准化文件名</li>
                <li>上传到Supabase存储桶</li>
                <li>更新数据库存储路径</li>
                <li>验证上传结果</li>
              </ol>
            </div>
          </el-collapse-item>
          
          <!-- 存储策略 -->
          <el-collapse-item title="💾 存储策略" name="storage-strategy">
            <div class="method-item">
              <h5>存储桶结构</h5>
              <p><strong>目标存储：</strong>缤纷云S3存储 / Supabase Storage</p>
               <p><strong>存储路径：</strong>documents文件夹 / 存储桶</p>
               <p><strong>路径格式：</strong>用户邮箱/ai-reports/文件名</p>
              <ul>
                <li><strong>AI分析报告：</strong>user@email.com/ai-reports/report_YYYY-MM-DD_petname.md</li>
                <li><strong>医疗记录：</strong>user@email.com/medical-records/record_YYYY-MM-DD_petname.md</li>
                <li><strong>其他文档：</strong>user@email.com/documents/document_name.ext</li>
              </ul>
            </div>
            
            <div class="method-item">
              <h5>数据库更新</h5>
              <p><strong>目标表：</strong>ai_analysis_reports</p>
              <p><strong>新增字段：</strong></p>
              <ul>
                <li><strong>storage_type：</strong>存储类型（'supabase'）</li>
                <li><strong>storage_path：</strong>存储路径</li>
                <li><strong>migration_status：</strong>迁移状态</li>
                <li><strong>migrated_at：</strong>迁移时间</li>
              </ul>
            </div>
          </el-collapse-item>
          
          <!-- 错误处理 -->
          <el-collapse-item title="⚠️ 错误处理" name="error-handling">
            <div class="method-item">
              <h5>迁移验证</h5>
              <ul>
                <li><strong>内容完整性：</strong>验证文档内容是否完整</li>
                <li><strong>元数据一致性：</strong>验证元数据是否正确</li>
                <li><strong>存储路径验证：</strong>验证存储路径是否有效</li>
                <li><strong>权限检查：</strong>验证存储桶访问权限</li>
              </ul>
            </div>
            
            <div class="method-item">
              <h5>错误分类处理</h5>
              <ul>
                <li><strong>网络错误：</strong>自动重试机制</li>
                <li><strong>权限错误：</strong>提示检查配置</li>
                <li><strong>存储空间不足：</strong>提示清理空间</li>
                <li><strong>数据损坏：</strong>从备份恢复</li>
              </ul>
            </div>
          </el-collapse-item>
          
          <!-- 性能优化 -->
          <el-collapse-item title="🚀 性能优化" name="performance">
            <div class="method-item">
              <h5>迁移优化</h5>
              <ul>
                <li><strong>批量处理：</strong>支持批量文档迁移</li>
                <li><strong>进度跟踪：</strong>实时显示迁移进度</li>
                <li><strong>断点续传：</strong>支持中断后继续迁移</li>
                <li><strong>并发控制：</strong>限制并发数量避免过载</li>
              </ul>
            </div>
            
            <div class="method-item">
              <h5>用户体验</h5>
              <ul>
                <li><strong>阶段化迁移：</strong>分阶段执行，可控制进度</li>
                <li><strong>详细日志：</strong>记录详细的迁移过程</li>
                <li><strong>回滚支持：</strong>支持迁移失败后回滚</li>
                <li><strong>状态持久化：</strong>迁移状态本地保存</li>
              </ul>
            </div>
          </el-collapse-item>
        </el-collapse>
      </div>
      
      <!-- 迁移日志 -->
      <div class="migration-log">
        <h4>迁移日志</h4>
        <el-scrollbar height="300px">
          <div 
            v-for="log in migrationLogs" 
            :key="log.id"
            :class="['log-item', log.level]"
          >
            <span class="timestamp">{{ log.timestamp }}</span>
            <span class="message">{{ log.message }}</span>
          </div>
        </el-scrollbar>
      </div>
    </el-card>
  </div>
</template>

<script setup>
import { ref, computed, inject, onMounted } from 'vue'
import { ElMessage, ElMessageBox } from 'element-plus'
import { DocumentMigrationService } from '@/services/migration/DocumentMigrationService.js'
import { BinfenCloudS3Storage } from '@/services/storage/BinfenCloudS3Storage.js'
import { getSettings } from '@/utils/settings.js'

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

const emit = defineEmits(['migration-complete', 'migration-error'])

const supabase = inject('supabase')

// 迁移状态
const migrationProgress = ref(0)
const migrationStatus = ref('normal')
const migrationMessage = ref('准备就绪')
const isMigrating = ref(false)
const isPaused = ref(false)
const migrationLogs = ref([])
const migrationStats = ref(null)
const migrationService = ref(null)
const currentPhase = ref(0) // 当前迁移阶段 0-4
const phaseData = ref({}) // 存储各阶段的数据
const activeSections = ref(['core-methods']) // 默认展开核心方法部分

// 文档记录相关
const documentRecords = ref([])
const loadingRecords = ref(false)
const currentStorageType = ref('supabase') // 当前存储类型
const loadingDocumentLink = ref(null) // 正在加载链接的文档ID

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

// 初始化
onMounted(async () => {
  const settings = getSettings()
  
  // 初始化缤纷云存储（如果配置了）
  let binfenStorage = null
  const binfenS3Config = settings.storage?.binfenS3
  
  if (binfenS3Config && binfenS3Config.accessKeyId && binfenS3Config.secretAccessKey && binfenS3Config.endpoint && binfenS3Config.bucket) {
    try {
      binfenStorage = new BinfenCloudS3Storage({
        accessKeyId: binfenS3Config.accessKeyId,
        secretAccessKey: binfenS3Config.secretAccessKey,
        endpoint: binfenS3Config.endpoint,
        bucket: binfenS3Config.bucket,
        region: binfenS3Config.region || 'us-east-1'
      })
      addLog('缤纷云存储初始化成功', 'success')
    } catch (error) {
      addLog('缤纷云存储初始化失败: ' + error.message, 'error')
    }
  }
  
  // 初始化迁移服务
  migrationService.value = new DocumentMigrationService(supabase, binfenStorage)
  
  // 检查Supabase配置
  if (supabase) {
    addLog('Supabase客户端初始化成功', 'success')
  } else {
    addLog('Supabase配置缺失，请检查配置', 'warning')
  }
  
  // 检查缤纷云存储配置
  if (binfenS3Config && binfenS3Config.accessKeyId && binfenS3Config.secretAccessKey && binfenS3Config.endpoint && binfenS3Config.bucket) {
    addLog('缤纷云存储配置已启用', 'success')
  } else {
    addLog('缤纷云存储配置未启用，将使用Supabase存储', 'info')
  }
  
  await loadMigrationStats()
  await loadDocumentRecords()
})

// 加载迁移统计
const loadMigrationStats = async () => {
  try {
    // 获取AI分析报告统计
    let query = supabase.from('ai_analysis_reports').select('*', { count: 'exact' })
    if (props.petId) {
      query = query.eq('pet_id', props.petId)
    }
    const { data: reports, count, error } = await query
    
    if (error) throw error
    
    // 计算统计信息
    const total = count || 0
    const completed = reports?.filter(r => r.migration_status === 'completed').length || 0
    const failed = reports?.filter(r => r.migration_status === 'failed').length || 0
    const totalSize = reports?.reduce((sum, r) => sum + (r.analysis_content?.length || 0), 0) || 0
    
    migrationStats.value = {
      total,
      completed,
      failed,
      totalSize
    }
  } catch (error) {
    console.error('加载迁移统计失败:', error)
    addLog('加载迁移统计失败: ' + error.message, 'error')
  }
}

// 阶段1: 文档扫描
const startPhase1 = async () => {
  try {
    await ElMessageBox.confirm(
      '阶段1将扫描所有AI分析报告文档并进行分析，确定要继续吗？',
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
    
    addLog(`找到 ${reports.length} 个文档需要处理`, 'info')
    
    // 分析文档
    const documentsToMigrate = []
    for (let i = 0; i < reports.length; i++) {
      const report = reports[i]
      const progress = Math.round(((i + 1) / reports.length) * 100)
      migrationProgress.value = progress
      migrationMessage.value = `正在分析: ${report.pet_name || '未知宠物'} 的报告 (${i + 1}/${reports.length})`
      
      // 检查是否需要迁移
      const needsMigration = report.analysis_content && (
        !report.storage_path || // 没有存储路径
        report.storage_path.includes('@') || // 虚拟路径格式（包含邮箱）
        report.storage_path.includes('ai-reports/') || // 旧的虚拟路径格式
        report.migration_status !== 'completed' // 迁移状态不是已完成
      )

      if (needsMigration) {
        documentsToMigrate.push(report)
        const pathInfo = report.storage_path ? `(当前路径: ${report.storage_path})` : '(无存储路径)'
        addLog(`发现需要迁移的文档: ${report.pet_name} - ${report.report_date} ${pathInfo}`, 'info')
      }
      
      // 模拟处理时间
      await new Promise(resolve => setTimeout(resolve, 100))
    }
    
    phaseData.value.documentsToMigrate = documentsToMigrate
    currentPhase.value = 1
    migrationProgress.value = 100
    migrationMessage.value = `扫描完成，发现 ${documentsToMigrate.length} 个文档需要迁移`
    addLog(`阶段1完成: 发现 ${documentsToMigrate.length} 个文档需要迁移`, 'success')
    
  } catch (error) {
    console.error('阶段1失败:', error)
    addLog('阶段1失败: ' + error.message, 'error')
    migrationStatus.value = 'exception'
    migrationMessage.value = '扫描失败'
  } finally {
    isMigrating.value = false
  }
}

// 阶段2: 数据备份
const startPhase2 = async () => {
  try {
    await ElMessageBox.confirm(
      '阶段2将备份所有文档数据到本地，确定要继续吗？',
      '确认开始阶段2',
      {
        type: 'warning',
        confirmButtonText: '开始备份',
        cancelButtonText: '取消'
      }
    )
    
    isMigrating.value = true
    migrationStatus.value = ''
    migrationMessage.value = '正在备份文档数据...'
    addLog('开始阶段2: 数据备份', 'info')
    
    const documentsToMigrate = phaseData.value.documentsToMigrate || []
    const backupData = []
    
    for (let i = 0; i < documentsToMigrate.length; i++) {
      const document = documentsToMigrate[i]
      const progress = Math.round(((i + 1) / documentsToMigrate.length) * 100)
      migrationProgress.value = progress
      migrationMessage.value = `正在备份: ${document.pet_name} 的报告 (${i + 1}/${documentsToMigrate.length})`
      
      // 创建备份数据
      const backup = {
        id: document.id,
        pet_id: document.pet_id,
        pet_name: document.pet_name,
        analysis_content: document.analysis_content,
        analysis_metadata: document.analysis_metadata,
        report_date: document.report_date,
        created_at: document.created_at,
        updated_at: document.updated_at
      }
      
      backupData.push(backup)
      addLog(`备份完成: ${document.pet_name} - ${document.report_date}`, 'info')
      
      // 模拟处理时间
      await new Promise(resolve => setTimeout(resolve, 50))
    }
    
    // 保存备份数据到本地存储
    const backupKey = `document_migration_backup_${Date.now()}`
    localStorage.setItem(backupKey, JSON.stringify(backupData))
    phaseData.value.backupKey = backupKey
    
    currentPhase.value = 2
    migrationProgress.value = 100
    migrationMessage.value = `备份完成，共备份 ${backupData.length} 个文档`
    addLog(`阶段2完成: 备份 ${backupData.length} 个文档到本地存储`, 'success')
    
  } catch (error) {
    console.error('阶段2失败:', error)
    addLog('阶段2失败: ' + error.message, 'error')
    migrationStatus.value = 'exception'
    migrationMessage.value = '备份失败'
  } finally {
    isMigrating.value = false
  }
}

// 阶段3: 云端迁移
const startPhase3 = async () => {
  try {
    const settings = getSettings()
    const binfenS3Config = settings.storage?.binfenS3
    const hasBinfenConfig = binfenS3Config && binfenS3Config.accessKeyId && binfenS3Config.secretAccessKey && binfenS3Config.endpoint && binfenS3Config.bucket
    const storageType = hasBinfenConfig ? '缤纷云对应文件夹' : 'Supabase存储桶'
    
    await ElMessageBox.confirm(
      `阶段3将把文档迁移到${storageType}，确定要继续吗？`,
      '确认开始阶段3',
      {
        type: 'warning',
        confirmButtonText: '开始迁移',
        cancelButtonText: '取消'
      }
    )
    
    isMigrating.value = true
    migrationStatus.value = ''
    migrationMessage.value = '正在迁移到云端...'
    addLog('开始阶段3: 云端迁移', 'info')
    
    const documentsToMigrate = phaseData.value.documentsToMigrate || []
    const migratedDocuments = []
    
    for (let i = 0; i < documentsToMigrate.length; i++) {
      const document = documentsToMigrate[i]
      const progress = Math.round(((i + 1) / documentsToMigrate.length) * 100)
      migrationProgress.value = progress
      migrationMessage.value = `正在迁移: ${document.pet_name} 的报告 (${i + 1}/${documentsToMigrate.length})`
      
      try {
        // 生成文件名
        const fileName = `report_${document.report_date}_${document.pet_name}.md`
        const filePath = `ai-reports/${fileName}`
        
        // 创建文件内容
        const fileContent = new Blob([document.analysis_content], { type: 'text/markdown' })
        
        // 获取用户邮箱
        const userEmail = await migrationService.value.getUserEmail()
        
        // 使用迁移服务进行文档迁移
        const result = await migrationService.value.migrateSingleDocument(document, userEmail)

        if (!result.success) {
          throw new Error(result.error || result.message)
        }

        // 更新数据库中的存储路径
        const { error: updateError } = await supabase
          .from('ai_analysis_reports')
          .update({
            storage_path: result.storagePath, // 使用真实的存储路径
            migration_status: 'completed',
            migrated_at: new Date().toISOString()
          })
          .eq('id', document.id)

        if (updateError) {
          throw new Error(`数据库更新失败: ${updateError.message}`)
        }

        migratedDocuments.push({
           ...document,
           storage_path: result.storagePath,
           migration_status: 'completed'
         })

        addLog(`迁移成功: ${document.pet_name} - ${document.report_date}`, 'success')
        addLog(`  真实存储路径: ${result.storagePath}`, 'info')
        
      } catch (error) {
        console.error(`迁移文档失败 ${document.id}:`, error)
        addLog(`迁移失败: ${document.pet_name} - ${error.message}`, 'error')
        
        // 更新失败状态
        await supabase
          .from('ai_analysis_reports')
          .update({
            migration_status: 'failed'
          })
          .eq('id', document.id)
      }
      
      // 模拟处理时间
      await new Promise(resolve => setTimeout(resolve, 200))
    }
    
    phaseData.value.migratedDocuments = migratedDocuments
    currentPhase.value = 3
    migrationProgress.value = 100
    migrationMessage.value = `迁移完成，成功迁移 ${migratedDocuments.length} 个文档`
    addLog(`阶段3完成: 成功迁移 ${migratedDocuments.length} 个文档`, 'success')

    // 刷新文档记录以显示更新后的存储路径
    await loadDocumentRecords()
    await loadMigrationStats()
    
  } catch (error) {
    console.error('阶段3失败:', error)
    addLog('阶段3失败: ' + error.message, 'error')
    migrationStatus.value = 'exception'
    migrationMessage.value = '迁移失败'
  } finally {
    isMigrating.value = false
  }
}

// 阶段4: 完整性验证
const startPhase4 = async () => {
  try {
    await ElMessageBox.confirm(
      '阶段4将验证迁移的完整性，确定要继续吗？',
      '确认开始阶段4',
      {
        type: 'warning',
        confirmButtonText: '开始验证',
        cancelButtonText: '取消'
      }
    )
    
    isMigrating.value = true
    migrationStatus.value = ''
    migrationMessage.value = '正在验证完整性...'
    addLog('开始阶段4: 完整性验证', 'info')
    
    const migratedDocuments = phaseData.value.migratedDocuments || []
    let verifiedCount = 0
    let failedCount = 0
    
    for (let i = 0; i < migratedDocuments.length; i++) {
      const document = migratedDocuments[i]
      const progress = Math.round(((i + 1) / migratedDocuments.length) * 100)
      migrationProgress.value = progress
      migrationMessage.value = `正在验证: ${document.pet_name} 的报告 (${i + 1}/${migratedDocuments.length})`
      
      try {
        // 验证文件是否存在
        const { data: fileData, error: downloadError } = await supabase.storage
          .from('documents')
          .download(document.storage_path)
        
        if (downloadError) throw downloadError
        
        // 验证文件内容
        const fileContent = await fileData.text()
        if (fileContent === document.analysis_content) {
          verifiedCount++
          addLog(`验证成功: ${document.pet_name} - ${document.report_date}`, 'success')
        } else {
          throw new Error('文件内容不匹配')
        }
        
      } catch (error) {
        failedCount++
        console.error(`验证文档失败 ${document.id}:`, error)
        addLog(`验证失败: ${document.pet_name} - ${error.message}`, 'error')
      }
      
      // 模拟处理时间
      await new Promise(resolve => setTimeout(resolve, 100))
    }
    
    currentPhase.value = 4
    migrationProgress.value = 100
    
    if (failedCount === 0) {
      migrationStatus.value = 'success'
      migrationMessage.value = `验证完成，所有 ${verifiedCount} 个文档验证通过`
      addLog(`阶段4完成: 所有文档验证通过`, 'success')
      
      // 清理备份数据
      if (phaseData.value.backupKey) {
        localStorage.removeItem(phaseData.value.backupKey)
        addLog('清理备份数据完成', 'info')
      }
      
      // 刷新统计
      await loadMigrationStats()
      
      emit('migration-complete', {
        total: migratedDocuments.length,
        verified: verifiedCount,
        failed: failedCount
      })
      
    } else {
      migrationStatus.value = 'exception'
      migrationMessage.value = `验证完成，${verifiedCount} 个成功，${failedCount} 个失败`
      addLog(`阶段4完成: ${verifiedCount} 个成功，${failedCount} 个失败`, 'warning')
      
      emit('migration-error', {
        total: migratedDocuments.length,
        verified: verifiedCount,
        failed: failedCount
      })
    }
    
  } catch (error) {
    console.error('阶段4失败:', error)
    addLog('阶段4失败: ' + error.message, 'error')
    migrationStatus.value = 'exception'
    migrationMessage.value = '验证失败'
  } finally {
    isMigrating.value = false
  }
}

// 暂停迁移
const pauseMigration = () => {
  isPaused.value = true
  addLog('迁移已暂停', 'warning')
}

// 重置迁移
const resetMigration = async () => {
  try {
    await ElMessageBox.confirm(
      '确定要重置迁移状态吗？这将清除所有进度数据。',
      '确认重置',
      {
        type: 'warning',
        confirmButtonText: '确认重置',
        cancelButtonText: '取消'
      }
    )
    
    currentPhase.value = 0
    migrationProgress.value = 0
    migrationStatus.value = 'normal'
    migrationMessage.value = '准备就绪'
    isPaused.value = false
    phaseData.value = {}
    
    // 清理备份数据
    if (phaseData.value.backupKey) {
      localStorage.removeItem(phaseData.value.backupKey)
    }
    
    addLog('迁移状态已重置', 'info')
    
  } catch (error) {
    // 用户取消
  }
}

// 添加日志
const addLog = (message, level = 'info') => {
  const log = {
    id: Date.now() + Math.random(),
    timestamp: new Date().toLocaleTimeString(),
    message,
    level
  }
  migrationLogs.value.unshift(log)
  
  // 限制日志数量
  if (migrationLogs.value.length > 100) {
    migrationLogs.value = migrationLogs.value.slice(0, 100)
  }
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
    
    if (error) throw error
    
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

    // 检查存储路径格式，判断存储类型
    let documentUrl = null

    if (document.storage_path.startsWith('documents/')) {
      // 缤纷云S3存储路径
      if (!migrationService.value || !migrationService.value.binfenStorage) {
        throw new Error('缤纷云存储服务未初始化')
      }

      // 使用缤纷云存储服务获取下载URL
      const urlResult = await migrationService.value.binfenStorage.getDownloadUrl(document.storage_path)
      if (urlResult.success) {
        documentUrl = urlResult.downloadUrl
        addLog(`获取缤纷云文档链接成功`, 'success')
      } else {
        throw new Error(`获取缤纷云链接失败: ${urlResult.message}`)
      }
    } else {
      // Supabase存储路径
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

// 格式化日期
const formatDate = (dateString) => {
  if (!dateString) return '-'
  const date = new Date(dateString)
  return date.toLocaleDateString('zh-CN')
}

// 格式化日期时间
const formatDateTime = (dateString) => {
  if (!dateString) return '-'
  const date = new Date(dateString)
  return date.toLocaleString('zh-CN')
}



// 格式化文件大小
const formatFileSize = (bytes) => {
  if (bytes === 0) return '0 B'
  const k = 1024
  const sizes = ['B', 'KB', 'MB', 'GB']
  const i = Math.floor(Math.log(bytes) / Math.log(k))
  return parseFloat((bytes / Math.pow(k, i)).toFixed(2)) + ' ' + sizes[i]
}

// 导出方法供模板使用
defineExpose({
  startPhase3,
  startPhase4,
  previewDocument,
  openDocumentLink
})
</script>

<style scoped>
.migration-panel {
  margin: 20px 0;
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
  text-align: center;
  color: #666;
}

.migration-phases {
  margin-bottom: 20px;
}

.migration-controls {
  display: flex;
  gap: 10px;
  flex-wrap: wrap;
  margin-bottom: 20px;
}

.migration-stats {
  margin-bottom: 20px;
  padding: 16px;
  background: #f5f7fa;
  border-radius: 8px;
}

.migration-summary-section {
  margin-bottom: 20px;
}

.method-item {
  margin-bottom: 16px;
  padding: 12px;
  background: #fafafa;
  border-radius: 6px;
}

.method-item h5 {
  margin: 0 0 8px 0;
  color: #409EFF;
}

.method-item p {
  margin: 4px 0;
}

.method-item ul,
.method-item ol {
  margin: 8px 0;
  padding-left: 20px;
}

.migration-log {
  margin-top: 20px;
}

.log-item {
  display: flex;
  gap: 12px;
  padding: 8px 12px;
  margin-bottom: 4px;
  border-radius: 4px;
  font-size: 13px;
  line-height: 1.4;
}

.log-item.info {
  background: #f0f9ff;
  border-left: 3px solid #409EFF;
}

.log-item.success {
  background: #f0f9f0;
  border-left: 3px solid #67C23A;
}

.log-item.warning {
  background: #fdf6ec;
  border-left: 3px solid #E6A23C;
}

.log-item.error {
  background: #fef0f0;
  border-left: 3px solid #F56C6C;
}

.timestamp {
  color: #999;
  font-family: monospace;
  min-width: 80px;
}

.message {
  flex: 1;
}

/* 文档存储状态样式 */
.storage-status-section {
  margin-bottom: 20px;
}

.storage-status-card {
  border: 1px solid #e4e7ed;
}

.storage-info {
  margin-bottom: 16px;
  padding: 12px;
  background: #f8f9fa;
  border-radius: 6px;
}

.info-item {
  display: flex;
  align-items: center;
  gap: 8px;
}

.info-item .label {
  font-weight: 500;
  color: #606266;
}

.info-item .value {
  font-weight: 600;
  color: #409EFF;
}

.document-records {
  margin-top: 16px;
}

.storage-path {
  font-family: monospace;
  font-size: 12px;
  color: #666;
  word-break: break-all;
}

.text-gray {
  color: #999;
}

.no-records {
  padding: 20px;
  text-align: center;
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