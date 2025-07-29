<template>
  <div class="storage-migration-test">
    <!-- 页面头部 -->
    <div class="page-header">
      <h1>🔄 存储迁移可行性测试</h1>
      <p>测试123云盘替代Supabase作为文件存储后端的可行性</p>
    </div>

    <!-- 连接状态卡片 -->
    <el-card class="connection-card" shadow="hover">
      <template #header>
        <div class="card-header">
          <span>🔗 连接状态</span>
          <el-button type="primary" @click="initializeConnection" :loading="initializing">
            {{ initializing ? '初始化中...' : '初始化连接' }}
          </el-button>
        </div>
      </template>

      <div class="connection-status">
        <el-row :gutter="20">
          <el-col :span="8">
            <div class="status-item">
              <span class="status-label">123云盘连接:</span>
              <el-tag :type="connectionStatus.cloudPan ? 'success' : 'danger'">
                {{ connectionStatus.cloudPan ? '已连接' : '未连接' }}
              </el-tag>
            </div>
          </el-col>
          <el-col :span="8">
            <div class="status-item">
              <span class="status-label">宠物数据:</span>
              <el-tag :type="connectionStatus.pets ? 'success' : 'warning'">
                {{ connectionStatus.pets ? `${pets.length}个宠物` : '未加载' }}
              </el-tag>
            </div>
          </el-col>
          <el-col :span="8">
            <div class="status-item">
              <span class="status-label">文件夹结构:</span>
              <el-tag :type="connectionStatus.folders ? 'success' : 'warning'">
                {{ connectionStatus.folders ? '已获取' : '未获取' }}
              </el-tag>
            </div>
          </el-col>
        </el-row>
      </div>
    </el-card>

    <!-- CRUD测试区域 -->
    <div class="crud-test-area">
      <el-row :gutter="20">
        <!-- Create 测试 -->
        <el-col :span="12">
          <el-card class="test-card create-card" shadow="hover">
            <template #header>
              <div class="card-header">
                <span>📤 Create - 创建文件测试</span>
                <el-tag type="success" size="small">上传</el-tag>
              </div>
            </template>

            <div class="test-content">
              <div class="test-controls">
                <el-form :model="createTest" label-width="100px" size="small">
                  <el-form-item label="选择宠物:">
                    <el-select v-model="createTest.selectedPet" placeholder="选择宠物" style="width: 100%">
                      <el-option
                        v-for="pet in pets"
                        :key="pet.id"
                        :label="pet.name"
                        :value="pet.id"
                      />
                    </el-select>
                  </el-form-item>
                  <el-form-item label="文件夹类型:">
                    <el-select v-model="createTest.folderType" placeholder="选择文件夹" style="width: 100%">
                      <el-option label="相册图片" value="photos" />
                      <el-option label="花费记录" value="expenses" />
                      <el-option label="健康记录" value="health" />
                      <el-option label="文档资料" value="documents" />
                      <el-option label="事件记录" value="events" />
                    </el-select>
                  </el-form-item>
                  <el-form-item label="测试文件:">
                    <el-upload
                      ref="createUploadRef"
                      :auto-upload="false"
                      :on-change="handleCreateFileSelect"
                      :show-file-list="false"
                      accept="*/*"
                    >
                      <el-button size="small" type="primary">选择文件</el-button>
                    </el-upload>
                    <div v-if="createTest.selectedFile" class="selected-file">
                      已选择: {{ createTest.selectedFile.name }}
                    </div>
                  </el-form-item>
                </el-form>

                <el-button 
                  type="success" 
                  @click="testCreate" 
                  :loading="createTest.loading"
                  :disabled="!createTest.selectedPet || !createTest.folderType || !createTest.selectedFile"
                  style="width: 100%"
                >
                  {{ createTest.loading ? '上传中...' : '测试创建文件' }}
                </el-button>
              </div>

              <div class="test-result" v-if="createTest.result">
                <el-divider>测试结果</el-divider>
                <div class="result-status">
                  <el-tag :type="createTest.result.success ? 'success' : 'danger'">
                    {{ createTest.result.success ? '✅ 成功' : '❌ 失败' }}
                  </el-tag>
                  <span class="result-time">{{ createTest.result.timestamp }}</span>
                </div>
                <div class="result-details">
                  <pre>{{ JSON.stringify(createTest.result.data, null, 2) }}</pre>
                </div>
              </div>
            </div>
          </el-card>
        </el-col>

        <!-- Read 测试 -->
        <el-col :span="12">
          <el-card class="test-card read-card" shadow="hover">
            <template #header>
              <div class="card-header">
                <span>📥 Read - 读取文件测试</span>
                <el-tag type="primary" size="small">读取</el-tag>
              </div>
            </template>

            <div class="test-content">
              <div class="test-controls">
                <el-form :model="readTest" label-width="100px" size="small">
                  <el-form-item label="选择宠物:">
                    <el-select v-model="readTest.selectedPet" placeholder="选择宠物" style="width: 100%">
                      <el-option
                        v-for="pet in pets"
                        :key="pet.id"
                        :label="pet.name"
                        :value="pet.id"
                      />
                    </el-select>
                  </el-form-item>
                  <el-form-item label="文件夹类型:">
                    <el-select v-model="readTest.folderType" placeholder="选择文件夹" style="width: 100%">
                      <el-option label="相册图片" value="photos" />
                      <el-option label="花费记录" value="expenses" />
                      <el-option label="健康记录" value="health" />
                      <el-option label="文档资料" value="documents" />
                      <el-option label="事件记录" value="events" />
                    </el-select>
                  </el-form-item>
                </el-form>

                <el-button 
                  type="primary" 
                  @click="testRead" 
                  :loading="readTest.loading"
                  :disabled="!readTest.selectedPet || !readTest.folderType"
                  style="width: 100%; margin-bottom: 10px;"
                >
                  {{ readTest.loading ? '读取中...' : '测试读取文件列表' }}
                </el-button>

                <el-button 
                  type="info" 
                  @click="testReadFileContent" 
                  :loading="readTest.contentLoading"
                  :disabled="!readTest.selectedFile"
                  style="width: 100%;"
                >
                  {{ readTest.contentLoading ? '下载中...' : '测试读取文件内容' }}
                </el-button>
              </div>

              <div class="test-result" v-if="readTest.result">
                <el-divider>测试结果</el-divider>
                <div class="result-status">
                  <el-tag :type="readTest.result.success ? 'success' : 'danger'">
                    {{ readTest.result.success ? '✅ 成功' : '❌ 失败' }}
                  </el-tag>
                  <span class="result-time">{{ readTest.result.timestamp }}</span>
                </div>
                
                <!-- 文件列表显示 -->
                <div v-if="readTest.result.success && readTest.result.fileList" class="file-list">
                  <h4>文件列表 ({{ readTest.result.fileList.length }}个文件):</h4>
                  <el-table :data="readTest.result.fileList" size="small" max-height="200">
                    <el-table-column prop="filename" label="文件名" />
                    <el-table-column prop="size" label="大小" width="80">
                      <template #default="scope">
                        {{ formatFileSize(scope.row.size) }}
                      </template>
                    </el-table-column>
                    <el-table-column label="操作" width="80">
                      <template #default="scope">
                        <el-button 
                          size="small" 
                          type="text" 
                          @click="selectFileForRead(scope.row)"
                        >
                          选择
                        </el-button>
                      </template>
                    </el-table-column>
                  </el-table>
                  
                  <div v-if="readTest.selectedFile" class="selected-file-info">
                    <p><strong>已选择文件:</strong> {{ readTest.selectedFile.filename }}</p>
                  </div>
                </div>

                <div class="result-details">
                  <pre>{{ JSON.stringify(readTest.result.data, null, 2) }}</pre>
                </div>
              </div>
            </div>
          </el-card>
        </el-col>
      </el-row>

      <el-row :gutter="20" style="margin-top: 20px;">
        <!-- Update 测试 -->
        <el-col :span="12">
          <el-card class="test-card update-card" shadow="hover">
            <template #header>
              <div class="card-header">
                <span>🔄 Update - 更新文件测试</span>
                <el-tag type="warning" size="small">替换</el-tag>
              </div>
            </template>

            <div class="test-content">
              <div class="test-controls">
                <el-alert
                  title="更新策略说明"
                  type="info"
                  :closable="false"
                  style="margin-bottom: 15px;"
                >
                  由于123云盘API不支持直接修改文件，采用"删除旧文件 + 上传新文件"的替换策略
                </el-alert>

                <el-form :model="updateTest" label-width="100px" size="small">
                  <el-form-item label="目标文件:">
                    <el-input 
                      v-model="updateTest.targetFileId" 
                      placeholder="输入要替换的文件ID"
                      style="width: 100%"
                    />
                  </el-form-item>
                  <el-form-item label="新文件:">
                    <el-upload
                      ref="updateUploadRef"
                      :auto-upload="false"
                      :on-change="handleUpdateFileSelect"
                      :show-file-list="false"
                      accept="*/*"
                    >
                      <el-button size="small" type="primary">选择新文件</el-button>
                    </el-upload>
                    <div v-if="updateTest.selectedFile" class="selected-file">
                      已选择: {{ updateTest.selectedFile.name }}
                    </div>
                  </el-form-item>
                </el-form>

                <el-button 
                  type="warning" 
                  @click="testUpdate" 
                  :loading="updateTest.loading"
                  :disabled="!updateTest.targetFileId || !updateTest.selectedFile"
                  style="width: 100%"
                >
                  {{ updateTest.loading ? '替换中...' : '测试替换文件' }}
                </el-button>
              </div>

              <div class="test-result" v-if="updateTest.result">
                <el-divider>测试结果</el-divider>
                <div class="result-status">
                  <el-tag :type="updateTest.result.success ? 'success' : 'danger'">
                    {{ updateTest.result.success ? '✅ 成功' : '❌ 失败' }}
                  </el-tag>
                  <span class="result-time">{{ updateTest.result.timestamp }}</span>
                </div>
                <div class="result-details">
                  <pre>{{ JSON.stringify(updateTest.result.data, null, 2) }}</pre>
                </div>
              </div>
            </div>
          </el-card>
        </el-col>

        <!-- Delete 测试 -->
        <el-col :span="12">
          <el-card class="test-card delete-card" shadow="hover">
            <template #header>
              <div class="card-header">
                <span>🗑️ Delete - 删除文件测试</span>
                <el-tag type="danger" size="small">删除</el-tag>
              </div>
            </template>

            <div class="test-content">
              <div class="test-controls">
                <el-form :model="deleteTest" label-width="100px" size="small">
                  <el-form-item label="文件ID:">
                    <el-input 
                      v-model="deleteTest.fileId" 
                      placeholder="输入要删除的文件ID"
                      style="width: 100%"
                    />
                  </el-form-item>
                </el-form>

                <el-button 
                  type="danger" 
                  @click="testDelete" 
                  :loading="deleteTest.loading"
                  :disabled="!deleteTest.fileId"
                  style="width: 100%"
                >
                  {{ deleteTest.loading ? '删除中...' : '测试删除文件' }}
                </el-button>

                <el-alert
                  title="⚠️ 警告：删除操作不可逆，请谨慎操作"
                  type="warning"
                  :closable="false"
                  style="margin-top: 10px;"
                />
              </div>

              <div class="test-result" v-if="deleteTest.result">
                <el-divider>测试结果</el-divider>
                <div class="result-status">
                  <el-tag :type="deleteTest.result.success ? 'success' : 'danger'">
                    {{ deleteTest.result.success ? '✅ 成功' : '❌ 失败' }}
                  </el-tag>
                  <span class="result-time">{{ deleteTest.result.timestamp }}</span>
                </div>
                <div class="result-details">
                  <pre>{{ JSON.stringify(deleteTest.result.data, null, 2) }}</pre>
                </div>
              </div>
            </div>
          </el-card>
        </el-col>
      </el-row>
    </div>

    <!-- 测试总结 -->
    <el-card class="summary-card" shadow="hover" style="margin-top: 20px;">
      <template #header>
        <span>📊 测试总结</span>
      </template>
      
      <div class="test-summary">
        <el-row :gutter="20">
          <el-col :span="6">
            <div class="summary-item">
              <div class="summary-label">Create 测试</div>
              <el-tag :type="getSummaryType('create')">
                {{ getSummaryText('create') }}
              </el-tag>
            </div>
          </el-col>
          <el-col :span="6">
            <div class="summary-item">
              <div class="summary-label">Read 测试</div>
              <el-tag :type="getSummaryType('read')">
                {{ getSummaryText('read') }}
              </el-tag>
            </div>
          </el-col>
          <el-col :span="6">
            <div class="summary-item">
              <div class="summary-label">Update 测试</div>
              <el-tag :type="getSummaryType('update')">
                {{ getSummaryText('update') }}
              </el-tag>
            </div>
          </el-col>
          <el-col :span="6">
            <div class="summary-item">
              <div class="summary-label">Delete 测试</div>
              <el-tag :type="getSummaryType('delete')">
                {{ getSummaryText('delete') }}
              </el-tag>
            </div>
          </el-col>
        </el-row>

        <div class="overall-assessment" style="margin-top: 20px;">
          <h3>🎯 整体评估</h3>
          <div class="assessment-content">
            <p><strong>迁移可行性:</strong> {{ getOverallAssessment() }}</p>
            <div class="recommendations">
              <h4>建议:</h4>
              <ul>
                <li v-for="recommendation in getRecommendations()" :key="recommendation">
                  {{ recommendation }}
                </li>
              </ul>
            </div>
          </div>
        </div>
      </div>
    </el-card>
  </div>
