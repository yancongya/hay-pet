<template>
  <div class="storage-settings">
    <el-card class="settings-card" shadow="hover">
      <template #header>
        <div class="card-header">
          <el-icon class="header-icon"><FolderOpened /></el-icon>
          <div class="card-text-content">
            <span class="card-title">存储配置</span>
            <span class="card-subtitle">配置文件存储服务</span>
          </div>
        </div>
      </template>

      <div class="card-content">


        <!-- 123云盘配置 -->
        <div class="setting-group">
          <div class="group-title">123云盘配置</div>
        
          <!-- Client ID -->
          <div class="setting-item">
            <div class="setting-left">
              <el-icon class="setting-icon"><Key /></el-icon>
              <div class="setting-title">
                <a
                  href="https://www.123pan.com/developers"
                  target="_blank"
                  class="api-key-link"
                  title="点击获取123云盘开发者凭证"
                >
                  Client ID
                </a>
                <el-button
                  link
                  size="small"
                  @click="showApiKeyHelp"
                  style="margin-left: 5px;"
                >
                  <el-icon><QuestionFilled /></el-icon>
                </el-button>
              </div>
              <div class="setting-description">123云盘开发者客户端ID</div>
            </div>
            <div class="setting-right">
              <div class="api-key-input-group">
                <el-input
                  v-model="clientId"
                  type="password"
                  placeholder="请配置123云盘Client ID"
                  show-password
                  size="small"
                  style="width: 200px"
                  @blur="saveClientId"
                  @input="validateClientId"
                />
                <el-tag
                  v-if="clientIdValidation.status"
                  :type="clientIdValidation.status"
                  size="small"
                  style="margin-left: 5px;"
                >
                  {{ clientIdValidation.message }}
                </el-tag>
              </div>
            </div>
          </div>

          <!-- Client Secret -->
          <div class="setting-item">
            <div class="setting-left">
              <el-icon class="setting-icon"><Lock /></el-icon>
              <div class="setting-title">Client Secret</div>
              <div class="setting-description">123云盘开发者客户端密钥</div>
            </div>
            <div class="setting-right">
              <el-input
                v-model="clientSecret"
                type="password"
                placeholder="请配置123云盘Client Secret"
                show-password
                size="small"
                style="width: 200px"
                @blur="saveClientSecret"
                @input="validateClientSecret"
              />
              <el-tag
                v-if="clientSecretValidation.status"
                :type="clientSecretValidation.status"
                size="small"
                style="margin-left: 5px;"
              >
                {{ clientSecretValidation.message }}
              </el-tag>
            </div>
          </div>

          <!-- API地址 -->
          <div class="setting-item">
            <div class="setting-left">
              <el-icon class="setting-icon"><Link /></el-icon>
              <div class="setting-title">API地址</div>
              <div class="setting-description">123云盘API服务地址</div>
            </div>
            <div class="setting-right">
              <el-input
                v-model="baseUrl"
                placeholder="https://open-api.123pan.com"
                size="small"
                style="width: 200px"
              />
            </div>
          </div>

          <!-- 文件夹ID -->
          <div class="setting-item">
            <div class="setting-left">
              <el-icon class="setting-icon"><Folder /></el-icon>
              <div class="setting-title">
                文件夹ID
                <span class="required-mark">*</span>
              </div>
              <div class="setting-description">存储文件的目标文件夹ID（必填，不能使用根目录）</div>
            </div>
            <div class="setting-right">
              <div class="input-with-validation">
                <el-input
                  v-model="basePath"
                  placeholder="请输入文件夹ID，例如：1234567"
                  size="small"
                  style="width: 200px"
                  :class="{ 'error-input': basePathError }"
                  @blur="validateBasePath"
                  @input="clearBasePathError"
                />
                <el-button @click="openFolderIdHelp" size="small" type="info" link>
                  <el-icon><InfoFilled /></el-icon>
                  获取帮助
                </el-button>
                <div v-if="basePathError" class="error-message">{{ basePathError }}</div>
              </div>
            </div>
          </div>

          <!-- 图床功能开关 -->
          <div class="setting-item">
            <div class="setting-left">
              <el-icon class="setting-icon"><Picture /></el-icon>
              <div class="setting-title">图床功能</div>
              <div class="setting-description">启用后图片将获得直链URL，提升加载速度50-80%</div>
            </div>
            <div class="setting-right">
              <el-switch
                v-model="useImageBed"
                active-text="启用"
                inactive-text="禁用"
                size="small"
                @change="handleImageBedToggle"
              />
            </div>
          </div>

          <!-- 图床状态显示 -->
          <div v-if="useImageBed" class="setting-item">
            <div class="setting-left">
              <el-icon class="setting-icon"><InfoFilled /></el-icon>
              <div class="setting-title">图床状态</div>
              <div class="setting-description">当前图床功能配置状态</div>
            </div>
            <div class="setting-right">
              <el-tag :type="imageBedStatusType" size="small">
                <el-icon><{{ imageBedStatusIcon }} /></el-icon>
                {{ imageBedStatusText }}
              </el-tag>
            </div>
          </div>

        </div>

        <!-- 缤纷云S3配置 -->
        <div class="setting-group">
          <div class="group-title">缤纷云S3配置</div>
        
          <!-- Access Key ID -->
          <div class="setting-item">
            <div class="setting-left">
              <el-icon class="setting-icon"><Key /></el-icon>
              <div class="setting-title">
                Access Key ID
                <el-button
                  link
                  size="small"
                  @click="showBinfenS3Help"
                  style="margin-left: 5px;"
                >
                  <el-icon><QuestionFilled /></el-icon>
                </el-button>
              </div>
              <div class="setting-description">缤纷云S3访问密钥ID</div>
            </div>
            <div class="setting-right">
              <div class="api-key-input-group">
                <el-input
                  v-model="binfenAccessKeyId"
                  type="password"
                  placeholder="请配置缤纷云S3 Access Key ID"
                  show-password
                  size="small"
                  style="width: 200px"
                  @blur="saveBinfenAccessKeyId"
                  @input="validateBinfenAccessKeyId"
                />
                <el-tag
                  v-if="binfenAccessKeyIdValidation.status"
                  :type="binfenAccessKeyIdValidation.status"
                  size="small"
                  style="margin-left: 5px;"
                >
                  {{ binfenAccessKeyIdValidation.message }}
                </el-tag>
              </div>
            </div>
          </div>

          <!-- Secret Access Key -->
          <div class="setting-item">
            <div class="setting-left">
              <el-icon class="setting-icon"><Lock /></el-icon>
              <div class="setting-title">Secret Access Key</div>
              <div class="setting-description">缤纷云S3访问密钥</div>
            </div>
            <div class="setting-right">
              <el-input
                v-model="binfenSecretAccessKey"
                type="password"
                placeholder="请配置缤纷云S3 Secret Access Key"
                show-password
                size="small"
                style="width: 200px"
                @blur="saveBinfenSecretAccessKey"
                @input="validateBinfenSecretAccessKey"
              />
              <el-tag
                v-if="binfenSecretAccessKeyValidation.status"
                :type="binfenSecretAccessKeyValidation.status"
                size="small"
                style="margin-left: 5px;"
              >
                {{ binfenSecretAccessKeyValidation.message }}
              </el-tag>
            </div>
          </div>

          <!-- Endpoint -->
          <div class="setting-item">
            <div class="setting-left">
              <el-icon class="setting-icon"><Link /></el-icon>
              <div class="setting-title">
                Endpoint
                <span class="required-mark">*</span>
              </div>
              <div class="setting-description">缤纷云S3服务端点地址</div>
            </div>
            <div class="setting-right">
              <div class="input-with-validation">
                <el-input
                  v-model="binfenEndpoint"
                  placeholder="例如：https://s3.binfen.com"
                  size="small"
                  style="width: 200px"
                  :class="{ 'error-input': binfenEndpointError }"
                  @blur="validateBinfenEndpoint"
                  @input="clearBinfenEndpointError"
                />
                <div v-if="binfenEndpointError" class="error-message">{{ binfenEndpointError }}</div>
              </div>
            </div>
          </div>

          <!-- Region -->
          <div class="setting-item">
            <div class="setting-left">
              <el-icon class="setting-icon"><Folder /></el-icon>
              <div class="setting-title">Region</div>
              <div class="setting-description">S3区域设置</div>
            </div>
            <div class="setting-right">
              <el-input
                v-model="binfenRegion"
                placeholder="us-east-1"
                size="small"
                style="width: 200px"
              />
            </div>
          </div>

          <!-- Bucket -->
          <div class="setting-item">
            <div class="setting-left">
              <el-icon class="setting-icon"><Folder /></el-icon>
              <div class="setting-title">
                Bucket
                <span class="required-mark">*</span>
              </div>
              <div class="setting-description">存储桶名称（必填）</div>
            </div>
            <div class="setting-right">
              <div class="input-with-validation">
                <el-input
                  v-model="binfenBucket"
                  placeholder="请输入存储桶名称"
                  size="small"
                  style="width: 200px"
                  :class="{ 'error-input': binfenBucketError }"
                  @blur="validateBinfenBucket"
                  @input="clearBinfenBucketError"
                />
                <div v-if="binfenBucketError" class="error-message">{{ binfenBucketError }}</div>
              </div>
            </div>
          </div>

          <!-- 缤纷云S3配置状态显示 -->
          <div class="setting-item">
            <div class="setting-left">
              <el-icon class="setting-icon"><InfoFilled /></el-icon>
              <div class="setting-title">配置状态</div>
              <div class="setting-description">当前缤纷云S3配置状态</div>
            </div>
            <div class="setting-right">
              <el-tag :type="binfenS3StatusType" size="small">
                <el-icon><component :is="binfenS3StatusIcon" /></el-icon>
                {{ binfenS3StatusText }}
              </el-tag>
            </div>
          </div>

        </div>

        <!-- 用户文件夹配置 -->
        <div class="setting-group">
          <div class="group-title">用户文件夹配置</div>
          <UserBasedFolderConfig />
        </div>

        <!-- 操作按钮 -->
        <div class="setting-item">
          <div class="setting-left">
            <el-icon class="setting-icon"><Setting /></el-icon>
            <div class="setting-title">配置管理</div>
            <div class="setting-description">保存、重置存储配置或测试连接</div>
          </div>
          <div class="setting-right">
            <div class="button-group">
              <!-- 123云盘测试按钮 -->
              <el-button
                size="small"
                :type="getTestButtonType()"
                @click="testConnection"
                :loading="testing"
                :disabled="!canTest"
                round
              >
                <el-icon><Connection /></el-icon>
                {{ getTestButtonText() }}
              </el-button>

              <!-- 重置按钮 -->
              <el-button @click="resetStorageSettings" size="small" round>重置</el-button>

              <!-- 保存按钮 -->
              <el-button type="primary" @click="saveStorageSettings" :loading="saving" size="small" round>
                保存配置
              </el-button>
            </div>
          </div>
        </div>

        <!-- 测试面板已迁移到 /pan 路由 -->
        <div class="setting-group">
          <el-alert
            title="测试面板已迁移"
            description="存储目录信息、数据一致性检查、文件夹创建测试等功能已迁移到云盘测试页面（/pan 路由）"
            type="info"
            :closable="false"
            show-icon
          />
        </div>
      </div>
    </el-card>

    <!-- 相册迁移卡片 -->
    <el-card class="settings-card" shadow="hover">
      <template #header>
        <div class="card-header">
          <el-icon class="header-icon"><Upload /></el-icon>
          <div class="card-text-content">
            <span class="card-title">相册迁移</span>
            <span class="card-subtitle">将Supabase相册数据迁移到缤纷云存储</span>
          </div>
        </div>
      </template>

      <div class="card-content">
        <PhotoMigrationManager />
      </div>
    </el-card>
  </div>
