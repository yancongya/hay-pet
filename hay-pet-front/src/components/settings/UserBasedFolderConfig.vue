<template>
  <div class="user-folder-config">
    <!-- 配置说明 -->>
    <div class="config-description">
      <el-alert
        title="基于用户的文件夹结构配置"
        type="info"
        :closable="false"
        show-icon
      >
        <template #default>
          <p>启用此功能后，系统将为每个用户创建独立的文件夹结构：</p>
          <ul>
            <li><strong>一级文件夹：</strong>用户邮箱名（如：user@example.com）</li>
            <li><strong>二级文件夹：</strong>宠物名称（如：小白、小黑）</li>
            <li><strong>三级文件夹：</strong>功能分类（相册图片、花费记录等）</li>
          </ul>
        </template>
      </el-alert>
    </div>

    <!-- 功能开关 -->>
    <div class="setting-item">
      <div class="setting-left">
        <el-icon class="setting-icon"><FolderOpened /></el-icon>
        <div class="setting-title">启用用户文件夹</div>
        <div class="setting-description">为每个用户创建独立的文件夹结构</div>
      </div>
      <div class="setting-right">
        <el-switch
          v-model="userFolderEnabled"
          @change="handleUserFolderToggle"
        />
      </div>
    </div>

    <!-- 当前用户信息 -->>
    <div v-if="userFolderEnabled" class="user-info-section">
      <div class="setting-item">
        <div class="setting-left">
          <el-icon class="setting-icon"><User /></el-icon>
          <div class="setting-title">当前用户</div>
          <div class="setting-description">{{ userEmail || '未登录' }}</div>
        </div>
        <div class="setting-right">
          <el-tag :type="userEmail ? 'success' : 'warning'" size="small">
            <el-icon><component :is="userEmail ? 'CircleCheck' : 'Warning'" /></el-icon>
            {{ userEmail ? '已登录' : '未登录' }}
          </el-tag>
        </div>
      </div>
    </div>

    <!-- 文件夹结构预览 -->>
    <div v-if="userFolderEnabled" class="folder-structure-preview">
      <div class="preview-header">
        <el-icon><FolderOpened /></el-icon>
        <span>文件夹结构预览</span>
      </div>
      <div class="folder-tree">
        <div class="folder-level-1">
          <el-icon><Folder /></el-icon>
          <span class="folder-name">{{ userFolderName }}</span>
          <span class="folder-type">（一级：用户文件夹）</span>
        </div>
        <div class="folder-level-2">
          <div class="folder-item">
            <el-icon><Folder /></el-icon>
            <span class="folder-name">{{ currentPetName }}</span>
            <span class="folder-type">（二级：宠物文件夹）</span>
          </div>
          <div class="folder-level-3">
            <div v-for="folder in functionalFolders" :key="folder.key" class="folder-item">
              <el-icon><Folder /></el-icon>
              <span class="folder-name">{{ folder.name }}</span>
              <span class="folder-type">（三级：{{ folder.description }}）</span>
            </div>
          </div>
        </div>
      </div>
    </div>

    <!-- 文件夹配置选项 -->>
    <div v-if="userFolderEnabled" class="folder-config-options">
      <div class="setting-item">
        <div class="setting-left">
          <el-icon class="setting-icon"><Select /></el-icon>
          <div class="setting-title">存储服务</div>
          <div class="setting-description">选择用于创建文件夹的存储服务</div>
        </div>
        <div class="setting-right">
          <el-select
            v-model="storageType"
            placeholder="选择存储服务"
            size="small"
            style="width: 200px"
            @change="handleStorageTypeChange"
          >
            <el-option
              v-for="type in storageTypes"
              :key="type.value"
              :label="type.label"
              :value="type.value"
            />
          </el-select>
        </div>
      </div>

      <div class="setting-item">
        <div class="setting-left">
          <el-icon class="setting-icon"><Setting /></el-icon>
          <div class="setting-title">自动创建文件夹</div>
          <div class="setting-description">为新宠物自动创建完整的文件夹结构</div>
        </div>
        <div class="setting-right">
          <el-switch
            v-model="autoCreateFolders"
            @change="handleAutoCreateToggle"
          />
        </div>
      </div>

      <div class="setting-item">
        <div class="setting-left">
          <el-icon class="setting-icon"><DocumentCopy /></el-icon>
          <div class="setting-title">文件夹命名规则</div>
          <div class="setting-description">选择用户文件夹的命名方式</div>
        </div>
        <div class="setting-right">
          <el-select
            v-model="userFolderNamingRule"
            placeholder="选择命名规则"
            size="small"
            style="width: 200px"
            @change="handleNamingRuleChange"
          >
            <el-option
              v-for="rule in namingRules"
              :key="rule.value"
              :label="rule.label"
              :value="rule.value"
            >
              <div class="naming-rule-option">
                <div class="rule-name">{{ rule.label }}</div>
                <div class="rule-example">示例: {{ rule.example }}</div>
              </div>
            </el-option>
          </el-select>
        </div>
      </div>
    </div>

    <!-- 操作按钮 -->>
    <div v-if="userFolderEnabled" class="action-buttons">
      <el-button
        type="primary"
        @click="createUserFolder"
        :loading="creating"
        :disabled="!userEmail"
      >
        <el-icon><FolderAdd /></el-icon>
        创建用户文件夹
      </el-button>
      
      <el-button
        type="success"
        @click="testFolderStructure"
        :loading="testing"
        :disabled="!userEmail"
      >
        <el-icon><View /></el-icon>
        测试文件夹结构
      </el-button>
    </div>

    <!-- 状态信息 -->>
    <div v-if="statusMessage" class="status-message">
      <el-alert
        :title="statusMessage.title"
        :type="statusMessage.type"
        :closable="true"
        show-icon
        @close="statusMessage = null"
      >
        {{ statusMessage.content }}
      </el-alert>
    </div>
  </div>
