<template>
  <div class="structured-storage-panel">
    <el-card>
      <template #header>
        <div class="card-header">
          <span>📁 结构化存储管理</span>
          <el-button 
            type="primary" 
            size="small" 
            @click="refreshData"
            :loading="loading"
          >
            {{ loading ? '刷新中...' : '刷新数据' }}
          </el-button>
        </div>
      </template>

      <div class="storage-content">
        <!-- 存储配置状态 -->
        <div class="config-status">
          <h4>📋 存储配置状态</h4>
          <el-descriptions :column="2" border size="small">
            <el-descriptions-item label="123云盘连接">
              <el-tag :type="configStatus.connection ? 'success' : 'danger'">
                {{ configStatus.connection ? '正常' : '异常' }}
              </el-tag>
            </el-descriptions-item>
            <el-descriptions-item label="根目录ID">
              <code>{{ configStatus.rootFolder || '未配置' }}</code>
            </el-descriptions-item>
            <el-descriptions-item label="文件夹权限">
              <el-tag :type="configStatus.permissions ? 'success' : 'warning'">
                {{ configStatus.permissions ? '正常' : '需要检查' }}
              </el-tag>
            </el-descriptions-item>
            <el-descriptions-item label="支持的数据类型">
              <el-tag size="small">{{ supportedDataTables.length }} 种</el-tag>
            </el-descriptions-item>
          </el-descriptions>
        </div>

        <!-- 宠物存储结构 -->
        <div class="pet-storage-list">
          <h4>🐾 宠物存储结构</h4>
          
          <div v-if="pets.length === 0" class="empty-state">
            <el-empty description="暂无宠物数据">
              <el-button type="primary" @click="$router.push('/pets')">
                添加宠物
              </el-button>
            </el-empty>
          </div>

          <div v-else class="pet-cards">
            <el-card 
              v-for="pet in pets" 
              :key="pet.id" 
              class="pet-card"
              shadow="hover"
            >
              <template #header>
                <div class="pet-header">
                  <div class="pet-info">
                    <el-avatar 
                      :src="pet.avatar_url" 
                      :size="32"
                      class="pet-avatar"
                    >
                      {{ pet.name.charAt(0) }}
                    </el-avatar>
                    <span class="pet-name">{{ pet.name }}</span>
                  </div>
                  <div class="pet-actions">
                    <el-button 
                      size="small" 
                      @click="initializePetStorage(pet)"
                      :loading="pet.initializing"
                    >
                      {{ pet.initializing ? '初始化中...' : '初始化存储' }}
                    </el-button>
                    <el-button 
                      size="small" 
                      type="info"
                      @click="getPetStorageStats(pet)"
                      :loading="pet.loadingStats"
                    >
                      {{ pet.loadingStats ? '加载中...' : '查看统计' }}
                    </el-button>
                  </div>
                </div>
              </template>

              <!-- 文件夹结构 -->
              <div v-if="pet.folderStructure" class="folder-structure">
                <div class="main-folder">
                  <el-icon><Folder /></el-icon>
                  <span>{{ pet.folderStructure.petName }}</span>
                  <el-tag size="small" type="success">主文件夹</el-tag>
                </div>
                
                <div class="sub-folders">
                  <div 
                    v-for="(folder, dataTable) in pet.folderStructure.subFolders"
                    :key="dataTable"
                    class="sub-folder"
                  >
                    <el-icon><FolderOpened /></el-icon>
                    <span>{{ folder.folderName }}</span>
                    <el-tag size="small" :type="folder.existed ? 'info' : 'success'">
                      {{ folder.existed ? '已存在' : '新创建' }}
                    </el-tag>
                  </div>
                </div>
              </div>

              <!-- 存储统计 -->
              <div v-if="pet.storageStats" class="storage-stats">
                <h5>📊 存储统计</h5>
                <el-row :gutter="16">
                  <el-col :span="8">
                    <el-statistic title="总文件数" :value="pet.storageStats.files.totalFiles" />
                  </el-col>
                  <el-col :span="8">
                    <el-statistic title="总大小" :value="formatFileSize(pet.storageStats.files.totalSize)" />
                  </el-col>
                  <el-col :span="8">
                    <el-statistic title="文件夹数" :value="pet.storageStats.folders.totalFolders" />
                  </el-col>
                </el-row>

                <!-- 按类型统计 -->
                <div v-if="Object.keys(pet.storageStats.files.filesByType).length > 0" class="files-by-type">
                  <h6>按类型统计</h6>
                  <el-table 
                    :data="Object.entries(pet.storageStats.files.filesByType)" 
                    size="small"
                    style="width: 100%"
                  >
                    <el-table-column prop="0" label="数据类型" width="120">
                      <template #default="{ row }">
                        <el-tag size="small">{{ getDataTableName(row[0]) }}</el-tag>
                      </template>
                    </el-table-column>
                    <el-table-column prop="1.count" label="文件数" width="80" />
                    <el-table-column prop="1.size" label="大小" width="100">
                      <template #default="{ row }">
                        {{ formatFileSize(row[1].size) }}
                      </template>
                    </el-table-column>
                    <el-table-column prop="1.folderName" label="文件夹名称" />
                  </el-table>
                </div>
              </div>

              <!-- 操作按钮 -->
              <div class="pet-operations">
                <el-button-group>
                  <el-button 
                    size="small" 
                    type="warning"
                    @click="cleanupPetStorage(pet)"
                  >
                    清理存储
                  </el-button>
                  <el-button 
                    size="small" 
                    type="info"
                    @click="viewPetFiles(pet)"
                  >
                    查看文件
                  </el-button>
                </el-button-group>
              </div>
            </el-card>
          </div>
        </div>

        <!-- 支持的数据类型 -->
        <div class="supported-types">
          <h4>📋 支持的数据类型</h4>
          <el-table :data="supportedDataTables" size="small">
            <el-table-column prop="key" label="数据表" width="150" />
            <el-table-column prop="name" label="文件夹名称" width="150" />
            <el-table-column prop="description" label="描述" />
          </el-table>
        </div>
      </div>
    </el-card>
  </div>
