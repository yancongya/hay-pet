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
        <!-- 存储提供商选择 -->
        <div class="setting-item">
          <div class="setting-left">
            <el-icon class="setting-icon"><Upload /></el-icon>
            <div class="setting-title">存储提供商</div>
            <div class="setting-description">选择文件存储服务提供商</div>
          </div>
          <div class="setting-right">
            <el-radio-group v-model="currentProvider" @change="handleProviderChange" size="small">
              <el-radio-button value="supabase">
                <el-icon><Upload /></el-icon>
                Supabase
              </el-radio-button>
              <el-radio-button value="123pan">
                <el-icon><FolderOpened /></el-icon>
                123云盘
              </el-radio-button>
            </el-radio-group>
          </div>
        </div>

        <!-- 123云盘配置 -->
        <div v-if="currentProvider === '123pan'" class="setting-group">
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
              <div class="setting-title">文件夹ID</div>
              <div class="setting-description">存储文件的目标文件夹ID（可选）</div>
            </div>
            <div class="setting-right">
              <el-input
                v-model="basePath"
                placeholder="留空使用根目录"
                size="small"
                style="width: 200px"
              />
            </div>
          </div>


        </div>

      <!-- Supabase配置信息 -->
      <div v-else class="provider-config">
        <el-divider content-position="left">Supabase配置</el-divider>
        
        <div class="setting-item">
          <label class="setting-label">存储桶</label>
          <el-input
            v-model="supabaseBucket"
            placeholder="Supabase存储桶名称"
            readonly
          />
        </div>

        <div class="setting-item">
          <label class="setting-label">最大文件大小</label>
          <el-select v-model="maxFileSizeSupabase">
            <el-option label="10MB" :value="10 * 1024 * 1024" />
            <el-option label="20MB" :value="20 * 1024 * 1024" />
            <el-option label="50MB" :value="50 * 1024 * 1024" />
          </el-select>
        </div>

        <el-alert
          type="info"
          title="Supabase存储已配置"
          description="当前使用项目内置的Supabase配置，无需额外设置"
          :closable="false"
          show-icon
        />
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
                v-if="currentProvider === '123pan'"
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

      </div>
    </el-card>
  </div>
</template>

<script setup>
import { ref, computed, watch, onMounted } from 'vue'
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
  Setting
} from '@element-plus/icons-vue'
import { globalSettings, saveSettings as saveGlobalSettings, loadSettings } from '@/utils/settings.js'
import { storageManager } from '@/services/storage/StorageManager.js'
import CloudPan123Storage from '@/services/storage/CloudPan123Storage.js'
import { apiKeyStorage } from '@/utils/apiKeyStorage.js'