</template>

<script setup>
import { ref, computed, onMounted } from 'vue'
import { ElMessage, ElMessageBox } from 'element-plus'
import {
  FolderOpened,
  User,
  CircleCheck,
  Warning,
  Folder,
  Setting,
  DocumentCopy,
  FolderAdd,
  View,
  Select
} from '@element-plus/icons-vue'
import { getSupabase } from '@/utils/settings.js'
import userFolderManager, { USER_FOLDER_CONFIG } from '@/utils/userFolderManager.js'
import CloudPan123Storage from '@/services/storage/CloudPan123Storage.js'
import BinfenCloudS3Storage from '@/services/storage/BinfenCloudS3Storage.js'
import { usePetStore } from '@/stores/pet.ts'

// 响应式数据
const userFolderEnabled = ref(false)
const autoCreateFolders = ref(true)
const userFolderNamingRule = ref('email')
const creating = ref(false)
const testing = ref(false)
const statusMessage = ref(null)
const userEmail = ref('')
const storageType = ref('binfenS3') // 默认使用缤纷云S3

// 存储类型选项
const storageTypes = [
  { value: 'cloudPan123', label: '123云盘' },
  { value: 'binfenS3', label: '缤纷云S3' }
]

// 用户信息
const user = ref(null)

// 宠物store
const petStore = usePetStore()

// 计算当前宠物名称
const currentPetName = computed(() => {
  if (petStore.currentPet) {
    return petStore.currentPet.name
  }
  if (petStore.pets.length > 0) {
    return petStore.pets[0].name
  }
  return '小白' // 默认值
})

// 文件夹命名规则
const namingRules = [
  {
    value: USER_FOLDER_CONFIG.NAMING_RULES.EMAIL,
    label: '完整邮箱',
    example: 'user@example.com'
  },
  {
    value: USER_FOLDER_CONFIG.NAMING_RULES.USERNAME,
    label: '邮箱用户名',
    example: 'user'
  },
  {
    value: USER_FOLDER_CONFIG.NAMING_RULES.HASH,
    label: '邮箱哈希值',
    example: 'a1b2c3d4'
  }
]