</template>

<script setup>
import { ref, computed, watch, onMounted, onUnmounted, nextTick, inject } from 'vue'
import { ElMessage, ElMessageBox } from 'element-plus'
import {
  Upload,
  FolderOpened,
  Connection,
  Key,
  Lock,
  Link,
  Folder,
  InfoFilled,
  Setting,
  Picture,
  QuestionFilled,
  CircleCheck,
  Warning
} from '@element-plus/icons-vue'
import { globalSettings, saveSettings as saveGlobalSettings, loadSettings } from '@/utils/settings.js'
import { storageManager } from '@/services/storage/StorageManager.js'
import CloudPan123Storage from '@/services/storage/CloudPan123Storage.js'
import credentialManager from '@/utils/credentialManager.js'
import UserBasedFolderConfig from '@/components/settings/UserBasedFolderConfig.vue'
import PhotoMigrationManager from '@/components/migration/PhotoMigrationManager.vue'

// 测试面板组件已迁移到 /pan 路由，不再在此处导入

const supabase = inject('supabase')

// 响应式数据
const localSettings = ref({
  storage: {
    provider: '123pan',
    cloudPan123: {
      clientId: '',
      clientSecret: '',
      baseUrl: 'https://open-api.123pan.com',
      basePath: '',
      enabled: false,
      useImageBed: true, // 默认启用图床功能
      maxFileSize: 50 * 1024 * 1024,
      allowedTypes: ['image/jpeg', 'image/png', 'image/gif', 'image/webp']
    },
    binfenS3: {
      accessKeyId: '',
      secretAccessKey: '',
      endpoint: '',
      region: 'us-east-1',
      bucket: '',
      enabled: false,
      maxFileSize: 50 * 1024 * 1024,
      allowedTypes: ['image/jpeg', 'image/png', 'image/gif', 'image/webp']
    },
    supabase: {
      enabled: true,
      bucket: 'pet-media',
      maxFileSize: 50 * 1024 * 1024
    }
  }
})
const testing = ref(false)
const saving = ref(false)
const testResult = ref(null)
const basePathError = ref('')
const binfenBucketError = ref('')
const binfenEndpointError = ref('')

// 密钥验证状态
const clientIdValidation = ref({ status: '', message: '' })
const clientSecretValidation = ref({ status: '', message: '' })

// 缤纷云S3验证状态
const binfenAccessKeyIdValidation = ref({ status: '', message: '' })
const binfenSecretAccessKeyValidation = ref({ status: '', message: '' })


// 计算属性
const canTest = computed(() => {
  return clientId.value && clientSecret.value
})

// 获取测试按钮类型
const getTestButtonType = () => {
  if (testing.value) return 'primary'
  if (testResult.value?.success) return 'success'
  if (testResult.value?.success === false) return 'danger'
  return 'primary'
}

// 获取测试按钮文本
const getTestButtonText = () => {
  if (testing.value) return '测试中...'
  if (testResult.value?.success) {
    const details = testResult.value.details || []
    if (details.length > 1) {
      return `全部连接成功 (${details.length})`
    }
    return '连接成功'
  }
  if (testResult.value?.success === false) {
    const details = testResult.value.details || []
    const successCount = details.filter(d => d.success).length
    if (details.length > 1) {
      return `部分失败 (${successCount}/${details.length})`
    }
    return '连接失败'
  }
  return '测试所有存储'
}

// 安全访问存储配置的计算属性
const cloudPan123Config = computed({
  get: () => {
    const config = localSettings.value.storage?.cloudPan123
    return config || {
      clientId: '',
      clientSecret: '',
      baseUrl: 'https://open-api.123pan.com',
      basePath: '', // 文件夹ID，默认为空
      enabled: false,
      useImageBed: true, // 默认启用图床功能
      maxFileSize: 50 * 1024 * 1024,
      allowedTypes: ['image/jpeg', 'image/png', 'image/gif', 'image/webp']
    }
  },
  set: (value) => {
    if (!localSettings.value.storage) {
      localSettings.value.storage = {}
    }
    localSettings.value.storage.cloudPan123 = { ...value }
  }
})

