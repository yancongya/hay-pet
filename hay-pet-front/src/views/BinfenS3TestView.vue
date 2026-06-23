<template>
  <div class="binfen-s3-test">
    <!-- 页面标题 -->
    <div class="page-header">
      <h1>☁️ 缤纷云S3存储测试</h1>
      <p>测试缤纷云S3存储服务的API功能和数据迁移</p>
    </div>

    <!-- 缤纷云S3配置状态显示 -->
    <el-card class="config-card" shadow="hover">
      <template #header>
        <div class="card-header">
          <span>🔧 缤纷云S3配置状态</span>
          <div class="header-actions">
            <el-button type="primary" @click="testBinfenConnection" :loading="binfenTesting">
              {{ binfenTesting ? '测试中...' : '测试连接' }}
            </el-button>
          </div>
        </div>
      </template>

      <div class="config-display">
        <el-row :gutter="20">
          <el-col :span="12">
            <div class="config-item">
              <label>Access Key ID:</label>
              <span>{{ binfenConfig.accessKeyId ? '已配置' : '未配置' }}</span>
            </div>
          </el-col>
          <el-col :span="12">
            <div class="config-item">
              <label>Secret Access Key:</label>
              <span>{{ binfenConfig.secretAccessKey ? '已配置' : '未配置' }}</span>
            </div>
          </el-col>
        </el-row>
        <el-row :gutter="20">
          <el-col :span="12">
            <div class="config-item">
              <label>Endpoint:</label>
              <span>{{ binfenConfig.endpoint || '未配置' }}</span>
            </div>
          </el-col>
          <el-col :span="12">
            <div class="config-item">
              <label>Bucket:</label>
              <span>{{ binfenConfig.bucket || '未配置' }}</span>
            </div>
          </el-col>
        </el-row>

        <el-alert
          type="info"
          title="配置说明"
          description="请在设置页面中配置缤纷云S3的API信息，配置完成后回到此页面进行测试。缤纷云兼容S3 API，支持标准的对象存储操作。"
          :closable="false"
          show-icon
        />
      </div>

      <!-- 连接状态显示 -->
      <div v-if="binfenConnectionResult" class="connection-result">
        <el-alert
          :title="binfenConnectionResult.success ? '连接成功' : '连接失败'"
          :type="binfenConnectionResult.success ? 'success' : 'error'"
          :description="binfenConnectionResult.message"
          show-icon
          :closable="false"
        />
      </div>
    </el-card>

    <!-- 缤纷云功能测试区域 -->
    <div class="test-sections">
      <!-- 存储桶管理 -->
      <el-card class="test-card" shadow="hover">
        <template #header>
          <div class="card-header">
            <span>🪣 存储桶管理</span>
            <div class="header-buttons">
              <el-button type="primary" @click="listBinfenBuckets" :loading="binfenLoading">
                刷新存储桶列表
              </el-button>
            </div>
          </div>
        </template>

        <div class="test-section">
          <el-table :data="binfenBuckets" style="width: 100%;" v-loading="binfenLoading">
            <el-table-column prop="name" label="存储桶名称" min-width="200" />
            <el-table-column prop="creationDate" label="创建时间" width="180" />
            <el-table-column label="操作" width="200">
              <template #default="scope">
                <el-button size="small" @click="selectBinfenBucket(scope.row.name)">
                  选择
                </el-button>
                <el-button size="small" type="info" @click="getBinfenBucketInfo(scope.row.name)">
                  详情
                </el-button>
              </template>
            </el-table-column>
          </el-table>
        </div>
      </el-card>

      <!-- 对象管理 -->
      <el-card class="test-card" shadow="hover">
        <template #header>
          <div class="card-header">
            <span>📁 对象管理</span>
            <div class="header-buttons">
              <el-button type="success" @click="triggerBinfenUpload" :loading="binfenUploading">
                上传文件
              </el-button>
              <el-button type="primary" @click="listBinfenObjects" :loading="binfenLoading">
                刷新对象列表
              </el-button>
            </div>
          </div>
        </template>

        <div class="test-section">
          <!-- 隐藏的文件上传组件 -->
          <el-upload
            ref="binfenUploadRef"
            :auto-upload="false"
            :on-change="handleBinfenFileSelect"
            :show-file-list="false"
            style="display: none;"
            multiple
          >
          </el-upload>

          <!-- 当前路径显示 -->
          <div class="path-display" style="margin-bottom: 16px;">
            <el-input
              v-model="binfenCurrentPath"
              placeholder="当前路径 (例如: folder/subfolder/)"
              style="width: 300px; margin-right: 12px;"
            />
            <el-button @click="binfenCurrentPath = ''" size="small">根目录</el-button>
          </div>

          <!-- 对象列表 -->
          <el-table :data="binfenObjects" style="width: 100%;" v-loading="binfenLoading">
            <el-table-column prop="key" label="对象名称" min-width="300">
              <template #default="scope">
                <span
                  :style="{ cursor: scope.row.isFolder ? 'pointer' : 'default', color: scope.row.isFolder ? '#409EFF' : 'inherit' }"
                  @dblclick="scope.row.isFolder && enterBinfenFolder(scope.row.key)"
                >
                  {{ scope.row.isFolder ? '📁' : '📄' }} {{ scope.row.displayName }}
                </span>
              </template>
            </el-table-column>
            <el-table-column prop="size" label="大小" width="120">
              <template #default="scope">
                {{ scope.row.isFolder ? '-' : formatFileSize(scope.row.size) }}
              </template>
            </el-table-column>
            <el-table-column prop="lastModified" label="修改时间" width="180" />
            <el-table-column label="操作" width="280">
              <template #default="scope">
                <el-button
                  v-if="!scope.row.isFolder && isBinfenPreviewable(scope.row.displayName)"
                  size="small"
                  type="primary"
                  @click="previewBinfenFile(scope.row.key)"
                  :icon="safeIsImageFile(scope.row.displayName) ? Picture : VideoPlay"
                >
                  预览
                </el-button>
                <el-button v-if="!scope.row.isFolder" size="small" @click="downloadBinfenObject(scope.row.key)">
                  下载
                </el-button>
                <el-button size="small" type="danger" @click="deleteBinfenObject(scope.row.key)">
                  删除
                </el-button>
              </template>
            </el-table-column>
          </el-table>
        </div>
      </el-card>

      <!-- 用户文件夹配置 -->
      <el-card class="config-card" shadow="hover">
        <template #header>
          <div class="card-header">
            <span>📁 用户文件夹配置</span>
            <el-tag type="info" size="small">迁移前置配置</el-tag>
          </div>
        </template>

        <div class="folder-config-content">
          <UserBasedFolderConfig />
        </div>
      </el-card>

      <!-- 标准化迁移管理：左侧标签 + 右侧面板 -->
      <el-card class="migration-hub-card" shadow="hover">
        <template #header>
          <div class="card-header">
            <span>🧭 数据迁移管理中心</span>
            <el-tag :type="hubStatusTagType" size="small">{{ hubStatusText }}</el-tag>
          </div>
        </template>

        <div class="migration-hub">
          <!-- 左侧标签（移动端自动切换到顶部） -->
          <el-tabs
            v-model="activeMigrationTab"
            :tab-position="isMobile ? 'top' : 'left'"
            class="migration-tabs"
          >
            <el-tab-pane name="photos">
              <template #label>
                <span>📸 相册迁移</span>
              </template>
            </el-tab-pane>
            <el-tab-pane name="documents">
              <template #label>
                <span>📄 文档迁移</span>
              </template>
            </el-tab-pane>
            <el-tab-pane name="expenses">
              <template #label>
                <span>💰 花费图片</span>
              </template>
            </el-tab-pane>
            <el-tab-pane name="avatars">
              <template #label>
                <span>🐾 宠物头像</span>
              </template>
            </el-tab-pane>
          </el-tabs>

          <!-- 右侧标准面板壳层 -->
          <div class="hub-content">
            <!-- 统一状态头部 -->
            <div class="hub-header">
              <div class="hub-title">{{ currentPanelTitle }}</div>
              <div class="hub-actions">
                <el-button type="primary" plain size="small" @click="emitHint('start')">开始</el-button>
                <el-button size="small" @click="emitHint('pause')">暂停</el-button>
                <el-button size="small" @click="emitHint('resume')">恢复</el-button>
                <el-button type="danger" plain size="small" @click="emitHint('stop')">停止</el-button>
              </div>
            </div>

            <!-- 统一进度与说明（样式覆盖子面板进度条） -->
            <div class="hub-progress">
              <el-alert type="info" :closable="false" show-icon>
                <template #default>
                  <span>提示：当前为标准化外壳，具体操作请使用下方面板按钮。后续可通过对子面板暴露方法实现完全统一的按钮控制。</span>
                </template>
              </el-alert>
            </div>

            <!-- 右侧具体面板：保持实例不销毁以保留状态 -->
            <div class="hub-panel">
              <div v-show="activeMigrationTab === 'photos'" class="panel-host">
                <PhotoMigrationManager @migration-complete="onChildComplete('photos')" @migration-error="onChildError('photos', $event)" />
              </div>
              <div v-show="activeMigrationTab === 'documents'" class="panel-host">
                <DocumentMigrationManager2 />
              </div>
              <div v-show="activeMigrationTab === 'expenses'" class="panel-host">
                <ExpenseImageMigrationManager @migration-complete="onChildComplete('expenses')" @migration-error="onChildError('expenses', $event)" />
              </div>
              <div v-show="activeMigrationTab === 'avatars'" class="panel-host">
                <PetAvatarMigrationManager @migration-complete="onChildComplete('avatars')" @migration-error="onChildError('avatars', $event)" />
              </div>
            </div>

            <!-- 统一日志区（占位，样式覆盖子组件日志外观） -->
            <div class="hub-logs">
              <el-alert :type="hubLogType" :title="hubLogTitle" :closable="false" show-icon />
            </div>
          </div>
        </div>
      </el-card>

      <!-- 操作结果显示 -->
      <el-card v-if="binfenLastResult" class="result-card" shadow="hover">
        <template #header>
          <span>📊 操作结果</span>
        </template>
        <pre class="result-content">{{ JSON.stringify(binfenLastResult, null, 2) }}</pre>
      </el-card>
    </div>
  </div>
