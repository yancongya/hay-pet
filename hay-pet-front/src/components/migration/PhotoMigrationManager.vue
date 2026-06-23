<template>
  <div class="migration-panel migration-standard">
    <el-card>
      <template #header>
        <div class="card-header">
          <span>相册迁移工具</span>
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
          <el-step title="数据下载" description="下载并验证原始数据" />
          <el-step title="云端上传" description="上传到缤纷云存储" />
          <el-step title="数据库更新" description="更新URL映射" />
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
          阶段1: 下载数据
        </el-button>

        <el-button
          type="primary"
          @click="startPhase2"
          :disabled="isMigrating || currentPhase !== 1"
          :loading="isMigrating && currentPhase === 1"
        >
          阶段2: 上传云端
        </el-button>

        <el-button
          type="primary"
          @click="startPhase3"
          :disabled="isMigrating || currentPhase !== 2"
          :loading="isMigrating && currentPhase === 2"
        >
          阶段3: 更新数据库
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
      </div>

      <!-- 迁移统计 -->
      <div class="migration-stats" v-if="migrationStats">
        <el-row :gutter="20">
          <el-col :span="6">
            <el-statistic title="总照片数" :value="migrationStats.total" />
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

      <!-- 相册上传功能总结 -->
      <div class="upload-summary-section">
        <h4>📸 相册上传功能总结</h4>
        <el-collapse v-model="activeUploadSections">
          <!-- 核心上传方法 -->
          <el-collapse-item title="🔧 核心上传方法" name="core-methods">
            <div class="method-item">
              <h5>uploadSingleFile(fileItem, fileInfo, index)</h5>
              <p><strong>功能：</strong>单个文件上传的核心方法</p>
              <p><strong>参数：</strong></p>
              <ul>
                <li>fileItem: 文件对象（包含raw文件和uid）</li>
                <li>fileInfo: 文件信息（包含EXIF数据、拍摄时间等）</li>
                <li>index: 文件索引</li>
              </ul>
              <p><strong>主要流程：</strong></p>
              <ol>
                <li>文件名清理（sanitizeFileName）</li>
                <li>获取当前宠物信息</li>
                <li>生成文件路径（UserFolderManager）</li>
                <li>文件验证（类型、大小、路径长度）</li>
                <li>缤纷云S3上传</li>
                <li>数据库记录保存</li>
                <li>标签关联保存</li>
              </ol>
            </div>

            <div class="method-item">
              <h5>uploadPhotos()</h5>
              <p><strong>功能：</strong>批量照片上传的主控制方法</p>
              <p><strong>主要流程：</strong></p>
              <ol>
                <li>初始化上传状态</li>
                <li>逐个调用uploadSingleFile</li>
                <li>进度跟踪和状态更新</li>
                <li>错误处理和重试机制</li>
                <li>完成后清理和刷新</li>
              </ol>
            </div>
          </el-collapse-item>

          <!-- 辅助工具函数 -->
          <el-collapse-item title="🛠️ 辅助工具函数" name="helper-functions">
            <div class="method-item">
              <h5>sanitizeFileName(fileName)</h5>
              <p><strong>功能：</strong>清理文件名，保留中文字符，移除不安全字符</p>
              <p><strong>处理规则：</strong></p>
              <ul>
                <li>移除Windows不支持字符：&lt;&gt;:"/\\|?*</li>
                <li>空格替换为下划线</li>
                <li>保留中文字符</li>
                <li>限制长度为50字符</li>
                <li>确保安全的图片扩展名</li>
              </ul>
            </div>

            <div class="method-item">
              <h5>UserFolderManager.generateFilePath()</h5>
              <p><strong>功能：</strong>生成标准化的文件存储路径</p>
              <p><strong>路径格式：</strong>用户邮箱/宠物名称/photos/文件名</p>
            </div>

            <div class="method-item">
              <h5>BinfenS3Client</h5>
              <p><strong>功能：</strong>缤纷云S3存储客户端</p>
              <p><strong>配置要求：</strong>accessKeyId, secretAccessKey, endpoint, bucket</p>
            </div>
          </el-collapse-item>

          <!-- 数据流和存储 -->
          <el-collapse-item title="💾 数据流和存储" name="data-flow">
            <div class="method-item">
              <h5>存储策略</h5>
              <p><strong>文件存储：</strong>缤纷云S3（storage_type: 'binfen'）</p>
              <p><strong>数据库表：</strong></p>
              <ul>
                <li><strong>photos表：</strong>存储照片元数据、URL、存储路径等</li>
                <li><strong>photo_category_relations表：</strong>存储照片与分类的关联关系</li>
              </ul>
            </div>

            <div class="method-item">
              <h5>关键字段</h5>
              <ul>
                <li><strong>storage_path：</strong>文件在存储中的路径</li>
                <li><strong>storage_type：</strong>存储类型标识（'binfen'）</li>
                <li><strong>migration_status：</strong>迁移状态（'completed'）</li>
                <li><strong>taken_at：</strong>真实拍摄时间（从EXIF提取）</li>
                <li><strong>file_id：</strong>存储服务返回的文件标识</li>
              </ul>
            </div>
          </el-collapse-item>

          <!-- 错误处理和验证 -->
          <el-collapse-item title="⚠️ 错误处理和验证" name="error-handling">
            <div class="method-item">
              <h5>文件验证</h5>
              <ul>
                <li><strong>类型验证：</strong>仅支持image/*类型</li>
                <li><strong>大小限制：</strong>最大10MB</li>
                <li><strong>路径长度：</strong>最大200字符</li>
                <li><strong>配置检查：</strong>缤纷云S3配置完整性</li>
              </ul>
            </div>

            <div class="method-item">
              <h5>错误分类处理</h5>
              <ul>
                <li><strong>重复文件：</strong>提示重命名</li>
                <li><strong>网络错误：</strong>提示检查网络</li>
                <li><strong>配置错误：</strong>提示完善设置</li>
                <li><strong>权限错误：</strong>提示刷新页面</li>
              </ul>
            </div>
          </el-collapse-item>

          <!-- 性能优化 -->
          <el-collapse-item title="🚀 性能优化特性" name="performance">
            <div class="method-item">
              <h5>上传优化</h5>
              <ul>
                <li><strong>进度跟踪：</strong>实时显示上传进度和速度</li>
                <li><strong>状态管理：</strong>详细的文件上传状态跟踪</li>
                <li><strong>取消机制：</strong>支持中途取消上传</li>
                <li><strong>自动清理：</strong>完成后自动重置状态</li>
              </ul>
            </div>

            <div class="method-item">
              <h5>用户体验</h5>
              <ul>
                <li><strong>批量处理：</strong>支持多文件同时上传</li>
                <li><strong>EXIF提取：</strong>自动提取照片拍摄时间</li>
                <li><strong>标签关联：</strong>支持照片分类标签</li>
                <li><strong>原名保持：</strong>保持原始文件名（含中文）</li>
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

/* 引入统一皮肤 */
import '@/styles/migration-standard.css'