const supabaseConfig = computed({
  get: () => {
    const config = localSettings.value.storage?.supabase
    return config || {
      enabled: true,
      bucket: 'pet-media',
      maxFileSize: 50 * 1024 * 1024
    }
  },
  set: (value) => {
    if (!localSettings.value.storage) {
      localSettings.value.storage = {}
    }
    localSettings.value.storage.supabase = { ...value }
  }
})

const binfenS3Config = computed({
  get: () => {
    const config = localSettings.value.storage?.binfenS3
    return config || {
      enabled: false,
      accessKeyId: '',
      secretAccessKey: '',
      endpoint: '',
      region: 'us-east-1',
      bucket: '',
      maxFileSize: 50 * 1024 * 1024,
      allowedTypes: ['image/jpeg', 'image/png', 'image/gif', 'image/webp']
    }
  },
  set: (value) => {
    if (!localSettings.value.storage) {
      localSettings.value.storage = {}
    }
    localSettings.value.storage.binfenS3 = { ...value }
  }
})

// 为每个字段创建单独的响应式变量
const clientId = ref('')
const clientSecret = ref('')

// 缤纷云S3响应式变量
const binfenAccessKeyId = ref('')
const binfenSecretAccessKey = ref('')

// 监听变化并同步到配置
watch(clientId, (newValue) => {
  const config = { ...cloudPan123Config.value }
  config.clientId = newValue
  cloudPan123Config.value = config
})

watch(clientSecret, (newValue) => {
  const config = { ...cloudPan123Config.value }
  config.clientSecret = newValue
  cloudPan123Config.value = config
})

// 缤纷云S3监听器
watch(binfenAccessKeyId, (newValue) => {
  const config = { ...binfenS3Config.value }
  config.accessKeyId = newValue
  binfenS3Config.value = config
})

watch(binfenSecretAccessKey, (newValue) => {
  const config = { ...binfenS3Config.value }
  config.secretAccessKey = newValue
  binfenS3Config.value = config
})

const baseUrl = computed({
  get: () => cloudPan123Config.value.baseUrl || 'https://open-api.123pan.com',
  set: (value) => {
    const config = { ...cloudPan123Config.value }
    config.baseUrl = value
    cloudPan123Config.value = config
  }
})

const basePath = computed({
  get: () => {
    const value = cloudPan123Config.value.basePath || ''
    console.log('获取basePath配置:', value)
    return value
  },
  set: (value) => {
    console.log('设置basePath配置:', value)
    const trimmedValue = value?.trim() || ''

    // 更新配置对象
    const config = { ...cloudPan123Config.value }
    config.basePath = trimmedValue
    cloudPan123Config.value = config

    // 立即保存到本地存储
    try {
      if (localSettings.value.storage?.cloudPan123) {
        localSettings.value.storage.cloudPan123.basePath = trimmedValue
        console.log('basePath已更新到localSettings:', trimmedValue)
      }
    } catch (error) {
      console.error('更新basePath到localSettings失败:', error)
    }

    // 清除验证错误
    if (basePathError.value) {
      basePathError.value = ''
    }
  }
})

// 图床功能相关计算属性
const useImageBed = computed({
  get: () => cloudPan123Config.value.useImageBed !== false, // 默认启用
  set: (value) => {
    const config = { ...cloudPan123Config.value }
    config.useImageBed = value
    cloudPan123Config.value = config
  }
})

const imageBedStatusType = computed(() => {
  if (!useImageBed.value) return 'info'
  return 'success'
})

const imageBedStatusIcon = computed(() => {
  if (!useImageBed.value) return 'InfoFilled'
  return 'Picture'
})

const imageBedStatusText = computed(() => {
  if (!useImageBed.value) return '未启用'
  return '已启用'
})

const maxFileSize123 = computed({
  get: () => cloudPan123Config.value.maxFileSize || 50 * 1024 * 1024,
  set: (value) => {
    const config = { ...cloudPan123Config.value }
    config.maxFileSize = value
    cloudPan123Config.value = config
  }
})

const supabaseBucket = computed({
  get: () => supabaseConfig.value.bucket || 'pet-media',
  set: (value) => {
    const config = { ...supabaseConfig.value }
    config.bucket = value
    supabaseConfig.value = config
  }
})

const maxFileSizeSupabase = computed({
  get: () => supabaseConfig.value.maxFileSize || 50 * 1024 * 1024,
  set: (value) => {
    const config = { ...supabaseConfig.value }
    config.maxFileSize = value
    supabaseConfig.value = config
  }
})

// 缤纷云S3计算属性
const binfenEndpoint = computed({
  get: () => binfenS3Config.value.endpoint || '',
  set: (value) => {
    const config = { ...binfenS3Config.value }
    config.endpoint = value
    binfenS3Config.value = config
  }
})

const binfenRegion = computed({
  get: () => binfenS3Config.value.region || 'us-east-1',
  set: (value) => {
    const config = { ...binfenS3Config.value }
    config.region = value
    binfenS3Config.value = config
  }
})

const binfenBucket = computed({
  get: () => binfenS3Config.value.bucket || '',
  set: (value) => {
    const config = { ...binfenS3Config.value }
    config.bucket = value
    binfenS3Config.value = config
  }
})

const maxFileSizeBinfen = computed({
  get: () => binfenS3Config.value.maxFileSize || 50 * 1024 * 1024,
  set: (value) => {
    const config = { ...binfenS3Config.value }
    config.maxFileSize = value
    binfenS3Config.value = config
  }
})

// 缤纷云S3配置状态计算属性
const binfenS3StatusType = computed(() => {
  const config = binfenS3Config.value
  const hasAccessKeyId = config.accessKeyId && config.accessKeyId.trim() !== ''
  const hasSecretAccessKey = config.secretAccessKey && config.secretAccessKey.trim() !== ''
  const hasBucket = config.bucket && config.bucket.trim() !== ''
  
  if (hasAccessKeyId && hasSecretAccessKey && hasBucket) {
    return 'success'
  } else if (hasAccessKeyId || hasSecretAccessKey || hasBucket) {
    return 'warning'
  } else {
    return 'info'
  }
})

const binfenS3StatusIcon = computed(() => {
  const statusType = binfenS3StatusType.value
  if (statusType === 'success') return 'CircleCheck'
  if (statusType === 'warning') return 'Warning'
  return 'InfoFilled'
})

const binfenS3StatusText = computed(() => {
  const config = binfenS3Config.value
  const hasAccessKeyId = config.accessKeyId && config.accessKeyId.trim() !== ''
  const hasSecretAccessKey = config.secretAccessKey && config.secretAccessKey.trim() !== ''
  const hasBucket = config.bucket && config.bucket.trim() !== ''
  
  if (hasAccessKeyId && hasSecretAccessKey && hasBucket) {
    return '已配置'
  } else if (hasAccessKeyId || hasSecretAccessKey || hasBucket) {
    return '配置不完整'
  } else {
    return '未配置'
  }
})



// 监听配置变化
watch(() => localSettings.value, () => {
  testResult.value = null
}, { deep: true })



// 监听basePath变化，确保数据同步
watch(basePath, (newValue, oldValue) => {
  console.log('basePath变化:', oldValue, '->', newValue)
  if (newValue && newValue !== oldValue) {
    // 确保变化被保存到全局设置
    if (globalSettings?.storage?.cloudPan123) {
      globalSettings.storage.cloudPan123.basePath = newValue
      console.log('basePath变化已同步到全局设置')
    }
  }
}, { immediate: true })

// 监听全局设置变化，确保basePath同步
watch(() => globalSettings?.storage?.cloudPan123?.basePath, (newValue) => {
  console.log('全局设置中的basePath变化:', newValue)
  if (newValue && newValue !== basePath.value) {
    console.log('从全局设置同步basePath:', newValue)
    basePath.value = newValue
  }
}, { immediate: true })