</template>

<script setup>
import { ref, reactive, onMounted, computed } from 'vue'
import { ElMessage, ElMessageBox } from 'element-plus'
import { Picture, VideoPlay } from '@element-plus/icons-vue'
import { globalSettings } from '@/utils/settings.js'
import PhotoMigrationManager from '@/components/migration/PhotoMigrationManager.vue'
import DocumentMigrationManager2 from '@/components/migration/DocumentMigrationManager2.vue'
import ExpenseImageMigrationManager from '@/components/migration/ExpenseImageMigrationManager.vue'
import PetAvatarMigrationManager from '@/components/migration/PetAvatarMigrationManager.vue'
import UserBasedFolderConfig from '@/components/settings/UserBasedFolderConfig.vue'

// 迁移中心本地状态
const activeMigrationTab = ref('photos')
const isMobile = computed(() => window.innerWidth < 768)

const hubState = reactive({
  lastCompleted: null,
  lastError: null,
})

const hubStatusTagType = computed(() => {
  if (hubState.lastError) return 'danger'
  if (hubState.lastCompleted) return 'success'
  return 'info'
})
const hubStatusText = computed(() => {
  if (hubState.lastError) return '最近失败'
  if (hubState.lastCompleted) return '最近完成'
  return '待操作'
})

const currentPanelTitle = computed(() => {
  switch (activeMigrationTab.value) {
    case 'photos': return '📸 相册迁移'
    case 'documents': return '📄 文档迁移'
    case 'expenses': return '💰 花费图片迁移'
    case 'avatars': return '🐾 宠物头像迁移'
    default: return '迁移面板'
  }
})

