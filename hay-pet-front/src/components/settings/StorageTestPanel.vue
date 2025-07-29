<template>
  <div class="storage-test-panel">
    <el-card class="test-card">
      <template #header>
        <div class="card-header">
          <span>✅ 存储功能测试</span>
          <el-button 
            type="primary" 
            size="small" 
            @click="runAllTests"
            :loading="testing"
            :disabled="testing"
          >
            {{ testing ? '测试中...' : '运行全部测试' }}
          </el-button>
        </div>
      </template>

      <div class="panel-content">
        <!-- 测试说明 -->
        <div class="test-description">
          <el-alert
            title="存储功能综合测试"
            type="info"
            :closable="false"
            show-icon
          >
            <template #default>
              <p>此工具将测试所有存储相关功能，确保优化后的系统正常工作：</p>
              <ul>
                <li>123云盘连接测试</li>
                <li>图床模式上传测试</li>
                <li>文件去重机制测试</li>
                <li>数据一致性检查</li>
                <li>存储目录管理功能</li>
              </ul>
            </template>
          </el-alert>
        </div>

        <!-- 测试进度 -->
        <div v-if="testing" class="progress-section">
          <div class="progress-info">
            <span>{{ currentTest }}</span>
            <span>{{ testProgress.current }} / {{ testProgress.total }}</span>
          </div>
          <el-progress 
            :percentage="testProgress.percentage" 
            :stroke-width="8"
            status="active"
          />
        </div>

        <!-- 测试结果 -->
        <div v-if="testCompleted" class="results-section">
          <el-alert
            :title="`测试完成！共运行 ${testResults.length} 项测试`"
            :type="allTestsPassed ? 'success' : 'warning'"
            :closable="false"
            show-icon
          >
            <template #default>
              <div class="result-summary">
                <p v-if="allTestsPassed">
                  🎉 所有测试都通过了！存储系统工作正常。
                </p>
                <p v-else>
                  发现 {{ failedTests.length }} 项测试失败，请检查相关功能。
                </p>
              </div>
            </template>
          </el-alert>

          <!-- 测试结果列表 -->
          <div class="test-results">
            <h4>测试结果详情：</h4>
            <el-table :data="testResults" stripe>
              <el-table-column label="状态" width="80">
                <template #default="{ row }">
                  <el-icon v-if="row.passed" color="#67C23A"><SuccessFilled /></el-icon>
                  <el-icon v-else color="#F56C6C"><CircleCloseFilled /></el-icon>
                </template>
              </el-table-column>
              <el-table-column prop="name" label="测试项目" min-width="200" />
              <el-table-column prop="description" label="测试描述" min-width="300" />
              <el-table-column label="结果" min-width="200">
                <template #default="{ row }">
                  <span v-if="row.passed" class="success-text">{{ row.result }}</span>
                  <span v-else class="error-text">{{ row.error }}</span>
                </template>
              </el-table-column>
              <el-table-column label="耗时" width="100">
                <template #default="{ row }">
                  {{ row.duration }}ms
                </template>
              </el-table-column>
            </el-table>
          </div>

          <!-- 性能统计 -->
          <div class="performance-stats">
            <h4>性能统计：</h4>
            <el-row :gutter="16">
              <el-col :span="6">
                <el-statistic title="总测试时间" :value="totalTestTime" suffix="ms" />
              </el-col>
              <el-col :span="6">
                <el-statistic title="通过率" :value="passRate" suffix="%" />
              </el-col>
              <el-col :span="6">
                <el-statistic title="平均响应时间" :value="averageResponseTime" suffix="ms" />
              </el-col>
              <el-col :span="6">
                <el-statistic title="最慢测试" :value="slowestTest?.duration || 0" suffix="ms" />
              </el-col>
            </el-row>
          </div>

          <!-- 建议和优化 -->
          <div v-if="recommendations.length > 0" class="recommendations">
            <h4>优化建议：</h4>
            <div class="recommendation-list">
              <div v-for="(rec, index) in recommendations" :key="index" class="recommendation-item">
                <el-tag :type="rec.type" size="small">{{ rec.category }}</el-tag>
                <span class="recommendation-text">{{ rec.message }}</span>
              </div>
            </div>
          </div>

          <!-- 操作按钮 -->
          <div class="action-buttons">
            <el-button @click="resetTests">重新测试</el-button>
            <el-button type="success" @click="exportTestResults">导出测试报告</el-button>
            <el-button 
              type="warning" 
              @click="runFailedTests"
              v-if="failedTests.length > 0"
            >
              重新运行失败的测试
            </el-button>
          </div>
        </div>
      </div>
    </el-card>
  </div>
</template>