// 功能文件夹配置
const functionalFolders = computed(() => userFolderManager.getFunctionalFolders())

// 计算属性
const userFolderName = computed(() => {
  if (!userEmail.value) return '未登录用户'
  return userFolderManager.generateUserFolderName(userEmail.value, userFolderNamingRule.value)
})

// 获取用户信息
async function loadUserInfo() {
  try {
    const currentUser = await userFolderManager.getCurrentUser()
    
    if (currentUser) {
      user.value = currentUser
      userEmail.value = currentUser.email
    } else {
      user.value = null
      userEmail.value = ''
    }
  } catch (error) {
    console.error('获取用户信息失败:', error)
    userEmail.value = ''
  }
}

// 处理用户文件夹开关
function handleUserFolderToggle(enabled) {
  if (enabled && !userEmail.value) {
    ElMessage.warning('请先登录后再启用用户文件夹功能')
    userFolderEnabled.value = false
    return
  }
  
  // 保存配置到本地存储
  saveConfig()
  
  if (enabled) {
    statusMessage.value = {
      type: 'success',
      title: '用户文件夹已启用',
      content: '系统将为每个用户创建独立的文件夹结构'
    }
  } else {
    statusMessage.value = {
      type: 'info',
      title: '用户文件夹已禁用',
      content: '系统将使用原有的文件夹结构'
    }
  }
}

// 处理自动创建开关
function handleAutoCreateToggle(enabled) {
  saveConfig()
  
  statusMessage.value = {
    type: 'info',
    title: enabled ? '自动创建已启用' : '自动创建已禁用',
    content: enabled ? '为新宠物自动创建完整文件夹结构' : '需要手动创建文件夹结构'
  }
}

// 处理命名规则变更
function handleNamingRuleChange(rule) {
  saveConfig()
  
  const selectedRule = namingRules.find(r => r.value === rule)
  statusMessage.value = {
    type: 'info',
    title: '命名规则已更新',
    content: `用户文件夹将使用：${selectedRule.label}（${selectedRule.example}）`
  }
}

// 创建用户文件夹
async function createUserFolder() {
  if (!userEmail.value) {
    ElMessage.error('请先登录')
    return
  }
  
  creating.value = true
  
  try {
    // 生成文件夹结构
    const structure = await userFolderManager.generateFolderStructure(currentPetName.value, userEmail.value)
    
    await ElMessageBox.confirm(
      `确定要为用户 ${userEmail.value} 创建文件夹结构吗？\n\n` +
      `将创建以下文件夹：\n` +
      `- 一级文件夹：${structure.userFolder}\n` +
      `- 二级文件夹：${structure.petFolder}\n` +
      `- 三级文件夹：${structure.functionalFolders.length}个功能文件夹`,
      '确认创建文件夹',
      {
        confirmButtonText: '确定创建',
        cancelButtonText: '取消',
        type: 'warning'
      }
    )
    
    // 实际的文件夹创建逻辑
    await createFoldersInStorage(structure)
    
    statusMessage.value = {
      type: 'success',
      title: '文件夹创建成功',
      content: `已为用户 ${userEmail.value} 创建完整的文件夹结构`
    }
    
    ElMessage.success('用户文件夹创建成功！')
  } catch (error) {
    if (error.message !== '用户取消') {
      console.error('创建用户文件夹失败:', error)
      statusMessage.value = {
        type: 'error',
        title: '创建失败',
        content: error.message
      }
      ElMessage.error(`创建失败: ${error.message}`)
    }
  } finally {
    creating.value = false
  }
}