const hubLogType = computed(() => hubState.lastError ? 'error' : (hubState.lastCompleted ? 'success' : 'info'))
const hubLogTitle = computed(() => hubState.lastError ? `最近错误：${hubState.lastError?.message || hubState.lastError}` : (hubState.lastCompleted ? '最近一次迁移已完成' : '等待操作'))

// 统一按钮占位（后续可映射到子组件暴露方法）
const emitHint = (action) => {
  console.log(`[MigrationHub] 触发占位动作: ${action}（后续可对接子组件方法）`)
}

const onChildComplete = (module) => {
  hubState.lastCompleted = { module, time: Date.now() }
  hubState.lastError = null
}

const onChildError = (module, err) => {
  hubState.lastError = err || { message: '未知错误' }
}


// 缤纷云S3响应式数据
const binfenConfig = reactive({
  accessKeyId: '',
  secretAccessKey: '',
  endpoint: '',
  bucket: ''
})

const binfenTesting = ref(false)
const binfenConnectionResult = ref(null)
const binfenLoading = ref(false)
const binfenUploading = ref(false)
const binfenBuckets = ref([])
const binfenObjects = ref([])
const binfenCurrentPath = ref('')
const binfenLastResult = ref(null)
const binfenUploadRef = ref(null)

// 缤纷云S3客户端实例
let binfenClient = null

