<template>
  <div class="folder-creation-test-panel">
    <el-card>
      <template #header>
        <div class="card-header">
          <span>📁 文件夹创建测试</span>
          <el-button 
            type="primary" 
            size="small" 
            @click="runTest"
            :loading="testing"
          >
            {{ testing ? '测试中...' : '运行测试' }}
          </el-button>
        </div>
      </template>

      <div class="test-content">
        <!-- 测试说明 -->
        <el-alert
          title="文件夹创建测试说明"
          type="info"
          :closable="false"
          show-icon
        >
          <template #default>
            <p>此测试使用123云盘官方API <code>/upload/v1/file/mkdir</code> 创建文件夹。</p>
            <p>测试将为账号下的<strong>所有宠物</strong>创建完整的文件夹结构。</p>
            <p><strong>检测到宠物数量：</strong>{{ pets.length }} 个</p>
            <p v-if="pets.length > 0"><strong>宠物列表：</strong>{{ pets.map(p => p.name).join('、') }}</p>
            <p v-else style="color: #f56c6c;"><strong>提示：</strong>请先添加宠物后再进行测试</p>
          </template>
        </el-alert>

        <!-- 测试结果 -->
        <div v-if="testResults.length > 0" class="test-results">
          <h4>测试结果</h4>
          <el-table :data="testResults" border size="small">
            <el-table-column prop="step" label="测试步骤" width="200" />
            <el-table-column prop="description" label="描述" />
            <el-table-column prop="status" label="状态" width="100">
              <template #default="{ row }">
                <el-tag :type="row.status === '成功' ? 'success' : 'danger'" size="small">
                  {{ row.status }}
                </el-tag>
              </template>
            </el-table-column>
            <el-table-column prop="result" label="结果" />
          </el-table>
        </div>

        <!-- 创建的文件夹结构 -->
        <div v-if="createdFolders.length > 0" class="created-folders">
          <h4>创建的文件夹</h4>
          <el-table :data="createdFolders" border size="small">
            <el-table-column prop="name" label="文件夹名称" />
            <el-table-column prop="fileID" label="文件夹ID" />
            <el-table-column prop="parentFileID" label="父文件夹ID" />
            <el-table-column prop="existed" label="是否已存在" width="100">
              <template #default="{ row }">
                <el-tag :type="row.existed ? 'info' : 'success'" size="small">
                  {{ row.existed ? '已存在' : '新创建' }}
                </el-tag>
              </template>
            </el-table-column>
          </el-table>
        </div>

        <!-- 测试统计 -->
        <div v-if="testStats" class="test-stats">
          <h4>测试统计</h4>
          <el-descriptions :column="3" border>
            <el-descriptions-item label="处理宠物数">
              <el-tag type="primary">{{ testStats.totalPetsProcessed }}/{{ pets.length }}</el-tag>
            </el-descriptions-item>
            <el-descriptions-item label="成功测试数">
              <el-tag type="success">{{ testStats.successCount }}</el-tag>
            </el-descriptions-item>
            <el-descriptions-item label="失败测试数">
              <el-tag type="danger">{{ testStats.failedCount }}</el-tag>
            </el-descriptions-item>
            <el-descriptions-item label="创建文件夹总数">
              <el-tag type="info">{{ testStats.totalFoldersCreated }}</el-tag>
            </el-descriptions-item>
            <el-descriptions-item label="新建文件夹数">
              {{ testStats.foldersCreated }}
            </el-descriptions-item>
            <el-descriptions-item label="已存在文件夹数">
              {{ testStats.foldersExisted }}
            </el-descriptions-item>
            <el-descriptions-item label="测试耗时">
              {{ testStats.duration }}ms
            </el-descriptions-item>
          </el-descriptions>
        </div>
      </div>
    </el-card>
  </div>
</template>

<script setup>
import { ref, inject, onMounted } from 'vue'
import { ElMessage } from 'element-plus'
import { CloudPan123Client } from '@/services/storage/CloudPan123Client.js'
import { StructuredStorageManager } from '@/services/storage/StructuredStorageManager.js'
import { globalSettings } from '@/utils/settings.js'

// 响应式数据
const testing = ref(false)
const testResults = ref([])
const createdFolders = ref([])
const testStats = ref(null)