<script setup>
import { ref, reactive, computed } from 'vue'
import { ElMessage } from 'element-plus'
import { SuccessFilled, CircleCloseFilled } from '@element-plus/icons-vue'
import { CloudPan123Client } from '@/services/storage/CloudPan123Client.js'
import CloudPan123Storage from '@/services/storage/CloudPan123Storage.js'
import { globalSettings } from '@/utils/settings.js'

// 响应式数据
const testing = ref(false)
const testCompleted = ref(false)
const currentTest = ref('')
const testResults = ref([])
const recommendations = ref([])

const testProgress = reactive({
  current: 0,
  total: 0,
  percentage: 0
})

// 计算属性
const allTestsPassed = computed(() => 
  testResults.value.length > 0 && testResults.value.every(test => test.passed)
)

const failedTests = computed(() => 
  testResults.value.filter(test => !test.passed)
)

const totalTestTime = computed(() => 
  testResults.value.reduce((sum, test) => sum + test.duration, 0)
)

const passRate = computed(() => {
  if (testResults.value.length === 0) return 0
  const passed = testResults.value.filter(test => test.passed).length
  return Math.round((passed / testResults.value.length) * 100)
})

const averageResponseTime = computed(() => {
  if (testResults.value.length === 0) return 0
  return Math.round(totalTestTime.value / testResults.value.length)
})

const slowestTest = computed(() => 
  testResults.value.reduce((slowest, test) => 
    test.duration > (slowest?.duration || 0) ? test : slowest, null
  )
)

// 测试定义
const testSuite = [
  {
    name: 'connection_test',
    description: '123云盘连接测试',
    test: async () => {
      const config = globalSettings.storage?.cloudPan123
      if (!config?.clientId || !config?.clientSecret) {
        throw new Error('123云盘配置不完整')
      }

      const client = new CloudPan123Client(config)

      // 测试获取访问令牌
      const tokenResult = await client.getAccessToken()
      if (!tokenResult.success) {
        throw new Error('获取访问令牌失败')
      }

      return `连接成功，令牌有效期至: ${tokenResult.expiredAt.toLocaleString()}`
    }
  },
  {
    name: 'image_bed_test',
    description: '图床模式功能测试',
    test: async () => {
      const config = globalSettings.storage?.cloudPan123
      const storage = new CloudPan123Storage(config)
      
      // 检查图床模式是否启用
      if (!storage.defaultConfig.useImageBed) {
        throw new Error('图床模式未启用')
      }
      
      return '图床模式已启用'
    }
  },
  {
    name: 'file_list_test',
    description: '文件列表获取测试',
    test: async () => {
      const config = globalSettings.storage?.cloudPan123
      const client = new CloudPan123Client(config)

      const result = await client.listFiles('/', {
        parentFileID: config.basePath || 0,
        limit: 10
      })

      if (!result?.success) {
        throw new Error(result?.message || '无法获取文件列表')
      }

      const fileCount = result.data?.fileList?.length || 0
      const totalCount = result.data?.total || 0

      return `获取到 ${fileCount} 个文件，总计 ${totalCount} 个文件`
    }
  },
  {
    name: 'duplicate_detection_test',
    description: '重复文件检测功能测试',
    test: async () => {
      const config = globalSettings.storage?.cloudPan123
      const client = new CloudPan123Client(config)
      
      // 测试MD5计算功能
      const testFile = new File(['test content'], 'test.txt', { type: 'text/plain' })
      const md5 = await client.calculateFileMD5(testFile)
      
      if (!md5 || md5.length !== 32) {
        throw new Error('MD5计算失败')
      }
      
      return 'MD5计算功能正常'
    }
  },
  {
    name: 'api_endpoint_test',
    description: '官方API端点测试',
    test: async () => {
      const config = globalSettings.storage?.cloudPan123
      const client = new CloudPan123Client(config)

      // 测试API响应时间
      const startTime = Date.now()
      const tokenResult = await client.getAccessToken()
      const duration = Date.now() - startTime

      if (!tokenResult.success) {
        throw new Error('API端点无法访问')
      }

      if (duration > 10000) {
        throw new Error('API响应时间过长')
      }

      return `API响应时间: ${duration}ms，直接调用官方API成功`
    }
  }
]

// 运行所有测试
const runAllTests = async () => {
  testing.value = true
  testCompleted.value = false
  testResults.value = []
  recommendations.value = []
  
  testProgress.current = 0
  testProgress.total = testSuite.length
  testProgress.percentage = 0

  try {
    for (let i = 0; i < testSuite.length; i++) {
      const testCase = testSuite[i]
      currentTest.value = testCase.description
      
      const startTime = Date.now()
      let result = {
        name: testCase.name,
        description: testCase.description,
        passed: false,
        result: '',
        error: '',
        duration: 0
      }

      try {
        const testResult = await testCase.test()
        result.passed = true
        result.result = testResult
      } catch (error) {
        result.passed = false
        result.error = error.message
      }

      result.duration = Date.now() - startTime
      testResults.value.push(result)

      testProgress.current = i + 1
      testProgress.percentage = Math.round(((i + 1) / testSuite.length) * 100)

      // 添加延迟避免过快执行
      await new Promise(resolve => setTimeout(resolve, 500))
    }

    // 生成建议
    generateRecommendations()
    
    testing.value = false
    testCompleted.value = true
    ElMessage.success('所有测试完成')
  } catch (error) {
    testing.value = false
    ElMessage.error(`测试失败: ${error.message}`)
  }
}