</template>

<script setup>
import { ref, onMounted } from 'vue'
import { ElMessage, ElMessageBox } from 'element-plus'
import { Folder, FolderOpened } from '@element-plus/icons-vue'
import { StructuredStorageManager } from '@/services/storage/StructuredStorageManager.js'
import { globalSettings } from '@/utils/settings.js'
import { supabase } from '@/utils/supabase.js'

// 响应式数据
const loading = ref(false)
const pets = ref([])
const configStatus = ref({
  connection: false,
  rootFolder: null,
  permissions: false
})
const supportedDataTables = ref([])

// 存储管理器
let storageManager = null

// 初始化
onMounted(async () => {
  await initializeStorageManager()
  await loadData()
})

// 初始化存储管理器
const initializeStorageManager = async () => {
  try {
    const config = globalSettings.storage?.cloudPan123
    if (!config?.clientId || !config?.clientSecret) {
      ElMessage.warning('请先配置123云盘API凭证')
      return
    }
    
    storageManager = new StructuredStorageManager(config)
    supportedDataTables.value = storageManager.getSupportedDataTables()
    
    // 验证存储配置
    const validation = await storageManager.validateStorageConfig()
    if (validation.success) {
      configStatus.value = {
        connection: true,
        rootFolder: validation.data.rootFolder,
        permissions: true
      }
    } else {
      ElMessage.error(`存储配置验证失败: ${validation.message}`)
    }
    
  } catch (error) {
    console.error('初始化存储管理器失败:', error)
    ElMessage.error('初始化存储管理器失败')
  }
}

// 加载数据
const loadData = async () => {
  loading.value = true
  
  try {
    // 获取宠物列表
    const { data: petsData, error } = await supabase
      .from('pets')
      .select('id, name, avatar_url')
      .order('created_at', { ascending: false })
    
    if (error) {
      throw error
    }
    
    pets.value = (petsData || []).map(pet => ({
      ...pet,
      folderStructure: null,
      storageStats: null,
      initializing: false,
      loadingStats: false
    }))
    
  } catch (error) {
    console.error('加载数据失败:', error)
    ElMessage.error('加载数据失败')
  } finally {
    loading.value = false
  }
}

// 刷新数据
const refreshData = async () => {
  await loadData()
  
  if (storageManager) {
    storageManager.clearAllCache()
  }
  
  ElMessage.success('数据已刷新')
}

// 初始化宠物存储
const initializePetStorage = async (pet) => {
  if (!storageManager) {
    ElMessage.error('存储管理器未初始化')
    return
  }
  
  pet.initializing = true
  
  try {
    const result = await storageManager.initializePetStorage(pet)
    
    if (result.success) {
      pet.folderStructure = result.data.folderStructure
      ElMessage.success(`宠物 "${pet.name}" 存储结构初始化成功`)
    } else {
      ElMessage.error(`初始化失败: ${result.message}`)
    }
    
  } catch (error) {
    console.error('初始化宠物存储失败:', error)
    ElMessage.error('初始化失败')
  } finally {
    pet.initializing = false
  }
}