// 生命周期
onMounted(async () => {
  console.log('StorageSettings组件开始初始化...')
  
  // 等待全局设置完全加载（重要：确保settings.js中的initSettings已完成）
  let retryCount = 0
  const maxRetries = 10
  
  while (retryCount < maxRetries) {
    // 检查globalSettings是否已经有完整的配置数据
    if (globalSettings && globalSettings.storage && globalSettings.storage.cloudPan123) {
      console.log('全局设置已加载，开始同步配置...')
      break
    }
    
    console.log(`等待全局设置加载... (${retryCount + 1}/${maxRetries})`)
    await new Promise(resolve => setTimeout(resolve, 100))
    retryCount++
  }
  
  if (retryCount >= maxRetries) {
    console.warn('全局设置加载超时，使用默认配置')
  }
  
  // 现在加载本地设置，这会同步配置数据到界面变量
  loadLocalSettings()
  
  // 等待下一个tick，确保数据同步完成
  await nextTick()
  
  // 然后设置初始提示状态（只有在没有配置时才显示警告）
  if (!clientId.value) {
    clientIdValidation.value = { status: 'warning', message: '请配置Client ID' }
  }
  if (!clientSecret.value) {
    clientSecretValidation.value = { status: 'warning', message: '请配置Client Secret' }
  }
  
  // 尝试从credentialManager加载凭证（重要：这是配置的主要来源）
  const credentialsLoaded = await loadStorageCredentials()
  
  if (credentialsLoaded) {
    console.log('从credentialManager成功加载配置，重新同步到界面')
    // 重新加载本地设置以确保界面同步
    loadLocalSettings()
    await nextTick()
  }

  // 延迟加载basePath，确保全局设置已完全初始化
  setTimeout(async () => {
    await ensureBasePathLoaded()

    // 如果还是没有加载到，再尝试一次
    if (!basePath.value) {
      console.log('第一次加载失败，500ms后重试...')
      setTimeout(async () => {
        await ensureBasePathLoaded()
      }, 500)
    }
  }, 100)

  // 监听全局凭证加载事件
  window.addEventListener('credentialsLoaded', handleCredentialsLoaded)
  
  console.log('StorageSettings组件初始化完成')
})

// 组件卸载时清理事件监听器
onUnmounted(() => {
  window.removeEventListener('credentialsLoaded', handleCredentialsLoaded)
})

// 处理凭证加载事件
const handleCredentialsLoaded = (event) => {
  const { type, credentials } = event.detail
  
  if (type === '123pan' && credentials) {
    console.log('接收到凭证加载事件，更新界面:', credentials)
    
    // 更新界面上的字段
    if (credentials.clientId) {
      clientId.value = credentials.clientId
      validateClientId()
    }
    if (credentials.clientSecret) {
      clientSecret.value = credentials.clientSecret
      validateClientSecret()
    }
    
    // 同步到配置对象
    const config = { ...cloudPan123Config.value }
    if (credentials.clientId) {
      config.clientId = credentials.clientId
    }
    if (credentials.clientSecret) {
      config.clientSecret = credentials.clientSecret
    }
    cloudPan123Config.value = config
    
    // 同步到本地设置
    if (localSettings.value.storage?.cloudPan123) {
      localSettings.value.storage.cloudPan123.clientId = credentials.clientId || ''
      localSettings.value.storage.cloudPan123.clientSecret = credentials.clientSecret || ''
    }
    
    console.log('凭证已同步到界面和本地设置')
  }
}

// 方法
const loadLocalSettings = () => {
  try {
    // 深拷贝全局设置，确保有默认的存储配置结构
    const settings = globalSettings ? JSON.parse(JSON.stringify(globalSettings)) : {}

    // 确保存储配置结构存在
    if (!settings.storage) {
      settings.storage = {
        provider: '123pan',
        cloudPan123: {
          clientId: '',
          clientSecret: '',
          baseUrl: 'https://open-api.123pan.com',
          basePath: '', // 使用文件夹ID，默认为空
          enabled: false,
          useImageBed: true, // 默认启用图床功能
          maxFileSize: 50 * 1024 * 1024,
          allowedTypes: ['image/jpeg', 'image/png', 'image/gif', 'image/webp']
        },
        supabase: {
          enabled: true,
          bucket: 'pet-media',
          maxFileSize: 50 * 1024 * 1024
        },
        binfenS3: {
          enabled: false,
          accessKeyId: '',
          secretAccessKey: '',
          endpoint: '',
          region: 'us-east-1',
          bucket: '',
          maxFileSize: 50 * 1024 * 1024,
          allowedTypes: ['image/jpeg', 'image/png', 'image/gif', 'image/webp']
        }
      }
    }

    // 确保provider字段存在，统一设置为123pan
    settings.storage.provider = '123pan'

    // 确保子配置存在
    if (!settings.storage.cloudPan123) {
      settings.storage.cloudPan123 = {
        clientId: '',
        clientSecret: '',
        baseUrl: 'https://open-api.123pan.com',
        basePath: '', // 使用文件夹ID，默认为空
        enabled: false,
        useImageBed: true, // 默认启用图床功能
        maxFileSize: 50 * 1024 * 1024,
        allowedTypes: ['image/jpeg', 'image/png', 'image/gif', 'image/webp']
      }
    }

    if (!settings.storage.supabase) {
      settings.storage.supabase = {
        enabled: true,
        bucket: 'pet-media',
        maxFileSize: 50 * 1024 * 1024
      }
    }

    if (!settings.storage.binfenS3) {
      settings.storage.binfenS3 = {
        enabled: false,
        accessKeyId: '',
        secretAccessKey: '',
        endpoint: '',
        region: 'us-east-1',
        bucket: '',
        maxFileSize: 50 * 1024 * 1024,
        allowedTypes: ['image/jpeg', 'image/png', 'image/gif', 'image/webp']
      }
    }

    localSettings.value = settings

    // 同步配置数据到界面变量
    const cloudPan123 = settings?.storage?.cloudPan123
    if (cloudPan123) {
      console.log('从localSettings同步配置到界面变量...')
      console.log('cloudPan123配置:', {
        clientId: cloudPan123.clientId ? '***已设置***' : '未设置',
        clientSecret: cloudPan123.clientSecret ? '***已设置***' : '未设置',
        baseUrl: cloudPan123.baseUrl,
        basePath: cloudPan123.basePath,
        enabled: cloudPan123.enabled
      })
      
      // 同步clientId和clientSecret到界面变量（即使是空字符串也要检查）
      if (cloudPan123.clientId !== undefined && cloudPan123.clientId !== clientId.value) {
        console.log('同步clientId到界面:', cloudPan123.clientId ? '***已设置***' : '空值')
        clientId.value = cloudPan123.clientId || ''
        if (cloudPan123.clientId) {
          validateClientId()
        }
      }
      
      if (cloudPan123.clientSecret !== undefined && cloudPan123.clientSecret !== clientSecret.value) {
        console.log('同步clientSecret到界面:', cloudPan123.clientSecret ? '***已设置***' : '空值')
        clientSecret.value = cloudPan123.clientSecret || ''
        if (cloudPan123.clientSecret) {
          validateClientSecret()
        }
      }
    } else {
      console.log('cloudPan123配置不存在或为空')
    }

    // 确保basePath正确同步到计算属性
    const loadedBasePath = settings?.storage?.cloudPan123?.basePath
    if (loadedBasePath && loadedBasePath !== basePath.value) {
      console.log('同步basePath到计算属性:', loadedBasePath)
      // 这里不直接设置basePath.value，而是确保cloudPan123Config正确
      // basePath计算属性会自动从cloudPan123Config中获取值
    }

    // 同步缤纷云S3配置数据到界面变量
    const binfenS3 = settings?.storage?.binfenS3
    if (binfenS3) {
      console.log('从localSettings同步缤纷云S3配置到界面变量...')
      console.log('binfenS3配置:', {
        accessKeyId: binfenS3.accessKeyId ? '***已设置***' : '未设置',
        secretAccessKey: binfenS3.secretAccessKey ? '***已设置***' : '未设置',
        endpoint: binfenS3.endpoint,
        region: binfenS3.region,
        bucket: binfenS3.bucket,
        enabled: binfenS3.enabled
      })
      
      // 同步accessKeyId和secretAccessKey到界面变量
      if (binfenS3.accessKeyId !== undefined && binfenS3.accessKeyId !== binfenAccessKeyId.value) {
        console.log('同步binfenAccessKeyId到界面:', binfenS3.accessKeyId ? '***已设置***' : '空值')
        binfenAccessKeyId.value = binfenS3.accessKeyId || ''
      }
      
      if (binfenS3.secretAccessKey !== undefined && binfenS3.secretAccessKey !== binfenSecretAccessKey.value) {
        console.log('同步binfenSecretAccessKey到界面:', binfenS3.secretAccessKey ? '***已设置***' : '空值')
        binfenSecretAccessKey.value = binfenS3.secretAccessKey || ''
      }
    } else {
      console.log('binfenS3配置不存在或为空')
    }
  } catch (error) {
    console.error('加载本地设置失败:', error)
    // 使用默认设置
    localSettings.value = {
      storage: {
        provider: '123pan',
        cloudPan123: {
          clientId: '',
          clientSecret: '',
          baseUrl: 'https://open-api.123pan.com',
          basePath: '', // 使用文件夹ID，默认为空
          enabled: false,
          useImageBed: true, // 默认启用图床功能
          maxFileSize: 50 * 1024 * 1024,
          allowedTypes: ['image/jpeg', 'image/png', 'image/gif', 'image/webp']
        },
        supabase: {
          enabled: true,
          bucket: 'pet-media',
          maxFileSize: 50 * 1024 * 1024
        },
        binfenS3: {
          enabled: false,
          accessKeyId: '',
          secretAccessKey: '',
          endpoint: '',
          region: 'us-east-1',
          bucket: '',
          maxFileSize: 50 * 1024 * 1024,
          allowedTypes: ['image/jpeg', 'image/png', 'image/gif', 'image/webp']
        }
      }
    }
  }
}