import { ElMessage, ElMessageBox } from 'element-plus'
import { PhotoMigrationService } from '@/services/migration/PhotoMigrationService.js'
import { BinfenS3Client } from '@/services/storage/BinfenS3Client.js'
import { globalSettings } from '@/utils/settings.js'
import { UserFolderManager } from '@/utils/userFolderManager.js'
import { MigrationStorageFacade, tryWithRetry, shouldRetryError } from '@/services/migration/MigrationStorageFacade.js'
import { isBinfenConfigured, testBinfenConnection } from '@/services/migration/ConfigReader.js'
import { formatElMessage, formatLogMessage, createErrorReport } from '@/services/migration/ErrorMessageFormatter.js'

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
const binfenS3Client = ref(null)
const migrationFacade = ref(null) // 新增：统一存储门面
const userFolderManager = ref(null)
const currentPhase = ref(0) // 当前迁移阶段 0-4
const phaseData = ref({}) // 存储各阶段的数据
const activeUploadSections = ref(['core-methods']) // 默认展开核心方法部分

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
  migrationService.value = new PhotoMigrationService(supabase)

  // 初始化用户文件夹管理器
  userFolderManager.value = new UserFolderManager(globalSettings.userFolder || {})

  // 初始化统一存储门面和缤纷云S3客户端
  if (isBinfenConfigured()) {
    // 创建统一存储门面
    migrationFacade.value = new MigrationStorageFacade()

    // 保持向后兼容：仍然创建原有的 S3 客户端
    const binfenS3Config = globalSettings.storage?.binfenS3
    const s3Config = {
      accessKeyId: binfenS3Config.accessKeyId,
      secretAccessKey: binfenS3Config.secretAccessKey,
      endpoint: binfenS3Config.endpoint,
      region: binfenS3Config.region || 'cn-east-1',
      bucket: binfenS3Config.bucket
    }
    binfenS3Client.value = new BinfenS3Client(s3Config)
    addLog('存储服务初始化成功（使用统一接口）', 'success')
  } else {
    addLog('缤纷云S3配置缺失，请在设置页面配置S3参数', 'warning')
  }

  await loadMigrationStats()
})