// 获取宠物存储统计
const getPetStorageStats = async (pet) => {
  if (!storageManager) {
    ElMessage.error('存储管理器未初始化')
    return
  }
  
  pet.loadingStats = true
  
  try {
    const result = await storageManager.getPetStorageStats(pet.id, pet.name)
    
    if (result.success) {
      pet.storageStats = result.data
      pet.folderStructure = result.data.folders.folderStructure
      ElMessage.success('统计信息加载成功')
    } else {
      ElMessage.error(`加载统计失败: ${result.message}`)
    }
    
  } catch (error) {
    console.error('获取存储统计失败:', error)
    ElMessage.error('加载统计失败')
  } finally {
    pet.loadingStats = false
  }
}

// 清理宠物存储
const cleanupPetStorage = async (pet) => {
  try {
    await ElMessageBox.confirm(
      `确定要清理宠物 "${pet.name}" 的存储结构吗？此操作不可恢复！`,
      '危险操作',
      {
        confirmButtonText: '确定清理',
        cancelButtonText: '取消',
        type: 'warning'
      }
    )
    
    if (!storageManager) {
      ElMessage.error('存储管理器未初始化')
      return
    }
    
    const result = await storageManager.cleanupPetStorage(pet.id, pet.name)
    
    if (result.success) {
      pet.folderStructure = null
      pet.storageStats = null
      ElMessage.success('存储清理成功')
    } else {
      ElMessage.error(`清理失败: ${result.message}`)
    }
    
  } catch (error) {
    if (error !== 'cancel') {
      console.error('清理存储失败:', error)
      ElMessage.error('清理失败')
    }
  }
}

// 查看宠物文件
const viewPetFiles = (pet) => {
  // 这里可以跳转到文件管理页面或打开文件浏览器
  ElMessage.info('文件浏览功能开发中...')
}

// 获取数据表显示名称
const getDataTableName = (dataTable) => {
  const found = supportedDataTables.value.find(item => item.key === dataTable)
  return found ? found.name : dataTable
}

// 格式化文件大小
const formatFileSize = (bytes) => {
  if (!bytes) return '0 B'
  const k = 1024
  const sizes = ['B', 'KB', 'MB', 'GB']
  const i = Math.floor(Math.log(bytes) / Math.log(k))
  return parseFloat((bytes / Math.pow(k, i)).toFixed(2)) + ' ' + sizes[i]
}
</script>

<style scoped>
.structured-storage-panel {
  margin-top: 20px;
}

.card-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
  font-weight: 600;
}

.storage-content {
  space-y: 24px;
}

.config-status,
.pet-storage-list,
.supported-types {
  margin-bottom: 24px;
}

.config-status h4,
.pet-storage-list h4,
.supported-types h4 {
  margin: 0 0 12px 0;
  font-size: 14px;
  color: #495057;
}

.pet-cards {
  display: grid;
  grid-template-columns: repeat(auto-fill, minmax(400px, 1fr));
  gap: 16px;
}

.pet-card {
  border-radius: 8px;
}

.pet-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
}

.pet-info {
  display: flex;
  align-items: center;
  gap: 8px;
}

.pet-name {
  font-weight: 500;
}

.pet-actions {
  display: flex;
  gap: 8px;
}

.folder-structure {
  margin-bottom: 16px;
}

.main-folder {
  display: flex;
  align-items: center;
  gap: 8px;
  padding: 8px;
  background: #f5f7fa;
  border-radius: 4px;
  margin-bottom: 8px;
}

.sub-folders {
  margin-left: 16px;
}

.sub-folder {
  display: flex;
  align-items: center;
  gap: 8px;
  padding: 4px 8px;
  margin-bottom: 4px;
}

.storage-stats {
  margin-bottom: 16px;
}

.storage-stats h5 {
  margin: 0 0 12px 0;
  font-size: 13px;
  color: #606266;
}

.files-by-type {
  margin-top: 12px;
}

.files-by-type h6 {
  margin: 0 0 8px 0;
  font-size: 12px;
  color: #909399;
}

.pet-operations {
  margin-top: 16px;
  text-align: center;
}

.empty-state {
  text-align: center;
  padding: 40px 20px;
}

@media (max-width: 768px) {
  .pet-cards {
    grid-template-columns: 1fr;
  }
  
  .pet-header {
    flex-direction: column;
    gap: 12px;
    align-items: stretch;
  }
  
  .pet-actions {
    justify-content: center;
  }
}
</style>