// 加载配置
const loadConfig = () => {
  console.log('开始加载缤纷云S3配置...')

  // 加载缤纷云配置 - 优先从globalSettings读取，如果没有则从环境变量读取
  let binfenSettings = null

  if (globalSettings.storage?.binfenS3) {
    binfenSettings = globalSettings.storage.binfenS3
    console.log('从globalSettings找到缤纷云S3配置:', binfenSettings)
  } else {
    // 从环境变量读取配置
    console.log('从环境变量读取缤纷云S3配置...')
    binfenSettings = {
      accessKeyId: import.meta.env.VITE_BINFEN_S3_ACCESS_KEY_ID || '',
      secretAccessKey: import.meta.env.VITE_BINFEN_S3_SECRET_ACCESS_KEY || '',
      endpoint: import.meta.env.VITE_BINFEN_S3_ENDPOINT || '',
      bucket: import.meta.env.VITE_BINFEN_S3_BUCKET || ''
    }
  }

  if (binfenSettings && (binfenSettings.accessKeyId || binfenSettings.secretAccessKey || binfenSettings.endpoint || binfenSettings.bucket)) {
    Object.assign(binfenConfig, {
      accessKeyId: binfenSettings.accessKeyId || '',
      secretAccessKey: binfenSettings.secretAccessKey || '',
      endpoint: binfenSettings.endpoint || '',
      bucket: binfenSettings.bucket || ''
    })

    console.log('缤纷云S3配置已更新:', {
      accessKeyId: binfenConfig.accessKeyId ? '***已设置***' : '未设置',
      secretAccessKey: binfenConfig.secretAccessKey ? '***已设置***' : '未设置',
      endpoint: binfenConfig.endpoint || '未设置',
      bucket: binfenConfig.bucket || '未设置'
    })
  } else {
    console.log('未找到缤纷云S3配置')
  }
}

// 工具函数
const formatFileSize = (bytes) => {
  if (bytes === 0) return '0 Bytes'
  const k = 1024
  const sizes = ['Bytes', 'KB', 'MB', 'GB', 'TB']
  const i = Math.floor(Math.log(bytes) / Math.log(k))
  return parseFloat((bytes / Math.pow(k, i)).toFixed(2)) + ' ' + sizes[i]
}