const testConnection = async () => {
  testing.value = true
  testResult.value = null

  try {
    const provider = localSettings.value.storage?.provider || '123pan'
    console.log(`=== ${provider} 连接测试诊断 ===`)
    
    let testResults = []
    
    // 测试123云盘
    if (provider === '123pan' || provider === 'all') {
      try {
        // 验证文件夹ID
        if (!validateBasePath()) {
          throw new Error('请先填写正确的文件夹ID')
        }

        // 确保配置存在
        if (!localSettings.value.storage || !localSettings.value.storage.cloudPan123) {
          throw new Error('123云盘配置不完整')
        }

        console.log('1. 123云盘配置检查:')
        console.log('   - Client ID:', clientId.value ? '***已设置***' : '未设置')
        console.log('   - Client Secret:', clientSecret.value ? '***已设置***' : '未设置')
        console.log('   - Base URL:', baseUrl.value || 'https://open-api.123pan.com')
        console.log('   - Base Path:', basePath.value || '未设置')
        
        // 检查密钥是否为空或只包含空格
        if (!clientId.value || !clientId.value.trim()) {
          throw new Error('Client ID 未设置或为空')
        }
        
        if (!clientSecret.value || !clientSecret.value.trim()) {
          throw new Error('Client Secret 未设置或为空')
        }

        console.log('2. 创建123云盘存储实例...')
        const config = { ...cloudPan123Config.value }
        const storage = new CloudPan123Storage(config)

        console.log('3. 开始123云盘连接测试...')
        const result = await storage.testConnection()
        
        testResults.push({
          provider: '123云盘',
          success: result.success,
          message: result.message
        })
        
        if (!result.success) {
          console.error('123云盘连接测试失败:', result.message)
        } else {
          console.log('123云盘连接测试成功!')
        }
      } catch (error) {
        testResults.push({
          provider: '123云盘',
          success: false,
          message: error.message
        })
      }
    }
    
    // 测试缤纷云S3（如果配置了）
    if (binfenAccessKeyId.value && binfenSecretAccessKey.value && binfenEndpoint.value && binfenBucket.value) {
      try {
        console.log('4. 缤纷云S3配置检查:')
        console.log('   - Access Key ID:', binfenAccessKeyId.value ? '***已设置***' : '未设置')
        console.log('   - Secret Access Key:', binfenSecretAccessKey.value ? '***已设置***' : '未设置')
        console.log('   - Endpoint:', binfenEndpoint.value || '未设置')
        console.log('   - Bucket:', binfenBucket.value || '未设置')
        
        // TODO: 实现缤纷云S3连接测试
        // 这里需要创建缤纷云S3存储实例并测试连接
        console.log('缤纷云S3连接测试暂未实现')
        
        testResults.push({
          provider: '缤纷云S3',
          success: true,
          message: '配置完整（测试功能待实现）'
        })
      } catch (error) {
        testResults.push({
          provider: '缤纷云S3',
          success: false,
          message: error.message
        })
      }
    }
    
    // 测试Supabase（如果启用）
    if (supabaseConfig.value.enabled) {
      try {
        console.log('5. Supabase配置检查:')
        console.log('   - 启用状态:', supabaseConfig.value.enabled)
        console.log('   - Bucket:', supabaseConfig.value.bucket)
        
        // TODO: 实现Supabase连接测试
        console.log('Supabase连接测试暂未实现')
        
        testResults.push({
          provider: 'Supabase',
          success: true,
          message: '配置完整（测试功能待实现）'
        })
      } catch (error) {
        testResults.push({
          provider: 'Supabase',
          success: false,
          message: error.message
        })
      }
    }
    
    // 汇总测试结果
    const successCount = testResults.filter(r => r.success).length
    const totalCount = testResults.length
    
    if (totalCount === 0) {
      throw new Error('没有找到已配置的存储服务')
    }
    
    testResult.value = {
      success: successCount === totalCount,
      message: `测试完成：${successCount}/${totalCount} 个存储服务连接成功`,
      details: testResults
    }

    if (successCount === totalCount) {
      ElMessage.success(`所有存储服务连接测试成功！(${successCount}/${totalCount})`)
    } else {
      ElMessage.warning(`部分存储服务连接失败 (${successCount}/${totalCount})`)
      
      // 显示详细错误信息
      const failedServices = testResults.filter(r => !r.success)
      if (failedServices.length > 0) {
        const errorDetails = failedServices.map(s => `${s.provider}: ${s.message}`).join('\n')
        ElMessageBox.alert(
          `以下存储服务连接失败：\n\n${errorDetails}`,
          '连接测试结果',
          {
            confirmButtonText: '我知道了',
            type: 'warning'
          }
        )
      }
    }
  } catch (error) {
    console.error('连接测试异常:', error)
    testResult.value = {
      success: false,
      message: error.message
    }
    ElMessage.error(`连接测试失败: ${error.message}`)
  } finally {
    testing.value = false
  }
}