// 加载迁移统计
const loadMigrationStats = async () => {
  try {
    // 如果没有指定petId，则获取全局统计
    const stats = await migrationService.value.getMigrationStats(props.petId || null)
    migrationStats.value = stats
  } catch (error) {
    console.error('加载迁移统计失败:', error)
  }
}

// 阶段1: 数据下载和验证
const startPhase1 = async () => {
  try {
    await ElMessageBox.confirm(
      '阶段1将从Supabase Storage下载所有照片数据并进行验证，这可能需要一些时间。确定要继续吗？',
      '确认开始阶段1',
      {
        type: 'warning',
        confirmButtonText: '开始下载',
        cancelButtonText: '取消'
      }
    )

    isMigrating.value = true
    migrationStatus.value = ''
    migrationMessage.value = '正在下载照片数据...'
    addLog('开始阶段1: 数据下载和验证', 'info')

    // 获取照片列表
     let query = supabase.from('photos').select('*')
     if (props.petId) {
       query = query.eq('pet_id', props.petId)
     }
     const { data: photos, error } = await query

    if (error) throw error

    addLog(`找到 ${photos.length} 张照片需要下载`, 'info')

    // 下载照片数据
    const downloadedPhotos = []
    for (let i = 0; i < photos.length; i++) {
      const photo = photos[i]
      try {
        addLog(`正在下载: ${photo.name}`, 'info')

        const { data: fileData, error: downloadError } = await supabase.storage
          .from('pet-media')
          .download(photo.storage_path)

        if (downloadError) throw downloadError

        // 验证文件大小
        if (fileData.size !== photo.size) {
          addLog(`文件大小不匹配: ${photo.name}`, 'warning')
        }

        downloadedPhotos.push({
          ...photo,
          fileData: fileData,
          downloaded: true
        })

        // 更新进度
        migrationProgress.value = Math.round(((i + 1) / photos.length) * 100)
        migrationMessage.value = `已下载 ${i + 1}/${photos.length} 张照片`

      } catch (error) {
        addLog(`下载失败: ${photo.name} - ${error.message}`, 'error')
        downloadedPhotos.push({
          ...photo,
          downloaded: false,
          error: error.message
        })
      }
    }

    // 保存阶段1数据
    phaseData.value.phase1 = {
      totalPhotos: photos.length,
      downloadedPhotos: downloadedPhotos,
      successCount: downloadedPhotos.filter(p => p.downloaded).length,
      failedCount: downloadedPhotos.filter(p => !p.downloaded).length
    }

    currentPhase.value = 1
    migrationStatus.value = 'success'
    migrationMessage.value = `阶段1完成: 成功下载 ${phaseData.value.phase1.successCount}/${photos.length} 张照片`
    addLog(`阶段1完成: 成功 ${phaseData.value.phase1.successCount}, 失败 ${phaseData.value.phase1.failedCount}`, 'success')

  } catch (error) {
    if (error !== 'cancel') {
      migrationStatus.value = 'exception'
      migrationMessage.value = '阶段1失败'
      addLog(`阶段1失败: ${error.message}`, 'error')
    }
  } finally {
    isMigrating.value = false
  }
}