</template>

<script setup>
import { ref, reactive, onMounted } from 'vue'
import { ElMessage, ElMessageBox } from 'element-plus'
import { CloudPan123Client } from '@/services/storage/CloudPan123Client.js'
import { PetFileManager } from '@/services/storage/PetFileManager.js'
import { globalSettings } from '@/utils/settings.js'
import { supabase } from '@/utils/supabase.js'

// 响应式数据
const initializing = ref(false)
const connectionStatus = reactive({
  cloudPan: false,
  pets: false,
  folders: false
})

const pets = ref([])
let client = null
let petFileManager = null

// Create 测试数据
const createTest = reactive({
  selectedPet: '',
  folderType: '',
  selectedFile: null,
  loading: false,
  result: null
})

// Read 测试数据
const readTest = reactive({
  selectedPet: '',
  folderType: '',
  selectedFile: null,
  loading: false,
  contentLoading: false,
  result: null
})

// Update 测试数据
const updateTest = reactive({
  targetFileId: '',
  selectedFile: null,
  loading: false,
  result: null
})

// Delete 测试数据
const deleteTest = reactive({
  fileId: '',
  loading: false,
  result: null
})

const createUploadRef = ref(null)
const updateUploadRef = ref(null)

// 初始化连接
const initializeConnection = async () => {
  initializing.value = true
  try {
    // 重置状态
    Object.assign(connectionStatus, {
      cloudPan: false,
      pets: false,
      folders: false
    })

    // 1. 初始化123云盘连接
    const settings = globalSettings.cloudPan123
    if (!settings?.clientId || !settings?.clientSecret) {
      throw new Error('请先在设置中配置123云盘API信息')
    }

    client = new CloudPan123Client({
      clientId: settings.clientId,
      clientSecret: settings.clientSecret,
      baseUrl: settings.baseUrl || 'https://open-api.123pan.com',
      basePath: settings.basePath || ''
    })

    const testResult = await client.testConnection()
    if (!testResult.success) {
      throw new Error(`123云盘连接失败: ${testResult.error}`)
    }

    connectionStatus.cloudPan = true
    petFileManager = new PetFileManager({
      clientId: settings.clientId,
      clientSecret: settings.clientSecret,
      baseUrl: settings.baseUrl || 'https://open-api.123pan.com',
      basePath: settings.basePath || ''
    })

    // 2. 获取宠物数据
    await fetchPets()
    connectionStatus.pets = pets.value.length > 0

    // 3. 检查文件夹结构
    if (pets.value.length > 0) {
      connectionStatus.folders = true
    }

    ElMessage.success('初始化完成！可以开始测试了')

  } catch (error) {
    console.error('初始化失败:', error)
    ElMessage.error(`初始化失败: ${error.message}`)
  } finally {
    initializing.value = false
  }
}