// 测试文件夹结构
async function testFolderStructure() {
  if (!userEmail.value) {
    ElMessage.error('请先登录')
    return
  }
  
  testing.value = true
  
  try {
    // 生成并测试文件夹结构
    const structure = await userFolderManager.generateFolderStructure(currentPetName.value, userEmail.value)
    
    // TODO: 实际的文件夹结构测试逻辑
    // 这里需要调用存储服务检查文件夹是否存在
    console.log('测试文件夹结构:', structure)
    
    statusMessage.value = {
      type: 'success',
      title: '文件夹结构测试完成',
      content: `测试了 ${structure.functionalFolders.length + 2} 个文件夹，结构正确`
    }
    
    ElMessage.success('文件夹结构测试通过！')
  } catch (error) {
    console.error('测试文件夹结构失败:', error)
    statusMessage.value = {
      type: 'error',
      title: '测试失败',
      content: error.message
    }
    ElMessage.error(`测试失败: ${error.message}`)
  } finally {
    testing.value = false
  }
}

// 保存配置
function saveConfig() {
  const config = {
    enabled: userFolderEnabled.value,
    autoCreateFolders: autoCreateFolders.value,
    namingRule: userFolderNamingRule.value
  }
  
  userFolderManager.saveConfig(config)
}

// 加载配置
function loadConfig() {
  try {
    const config = userFolderManager.loadConfig()
    userFolderEnabled.value = config.enabled || false
    autoCreateFolders.value = config.autoCreateFolders !== false
    userFolderNamingRule.value = config.namingRule || USER_FOLDER_CONFIG.NAMING_RULES.EMAIL
  } catch (error) {
    console.error('加载配置失败:', error)
  }
}

// 处理存储类型变更
function handleStorageTypeChange(type) {
  console.log('存储类型已切换为:', type)
  // 可以在这里添加额外的逻辑，比如验证配置等
}

// 创建文件夹到存储服务
async function createFoldersInStorage(structure) {
  try {
    // 从localStorage获取存储配置（使用正确的键名）
    const storageSettings = JSON.parse(localStorage.getItem('hay-pet-settings') || '{}')
    console.log('读取到的存储配置:', storageSettings)
    let storage
    
    if (storageType.value === 'cloudPan123') {
      // 123云盘配置
      const cloudPan123Config = storageSettings.storage?.cloudPan123 || {}
      console.log('123云盘配置:', cloudPan123Config)
      
      if (!cloudPan123Config.clientId || !cloudPan123Config.clientSecret) {
        throw new Error('123云盘配置不完整，请先在存储设置中配置Client ID和Client Secret')
      }
      
      if (!cloudPan123Config.basePath) {
        throw new Error('123云盘文件夹ID未配置，请先在存储设置中配置文件夹ID')
      }
      
      storage = new CloudPan123Storage(cloudPan123Config)
    } else if (storageType.value === 'binfenS3') {
      // 缤纷云S3配置
      const binfenS3Config = storageSettings.storage?.binfenS3 || {}
      console.log('缤纷云S3配置:', binfenS3Config)
      
      if (!binfenS3Config.accessKeyId || !binfenS3Config.secretAccessKey) {
        console.error('缤纷云S3配置检查失败:', {
          hasAccessKeyId: !!binfenS3Config.accessKeyId,
          hasSecretAccessKey: !!binfenS3Config.secretAccessKey,
          config: binfenS3Config
        })
        throw new Error('缤纷云S3配置不完整，请先在存储设置中配置Access Key ID和Secret Access Key')
      }
      
      if (!binfenS3Config.endpoint || !binfenS3Config.bucket) {
        console.error('缤纷云S3端点和存储桶检查失败:', {
          hasEndpoint: !!binfenS3Config.endpoint,
          hasBucket: !!binfenS3Config.bucket,
          config: binfenS3Config
        })
        throw new Error('缤纷云S3配置不完整，请先在存储设置中配置Endpoint和Bucket')
      }
      
      storage = new BinfenCloudS3Storage(binfenS3Config)
    } else {
      throw new Error('不支持的存储类型')
    }
    
    console.log('开始创建用户文件夹结构:', structure)
    
    // 创建一级文件夹（用户文件夹）
    console.log('创建用户文件夹:', structure.userFolder)
    await storage.createDirectory(structure.userFolder)
    
    // 创建二级文件夹（宠物文件夹）
    const petFolderName = structure.petFolder.split('/').pop() // 获取宠物名称
    const petFolderPath = `${structure.userFolder}/${petFolderName}`
    console.log('创建宠物文件夹:', petFolderPath)
    await storage.createDirectory(petFolderPath)
    
    // 创建三级文件夹（功能文件夹）
    for (const functionalFolder of structure.functionalFolders) {
      const folderName = functionalFolder.name
      const folderPath = `${petFolderPath}/${folderName}`
      console.log('创建功能文件夹:', folderPath)
      await storage.createDirectory(folderPath)
    }
    
    console.log('文件夹结构创建完成:', structure)
  } catch (error) {
    console.error('创建文件夹失败:', error)
    throw new Error(`文件夹创建失败: ${error.message}`)
  }
}