// 阶段2: 缤纷云上传
const startPhase2 = async () => {
  try {
    if (!phaseData.value.phase1) {
      ElMessage.error('请先完成阶段1')
      return
    }

    // 检查缤纷云S3连接（使用统一接口）
    if (!migrationFacade.value) {
      const errorReport = createErrorReport('MIG.CONFIG.MISSING', '存储服务初始化')
      ElMessage(errorReport.elMessage)
      return
    }

    try {
       const connectionResult = await testBinfenConnection()
       if (!connectionResult.success) {
         const errorReport = createErrorReport(connectionResult.message, '连接测试')
         ElMessage(errorReport.elMessage)
         addLog(errorReport.logMessage, 'error')
         return
       }
       addLog(`缤纷云S3连接成功: ${connectionResult.message}`, 'success')
     } catch (error) {
       const errorReport = createErrorReport(error, '连接检查')
       ElMessage(errorReport.elMessage)
       addLog(errorReport.logMessage, 'error')
       return
     }

    await ElMessageBox.confirm(
      '阶段2将把下载的照片上传到缤纷云存储。确定要继续吗？',
      '确认开始阶段2',
      {
        type: 'warning',
        confirmButtonText: '开始上传',
        cancelButtonText: '取消'
      }
    )

    isMigrating.value = true
    migrationStatus.value = ''
    migrationMessage.value = '正在上传到缤纷云...'
    addLog('开始阶段2: 缤纷云上传', 'info')

    const downloadedPhotos = phaseData.value.phase1.downloadedPhotos.filter(p => p.downloaded)
    const uploadResults = []

    for (let i = 0; i < downloadedPhotos.length; i++) {
      const photo = downloadedPhotos[i]
      try {
        addLog(`正在上传: ${photo.name}`, 'info')

        // 实现缤纷云S3上传逻辑
        const bucketName = globalSettings.storage?.binfenS3?.bucket
        if (!bucketName) {
          throw new Error('缤纷云S3存储桶配置缺失')
        }

        // 构建S3对象键（路径）- 使用用户文件夹结构
        let s3Key
        if (userFolderManager.value && userFolderManager.value.isEnabled()) {
          // 使用用户文件夹管理器生成路径
          const fileName = photo.name || photo.storage_path.split('/').pop() // 优先使用原始文件名

          // 从照片数据中获取宠物名称
          let petName = props.petName
          if (!petName && photo.pet_id) {
            try {
              const { data: petData, error: petError } = await supabase
                .from('pets')
                .select('name')
                .eq('id', photo.pet_id)
                .single()

              if (!petError && petData) {
                petName = petData.name
              }
            } catch (error) {
              addLog(`获取宠物名称失败: ${error.message}`, 'warning')
            }
          }

          // 如果仍然没有宠物名称，使用默认值
          petName = petName || 'default-pet'

          // 生成路径并对中文字符进行URL编码处理
          const rawPath = await userFolderManager.value.generateFilePath(petName, 'photos', fileName)
          // 对路径中的目录部分进行编码，保留原始文件名
          const pathParts = rawPath.split('/')
          const encodedParts = pathParts.map((part, index) => {
            // 最后一个部分是文件名，保留原始文件名
            if (index === pathParts.length - 1) {
              return part
            }
            // 其他部分是目录名，需要编码
            return encodeURIComponent(part)
          })
          s3Key = encodedParts.join('/')
        } else {
          // 使用原始路径，同样需要编码处理
          const rawPath = `pet-media/${photo.storage_path}`
          const pathParts = rawPath.split('/')
          const encodedParts = pathParts.map((part, index) => {
            // 最后一个部分是文件名，保留原始文件名
            if (index === pathParts.length - 1) {
              return part
            }
            // 其他部分是目录名，需要编码
            return encodeURIComponent(part)
          })
          s3Key = encodedParts.join('/')
        }

        // 使用统一存储门面进行上传（带重试机制）
        const uploadResult = await tryWithRetry(
          () => migrationFacade.value.upload(photo.fileData, s3Key),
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
        const newUrl = urlResult.success ? urlResult.data.url : `${globalSettings.storage.binfenS3.endpoint}/${bucketName}/${s3Key}`

        uploadResults.push({
          ...photo,
          uploaded: true,
          newUrl: newUrl,
          newPath: uploadResult.data.key, // 使用统一返回结构
          etag: uploadResult.meta?.etag || null,
          strategy: uploadResult.meta?.strategy || 'unknown'
        })

        // 更新进度
        migrationProgress.value = Math.round(((i + 1) / downloadedPhotos.length) * 100)
        migrationMessage.value = `已上传 ${i + 1}/${downloadedPhotos.length} 张照片`

      } catch (error) {
        const errorReport = createErrorReport(error, `上传文件: ${photo.name}`)
        addLog(errorReport.logMessage, 'error')
        uploadResults.push({
          ...photo,
          uploaded: false,
          error: errorReport.userMessage
        })
      }
    }

    // 保存阶段2数据
    phaseData.value.phase2 = {
      uploadResults: uploadResults,
      successCount: uploadResults.filter(p => p.uploaded).length,
      failedCount: uploadResults.filter(p => !p.uploaded).length
    }

    currentPhase.value = 2
    migrationStatus.value = 'success'
    migrationMessage.value = `阶段2完成: 成功上传 ${phaseData.value.phase2.successCount}/${downloadedPhotos.length} 张照片`
    addLog(`阶段2完成: 成功 ${phaseData.value.phase2.successCount}, 失败 ${phaseData.value.phase2.failedCount}`, 'success')

  } catch (error) {
    if (error !== 'cancel') {
      migrationStatus.value = 'exception'
      migrationMessage.value = '阶段2失败'
      addLog(`阶段2失败: ${error.message}`, 'error')
    }
  } finally {
    isMigrating.value = false
  }
}

// 阶段3: 数据库更新
const startPhase3 = async () => {
  try {
    if (!phaseData.value.phase2) {
      ElMessage.error('请先完成阶段2')
      return
    }

    await ElMessageBox.confirm(
      '阶段3将更新数据库中的照片URL映射。确定要继续吗？',
      '确认开始阶段3',
      {
        type: 'warning',
        confirmButtonText: '开始更新',
        cancelButtonText: '取消'
      }
    )

    isMigrating.value = true
    migrationStatus.value = ''
    migrationMessage.value = '正在更新数据库...'
    addLog('开始阶段3: 数据库更新', 'info')

    const uploadedPhotos = phaseData.value.phase2.uploadResults.filter(p => p.uploaded)
    const updateResults = []

    for (let i = 0; i < uploadedPhotos.length; i++) {
      const photo = uploadedPhotos[i]
      try {
        addLog(`正在更新数据库: ${photo.name}`, 'info')

        const { error } = await supabase
          .from('photos')
          .update({
            url: photo.newUrl,
            storage_path: photo.newPath,
            storage_type: 'binfen',
            migration_status: 'completed',
            migrated_at: new Date().toISOString()
          })
          .eq('id', photo.id)

        if (error) throw error

        updateResults.push({
          ...photo,
          updated: true
        })

        // 更新进度
        migrationProgress.value = Math.round(((i + 1) / uploadedPhotos.length) * 100)
        migrationMessage.value = `已更新 ${i + 1}/${uploadedPhotos.length} 条记录`

      } catch (error) {
        addLog(`数据库更新失败: ${photo.name} - ${error.message}`, 'error')
        updateResults.push({
          ...photo,
          updated: false,
          error: error.message
        })
      }
    }

    // 保存阶段3数据
    phaseData.value.phase3 = {
      updateResults: updateResults,
      successCount: updateResults.filter(p => p.updated).length,
      failedCount: updateResults.filter(p => !p.updated).length
    }

    currentPhase.value = 3
    migrationStatus.value = 'success'
    migrationMessage.value = `阶段3完成: 成功更新 ${phaseData.value.phase3.successCount}/${uploadedPhotos.length} 条记录`
    addLog(`阶段3完成: 成功 ${phaseData.value.phase3.successCount}, 失败 ${phaseData.value.phase3.failedCount}`, 'success')

  } catch (error) {
    if (error !== 'cancel') {
      migrationStatus.value = 'exception'
      migrationMessage.value = '阶段3失败'
      addLog(`阶段3失败: ${error.message}`, 'error')
    }
  } finally {
    isMigrating.value = false
  }
}

// 阶段4: 完整性验证
const startPhase4 = async () => {
  try {
    if (!phaseData.value.phase3) {
      ElMessage.error('请先完成阶段3')
      return
    }

    isMigrating.value = true
    migrationStatus.value = ''
    migrationMessage.value = '正在验证完整性...'
    addLog('开始阶段4: 完整性验证', 'info')

    const updatedPhotos = phaseData.value.phase3.updateResults.filter(p => p.updated)
    const verificationResults = []

    for (let i = 0; i < updatedPhotos.length; i++) {
      const photo = updatedPhotos[i]
      try {
        addLog(`正在验证: ${photo.name}`, 'info')

        // 验证新URL可访问性
        const response = await fetch(photo.newUrl, { method: 'HEAD' })

        verificationResults.push({
          ...photo,
          verified: response.ok,
          statusCode: response.status
        })

        // 更新进度
        migrationProgress.value = Math.round(((i + 1) / updatedPhotos.length) * 100)
        migrationMessage.value = `已验证 ${i + 1}/${updatedPhotos.length} 张照片`

      } catch (error) {
        addLog(`验证失败: ${photo.name} - ${error.message}`, 'error')
        verificationResults.push({
          ...photo,
          verified: false,
          error: error.message
        })
      }
    }

    // 保存阶段4数据
    phaseData.value.phase4 = {
      verificationResults: verificationResults,
      successCount: verificationResults.filter(p => p.verified).length,
      failedCount: verificationResults.filter(p => !p.verified).length
    }

    currentPhase.value = 4
    migrationStatus.value = 'success'
    migrationMessage.value = `验证完成: ${phaseData.value.phase4.successCount}/${updatedPhotos.length} 张照片验证通过`
    addLog(`阶段4完成: 验证通过 ${phaseData.value.phase4.successCount}, 验证失败 ${phaseData.value.phase4.failedCount}`, 'success')
    addLog('所有迁移阶段已完成！', 'success')

    emit('migration-complete', {
      phase1: phaseData.value.phase1,
      phase2: phaseData.value.phase2,
      phase3: phaseData.value.phase3,
      phase4: phaseData.value.phase4
    })

  } catch (error) {
    migrationStatus.value = 'exception'
    migrationMessage.value = '阶段4失败'
    addLog(`阶段4失败: ${error.message}`, 'error')
  } finally {
    isMigrating.value = false
  }
}

// 重置迁移
const resetMigration = async () => {
  try {
    await ElMessageBox.confirm(
      '重置将清除所有迁移进度和数据。确定要继续吗？',
      '确认重置',
      {
        type: 'warning',
        confirmButtonText: '确认重置',
        cancelButtonText: '取消'
      }
    )

    currentPhase.value = 0
    phaseData.value = {}
    migrationProgress.value = 0
    migrationStatus.value = 'normal'
    migrationMessage.value = '准备就绪'
    migrationLogs.value = []

    addLog('迁移已重置', 'info')

  } catch (error) {
    // 用户取消
  }
}


// 暂停迁移
const pauseMigration = () => {
  isPaused.value = true
  addLog('当前阶段已暂停', 'warning')
  ElMessage.warning('当前阶段已暂停，请刷新页面重新开始')
}

// 更新进度
const updateProgress = (progress) => {
  migrationProgress.value = Math.round(progress.percentage)
  migrationMessage.value = progress.message
}

// 更新统计
const updateStats = (stats) => {
  migrationStats.value = stats
}

// 添加日志
const addLog = (message, level = 'info') => {
  migrationLogs.value.push({
    id: Date.now() + Math.random(),
    timestamp: new Date().toLocaleTimeString(),
    message,
    level
  })

  // 限制日志数量
  if (migrationLogs.value.length > 100) {
    migrationLogs.value = migrationLogs.value.slice(-100)
  }
}

// 格式化文件大小
const formatFileSize = (bytes) => {
  if (!bytes) return '0 B'
  if (bytes < 1024) return bytes + ' B'
  if (bytes < 1024 * 1024) return (bytes / 1024).toFixed(1) + ' KB'
  return (bytes / (1024 * 1024)).toFixed(1) + ' MB'
}
</script>

<style scoped>
.migration-panel {
  max-width: 800px;
  margin: 0 auto;
}

.card-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
}