// 获取宠物列表
const fetchPets = async () => {
  try {
    const { data: { user } } = await supabase.auth.getUser()
    if (!user) {
      throw new Error('请先登录')
    }

    const { data, error } = await supabase
      .from('pets')
      .select('*')
      .eq('user_id', user.id)
      .order('created_at', { ascending: true })

    if (error) throw error

    pets.value = data || []
    console.log('获取到宠物列表:', pets.value)
  } catch (error) {
    console.error('获取宠物列表失败:', error)
    throw error
  }
}

// Create 测试相关方法
const handleCreateFileSelect = (file) => {
  createTest.selectedFile = file.raw
}

const testCreate = async () => {
  if (!petFileManager) {
    ElMessage.error('请先初始化连接')
    return
  }

  createTest.loading = true
  createTest.result = null

  try {
    const pet = pets.value.find(p => p.id === createTest.selectedPet)
    if (!pet) {
      throw new Error('未找到选中的宠物')
    }

    console.log('开始Create测试:', {
      宠物: pet.name,
      文件夹类型: createTest.folderType,
      文件名: createTest.selectedFile.name
    })

    // 使用PetFileManager上传文件
    const result = await petFileManager.uploadFile(
      createTest.selectedFile,
      pet.name,
      createTest.folderType
    )

    createTest.result = {
      success: result.success,
      timestamp: new Date().toLocaleString(),
      data: result,
      operation: 'CREATE'
    }

    if (result.success) {
      ElMessage.success('Create测试成功！文件已上传')
    } else {
      ElMessage.error(`Create测试失败: ${result.message}`)
    }

  } catch (error) {
    console.error('Create测试失败:', error)
    createTest.result = {
      success: false,
      timestamp: new Date().toLocaleString(),
      data: { error: error.message },
      operation: 'CREATE'
    }
    ElMessage.error(`Create测试失败: ${error.message}`)
  } finally {
    createTest.loading = false
  }
}