const safeIsImageFile = (filename) => {
  if (!filename) return false
  const imageExtensions = ['.jpg', '.jpeg', '.png', '.gif', '.bmp', '.webp', '.svg']
  return imageExtensions.some(ext => filename.toLowerCase().endsWith(ext))
}

const safeIsVideoFile = (filename) => {
  if (!filename) return false
  const videoExtensions = ['.mp4', '.avi', '.mov', '.wmv', '.flv', '.webm', '.mkv']
  return videoExtensions.some(ext => filename.toLowerCase().endsWith(ext))
}

const isBinfenPreviewable = (filename) => {
  return safeIsImageFile(filename) || safeIsVideoFile(filename)
}

/**
 * 测试缤纷云连接
 */
const testBinfenConnection = async () => {
  if (!binfenConfig.accessKeyId || !binfenConfig.secretAccessKey || !binfenConfig.endpoint) {
    ElMessage.error('请先在设置页面配置缤纷云S3的API信息')
    return
  }

  binfenTesting.value = true
  binfenConnectionResult.value = null

  try {
    // 动态导入AWS SDK
    const { BinfenS3Client } = await import('@/services/storage/BinfenS3Client.js')

    binfenClient = new BinfenS3Client(binfenConfig)
    const result = await binfenClient.testConnection()

    binfenConnectionResult.value = result
    binfenLastResult.value = result

    if (result.success) {
      ElMessage.success('缤纷云S3连接测试成功！')
      // 自动加载存储桶列表
      await listBinfenBuckets()
    } else {
      ElMessage.error(`连接测试失败：${result.message}`)
    }
  } catch (error) {
    const errorMsg = error.message || '连接测试失败'
    binfenConnectionResult.value = { success: false, message: errorMsg }
    binfenLastResult.value = { error: errorMsg }
    ElMessage.error(`连接测试失败：${errorMsg}`)
    console.error('缤纷云连接测试错误:', error)
  } finally {
    binfenTesting.value = false
  }
}

/**
 * 列出存储桶
 */
const listBinfenBuckets = async () => {
  if (!binfenClient) {
    ElMessage.error('请先测试连接')
    return
  }

  binfenLoading.value = true
  try {
    const result = await binfenClient.listBuckets()
    if (result.success) {
      binfenBuckets.value = result.buckets
      binfenLastResult.value = result
      ElMessage.success(`获取到 ${result.buckets.length} 个存储桶`)
    } else {
      ElMessage.error(`获取存储桶失败：${result.error}`)
      binfenLastResult.value = result
    }
  } catch (error) {
    ElMessage.error(`获取存储桶失败：${error.message}`)
    binfenLastResult.value = { error: error.message }
  } finally {
    binfenLoading.value = false
  }
}

/**
 * 选择存储桶
 */
const selectBinfenBucket = async (bucketName) => {
  binfenConfig.bucket = bucketName
  ElMessage.success(`已选择存储桶：${bucketName}`)

  // 自动加载对象列表
  await listBinfenObjects()
}

/**
 * 获取存储桶信息
 */
const getBinfenBucketInfo = async (bucketName) => {
  if (!binfenClient) {
    ElMessage.error('请先测试连接')
    return
  }

  binfenLoading.value = true
  try {
    const result = await binfenClient.getBucketInfo(bucketName)
    binfenLastResult.value = result

    if (result.success) {
      ElMessage.success(result.message)
    } else {
      ElMessage.error(`获取存储桶信息失败：${result.error}`)
    }
  } catch (error) {
    ElMessage.error(`获取存储桶信息失败：${error.message}`)
    binfenLastResult.value = { error: error.message }
  } finally {
    binfenLoading.value = false
  }
}