.migration-status {
  margin-bottom: 30px;
}

.progress-text {
  text-align: center;
  margin-top: 10px;
  color: #606266;
  font-size: 14px;
}

.migration-phases {
  margin-bottom: 30px;
}

.migration-phases h4 {
  margin: 0 0 20px 0;
  color: #409eff;
  text-align: center;
}

.migration-controls {
  text-align: center;
  margin-bottom: 30px;
}

.migration-controls .el-button {
  margin: 5px;
  min-width: 120px;
}

.migration-stats {
  margin-bottom: 30px;
  padding: 20px;
  background: #f5f7fa;
  border-radius: 8px;
}

.migration-log h4 {
  margin: 0 0 15px 0;
  color: #409eff;
}

.log-item {
  display: flex;
  padding: 8px 12px;
  margin-bottom: 5px;
  border-radius: 4px;
  font-size: 13px;
  line-height: 1.4;
}

.log-item.info {
  background: #f0f9ff;
  color: #0369a1;
}

.log-item.success {
  background: #f0fdf4;
  color: #166534;
}

.log-item.warning {
  background: #fffbeb;
  color: #d97706;
}

.log-item.error {
  background: #fef2f2;
  color: #dc2626;
}

.timestamp {
  flex-shrink: 0;
  margin-right: 10px;
  font-weight: 500;
}