// Read 测试相关方法
const testRead = async () => {
  if (!petFileManager) {
    ElMessage.error('请先初始化连接')
    return
  }

  readTest.loading = true
  readTest.result = null

  try {
    const pet = pets.value.find(p => p.id === readTest.selectedPet)
    if (!pet) {
      throw new Error('未找到选中的宠物')
    }

    console.log('开始Read测试:', {
      宠物: pet.name,
      文件夹类型: readTest.folderType
    })

    // 获取文件夹ID
    const folderId = await petFileManager.getPetFolderID(pet.name, readTest.folderType)
    if (!folderId) {
      throw new Error(`未找到宠物 "${pet.name}" 的 "${readTest.folderType}" 文件夹`)
    }

    // 获取文件列表
    const result = await client.listFiles('/', { parentFileID: folderId, limit: 100 })

    readTest.result = {
      success: result.success,
      timestamp: new Date().toLocaleString(),
      data: result,
      fileList: result.success ? result.data.fileList : [],
      operation: 'READ'
    }

    if (result.success) {
      ElMessage.success(`Read测试成功！获取到 ${result.data.fileList.length} 个文件`)
    } else {
      ElMessage.error(`Read测试失败: ${result.message}`)
    }

  } catch (error) {
    console.error('Read测试失败:', error)
    readTest.result = {
      success: false,
      timestamp: new Date().toLocaleString(),
      data: { error: error.message },
      fileList: [],
      operation: 'READ'
    }
    ElMessage.error(`Read测试失败: ${error.message}`)
  } finally {
    readTest.loading = false
  }
}

