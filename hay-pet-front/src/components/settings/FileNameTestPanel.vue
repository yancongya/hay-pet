<template>
  <div class="filename-test-panel">
    <el-card>
      <template #header>
        <div class="card-header">
          <span>🔍 文件名处理测试</span>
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
          title="测试说明"
          type="info"
          :closable="false"
          show-icon
        >
          <template #default>
            <p>此测试用于验证文件名处理函数的安全性，解决 <code>lastIndexOf</code> 错误。</p>
            <p>测试将检查各种边界情况，包括 undefined、null、空字符串等。</p>
          </template>
        </el-alert>

        <!-- 测试结果 -->
        <div v-if="testResults.length > 0" class="test-results">
          <h4>测试结果</h4>
          <el-table :data="testResults" border size="small">
            <el-table-column prop="input" label="输入值" width="200">
              <template #default="{ row }">
                <code>{{ row.inputDisplay }}</code>
              </template>
            </el-table-column>
            <el-table-column prop="type" label="类型" width="100" />
            <el-table-column prop="extension" label="提取的扩展名" width="120" />
            <el-table-column prop="isImage" label="是否图片" width="100">
              <template #default="{ row }">
                <el-tag :type="row.isImage ? 'success' : 'info'" size="small">
                  {{ row.isImage ? '是' : '否' }}
                </el-tag>
              </template>
            </el-table-column>
            <el-table-column prop="status" label="状态" width="100">
              <template #default="{ row }">
                <el-tag :type="row.status === '成功' ? 'success' : 'danger'" size="small">
                  {{ row.status }}
                </el-tag>
              </template>
            </el-table-column>
            <el-table-column prop="error" label="错误信息" />
          </el-table>
        </div>

        <!-- 实际文件测试 -->
        <div v-if="fileTestResults.length > 0" class="file-test-results">
          <h4>实际文件测试结果</h4>
          <el-table :data="fileTestResults" border size="small">
            <el-table-column prop="fileName" label="文件名" width="200" />
            <el-table-column prop="extension" label="扩展名" width="100" />
            <el-table-column prop="isImage" label="是否图片" width="100">
              <template #default="{ row }">
                <el-tag :type="row.isImage ? 'success' : 'info'" size="small">
                  {{ row.isImage ? '是' : '否' }}
                </el-tag>
              </template>
            </el-table-column>
            <el-table-column prop="fileSize" label="文件大小" width="120" />
          </el-table>
        </div>

        <!-- 统计信息 -->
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
            <el-descriptions-item label="图片文件数">
              {{ testStats.imageFiles }}
            </el-descriptions-item>
            <el-descriptions-item label="其他文件数">
              {{ testStats.otherFiles }}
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
import { safeGetFileExtension, safeIsImageFile, extractFileName } from '@/utils/file-name-debug.js'
import { CloudPan123Client } from '@/services/storage/CloudPan123Client.js'
import { globalSettings } from '@/utils/settings.js'

// 响应式数据
const testing = ref(false)
const testResults = ref([])
const fileTestResults = ref([])
const testStats = ref(null)

// 测试用例
const testCases = [
  { input: undefined, description: 'undefined' },
  { input: null, description: 'null' },
  { input: '', description: '空字符串' },
  { input: 'test.jpg', description: '正常图片文件' },
  { input: 'document.pdf', description: '正常文档文件' },
  { input: 'noextension', description: '无扩展名文件' },
  { input: '.hidden', description: '隐藏文件' },
  { input: 'test.', description: '以点结尾' },
  { input: 'test..jpg', description: '多个点' },
  { input: 123, description: '数字类型' },
  { input: {}, description: '对象类型' },
  { input: [], description: '数组类型' }
]

// 运行测试
const runTest = async () => {
  testing.value = true
  testResults.value = []
  fileTestResults.value = []
  testStats.value = null

  const startTime = Date.now()

  try {
    // 1. 基础函数测试
    console.log('开始基础函数测试...')
    
    for (const testCase of testCases) {
      try {
        const extension = safeGetFileExtension(testCase.input)
        const isImage = safeIsImageFile(testCase.input)
        
        testResults.value.push({
          input: testCase.input,
          inputDisplay: testCase.description,
          type: typeof testCase.input,
          extension,
          isImage,
          status: '成功',
          error: ''
        })
      } catch (error) {
        testResults.value.push({
          input: testCase.input,
          inputDisplay: testCase.description,
          type: typeof testCase.input,
          extension: '错误',
          isImage: false,
          status: '失败',
          error: error.message
        })
      }
    }

    // 2. 实际文件测试
    console.log('开始实际文件测试...')
    
    const config = globalSettings.storage?.cloudPan123
    if (config?.clientId && config?.clientSecret) {
      try {
        const client = new CloudPan123Client(config)
        const fileList = await client.listFiles('/', {
          parentFileID: config.basePath || 0,
          limit: 20
        })

        if (fileList?.success && fileList.data?.fileList) {
          const files = fileList.data.fileList.filter(item => item.type === 0) // 只要文件
          
          files.forEach(file => {
            try {
              const fileName = extractFileName(file)
              const extension = safeGetFileExtension(fileName)
              const isImage = safeIsImageFile(fileName)
              
              fileTestResults.value.push({
                fileName,
                extension,
                isImage,
                fileSize: file.size || 0
              })
            } catch (error) {
              console.error('处理文件失败:', error, file)
            }
          })
        }
      } catch (error) {
        console.error('获取文件列表失败:', error)
        ElMessage.warning('无法获取实际文件进行测试')
      }
    }

    // 3. 计算统计信息
    const duration = Date.now() - startTime
    const successCount = testResults.value.filter(r => r.status === '成功').length
    const failedCount = testResults.value.filter(r => r.status === '失败').length
    const imageCount = fileTestResults.value.filter(f => f.isImage).length
    const otherCount = fileTestResults.value.length - imageCount

    testStats.value = {
      total: testResults.value.length,
      success: successCount,
      failed: failedCount,
      imageFiles: imageCount,
      otherFiles: otherCount,
      duration
    }

    if (failedCount === 0) {
      ElMessage.success('所有测试通过！文件名处理函数工作正常')
    } else {
      ElMessage.warning(`测试完成，${failedCount} 个测试失败`)
    }

  } catch (error) {
    console.error('测试执行失败:', error)
    ElMessage.error(`测试执行失败: ${error.message}`)
  } finally {
    testing.value = false
  }
}
</script>

<style scoped>
.filename-test-panel {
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
.file-test-results,
.test-stats {
  margin-top: 20px;
}

.test-results h4,
.file-test-results h4,
.test-stats h4 {
  margin: 0 0 12px 0;
  font-size: 14px;
  color: #495057;
}

code {
  background: #f5f5f5;
  padding: 2px 4px;
  border-radius: 3px;
  font-family: 'Courier New', monospace;
  font-size: 12px;
}

.el-table {
  margin-top: 8px;
}

@media (max-width: 768px) {
  .el-descriptions {
    --el-descriptions-item-bordered-label-background: #fafafa;
  }
}
</style>