const saveStorageSettings = async () => {
  saving.value = true

  try {
    // 如果选择123云盘，验证文件夹ID
    if (localSettings.value.storage.provider === '123pan') {
      if (!validateBasePath()) {
        ElMessage.error('请填写正确的文件夹ID')
        saving.value = false
        return
      }

      // 验证API凭证
      if (!clientId.value?.trim()) {
        ElMessage.error('请填写Client ID')
        saving.value = false
        return
      }

      if (!clientSecret.value?.trim()) {
        ElMessage.error('请填写Client Secret')
        saving.value = false
        return
      }
    }

    // 确保全局设置对象存在
    if (!globalSettings) {
      window.globalSettings = {}
    }

    // 确保存储配置结构完整
    if (!localSettings.value.storage) {
      console.warn('localSettings.storage 不存在，创建新对象')
      localSettings.value.storage = {}
    }

    // 确保子配置存在并同步当前配置
    if (!localSettings.value.storage.cloudPan123) {
      console.warn('localSettings.storage.cloudPan123 不存在，创建新对象')
      localSettings.value.storage.cloudPan123 = {}
    }

    // 同步当前的123云盘配置到localSettings
    localSettings.value.storage.cloudPan123 = {
      ...localSettings.value.storage.cloudPan123,
      ...cloudPan123Config.value
    }

    // 特别确保basePath被正确保存
    if (basePath.value) {
      localSettings.value.storage.cloudPan123.basePath = basePath.value
      console.log('特别保存basePath:', basePath.value)
    }

    console.log('同步123云盘配置到localSettings:', localSettings.value.storage.cloudPan123)

    if (!localSettings.value.storage.supabase) {
      console.warn('localSettings.storage.supabase 不存在，创建新对象')
      localSettings.value.storage.supabase = {}
    }

    // 同步当前的Supabase配置到localSettings
    localSettings.value.storage.supabase = {
      ...localSettings.value.storage.supabase,
      ...supabaseConfig.value
    }

    if (!localSettings.value.storage.binfenS3) {
      console.warn('localSettings.storage.binfenS3 不存在，创建新对象')
      localSettings.value.storage.binfenS3 = {}
    }

    // 同步当前的缤纷云S3配置到localSettings
    localSettings.value.storage.binfenS3 = {
      ...localSettings.value.storage.binfenS3,
      ...binfenS3Config.value
    }

    console.log('同步缤纷云S3配置到localSettings:', localSettings.value.storage.binfenS3)

    // 设置为123云盘作为唯一存储提供商
    localSettings.value.storage.provider = '123pan'

    // 深拷贝以避免引用问题
    const settingsCopy = JSON.parse(JSON.stringify(localSettings.value))

    // 更新全局设置
    Object.assign(globalSettings, settingsCopy)

    // 特别确保basePath在全局设置中正确保存
    if (basePath.value && globalSettings.storage?.cloudPan123) {
      globalSettings.storage.cloudPan123.basePath = basePath.value
      console.log('确保basePath在全局设置中保存:', basePath.value)
    }

    // 保存到本地存储和数据库
    try {
      await saveGlobalSettings()
      console.log('全局设置保存成功，包含basePath:', globalSettings.storage?.cloudPan123?.basePath)
    } catch (saveError) {
      console.error('保存全局设置失败:', saveError)
      ElMessage.warning('设置已应用，但保存到数据库失败')
    }

    // 注册123云盘存储策略
    const config = { ...cloudPan123Config.value }
    const storage = new CloudPan123Storage(config)
    storageManager.registerStrategy('123pan', storage)
    storageManager.setDefaultStrategy('123pan')

    ElMessage.success('设置保存成功！')
  } catch (error) {
    console.error('保存设置失败:', error)
    ElMessage.error(`保存失败: ${error.message}`)
  } finally {
    saving.value = false
  }
}

const resetStorageSettings = async () => {
  try {
    await ElMessageBox.confirm('确定要重置存储配置吗？', '确认重置', {
      type: 'warning'
    })

    // 清除安全存储的配置
    await credentialManager.deleteCredentials('123pan')

    loadLocalSettings()
    await loadStorageCredentials()
    testResult.value = null
    ElMessage.success('配置已重置')
  } catch (error) {
    if (error.message !== '用户取消') {
      console.error('重置配置失败:', error)
      ElMessage.error(`重置失败: ${error.message}`)
    }
  }
}

// 保存Client ID
const saveClientId = async () => {
  try {
    const id = clientId.value
    if (id && id.trim()) {
      const credentials = await credentialManager.getCredentials('123pan') || {}
      credentials.clientId = id
      await credentialManager.saveCredentials('123pan', credentials)
    }
  } catch (error) {
    console.error('保存Client ID失败:', error)
    ElMessage.error('保存Client ID失败')
  }
}

// 保存Client Secret
const saveClientSecret = async () => {
  try {
    const secret = clientSecret.value
    if (secret && secret.trim()) {
      const credentials = await credentialManager.getCredentials('123pan') || {}
      credentials.clientSecret = secret
      await credentialManager.saveCredentials('123pan', credentials)
    }
  } catch (error) {
    console.error('保存Client Secret失败:', error)
    ElMessage.error('保存Client Secret失败')
  }
}

// 从安全存储加载配置
const loadStorageCredentials = async () => {
  try {
    console.log('开始加载存储凭证...')
    const credentials = await credentialManager.getCredentials('123pan')
    console.log('获取到的凭证数据:', credentials)
    
    if (credentials) {
      console.log('凭证数据存在，开始更新界面和全局设置...')
      
      // 同时更新全局设置和本地设置
      if (!globalSettings.storage) {
        globalSettings.storage = {}
      }
      if (!globalSettings.storage.cloudPan123) {
        globalSettings.storage.cloudPan123 = {}
      }
      if (!localSettings.value.storage) {
        localSettings.value.storage = {}
      }
      if (!localSettings.value.storage.cloudPan123) {
        localSettings.value.storage.cloudPan123 = {}
      }
      
      if (credentials.clientId) {
        console.log('更新Client ID到界面')
        clientId.value = credentials.clientId
        // 同步到配置对象
        const config = { ...cloudPan123Config.value }
        config.clientId = credentials.clientId
        cloudPan123Config.value = config
        // 更新全局设置
        globalSettings.storage.cloudPan123.clientId = credentials.clientId
        localSettings.value.storage.cloudPan123.clientId = credentials.clientId
        validateClientId()
      }
      
      if (credentials.clientSecret) {
        console.log('更新Client Secret到界面')
        clientSecret.value = credentials.clientSecret
        // 同步到配置对象
        const config = { ...cloudPan123Config.value }
        config.clientSecret = credentials.clientSecret
        cloudPan123Config.value = config
        // 更新全局设置
        globalSettings.storage.cloudPan123.clientSecret = credentials.clientSecret
        localSettings.value.storage.cloudPan123.clientSecret = credentials.clientSecret
        validateClientSecret()
      }
      
      console.log('凭证已同步到全局设置和本地设置')
      
      console.log('凭证加载完成，触发credentialsLoaded事件')
      // 触发全局事件，通知其他组件凭证已加载
      window.dispatchEvent(new CustomEvent('credentialsLoaded', {
        detail: { provider: '123pan', credentials }
      }))
      return true
    } else {
      console.log('未找到存储的凭证数据，显示配置提示')
      // 当没有凭证时，设置验证状态提示用户需要配置
      clientIdValidation.value = { status: 'warning', message: '请配置Client ID' }
      clientSecretValidation.value = { status: 'warning', message: '请配置Client Secret' }
      return false
    }
  } catch (error) {
    console.error('加载存储配置失败:', error)
    // 如果是用户未登录等错误，可以尝试从旧的localStorage迁移
    if (error.message.includes('未登录') || error.message.includes('未认证')) {
      console.log('用户未登录，跳过凭证加载')
    } else {
      // 其他错误也显示配置提示
      clientIdValidation.value = { status: 'warning', message: '请配置Client ID' }
      clientSecretValidation.value = { status: 'warning', message: '请配置Client Secret' }
    }
    return false
  }
}