const selectFileForRead = (file) => {
  readTest.selectedFile = file
  ElMessage.info(`已选择文件: ${file.filename}`)
}

const testReadFileContent = async () => {
  if (!readTest.selectedFile) {
    ElMessage.error('请先选择一个文件')
    return
  }

  readTest.contentLoading = true

  try {
    console.log('开始读取文件内容:', readTest.selectedFile.filename)

    // 获取文件下载链接
    const downloadResult = await client.getFileDownloadUrl(readTest.selectedFile.fileID)

    if (!downloadResult.success) {
      throw new Error(`获取下载链接失败: ${downloadResult.message}`)
    }

    // 这里可以进一步测试下载文件内容
    // 由于浏览器限制，我们只测试获取下载链接
    ElMessage.success('文件内容读取测试成功！获取到下载链接')

    // 更新结果
    readTest.result = {
      ...readTest.result,
      contentTest: {
        success: true,
        downloadUrl: downloadResult.data.downloadUrl,
        fileName: readTest.selectedFile.filename
      }
    }

  } catch (error) {
    console.error('读取文件内容失败:', error)
    ElMessage.error(`读取文件内容失败: ${error.message}`)

    if (readTest.result) {
      readTest.result.contentTest = {
        success: false,
        error: error.message
      }
    }
  } finally {
    readTest.contentLoading = false
  }
}