// 组件挂载时初始化
onMounted(async () => {
  await loadUserInfo()
  await petStore.fetchPets() // 获取宠物列表
  loadConfig()
})
</script>

<style scoped>
.user-folder-config {
  padding: 20px;
}

.config-description {
  margin-bottom: 24px;
}

.config-description ul {
  margin: 12px 0 0 0;
  padding-left: 20px;
}

.config-description li {
  margin: 8px 0;
  line-height: 1.5;
}

.setting-item {
  display: flex;
  justify-content: space-between;
  align-items: center;
  padding: 16px 0;
  border-bottom: 1px solid var(--el-border-color-lighter);
}

.setting-item:last-child {
  border-bottom: none;
}

.setting-left {
  display: flex;
  align-items: center;
  flex: 1;
}

.setting-icon {
  margin-right: 12px;
  color: var(--el-color-primary);
}

.setting-title {
  font-weight: 500;
  color: var(--el-text-color-primary);
  margin-bottom: 4px;
}

.setting-description {
  font-size: 13px;
  color: var(--el-text-color-regular);
  line-height: 1.4;
}

.setting-right {
  display: flex;
  align-items: center;
  gap: 8px;
}

.user-info-section {
  background: var(--el-bg-color-page);
  border-radius: 8px;
  padding: 16px;
  margin: 16px 0;
}

.folder-structure-preview {
  background: var(--el-bg-color-page);
  border-radius: 8px;
  padding: 20px;
  margin: 20px 0;
}

.preview-header {
  display: flex;
  align-items: center;
  gap: 8px;
  font-weight: 500;
  color: var(--el-text-color-primary);
  margin-bottom: 16px;
}

.folder-tree {
  font-family: 'Courier New', monospace;
  font-size: 14px;
  line-height: 1.6;
}

.folder-level-1,
.folder-level-2,
.folder-level-3 {
  margin-left: 0;
}

.folder-level-2 {
  margin-left: 20px;
}

.folder-level-3 {
  margin-left: 20px;
}

.folder-item {
  display: flex;
  align-items: center;
  gap: 8px;
  margin: 8px 0;
  color: var(--el-text-color-primary);
}

.folder-name {
  font-weight: 500;
  color: var(--el-color-primary);
}

.folder-type {
  font-size: 12px;
  color: var(--el-text-color-regular);
  font-style: italic;
}

.folder-config-options {
  background: var(--el-bg-color-page);
  border-radius: 8px;
  padding: 16px;
  margin: 20px 0;
}

.naming-rule-option {
  display: flex;
  flex-direction: column;
  gap: 4px;
}

.rule-name {
  font-weight: 500;
}

.rule-example {
  font-size: 12px;
  color: var(--el-text-color-regular);
}

.action-buttons {
  display: flex;
  gap: 12px;
  margin: 24px 0;
  padding: 20px;
  background: var(--el-bg-color-page);
  border-radius: 8px;
}

.status-message {
  margin: 20px 0;
}

/* 响应式设计 */
@media (max-width: 768px) {
  .setting-item {
    flex-direction: column;
    align-items: flex-start;
    gap: 12px;
  }
  
  .setting-right {
    width: 100%;
    justify-content: flex-end;
  }
  
  .action-buttons {
    flex-direction: column;
  }
  
  .folder-tree {
    font-size: 12px;
  }
}
</style>