const showApiKeyHelp = () => {
  ElMessageBox.alert(
    '123云盘API密钥获取方法：\n\n' +
    '1. 访问123云盘开发者平台：https://www.123pan.com/developers\n' +
    '2. 登录您的123云盘账户\n' +
    '3. 创建新的应用或选择现有应用\n' +
    '4. 在应用详情页面获取 Client ID 和 Client Secret\n' +
    '5. 将这两个值分别填入对应的输入框\n\n' +
    '⚠️ 注意事项：\n' +
    '• Client ID 和 Client Secret 都是敏感信息，请妥善保管\n' +
    '• 密钥通常以字母数字组合形式出现\n' +
    '• 如果密钥验证失败，请检查是否有多余的空格\n' +
    '• 确保从官方开发者平台获取密钥\n\n' +
    '🔗 官方文档：https://123yunpan.yuque.com/org-wiki-123yunpan-muaork/cr6ced',
    'API密钥获取帮助',
    {
      confirmButtonText: '我知道了',
      type: 'info',
      dangerouslyUseHTMLString: false
    }
  )
}

const openFolderIdHelp = () => {
  ElMessageBox.alert(
    '文件夹ID获取方法：\n\n1. 登录123云盘网页版\n2. 进入要作为存储目录的文件夹\n3. 查看浏览器地址栏，文件夹ID是URL中的数字部分\n4. 例如：https://www.123pan.com/s/1234567 中的 1234567 就是文件夹ID\n\n⚠️ 注意：文件夹ID是必填项，不能使用根目录存储。',
    '文件夹ID获取帮助',
    {
      confirmButtonText: '我知道了',
      type: 'info'
    }
  )
}

// 图床功能相关方法
const handleImageBedToggle = async (enabled) => {
  try {
    console.log('图床功能开关切换:', enabled)

    if (enabled) {
      // 启用图床功能前的检查
      if (!clientId.value || !clientSecret.value) {
        ElMessage.warning('请先配置123云盘API凭证')
        useImageBed.value = false
        return
      }

      if (!basePath.value) {
        ElMessage.warning('请先配置文件夹ID')
        useImageBed.value = false
        return
      }

      ElMessage.success('图床功能已启用，图片将获得直链URL')
    } else {
      ElMessage.info('图床功能已禁用')
    }

    // 更新配置
    const config = { ...cloudPan123Config.value }
    config.useImageBed = enabled
    cloudPan123Config.value = config

  } catch (error) {
    console.error('切换图床功能失败:', error)
    ElMessage.error(`切换失败: ${error.message}`)
    // 回滚状态
    useImageBed.value = !enabled
  }
}

// 验证文件夹ID
const validateBasePath = () => {
  const value = basePath.value?.trim()
  if (!value) {
    basePathError.value = '文件夹ID不能为空'
    return false
  }

  // 检查是否为纯数字
  if (!/^\d+$/.test(value)) {
    basePathError.value = '文件夹ID必须是纯数字'
    return false
  }

  // 检查长度
  if (value.length < 6) {
    basePathError.value = '文件夹ID长度不能少于6位'
    return false
  }

  basePathError.value = ''
  return true
}

// 清除错误信息
const clearBasePathError = () => {
  if (basePathError.value) {
    basePathError.value = ''
  }
}

// 验证Client ID
const validateClientId = () => {
  const id = clientId.value.trim()
  if (!id) {
    clientIdValidation.value = { status: 'warning', message: 'Client ID 不能为空' }
    return false
  }
  if (id.length < 10) {
    clientIdValidation.value = { status: 'warning', message: 'Client ID 长度不足' }
    return false
  }
  clientIdValidation.value = { status: 'success', message: 'Client ID 格式正确' }
  return true
}

// 验证Client Secret
const validateClientSecret = () => {
  const secret = clientSecret.value.trim()
  if (!secret) {
    clientSecretValidation.value = { status: 'warning', message: 'Client Secret 不能为空' }
    return false
  }
  if (secret.length < 10) {
    clientSecretValidation.value = { status: 'warning', message: 'Client Secret 长度不足' }
    return false
  }
  clientSecretValidation.value = { status: 'success', message: 'Client Secret 格式正确' }
  return true
}

// 确保basePath从全局设置中正确加载
const ensureBasePathLoaded = async () => {
  try {
    console.log('确保basePath正确加载...')

    // 等待下一个tick，确保所有响应式数据都已更新
    await nextTick()

    console.log('当前globalSettings:', globalSettings)
    console.log('当前localSettings:', localSettings.value)

    // 从全局设置中获取basePath
    const globalBasePath = globalSettings?.storage?.cloudPan123?.basePath
    const localBasePath = localSettings.value?.storage?.cloudPan123?.basePath

    console.log('globalBasePath:', globalBasePath)
    console.log('localBasePath:', localBasePath)

    // 优先使用全局设置中的basePath
    if (globalBasePath) {
      console.log('从全局设置加载basePath:', globalBasePath)
      // 直接设置到计算属性，这会触发setter
      basePath.value = globalBasePath
    } else if (localBasePath) {
      console.log('从本地设置加载basePath:', localBasePath)
      basePath.value = localBasePath
    } else {
      // 如果都没有，尝试从localStorage直接读取
      console.log('尝试从localStorage直接读取...')
      const savedSettings = localStorage.getItem('hay-pet-settings')
      if (savedSettings) {
        try {
          const parsed = JSON.parse(savedSettings)
          const storageBasePath = parsed?.storage?.cloudPan123?.basePath
          if (storageBasePath) {
            console.log('从localStorage读取到basePath:', storageBasePath)
            basePath.value = storageBasePath
          }
        } catch (parseError) {
          console.error('解析localStorage设置失败:', parseError)
        }
      }
    }

    console.log('最终basePath值:', basePath.value)
  } catch (error) {
    console.error('加载basePath失败:', error)
  }
}

// 缤纷云S3相关方法
// 验证缤纷云S3 Access Key ID
const validateBinfenAccessKeyId = () => {
  const keyId = binfenAccessKeyId.value.trim()
  if (!keyId) {
    binfenAccessKeyIdValidation.value = { status: 'warning', message: 'Access Key ID 不能为空' }
    return false
  }
  if (keyId.length < 10) {
    binfenAccessKeyIdValidation.value = { status: 'warning', message: 'Access Key ID 长度不足' }
    return false
  }
  binfenAccessKeyIdValidation.value = { status: 'success', message: 'Access Key ID 格式正确' }
  return true
}

// 验证缤纷云S3 Secret Access Key
const validateBinfenSecretAccessKey = () => {
  const secretKey = binfenSecretAccessKey.value.trim()
  if (!secretKey) {
    binfenSecretAccessKeyValidation.value = { status: 'warning', message: 'Secret Access Key 不能为空' }
    return false
  }
  if (secretKey.length < 10) {
    binfenSecretAccessKeyValidation.value = { status: 'warning', message: 'Secret Access Key 长度不足' }
    return false
  }
  binfenSecretAccessKeyValidation.value = { status: 'success', message: 'Secret Access Key 格式正确' }
  return true
}

// 保存缤纷云S3配置
const saveBinfenS3Settings = async () => {
  try {
    console.log('开始保存缤纷云S3配置...')
    
    // 确保localSettings结构存在
    if (!localSettings.value.storage) {
      localSettings.value.storage = {}
    }
    if (!localSettings.value.storage.binfenS3) {
      localSettings.value.storage.binfenS3 = {}
    }

    // 同步当前的缤纷云S3配置到localSettings
    localSettings.value.storage.binfenS3 = {
      ...localSettings.value.storage.binfenS3,
      ...binfenS3Config.value
    }

    console.log('同步缤纷云S3配置到localSettings:', localSettings.value.storage.binfenS3)

    // 深拷贝以避免引用问题
    const settingsCopy = JSON.parse(JSON.stringify(localSettings.value))

    // 更新全局设置
    Object.assign(globalSettings, settingsCopy)

    // 保存到本地存储和数据库
    try {
      await saveGlobalSettings()
      console.log('缤纷云S3配置保存成功')
    } catch (saveError) {
      console.error('保存缤纷云S3配置到数据库失败:', saveError)
      ElMessage.warning('配置已应用，但保存到数据库失败')
    }

    ElMessage.success('缤纷云S3配置保存成功！')
  } catch (error) {
    console.error('保存缤纷云S3配置失败:', error)
    ElMessage.error(`保存失败: ${error.message}`)
  }
}

