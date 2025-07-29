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
              </div>
              <div class="setting-description">123云盘开发者客户端ID</div>
            </div>
            <div class="setting-right">
              <div class="api-key-input-group">
                <el-input
                  v-model="clientId"
                  type="password"
                  placeholder="输入Client ID"
                  show-password
                  size="small"
                  style="width: 200px"
                  @blur="saveClientId"
                />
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
                placeholder="输入Client Secret"
                show-password
                size="small"
                style="width: 200px"
                @blur="saveClientSecret"
              />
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

        <!-- 存储目录管理 -->
        <div class="setting-group">
          <StorageDirectoryManager />
        </div>

        <!-- 数据一致性检查 -->
        <div class="setting-group">
          <DataConsistencyPanel />
        </div>

        <!-- 文件夹创建测试 -->
        <div class="setting-group">
          <FolderCreationTestPanel />
        </div>

        <!-- 结构化存储管理 -->
        <div class="setting-group">
          <StructuredStoragePanel />
        </div>

        <!-- 重复文件清理 -->
        <div class="setting-group">
          <DuplicateCleanupPanel />
        </div>

        <!-- API测试工具 -->
        <div class="setting-group">
          <ApiTestPage />
        </div>

        <!-- 文件名处理测试 -->
        <div class="setting-group">
          <FileNameTestPanel />
        </div>

        <!-- 存储功能测试 -->
        <div class="setting-group">
          <StorageTestPanel />
        </div>
      </div>
    </el-card>
  </div>
</template>

<script setup>
import { ref, computed, watch, onMounted, nextTick, inject } from 'vue'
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
  Picture
} from '@element-plus/icons-vue'
import { globalSettings, saveSettings as saveGlobalSettings, loadSettings } from '@/utils/settings.js'
import { storageManager } from '@/services/storage/StorageManager.js'
import CloudPan123Storage from '@/services/storage/CloudPan123Storage.js'
import { apiKeyStorage } from '@/utils/apiKeyStorage.js'

import StorageDirectoryManager from './StorageDirectoryManager.vue'
import DataConsistencyPanel from './DataConsistencyPanel.vue'
import DuplicateCleanupPanel from './DuplicateCleanupPanel.vue'
import StorageTestPanel from './StorageTestPanel.vue'
import ApiTestPage from './ApiTestPage.vue'
import StructuredStoragePanel from './StructuredStoragePanel.vue'
import FolderCreationTestPanel from './FolderCreationTestPanel.vue'
import FileNameTestPanel from './FileNameTestPanel.vue'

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
  if (testResult.value?.success) return '连接成功'
  if (testResult.value?.success === false) return '连接失败'
  return '测试连接'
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

// 为每个字段创建单独的响应式变量
const clientId = ref('')
const clientSecret = ref('')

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
  loadLocalSettings()
  loadStorageCredentials()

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
})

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

    localSettings.value = settings

    // 确保basePath正确同步到计算属性
    const loadedBasePath = settings?.storage?.cloudPan123?.basePath
    if (loadedBasePath && loadedBasePath !== basePath.value) {
      console.log('同步basePath到计算属性:', loadedBasePath)
      // 这里不直接设置basePath.value，而是确保cloudPan123Config正确
      // basePath计算属性会自动从cloudPan123Config中获取值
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
        }
      }
    }
  }
}



const testConnection = async () => {
  testing.value = true
  testResult.value = null

  try {
    // 验证文件夹ID
    if (!validateBasePath()) {
      ElMessage.error('请先填写正确的文件夹ID')
      testing.value = false
      return
    }

    // 确保配置存在
    if (!localSettings.value.storage || !localSettings.value.storage.cloudPan123) {
      throw new Error('123云盘配置不完整')
    }

    // 创建临时的123云盘存储实例进行测试
    const config = { ...cloudPan123Config.value }

    const storage = new CloudPan123Storage(config)

    const result = await storage.testConnection()
    testResult.value = result

    if (!result.success) {
      ElMessage.error(`连接测试失败: ${result.message}`)
    }
  } catch (error) {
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

    // 清除本地存储的配置
    apiKeyStorage.removeApiKey('123pan-client-id')
    apiKeyStorage.removeApiKey('123pan-client-secret')

    loadLocalSettings()
    testResult.value = null
    ElMessage.success('配置已重置')
  } catch (error) {
    // 用户取消
  }
}

// 保存Client ID
const saveClientId = () => {
  try {
    const id = clientId.value
    if (id && id.trim()) {
      apiKeyStorage.saveApiKey('123pan-client-id', id)
    }
  } catch (error) {
    console.error('保存Client ID失败:', error)
  }
}

// 保存Client Secret
const saveClientSecret = () => {
  try {
    const secret = clientSecret.value
    if (secret && secret.trim()) {
      apiKeyStorage.saveApiKey('123pan-client-secret', secret)
    }
  } catch (error) {
    console.error('保存Client Secret失败:', error)
  }
}

// 从本地存储加载配置
const loadStorageCredentials = () => {
  try {
    const savedClientId = apiKeyStorage.getApiKey('123pan-client-id')
    const savedClientSecret = apiKeyStorage.getApiKey('123pan-client-secret')

    if (savedClientId) {
      clientId.value = savedClientId
      // 同步到配置对象
      const config = { ...cloudPan123Config.value }
      config.clientId = savedClientId
      cloudPan123Config.value = config
    }
    if (savedClientSecret) {
      clientSecret.value = savedClientSecret
      // 同步到配置对象
      const config = { ...cloudPan123Config.value }
      config.clientSecret = savedClientSecret
      cloudPan123Config.value = config
    }


  } catch (error) {
    console.error('加载存储配置失败:', error)
  }
}

const openApiKeyHelp = () => {
  window.open('https://123yunpan.yuque.com/org-wiki-123yunpan-muaork/cr6ced', '_blank')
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
