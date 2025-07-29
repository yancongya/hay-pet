<template>
  <div class="api-test-page">
    <el-card class="test-card">
      <template #header>
        <div class="card-header">
          <span>🔧 123云盘官方API测试</span>
          <el-button 
            type="primary" 
            size="small" 
            @click="runQuickTest"
            :loading="testing"
          >
            {{ testing ? '测试中...' : '快速测试' }}
          </el-button>
        </div>
      </template>

      <div class="test-content">
        <!-- 配置检查 -->
        <div class="config-section">
          <h4>📋 配置检查</h4>
          <el-descriptions :column="2" border>
            <el-descriptions-item label="Client ID">
              <el-tag :type="config?.clientId ? 'success' : 'danger'">
                {{ config?.clientId ? '已配置' : '未配置' }}
              </el-tag>
            </el-descriptions-item>
            <el-descriptions-item label="Client Secret">
              <el-tag :type="config?.clientSecret ? 'success' : 'danger'">
                {{ config?.clientSecret ? '已配置' : '未配置' }}
              </el-tag>
            </el-descriptions-item>
            <el-descriptions-item label="API地址">
              <span>{{ config?.baseUrl || 'https://open-api.123pan.com' }}</span>
            </el-descriptions-item>
            <el-descriptions-item label="文件夹ID">
              <span>{{ config?.basePath || '0 (根目录)' }}</span>
            </el-descriptions-item>
          </el-descriptions>
        </div>

        <!-- 测试结果 -->
        <div v-if="testResults.length > 0" class="results-section">
          <h4>📊 测试结果</h4>
          <el-timeline>
            <el-timeline-item
              v-for="(result, index) in testResults"
              :key="index"
              :type="result.success ? 'success' : 'danger'"
              :timestamp="result.timestamp"
            >
              <div class="result-item">
                <div class="result-title">
                  <el-icon v-if="result.success"><SuccessFilled /></el-icon>
                  <el-icon v-else><CircleCloseFilled /></el-icon>
                  <span>{{ result.title }}</span>
                </div>
                <div class="result-content">
                  <p v-if="result.success" class="success-text">{{ result.message }}</p>
                  <p v-else class="error-text">{{ result.error }}</p>
                  <div v-if="result.details" class="result-details">
                    <el-tag size="small">耗时: {{ result.duration }}ms</el-tag>
                    <el-tag v-if="result.details.url" size="small" type="info">
                      API: {{ result.details.url }}
                    </el-tag>
                  </div>
                </div>
              </div>
            </el-timeline-item>
          </el-timeline>
        </div>

        <!-- 手动测试按钮 -->
        <div class="manual-tests">
          <h4>🧪 手动测试</h4>
          <el-space wrap>
            <el-button 
              @click="testAccessToken"
              :loading="testing"
              size="small"
            >
              测试访问令牌
            </el-button>
            <el-button 
              @click="testFileList"
              :loading="testing"
              size="small"
            >
              测试文件列表
            </el-button>
            <el-button 
              @click="testDirectApi"
              :loading="testing"
              size="small"
            >
              测试直接API调用
            </el-button>
            <el-button 
              @click="clearResults"
              size="small"
              type="info"
            >
              清空结果
            </el-button>
          </el-space>
        </div>

        <!-- API文档链接 -->
        <div class="api-docs">
          <h4>📚 相关资源</h4>
          <el-alert
            title="API调用说明"
            type="info"
            :closable="false"
            show-icon
          >
            <template #default>
              <p>现在使用123云盘官方API，不再依赖CORS代理：</p>
              <ul>
                <li>✅ 直接调用 <code>https://open-api.123pan.com</code></li>
                <li>✅ 使用官方API端点：<code>/api/v1/access_token</code>、<code>/api/v1/file/list</code> 等</li>
                <li>✅ 支持标准的OAuth2 Bearer Token认证</li>
                <li>⚠️ 需要确保浏览器支持CORS，或者配置适当的代理</li>
              </ul>
            </template>
          </el-alert>
        </div>
      </div>
    </el-card>
  </div>
</template>

<script setup>
import { ref, computed, onMounted } from 'vue'
import { ElMessage } from 'element-plus'
import { SuccessFilled, CircleCloseFilled } from '@element-plus/icons-vue'
import { CloudPan123Client } from '@/services/storage/CloudPan123Client.js'
import { globalSettings } from '@/utils/settings.js'

// 响应式数据
const testing = ref(false)
const testResults = ref([])

// 计算属性
const config = computed(() => globalSettings.storage?.cloudPan123)

// 添加测试结果
const addTestResult = (title, success, message, error = null, details = {}) => {
  testResults.value.unshift({
    title,
    success,
    message,
    error,
    details,
    timestamp: new Date().toLocaleTimeString(),
    duration: details.duration || 0
  })
}