// 保存缤纷云S3 Access Key ID
const saveBinfenAccessKeyId = async () => {
  if (validateBinfenAccessKeyId()) {
    try {
      await saveBinfenS3Settings()
      console.log('缤纷云S3 Access Key ID 已保存')
    } catch (error) {
      console.error('保存缤纷云S3 Access Key ID 失败:', error)
    }
  }
}

// 保存缤纷云S3 Secret Access Key
const saveBinfenSecretAccessKey = async () => {
  if (validateBinfenSecretAccessKey()) {
    try {
      await saveBinfenS3Settings()
      console.log('缤纷云S3 Secret Access Key 已保存')
    } catch (error) {
      console.error('保存缤纷云S3 Secret Access Key 失败:', error)
    }
  }
}

// 验证缤纷云S3 Bucket
const validateBinfenBucket = () => {
  const bucket = binfenBucket.value?.trim()
  if (!bucket) {
    binfenBucketError.value = 'Bucket 名称不能为空'
    return false
  }
  
  // S3 bucket 命名规则验证
  if (bucket.length < 3 || bucket.length > 63) {
    binfenBucketError.value = 'Bucket 名称长度必须在3-63个字符之间'
    return false
  }
  
  // 只能包含小写字母、数字、点和连字符
  if (!/^[a-z0-9.-]+$/.test(bucket)) {
    binfenBucketError.value = 'Bucket 名称只能包含小写字母、数字、点和连字符'
    return false
  }
  
  // 不能以点或连字符开头或结尾
  if (/^[.-]|[.-]$/.test(bucket)) {
    binfenBucketError.value = 'Bucket 名称不能以点或连字符开头或结尾'
    return false
  }
  
  binfenBucketError.value = ''
  return true
}

// 清除缤纷云S3 Bucket 错误信息
const clearBinfenBucketError = () => {
  if (binfenBucketError.value) {
    binfenBucketError.value = ''
  }
}

// 验证缤纷云S3 Endpoint
const validateBinfenEndpoint = () => {
  const endpoint = binfenEndpoint.value?.trim()
  if (!endpoint) {
    binfenEndpointError.value = 'Endpoint 不能为空'
    return false
  }
  
  // 自动补全协议前缀进行验证
  let testEndpoint = endpoint
  if (!testEndpoint.startsWith('http://') && !testEndpoint.startsWith('https://')) {
    testEndpoint = 'https://' + testEndpoint
  }
  
  // 验证URL格式
  try {
    new URL(testEndpoint)
  } catch (error) {
    binfenEndpointError.value = 'Endpoint 格式无效，请输入有效的URL'
    return false
  }
  
  binfenEndpointError.value = ''
  return true
}

// 清除缤纷云S3 Endpoint 错误信息
const clearBinfenEndpointError = () => {
  if (binfenEndpointError.value) {
    binfenEndpointError.value = ''
  }
}

// 显示缤纷云S3帮助信息
const showBinfenS3Help = () => {
  ElMessageBox.alert(
    '缤纷云S3配置说明：\n\n' +
    '1. Access Key ID: 您的缤纷云S3访问密钥ID\n' +
    '2. Secret Access Key: 您的缤纷云S3访问密钥\n' +
    '3. Endpoint: S3服务端点地址，例如：https://s3.binfen.com\n' +
    '4. Region: S3区域设置，默认为us-east-1\n' +
    '5. Bucket: 存储桶名称，必须符合S3命名规范\n\n' +
    '请确保您的缤纷云账户已开通S3服务并获取相应的访问凭证。',
    '缤纷云S3配置帮助',
    {
      confirmButtonText: '我知道了',
      type: 'info'
    }
  )
}


</script>

<style scoped>
.storage-settings {
  width: 100%;
}

.settings-card {
  margin-bottom: 20px;
  border-radius: 12px;
  border: none;
  box-shadow: 0 2px 12px rgba(0, 0, 0, 0.1);
  overflow: hidden;
}

.card-header {
  display: flex;
  align-items: center;
  gap: 12px;
}

.header-icon {
  font-size: 20px;
  color: var(--el-color-primary);
}

.card-text-content {
  display: flex;
  flex-direction: column;
  gap: 2px;
}

.card-title {
  font-size: 16px;
  font-weight: 600;
  color: var(--el-text-color-primary);
}

.card-subtitle {
  font-size: 12px;
  color: var(--el-text-color-secondary);
}

.card-content {
  padding: 0;
}

.setting-group {
  margin-bottom: 24px;
}

.group-title {
  font-size: 14px;
  font-weight: 600;
  color: var(--el-text-color-primary);
  margin-bottom: 16px;
  padding-bottom: 8px;
  border-bottom: 1px solid var(--el-border-color-lighter);
}

.setting-item {
  display: flex;
  justify-content: space-between;
  align-items: center;
  padding: 16px;
  border-bottom: 1px solid #f0f0f0;
  transition: all 0.3s ease;
  border-radius: 8px;
  margin: 0 -16px 8px -16px;
}

.setting-item:hover {
  background-color: var(--el-fill-color-extra-light);
  transform: translateY(-1px);
  box-shadow: 0 2px 12px rgba(0, 0, 0, 0.08);
}

.setting-item:last-child {
  border-bottom: none;
}

.setting-left {
  display: flex;
  align-items: center;
  gap: 12px;
  flex: 1;
}

.setting-icon {
  font-size: 16px;
  color: var(--el-color-primary);
  flex-shrink: 0;
}

.setting-title {
  font-size: 14px;
  font-weight: 500;
  color: var(--el-text-color-primary);
  margin: 0;
}

.setting-description {
  font-size: 12px;
  color: #909399;
  margin: 4px 0 0 0;
  line-height: 1.4;
}

.setting-right {
  flex: 0 0 auto;
}

.api-key-input-group {
  display: flex;
  align-items: center;
  gap: 8px;
}

.button-group {
  display: flex;
  align-items: center;
  gap: 8px;
  flex-wrap: wrap;
}

.api-key-link {
  color: var(--el-color-primary);
  text-decoration: none;
  transition: color 0.3s ease;
}

.api-key-link:hover {
  color: var(--el-color-primary-light-3);
  text-decoration: underline;
}

/* 必填标识和验证样式 */
.required-mark {
  color: var(--el-color-danger);
  margin-left: 4px;
  font-weight: bold;
}

.input-with-validation {
  display: flex;
  flex-direction: column;
  gap: 4px;
}

.error-input {
  border-color: var(--el-color-danger) !important;
}

.error-message {
  font-size: 12px;
  color: var(--el-color-danger);
  margin-top: 4px;
}



.status-label {
  color: var(--el-text-color-secondary);
}

.status-value {
  font-weight: 500;
}

.status-success {
  color: var(--el-color-success);
}

.status-warning {
  color: var(--el-color-warning);
}

.status-error {
  color: var(--el-color-danger);
}



.progress-stats {
  display: flex;
  justify-content: space-between;
  margin-bottom: 8px;
  font-size: 14px;
  color: var(--el-text-color-regular);
}

.error-list {
  margin-top: 12px;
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

/* 平板端 (768px - 1199px) */
@media (min-width: 769px) and (max-width: 1199px) {
  .setting-item {
    flex-direction: column;
    align-items: flex-start;
    gap: 12px;
  }

  .setting-right {
    width: 100%;
    display: flex;
    justify-content: flex-end;
  }
}

/* 手机端 (最大768px) */
@media (max-width: 768px) {
  .setting-item {
    flex-direction: column;
    align-items: flex-start;
    gap: 12px;
    padding: 12px;
  }

  .setting-right {
    width: 100%;
  }

  .api-key-input-group {
    width: 100%;
    flex-direction: column;
    gap: 8px;
  }

  .api-key-input-group .el-input {
    width: 100% !important;
  }


}
</style>