/**
 * 列出对象
 */
const listBinfenObjects = async () => {
  if (!binfenClient || !binfenConfig.bucket) {
    ElMessage.error('请先选择存储桶')
    return
  }

  binfenLoading.value = true
  try {
    const result = await binfenClient.listObjects(binfenConfig.bucket, binfenCurrentPath.value)
    if (result.success) {
      binfenObjects.value = result.objects
      binfenLastResult.value = result
      ElMessage.success(`获取到 ${result.objects.length} 个对象`)
    } else {
      ElMessage.error(`获取对象列表失败：${result.error}`)
      binfenLastResult.value = result
    }
  } catch (error) {
    ElMessage.error(`获取对象列表失败：${error.message}`)
    binfenLastResult.value = { error: error.message }
  } finally {
    binfenLoading.value = false
  }
}

/**
 * 进入文件夹
 */
const enterBinfenFolder = async (folderKey) => {
  binfenCurrentPath.value = folderKey
  await listBinfenObjects()
}

/**
 * 触发文件上传
 */
const triggerBinfenUpload = () => {
  if (!binfenConfig.bucket) {
    ElMessage.error('请先选择存储桶')
    return
  }
  binfenUploadRef.value?.clearFiles()
  binfenUploadRef.value?.$el.querySelector('input').click()
}

/**
 * 处理文件选择
 */
const handleBinfenFileSelect = async (file) => {
  if (!binfenClient || !binfenConfig.bucket) {
    ElMessage.error('请先选择存储桶')
    return
  }

  binfenUploading.value = true
  try {
    // 构建文件key
    const fileName = file.name
    const fileKey = binfenCurrentPath.value + fileName

    const result = await binfenClient.uploadFile(binfenConfig.bucket, fileKey, file.raw)

    if (result.success) {
      ElMessage.success('文件上传成功')
      binfenLastResult.value = result
      // 刷新对象列表
      await listBinfenObjects()
    } else {
      ElMessage.error(`文件上传失败：${result.error}`)
      binfenLastResult.value = result
    }
  } catch (error) {
    ElMessage.error(`文件上传失败：${error.message}`)
    binfenLastResult.value = { error: error.message }
  } finally {
    binfenUploading.value = false
  }
}

/**
 * 下载对象
 */
const downloadBinfenObject = async (objectKey) => {
  if (!binfenClient || !binfenConfig.bucket) {
    ElMessage.error('请先选择存储桶')
    return
  }

  try {
    const result = await binfenClient.downloadFile(binfenConfig.bucket, objectKey)

    if (result.success) {
      // 在新窗口打开下载链接
      window.open(result.downloadUrl, '_blank')
      ElMessage.success('下载链接已生成')
      binfenLastResult.value = result
    } else {
      ElMessage.error(`生成下载链接失败：${result.error}`)
      binfenLastResult.value = result
    }
  } catch (error) {
    ElMessage.error(`下载失败：${error.message}`)
    binfenLastResult.value = { error: error.message }
  }
}

/**
 * 删除对象
 */
const deleteBinfenObject = async (objectKey) => {
  if (!binfenClient || !binfenConfig.bucket) {
    ElMessage.error('请先选择存储桶')
    return
  }

  try {
    await ElMessageBox.confirm(
      `确定要删除对象 "${objectKey}" 吗？此操作不可恢复。`,
      '确认删除',
      {
        confirmButtonText: '确定',
        cancelButtonText: '取消',
        type: 'warning'
      }
    )

    const result = await binfenClient.deleteObject(binfenConfig.bucket, objectKey)

    if (result.success) {
      ElMessage.success('删除成功')
      binfenLastResult.value = result
      // 刷新对象列表
      await listBinfenObjects()
    } else {
      ElMessage.error(`删除失败：${result.error}`)
      binfenLastResult.value = result
    }
  } catch (error) {
    if (error !== 'cancel') {
      ElMessage.error(`删除失败：${error.message}`)
      binfenLastResult.value = { error: error.message }
    }
  }
}