.message {
  flex: 1;
}

/* 相册上传功能总结样式 */
.upload-summary-section {
  margin-bottom: 30px;
  padding: 20px;
  background: linear-gradient(135deg, #f8f9fa 0%, #e9ecef 100%);
  border-radius: 12px;
  border: 1px solid #dee2e6;
}

.upload-summary-section h4 {
  margin: 0 0 20px 0;
  color: #495057;
  font-size: 18px;
  font-weight: 600;
  text-align: center;
  background: linear-gradient(135deg, #409EFF, #67C23A);
  -webkit-background-clip: text;
  -webkit-text-fill-color: transparent;
  background-clip: text;
}

.method-item {
  margin-bottom: 20px;
  padding: 16px;
  background: #ffffff;
  border-radius: 8px;
  border-left: 4px solid #409EFF;
  box-shadow: 0 2px 4px rgba(0, 0, 0, 0.1);
}

.method-item:last-child {
  margin-bottom: 0;
}

.method-item h5 {
  margin: 0 0 12px 0;
  color: #409EFF;
  font-size: 16px;
  font-weight: 600;
  font-family: 'Consolas', 'Monaco', monospace;
  background: #f8f9fa;
  padding: 8px 12px;
  border-radius: 4px;
  border: 1px solid #e9ecef;
}

.method-item p {
  margin: 8px 0;
  color: #495057;
  line-height: 1.6;
}

.method-item ul,
.method-item ol {
  margin: 8px 0;
  padding-left: 20px;
  color: #6c757d;
}

.method-item li {
  margin: 4px 0;
  line-height: 1.5;
}

.method-item strong {
  color: #495057;
  font-weight: 600;
}

/* 折叠面板样式优化 */
:deep(.el-collapse-item__header) {
  background: #f8f9fa;
  border-radius: 6px;
  margin-bottom: 8px;
  padding: 0 16px;
  font-weight: 600;
  color: #495057;
}

:deep(.el-collapse-item__content) {
  padding: 16px 0;
}

:deep(.el-collapse-item__wrap) {
  border: none;
}

@media (max-width: 768px) {
  .migration-controls .el-button {
    margin: 5px;
    width: calc(50% - 10px);
  }

  .migration-stats .el-col {
    margin-bottom: 15px;
  }

  .upload-summary-section {
    padding: 16px;
  }

  .method-item {
    padding: 12px;
  }

  .method-item h5 {
    font-size: 14px;
    padding: 6px 10px;
  }
}
</style>