// 响应式数据
const localSettings = ref({
  storage: {
    provider: 'supabase',
    cloudPan123: {
      clientId: '',
      clientSecret: '',
      baseUrl: 'https://open-api.123pan.com',
      basePath: '',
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

// 计算属性
const currentProvider = computed({
  get: () => localSettings.value.storage?.provider || 'supabase',
  set: (value) => {
    if (!localSettings.value.storage) {
      localSettings.value.storage = {}
    }
    localSettings.value.storage.provider = value
  }
})

const providerLabels = {
  'supabase': 'Supabase Storage',
  '123pan': '123云盘'
}

const canTest = computed(() => {
  if (currentProvider.value !== '123pan') return false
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
  get: () => cloudPan123Config.value.basePath || '',
  set: (value) => {
    const config = { ...cloudPan123Config.value }
    config.basePath = value
    cloudPan123Config.value = config
  }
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

// 生命周期
onMounted(() => {
  loadLocalSettings()
  loadStorageCredentials()
})

// 方法
const loadLocalSettings = () => {
  try {
    // 深拷贝全局设置，确保有默认的存储配置结构
    const settings = globalSettings ? JSON.parse(JSON.stringify(globalSettings)) : {}

    // 确保存储配置结构存在
    if (!settings.storage) {
      settings.storage = {
        provider: 'supabase',
        cloudPan123: {
          clientId: '',
          clientSecret: '',
          baseUrl: 'https://open-api.123pan.com',
          basePath: '', // 使用文件夹ID，默认为空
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
    }

    // 确保provider字段存在，但不覆盖已有的值
    if (!settings.storage.provider) {
      settings.storage.provider = 'supabase'
    }

    // 确保子配置存在
    if (!settings.storage.cloudPan123) {
      settings.storage.cloudPan123 = {
        clientId: '',
        clientSecret: '',
        baseUrl: 'https://open-api.123pan.com',
        basePath: '', // 使用文件夹ID，默认为空
        enabled: false,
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
  } catch (error) {
    console.error('加载本地设置失败:', error)
    // 使用默认设置
    localSettings.value = {
      storage: {
        provider: 'supabase',
        cloudPan123: {
          clientId: '',
          clientSecret: '',
          baseUrl: 'https://open-api.123pan.com',
          basePath: '', // 使用文件夹ID，默认为空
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
    }
  }
}

const handleProviderChange = async (provider) => {
  testResult.value = null
  ElMessage.info(`已切换到 ${providerLabels[provider]}`)

  // 立即保存provider选择
  await saveProviderChoice(provider)
}

// 保存存储提供商选择
const saveProviderChoice = async (provider) => {
  try {
    // 确保全局设置对象存在
    if (!globalSettings) {
      window.globalSettings = {}
    }

    // 确保存储配置结构存在
    if (!globalSettings.storage) {
      globalSettings.storage = {}
    }

    // 确保localSettings结构存在
    if (!localSettings.value.storage) {
      localSettings.value.storage = {}
    }

    // 更新provider选择
    localSettings.value.storage.provider = provider
    globalSettings.storage.provider = provider

    // 保存到全局设置
    Object.assign(globalSettings, localSettings.value)

    // 尝试保存到数据库
    try {
      await saveGlobalSettings()
      ElMessage.success('存储提供商已保存')
    } catch (saveError) {
      console.error('保存存储提供商选择失败:', saveError)
      ElMessage.warning('存储提供商已切换，但保存到数据库失败')
    }
  } catch (error) {
    console.error('保存存储提供商选择时出错:', error)
    ElMessage.error('保存存储提供商失败')
  }
}

const testConnection = async () => {
  testing.value = true
  testResult.value = null

  try {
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

    // 确保全局设置对象存在
    if (!globalSettings) {
      window.globalSettings = {}
    }

    // 确保存储配置结构完整
    if (!localSettings.value.storage) {
      console.warn('localSettings.storage 不存在，创建新对象')
      localSettings.value.storage = {}
    }

    // 确保子配置存在
    if (!localSettings.value.storage.cloudPan123) {
      console.warn('localSettings.storage.cloudPan123 不存在，创建新对象')
      localSettings.value.storage.cloudPan123 = { ...cloudPan123Config.value }
    }

    if (!localSettings.value.storage.supabase) {
      console.warn('localSettings.storage.supabase 不存在，创建新对象')
      localSettings.value.storage.supabase = { ...supabaseConfig.value }
    }

    // 确保provider设置正确
    localSettings.value.storage.provider = currentProvider.value

    // 深拷贝以避免引用问题
    const settingsCopy = JSON.parse(JSON.stringify(localSettings.value))

    // 更新全局设置
    Object.assign(globalSettings, settingsCopy)

    // 保存到本地存储和数据库
    try {
      await saveGlobalSettings()
    } catch (saveError) {
      console.error('保存全局设置失败:', saveError)
      ElMessage.warning('设置已应用，但保存到数据库失败')
    }

    // 如果切换到123云盘，注册存储策略
    if (currentProvider.value === '123pan') {
      const config = { ...cloudPan123Config.value }
      const storage = new CloudPan123Storage(config)
      storageManager.registerStrategy('123pan', storage)
      storageManager.setDefaultStrategy('123pan')
    } else {
      storageManager.setDefaultStrategy('supabase')
    }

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
    '文件夹ID获取方法：\n\n1. 登录123云盘网页版\n2. 进入要作为存储目录的文件夹\n3. 查看浏览器地址栏，文件夹ID是URL中的数字部分\n4. 例如：https://www.123pan.com/s/1234567 中的 1234567 就是文件夹ID\n\n如果不填写，将使用根目录作为存储位置。',
    '文件夹ID获取帮助',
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