/**
 * 预览缤纷云文件
 */
const previewBinfenFile = async (objectKey) => {
  if (!binfenClient || !binfenConfig.bucket) {
    ElMessage.error('请先选择存储桶')
    return
  }

  try {
    // 生成预览URL
    const result = await binfenClient.downloadFile(binfenConfig.bucket, objectKey)

    if (result.success) {
      // 在新窗口打开预览链接
      window.open(result.downloadUrl, '_blank')
      ElMessage.success('预览链接已生成')
      binfenLastResult.value = result
    } else {
      ElMessage.error(`生成预览链接失败：${result.error}`)
      binfenLastResult.value = result
    }
  } catch (error) {
    ElMessage.error(`预览失败：${error.message}`)
    binfenLastResult.value = { error: error.message }
  }
}

// 组件挂载时加载配置
onMounted(() => {
  loadConfig()
})
</script>

<style scoped>
.binfen-s3-test {
  padding: 20px;
}

.page-header {
  text-align: center;
  margin-bottom: 30px;
}

.page-header h1 {
  color: #409EFF;
  margin-bottom: 10px;
}

.page-header p {
  color: #666;
  font-size: 16px;
}

.config-card {
  margin-bottom: 20px;
}

.card-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
}

.config-display {
  margin-bottom: 20px;
}

.config-item {
  display: flex;
  align-items: center;
  margin-bottom: 10px;
}

.config-item label {
  font-weight: bold;
  margin-right: 10px;
  min-width: 120px;
}

.connection-result {
  margin-top: 20px;
}

.test-sections {
  display: flex;
  flex-direction: column;
  gap: 20px;
}

.test-card {
  margin-bottom: 20px;
}

.header-buttons {
  display: flex;
  gap: 10px;
}

.test-section {
  padding: 20px;
}

/* 迁移管理中心布局 */
.migration-hub-card { margin-top: 10px; }
.migration-hub { display: grid; grid-template-columns: 220px 1fr; gap: 16px; }
.migration-tabs { min-height: 360px; }
.hub-content { display: flex; flex-direction: column; gap: 12px; }
.hub-header { display: flex; justify-content: space-between; align-items: center; }
.hub-actions .el-button + .el-button { margin-left: 8px; }
.hub-panel { background: #fff; border-radius: 8px; }
.panel-host { padding: 0; }
.hub-logs { margin-top: 6px; }

/* 统一覆盖子面板的进度条与日志外观（尽量非侵入） */
:deep(.migration-status .el-progress-bar__outer) { height: 10px !important; }
:deep(.migration-status .progress-text) { color: #606266; font-size: 12px; }
:deep(.migration-log h4), :deep(.migration-logs .el-collapse-item__header) { color: #409EFF !important; }

.path-display {
  display: flex;
  align-items: center;
  margin-bottom: 16px;
}

/* 移动端优化：左侧标签改为顶部 */
@media (max-width: 768px) {
  .migration-hub { grid-template-columns: 1fr; }
}

/* 用户文件夹配置样式 */
.folder-config-content {
  padding: 0;
}

.result-card {
  margin-top: 20px;
}

.result-content {
  background-color: #f5f5f5;
  padding: 15px;
  border-radius: 4px;
  font-family: 'Courier New', monospace;
  font-size: 12px;
  line-height: 1.4;
  max-height: 400px;
  overflow-y: auto;
}

@media (max-width: 768px) {
  .binfen-s3-test {
    padding: 10px;
  }

  .header-buttons {
    flex-direction: column;
    gap: 5px;
  }

  .config-display .el-row {
    flex-direction: column;
  }

  .config-item {
    flex-direction: column;
    align-items: flex-start;
  }

  .config-item label {
    min-width: auto;
    margin-bottom: 5px;
  }
}
</style>