// 获取宠物信息
const supabase = inject('supabase')
const pets = ref([])

// 获取宠物列表
const fetchPets = async () => {
  try {
    const { data: { user } } = await supabase.auth.getUser()
    if (!user) {
      pets.value = []
      return
    }

    const { data, error } = await supabase
      .from('pets')
      .select('*')
      .eq('user_id', user.id)
      .order('created_at', { ascending: true })

    if (error) throw error
    pets.value = data || []
  } catch (error) {
    console.error('获取宠物列表失败:', error)
    pets.value = []
  }
}

// 运行测试
const runTest = async () => {
  // 检查是否有宠物
  if (pets.value.length === 0) {
    ElMessage.warning('请先添加宠物后再进行文件夹创建测试')
    return
  }

  testing.value = true
  testResults.value = []
  createdFolders.value = []
  testStats.value = null

  const startTime = Date.now()

  try {
    // 1. 验证配置
    addTestResult('验证配置', '检查123云盘API配置', '进行中', '')
    
    const config = globalSettings.storage?.cloudPan123
    if (!config?.clientId || !config?.clientSecret) {
      throw new Error('123云盘配置不完整')
    }
    
    addTestResult('验证配置', '检查123云盘API配置', '成功', '配置完整')

    // 2. 创建客户端
    addTestResult('创建客户端', '初始化CloudPan123Client', '进行中', '')
    
    const client = new CloudPan123Client(config)
    
    addTestResult('创建客户端', '初始化CloudPan123Client', '成功', '客户端创建成功')

    // 3. 先测试基础API调用（获取文件列表）
    addTestResult('测试基础API', '获取根目录文件列表', '进行中', '')

    try {
      const listResult = await client.listFiles('/', { parentFileID: 0, limit: 10 })
      console.log('文件列表结果:', listResult)

      if (listResult.success) {
        addTestResult('测试基础API', '获取根目录文件列表', '成功',
          `找到 ${listResult.data.fileList?.length || 0} 个文件/文件夹`)
      } else {
        addTestResult('测试基础API', '获取根目录文件列表', '失败', listResult.message)
        throw new Error(`基础API调用失败: ${listResult.message}`)
      }
    } catch (error) {
      addTestResult('测试基础API', '获取根目录文件列表', '失败', error.message)
      throw new Error(`基础API调用失败: ${error.message}`)
    }

    // 4. 等待一段时间避免API限流
    addTestResult('等待API限流', '避免请求过于频繁', '进行中', '')
    await new Promise(resolve => setTimeout(resolve, 2000))
    addTestResult('等待API限流', '避免请求过于频繁', '成功', '等待2秒完成')

    // 5. 直接创建所需的文件夹结构（跳过测试文件夹）
    addTestResult('准备创建文件夹', '跳过测试文件夹，直接创建所需结构', '成功', '避免重复创建问题')

    // 获取配置的basePath作为父目录ID
    const configuredParentID = parseInt(config.basePath) || 0
    console.log('使用配置的父目录ID:', configuredParentID)

    // 6. 为所有宠物创建文件夹结构
    addTestResult('创建文件夹结构', `为 ${pets.value.length} 个宠物创建数据存储文件夹`, '进行中', '')

    const storageManager = new StructuredStorageManager(config)
    let totalFoldersCreated = 0
    let totalPetsProcessed = 0

    // 遍历所有宠物，为每个宠物创建文件夹结构
    for (const pet of pets.value) {
      try {
        addTestResult(`处理宠物: ${pet.name}`, `为宠物 "${pet.name}" 创建文件夹结构`, '进行中', '')

        const initResult = await storageManager.initializePetStorage(pet)

        if (initResult.success) {
          const folderStructure = initResult.data.folderStructure

          // 记录创建的文件夹
          createdFolders.value.push({
            name: `${folderStructure.petName} (宠物主文件夹)`,
            fileID: folderStructure.petFolderID,
            parentFileID: configuredParentID,
            existed: false
          })

          for (const [, folder] of Object.entries(folderStructure.subFolders)) {
            createdFolders.value.push({
              name: `${folderStructure.petName}/${folder.folderName}`,
              fileID: folder.folderID,
              parentFileID: folderStructure.petFolderID,
              existed: folder.existed
            })
          }

          const petFoldersCount = Object.keys(folderStructure.subFolders).length + 1
          totalFoldersCreated += petFoldersCount
          totalPetsProcessed++

          addTestResult(`处理宠物: ${pet.name}`, `为宠物 "${pet.name}" 创建文件夹结构`, '成功',
            `成功创建了 ${petFoldersCount} 个文件夹`)
        } else {
          addTestResult(`处理宠物: ${pet.name}`, `为宠物 "${pet.name}" 创建文件夹结构`, '失败',
            initResult.message)
        }

        // 避免API限流，每个宠物处理完后等待一下
        if (pets.value.indexOf(pet) < pets.value.length - 1) {
          await new Promise(resolve => setTimeout(resolve, 1000))
        }

      } catch (error) {
        addTestResult(`处理宠物: ${pet.name}`, `为宠物 "${pet.name}" 创建文件夹结构`, '失败',
          error.message)
      }
    }

    // 7. 计算测试统计
    const duration = Date.now() - startTime
    const successCount = testResults.value.filter(r => r.status === '成功').length
    const failedCount = testResults.value.filter(r => r.status === '失败').length
    const foldersCreated = createdFolders.value.filter(f => !f.existed).length
    const foldersExisted = createdFolders.value.filter(f => f.existed).length

    testStats.value = {
      total: testResults.value.length,
      success: successCount,
      failed: failedCount,
      foldersCreated: foldersCreated,
      foldersExisted: foldersExisted,
      duration,
      totalPetsProcessed,
      totalFoldersCreated
    }

    // 更新最终结果
    addTestResult('创建文件夹结构', `为 ${pets.value.length} 个宠物创建数据存储文件夹`,
      totalPetsProcessed === pets.value.length ? '成功' : '部分成功',
      `成功处理 ${totalPetsProcessed}/${pets.value.length} 个宠物，共创建 ${totalFoldersCreated} 个文件夹`)

    if (failedCount === 0) {
      ElMessage.success(`文件夹创建测试全部通过！为 ${totalPetsProcessed} 个宠物创建了 ${totalFoldersCreated} 个文件夹`)
    } else {
      ElMessage.warning(`测试完成，${failedCount} 个测试失败，成功处理 ${totalPetsProcessed} 个宠物`)
    }

  } catch (error) {
    console.error('测试执行失败:', error)
    console.error('错误堆栈:', error.stack)

    // 显示详细的错误信息
    const errorMessage = error.message || '未知错误'
    const errorDetails = error.stack ? error.stack.split('\n').slice(0, 3).join('\n') : ''

    addTestResult('测试执行', '执行文件夹创建测试', '失败',
      `${errorMessage}\n详细信息: ${errorDetails}`)

    ElMessage.error({
      message: `测试执行失败: ${errorMessage}`,
      duration: 5000,
      showClose: true
    })
  } finally {
    testing.value = false
  }
}

// 添加测试结果
const addTestResult = (step, description, status, result) => {
  const existingIndex = testResults.value.findIndex(r => r.step === step)
  const testResult = { step, description, status, result }

  if (existingIndex >= 0) {
    testResults.value[existingIndex] = testResult
  } else {
    testResults.value.push(testResult)
  }
}

// 生命周期钩子
onMounted(() => {
  // 获取宠物列表
  fetchPets()
})
</script>

<style scoped>
.folder-creation-test-panel {
  margin-top: 20px;
}

.card-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
  font-weight: 600;
}

.test-content {
  space-y: 20px;
}

.test-results,
.created-folders,
.test-stats {
  margin-top: 20px;
}

.test-results h4,
.created-folders h4,
.test-stats h4 {
  margin: 0 0 12px 0;
  font-size: 14px;
  color: #495057;
}

.el-table {
  margin-top: 8px;
}

code {
  background: #f5f5f5;
  padding: 2px 4px;
  border-radius: 3px;
  font-family: 'Courier New', monospace;
  font-size: 12px;
}

@media (max-width: 768px) {
  .el-descriptions {
    --el-descriptions-item-bordered-label-background: #fafafa;
  }
}
</style>
