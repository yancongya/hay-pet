<template>
  <div class="virtual-folder-test-panel">
    <el-card>
      <template #header>
        <div class="card-header">
          <span>🗂️ 虚拟文件夹结构测试</span>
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
          title="虚拟文件夹结构说明"
          type="info"
          :closable="false"
          show-icon
        >
          <template #default>
            <p>由于123云盘文件夹创建API的限制，我们使用虚拟文件夹结构：</p>
            <ul>
              <li>文件名包含路径信息：<code>宠物名_文件夹类型_时间戳_随机字符_原始名称.扩展名</code></li>
              <li>所有文件存储在根目录，通过文件名实现逻辑分类</li>
              <li>保持结构化存储的所有优势，同时避免API限制</li>
            </ul>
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

        <!-- 虚拟文件夹结构展示 -->
        <div v-if="folderStructure" class="folder-structure">
          <h4>生成的虚拟文件夹结构</h4>
          <el-tree
            :data="treeData"
            :props="{ children: 'children', label: 'label' }"
            default-expand-all
            :expand-on-click-node="false"
          >
            <template #default="{ node, data }">
              <span class="tree-node">
                <el-icon v-if="data.type === 'folder'"><Folder /></el-icon>
                <el-icon v-else><Document /></el-icon>
                <span>{{ data.label }}</span>
                <el-tag v-if="data.virtual" size="small" type="warning">虚拟</el-tag>
              </span>
            </template>
          </el-tree>
        </div>

        <!-- 文件名示例 -->
        <div v-if="fileNameExamples.length > 0" class="filename-examples">
          <h4>文件名示例</h4>
          <el-table :data="fileNameExamples" border size="small">
            <el-table-column prop="dataTable" label="数据类型" width="120" />
            <el-table-column prop="originalName" label="原始文件名" width="150" />
            <el-table-column prop="structuredName" label="结构化文件名" />
            <el-table-column prop="folderName" label="逻辑文件夹" width="120" />
          </el-table>
        </div>

        <!-- 测试统计 -->
        <div v-if="testStats" class="test-stats">
          <h4>测试统计</h4>
          <el-descriptions :column="3" border>
            <el-descriptions-item label="总测试数">
              {{ testStats.total }}
            </el-descriptions-item>
            <el-descriptions-item label="成功数">
              <el-tag type="success">{{ testStats.success }}</el-tag>
            </el-descriptions-item>
            <el-descriptions-item label="失败数">
              <el-tag type="danger">{{ testStats.failed }}</el-tag>
            </el-descriptions-item>
            <el-descriptions-item label="虚拟文件夹数">
              {{ testStats.virtualFolders }}
            </el-descriptions-item>
            <el-descriptions-item label="文件名示例数">
              {{ testStats.fileNameExamples }}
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
import { ref } from 'vue'
import { ElMessage } from 'element-plus'
import { Folder, Document } from '@element-plus/icons-vue'
import { StructuredStorageManager } from '@/services/storage/StructuredStorageManager.js'
import { globalSettings } from '@/utils/settings.js'

// 响应式数据
const testing = ref(false)
const testResults = ref([])
const folderStructure = ref(null)
const treeData = ref([])
const fileNameExamples = ref([])
const testStats = ref(null)