// 快速测试
const runQuickTest = async () => {
  if (!config.value?.clientId || !config.value?.clientSecret) {
    ElMessage.error('请先配置123云盘API凭证')
    return
  }

  testing.value = true
  
  try {
    // 测试1: 访问令牌
    await testAccessToken()
    
    // 测试2: 文件列表
    await testFileList()
    
    ElMessage.success('快速测试完成')
  } catch (error) {
    ElMessage.error(`测试失败: ${error.message}`)
  } finally {
    testing.value = false
  }
}

// 测试访问令牌
const testAccessToken = async () => {
  const startTime = Date.now()
  
  try {
    const client = new CloudPan123Client(config.value)
    const result = await client.getAccessToken()
    const duration = Date.now() - startTime
    
    if (result.success) {
      addTestResult(
        '获取访问令牌',
        true,
        `成功获取访问令牌，有效期至: ${result.expiredAt.toLocaleString()}`,
        null,
        { 
          duration,
          url: '/api/v1/access_token'
        }
      )
    } else {
      throw new Error('获取访问令牌失败')
    }
  } catch (error) {
    const duration = Date.now() - startTime
    addTestResult(
      '获取访问令牌',
      false,
      null,
      error.message,
      { 
        duration,
        url: '/api/v1/access_token'
      }
    )
    throw error
  }
}

// 测试文件列表
const testFileList = async () => {
  const startTime = Date.now()
  
  try {
    const client = new CloudPan123Client(config.value)
    const result = await client.listFiles('/', {
      parentFileID: config.value.basePath || 0,
      limit: 10
    })
    const duration = Date.now() - startTime
    
    if (result.success) {
      const fileCount = result.data?.fileList?.length || 0
      const totalCount = result.data?.total || 0
      
      addTestResult(
        '获取文件列表',
        true,
        `成功获取文件列表，当前页 ${fileCount} 个文件，总计 ${totalCount} 个文件`,
        null,
        { 
          duration,
          url: '/api/v1/file/list'
        }
      )
    } else {
      throw new Error(result.message || '获取文件列表失败')
    }
  } catch (error) {
    const duration = Date.now() - startTime
    addTestResult(
      '获取文件列表',
      false,
      null,
      error.message,
      { 
        duration,
        url: '/api/v1/file/list'
      }
    )
    throw error
  }
}

// 测试直接API调用
const testDirectApi = async () => {
  const startTime = Date.now()
  
  try {
    // 直接测试API连通性
    const response = await fetch('https://open-api.123pan.com/api/v1/access_token', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'Platform': 'open_platform'
      },
      body: JSON.stringify({
        clientID: config.value.clientId,
        clientSecret: config.value.clientSecret
      }),
      mode: 'cors'
    })
    
    const duration = Date.now() - startTime
    
    if (response.ok) {
      const result = await response.json()
      
      addTestResult(
        '直接API调用',
        true,
        `API连通性正常，响应状态: ${response.status}`,
        null,
        { 
          duration,
          url: 'https://open-api.123pan.com/api/v1/access_token'
        }
      )
    } else {
      throw new Error(`HTTP ${response.status}: ${response.statusText}`)
    }
  } catch (error) {
    const duration = Date.now() - startTime
    addTestResult(
      '直接API调用',
      false,
      null,
      error.message,
      { 
        duration,
        url: 'https://open-api.123pan.com/api/v1/access_token'
      }
    )
    throw error
  }
}

// 清空结果
const clearResults = () => {
  testResults.value = []
}

// 组件挂载时检查配置
onMounted(() => {
  if (!config.value?.clientId || !config.value?.clientSecret) {
    addTestResult(
      '配置检查',
      false,
      null,
      '请先在设置页面配置123云盘API凭证',
      {}
    )
  }
})
</script>

<style scoped>
.api-test-page {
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

.test-content {
  space-y: 24px;
}

.config-section,
.results-section,
.manual-tests,
.api-docs {
  margin-bottom: 24px;
}

.config-section h4,
.results-section h4,
.manual-tests h4,
.api-docs h4 {
  margin: 0 0 12px 0;
  font-size: 14px;
  color: #495057;
}

.result-item {
  padding: 8px 0;
}

.result-title {
  display: flex;
  align-items: center;
  gap: 8px;
  font-weight: 500;
  margin-bottom: 4px;
}

.result-content {
  margin-left: 24px;
}

.success-text {
  color: #67C23A;
  margin: 0;
}

.error-text {
  color: #F56C6C;
  margin: 0;
}

.result-details {
  margin-top: 8px;
  display: flex;
  gap: 8px;
}

.api-docs ul {
  margin: 8px 0 0 20px;
  padding: 0;
}

.api-docs li {
  margin: 4px 0;
}

.api-docs code {
  background: #f5f5f5;
  padding: 2px 4px;
  border-radius: 3px;
  font-family: 'Courier New', monospace;
}

@media (max-width: 768px) {
  .manual-tests .el-space {
    flex-direction: column;
    align-items: stretch;
  }
}
</style>