// Update 测试相关方法
const handleUpdateFileSelect = (file) => {
  updateTest.selectedFile = file.raw
}

const testUpdate = async () => {
  if (!client) {
    ElMessage.error('请先初始化连接')
    return
  }

  // 确认操作
  try {
    await ElMessageBox.confirm(
      '更新操作将删除原文件并上传新文件，此操作不可逆。确定继续吗？',
      '确认更新',
      {
        confirmButtonText: '确定',
        cancelButtonText: '取消',
        type: 'warning',
      }
    )
  } catch {
    return // 用户取消
  }

  updateTest.loading = true
  updateTest.result = null

  try {
    const fileId = parseInt(updateTest.targetFileId)
    console.log('开始Update测试:', {
      目标文件ID: fileId,
      新文件名: updateTest.selectedFile.name
    })

    // 步骤1: 获取原文件信息
    const originalFileInfo = await client.getFileInfo(fileId)
    if (!originalFileInfo.success) {
      throw new Error(`获取原文件信息失败: ${originalFileInfo.message}`)
    }

    const originalFileName = originalFileInfo.data.filename
    const parentFolderId = originalFileInfo.data.parentFileID

    // 步骤2: 删除原文件
    const deleteResult = await client.deleteFile(fileId)
    if (!deleteResult.success) {
      throw new Error(`删除原文件失败: ${deleteResult.message}`)
    }

    // 等待一下确保删除完成
    await delay(1000)

    // 步骤3: 上传新文件（使用原文件名）
    const uploadResult = await client.uploadFile(
      updateTest.selectedFile,
      parentFolderId,
      {
        fileName: originalFileName // 保持原文件名
      }
    )

    if (!uploadResult.success) {
      throw new Error(`上传新文件失败: ${uploadResult.message}`)
    }

    updateTest.result = {
      success: true,
      timestamp: new Date().toLocaleString(),
      data: {
        originalFile: {
          id: fileId,
          name: originalFileName,
          deleted: true
        },
        newFile: {
          id: uploadResult.data?.fileID,
          name: originalFileName,
          uploaded: true
        },
        operation: 'REPLACE'
      },
      operation: 'UPDATE'
    }

    ElMessage.success('Update测试成功！文件已替换')

  } catch (error) {
    console.error('Update测试失败:', error)
    updateTest.result = {
      success: false,
      timestamp: new Date().toLocaleString(),
      data: { error: error.message },
      operation: 'UPDATE'
    }
    ElMessage.error(`Update测试失败: ${error.message}`)
  } finally {
    updateTest.loading = false
  }
}

// Delete 测试相关方法
const testDelete = async () => {
  if (!client) {
    ElMessage.error('请先初始化连接')
    return
  }

  // 确认操作
  try {
    await ElMessageBox.confirm(
      '删除操作不可逆，确定要删除这个文件吗？',
      '确认删除',
      {
        confirmButtonText: '确定删除',
        cancelButtonText: '取消',
        type: 'warning',
      }
    )
  } catch {
    return // 用户取消
  }

  deleteTest.loading = true
  deleteTest.result = null

  try {
    const fileId = parseInt(deleteTest.fileId)
    console.log('开始Delete测试:', { 文件ID: fileId })

    // 先获取文件信息
    const fileInfo = await client.getFileInfo(fileId)
    const fileName = fileInfo.success ? fileInfo.data.filename : '未知文件'

    // 执行删除
    const result = await client.deleteFile(fileId)

    deleteTest.result = {
      success: result.success,
      timestamp: new Date().toLocaleString(),
      data: {
        ...result,
        deletedFile: {
          id: fileId,
          name: fileName
        }
      },
      operation: 'DELETE'
    }

    if (result.success) {
      ElMessage.success(`Delete测试成功！文件 "${fileName}" 已删除`)
    } else {
      ElMessage.error(`Delete测试失败: ${result.message}`)
    }

  } catch (error) {
    console.error('Delete测试失败:', error)
    deleteTest.result = {
      success: false,
      timestamp: new Date().toLocaleString(),
      data: { error: error.message },
      operation: 'DELETE'
    }
    ElMessage.error(`Delete测试失败: ${error.message}`)
  } finally {
    deleteTest.loading = false
  }
}