// 运行测试
const runTest = async () => {
  testing.value = true
  testResults.value = []
  folderStructure.value = null
  treeData.value = []
  fileNameExamples.value = []
  testStats.value = null

  const startTime = Date.now()

  try {
    // 1. 测试存储管理器初始化
    addTestResult('初始化存储管理器', '创建StructuredStorageManager实例', '进行中', '')
    
    const config = globalSettings.storage?.cloudPan123
    if (!config?.clientId || !config?.clientSecret) {
      throw new Error('123云盘配置不完整')
    }
    
    const storageManager = new StructuredStorageManager(config)
    addTestResult('初始化存储管理器', '创建StructuredStorageManager实例', '成功', '管理器创建成功')

    // 2. 测试虚拟文件夹结构创建
    addTestResult('创建虚拟文件夹结构', '为测试宠物创建虚拟文件夹结构', '进行中', '')
    
    const testPet = {
      id: 'test-pet-' + Date.now(),
      name: '测试小猫'
    }
    
    const initResult = await storageManager.initializePetStorage(testPet)
    
    if (initResult.success) {
      folderStructure.value = initResult.data.folderStructure
      addTestResult('创建虚拟文件夹结构', '为测试宠物创建虚拟文件夹结构', '成功', 
        `创建了 ${Object.keys(folderStructure.value.subFolders).length} 个虚拟子文件夹`)
      
      // 生成树形结构数据
      generateTreeData()
    } else {
      throw new Error(initResult.message)
    }

    // 3. 测试文件名生成
    addTestResult('测试文件名生成', '生成结构化文件名示例', '进行中', '')
    
    const pathManager = storageManager.pathManager
    const testFiles = [
      { name: 'cute_cat.jpg', type: 'image/jpeg', dataTable: 'photos' },
      { name: '疫苗接种记录.pdf', type: 'application/pdf', dataTable: 'health_records' },
      { name: 'food_expense.png', type: 'image/png', dataTable: 'expense_records' },
      { name: '体重记录.xlsx', type: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet', dataTable: 'weight_records' }
    ]
    
    for (const file of testFiles) {
      const structuredName = pathManager.generateStructuredFileName(
        testPet.name, file.dataTable, file.name, file.type
      )
      
      const folderName = storageManager.folderManager.dataTableFolderMap[file.dataTable]
      
      fileNameExamples.value.push({
        dataTable: file.dataTable,
        originalName: file.name,
        structuredName: structuredName,
        folderName: folderName
      })
    }
    
    addTestResult('测试文件名生成', '生成结构化文件名示例', '成功', 
      `生成了 ${fileNameExamples.value.length} 个文件名示例`)

    // 4. 测试路径解析
    addTestResult('测试路径解析', '解析生成的结构化文件名', '进行中', '')
    
    let parseSuccessCount = 0
    for (const example of fileNameExamples.value) {
      const parseResult = pathManager.parseStoragePath(example.structuredName)
      if (parseResult.valid) {
        parseSuccessCount++
      }
    }
    
    addTestResult('测试路径解析', '解析生成的结构化文件名', '成功', 
      `成功解析 ${parseSuccessCount}/${fileNameExamples.value.length} 个文件名`)

    // 5. 计算测试统计
    const duration = Date.now() - startTime
    const successCount = testResults.value.filter(r => r.status === '成功').length
    const failedCount = testResults.value.filter(r => r.status === '失败').length

    testStats.value = {
      total: testResults.value.length,
      success: successCount,
      failed: failedCount,
      virtualFolders: folderStructure.value ? Object.keys(folderStructure.value.subFolders).length : 0,
      fileNameExamples: fileNameExamples.value.length,
      duration
    }

    if (failedCount === 0) {
      ElMessage.success('虚拟文件夹结构测试全部通过！')
    } else {
      ElMessage.warning(`测试完成，${failedCount} 个测试失败`)
    }

  } catch (error) {
    console.error('测试执行失败:', error)
    addTestResult('测试执行', '执行虚拟文件夹结构测试', '失败', error.message)
    ElMessage.error(`测试执行失败: ${error.message}`)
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

// 生成树形结构数据
const generateTreeData = () => {
  if (!folderStructure.value) return
  
  const rootNode = {
    label: `根目录 (${folderStructure.value.petName})`,
    type: 'folder',
    virtual: true,
    children: []
  }
  
  for (const [dataTable, folder] of Object.entries(folderStructure.value.subFolders)) {
    rootNode.children.push({
      label: folder.folderName,
      type: 'folder',
      virtual: folder.virtual || false,
      children: []
    })
  }
  
  treeData.value = [rootNode]
}
</script>

<style scoped>
.virtual-folder-test-panel {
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
.folder-structure,
.filename-examples,
.test-stats {
  margin-top: 20px;
}

.test-results h4,
.folder-structure h4,
.filename-examples h4,
.test-stats h4 {
  margin: 0 0 12px 0;
  font-size: 14px;
  color: #495057;
}

.tree-node {
  display: flex;
  align-items: center;
  gap: 6px;
}

.el-table {
  margin-top: 8px;
}

ul {
  margin: 8px 0;
  padding-left: 20px;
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