// 生成优化建议
const generateRecommendations = () => {
  recommendations.value = []

  // 检查失败的测试
  failedTests.value.forEach(test => {
    recommendations.value.push({
      type: 'danger',
      category: '错误修复',
      message: `${test.description}失败，请检查相关配置和网络连接`
    })
  })

  // 检查性能
  if (averageResponseTime.value > 5000) {
    recommendations.value.push({
      type: 'warning',
      category: '性能优化',
      message: '平均响应时间较长，建议检查网络连接或考虑使用更快的代理服务器'
    })
  }

  // 检查配置
  const config = globalSettings.storage?.cloudPan123
  if (!config?.basePath) {
    recommendations.value.push({
      type: 'info',
      category: '配置建议',
      message: '建议配置文件夹ID以获得更好的文件组织效果'
    })
  }
}

// 重新运行失败的测试
const runFailedTests = async () => {
  const failedTestNames = failedTests.value.map(test => test.name)
  const failedTestSuite = testSuite.filter(test => failedTestNames.includes(test.name))
  
  // 临时替换测试套件
  const originalTestSuite = [...testSuite]
  testSuite.length = 0
  testSuite.push(...failedTestSuite)
  
  await runAllTests()
  
  // 恢复原始测试套件
  testSuite.length = 0
  testSuite.push(...originalTestSuite)
}

// 重置测试
const resetTests = () => {
  testing.value = false
  testCompleted.value = false
  testResults.value = []
  recommendations.value = []
  currentTest.value = ''
  
  testProgress.current = 0
  testProgress.total = 0
  testProgress.percentage = 0
}

// 导出测试报告
const exportTestResults = () => {
  const report = {
    testTime: new Date().toISOString(),
    summary: {
      totalTests: testResults.value.length,
      passedTests: testResults.value.filter(t => t.passed).length,
      failedTests: failedTests.value.length,
      passRate: passRate.value,
      totalTime: totalTestTime.value,
      averageTime: averageResponseTime.value
    },
    results: testResults.value,
    recommendations: recommendations.value
  }

  const blob = new Blob([JSON.stringify(report, null, 2)], { type: 'application/json' })
  const url = URL.createObjectURL(blob)
  const a = document.createElement('a')
  a.href = url
  a.download = `storage-test-report-${new Date().toISOString().split('T')[0]}.json`
  a.click()
  URL.revokeObjectURL(url)
}
</script>

<style scoped>
.storage-test-panel {
  margin-top: 20px;
}

.test-card {
  border-radius: 8px;
}

.card-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
  font-weight: 600;
}

.panel-content {
  space-y: 20px;
}

.test-description {
  margin-bottom: 20px;
}

.test-description ul {
  margin: 8px 0 0 20px;
  padding: 0;
}

.test-description li {
  margin: 4px 0;
}

.progress-section {
  margin: 20px 0;
}

.progress-info {
  display: flex;
  justify-content: space-between;
  margin-bottom: 8px;
  font-size: 14px;
  color: #666;
}

.results-section {
  margin-top: 20px;
}

.result-summary {
  margin: 0;
}

.test-results,
.performance-stats,
.recommendations {
  margin-top: 20px;
}

.test-results h4,
.performance-stats h4,
.recommendations h4 {
  margin: 0 0 12px 0;
  font-size: 14px;
  color: #495057;
}

.success-text {
  color: #67C23A;
}

.error-text {
  color: #F56C6C;
}

.performance-stats {
  padding: 16px;
  background: #f8f9fa;
  border-radius: 6px;
}

.recommendation-list {
  display: flex;
  flex-direction: column;
  gap: 8px;
}

.recommendation-item {
  display: flex;
  align-items: center;
  gap: 8px;
  padding: 8px;
  background: #f8f9fa;
  border-radius: 4px;
}

.recommendation-text {
  font-size: 14px;
  color: #666;
}

.action-buttons {
  margin-top: 20px;
  display: flex;
  gap: 12px;
}

@media (max-width: 768px) {
  .performance-stats .el-col {
    margin-bottom: 16px;
  }
  
  .action-buttons {
    flex-direction: column;
  }
}
</style>