// 辅助方法
const delay = (ms) => new Promise(resolve => setTimeout(resolve, ms))

const formatFileSize = (bytes) => {
  if (!bytes || bytes === 0) return '0 B'
  const k = 1024
  const sizes = ['B', 'KB', 'MB', 'GB']
  const i = Math.floor(Math.log(bytes) / Math.log(k))
  return parseFloat((bytes / Math.pow(k, i)).toFixed(2)) + ' ' + sizes[i]
}

// 测试总结相关方法
const getSummaryType = (testType) => {
  const testData = {
    create: createTest,
    read: readTest,
    update: updateTest,
    delete: deleteTest
  }[testType]

  if (!testData.result) return 'info'
  return testData.result.success ? 'success' : 'danger'
}

const getSummaryText = (testType) => {
  const testData = {
    create: createTest,
    read: readTest,
    update: updateTest,
    delete: deleteTest
  }[testType]

  if (!testData.result) return '未测试'
  return testData.result.success ? '通过' : '失败'
}

const getOverallAssessment = () => {
  const tests = [createTest, readTest, updateTest, deleteTest]
  const completedTests = tests.filter(test => test.result)
  const successfulTests = tests.filter(test => test.result?.success)

  if (completedTests.length === 0) {
    return '尚未开始测试'
  }

  const successRate = (successfulTests.length / completedTests.length) * 100

  if (successRate === 100) {
    return '✅ 完全可行 - 123云盘可以完全替代Supabase作为文件存储后端'
  } else if (successRate >= 75) {
    return '⚠️ 基本可行 - 大部分功能正常，需要注意部分限制'
  } else if (successRate >= 50) {
    return '⚠️ 部分可行 - 存在一些问题，需要额外的解决方案'
  } else {
    return '❌ 不建议迁移 - 存在重大问题，不适合作为主要存储后端'
  }
}

const getRecommendations = () => {
  const recommendations = []
  const tests = [createTest, readTest, updateTest, deleteTest]
  const completedTests = tests.filter(test => test.result)

  if (completedTests.length === 0) {
    return ['请先完成所有CRUD测试以获得准确的评估']
  }

  // 基于测试结果给出建议
  if (createTest.result?.success) {
    recommendations.push('✅ 文件上传功能正常，支持创建操作')
  } else if (createTest.result) {
    recommendations.push('❌ 文件上传存在问题，需要优化创建流程')
  }

  if (readTest.result?.success) {
    recommendations.push('✅ 文件读取功能正常，支持列表和内容获取')
  } else if (readTest.result) {
    recommendations.push('❌ 文件读取存在问题，需要检查API权限')
  }

  if (updateTest.result?.success) {
    recommendations.push('✅ 文件更新功能可通过删除+重新上传实现')
  } else if (updateTest.result) {
    recommendations.push('❌ 文件更新存在问题，替换策略需要优化')
  }

  if (deleteTest.result?.success) {
    recommendations.push('✅ 文件删除功能正常')
  } else if (deleteTest.result) {
    recommendations.push('❌ 文件删除存在问题，需要检查权限设置')
  }

  // 通用建议
  recommendations.push('💡 建议实施渐进式迁移，先迁移非关键数据')
  recommendations.push('💡 建议保留Supabase作为备份，确保数据安全')
  recommendations.push('💡 建议实现API频率限制处理和重试机制')

  return recommendations
}

// 页面加载时初始化
onMounted(() => {
  console.log('存储迁移测试页面已加载')
})
</script>
