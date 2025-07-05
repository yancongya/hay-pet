<template>
  <div class="ai-config-overlay" @click.self="$emit('close')">
    <div class="ai-config-panel">
      <!-- 标题栏 -->
      <div class="panel-header">
        <h3 class="panel-title">
          <el-icon><DataAnalysis /></el-icon>
          AI智能分析配置
        </h3>
        <el-button text @click="$emit('close')" class="close-btn">
          <el-icon><Close /></el-icon>
        </el-button>
      </div>

      <!-- 内容区域 -->
      <div class="panel-content">
        <!-- AI服务状态 -->
        <div class="status-section">
          <h4 class="section-title">
            <el-icon><Setting /></el-icon>
            AI服务状态
          </h4>

          <!-- 未配置提示 -->
          <div v-if="!isConfigured" class="config-warning">
            <el-icon><Warning /></el-icon>
            <span>AI服务尚未配置，请先前往设置页面配置AI服务</span>
            <el-button type="primary" size="small" @click="$emit('open-settings')">
              前往设置
            </el-button>
          </div>

          <!-- 状态信息 -->
          <div v-else class="status-grid">
            <div class="status-item">
              <span class="label">当前模式</span>
              <el-tag :type="aiModeType" size="small">{{ aiModeText }}</el-tag>
            </div>
            <div class="status-item">
              <span class="label">连接状态</span>
              <div class="connection-status">
                <el-tag :type="connectionStatusType" size="small">
                  <el-icon v-if="connectionTesting"><Loading /></el-icon>
                  {{ connectionStatusText }}
                </el-tag>
                <el-button
                  v-if="connectionStatus !== 'connected'"
                  size="small"
                  type="primary"
                  @click="testConnection"
                  :loading="connectionTesting"
                  style="margin-left: 8px;"
                >
                  测试
                </el-button>
              </div>
            </div>
            <div class="status-item">
              <span class="label">提供商</span>
              <span class="value">{{ currentProvider }}</span>
            </div>
          </div>
        </div>

        <!-- 数据优化配置 -->
        <div class="config-section">
          <h4 class="section-title">
            <el-icon><Cpu /></el-icon>
            数据传输优化
          </h4>

          <div class="config-form">
            <div class="form-row">
              <div class="form-item">
                <label>时间范围</label>
                <el-select v-model="optimizationConfig.timeRangeMonths" @change="updateOptimization">
                  <el-option label="3个月" :value="3" />
                  <el-option label="6个月" :value="6" />
                  <el-option label="12个月" :value="12" />
                  <el-option label="全部" :value="0" />
                </el-select>
              </div>
              <div class="form-item">
                <label>最大记录数</label>
                <el-input-number
                  v-model="optimizationConfig.maxRecords"
                  :min="20"
                  :max="100"
                  @change="updateOptimization"
                />
              </div>
            </div>

            <el-checkbox
              v-model="optimizationConfig.smartSampling"
              @change="updateOptimization"
            >
              智能采样（保留关键变化点）
            </el-checkbox>
          </div>

          <!-- 数据预览 -->
          <div v-if="dataPreview" class="data-preview">
            <div class="preview-stats">
              <div class="stat-card">
                <span class="stat-label">原始记录</span>
                <span class="stat-value">{{ dataPreview.metadata.originalCount }}条</span>
              </div>
              <div class="stat-card">
                <span class="stat-label">优化后</span>
                <span class="stat-value">{{ dataPreview.metadata.optimizedCount }}条</span>
              </div>
              <div class="stat-card">
                <span class="stat-label">压缩比</span>
                <span class="stat-value">{{ (dataPreview.metadata.compressionRatio * 100).toFixed(1) }}%</span>
              </div>
              <div class="stat-card">
                <span class="stat-label">Token估算</span>
                <span class="stat-value">~{{ estimatedTokens }}</span>
              </div>
            </div>
          </div>
        </div>
      </div>

      <!-- 操作按钮 -->
      <div class="panel-footer">
        <div class="action-buttons">
          <el-button
            :type="promptPreview ? 'success' : 'primary'"
            @click="generatePromptPreview"
            :loading="promptGenerating"
            :disabled="connectionStatus !== 'connected'"
            size="large"
          >
            <el-icon><Document /></el-icon>
            {{ promptPreview ? '重新生成' : '生成Prompt' }}
          </el-button>

          <el-button
            type="primary"
            @click="startAnalysis"
            :loading="analyzing"
            :disabled="!promptPreview"
            size="large"
          >
            <el-icon><DataAnalysis /></el-icon>
            开始分析
          </el-button>
        </div>

        <div v-if="promptPreview" class="secondary-actions">
          <el-button @click="showPromptDialog = true" size="small">
            <el-icon><View /></el-icon>
            查看Prompt
          </el-button>
        </div>
      </div>
    </div>
  </div>

  <!-- Prompt预览对话框 -->
  <el-dialog
    v-model="showPromptDialog"
    title="Prompt预览"
    width="70%"
    :before-close="handlePromptDialogClose"
  >
    <div v-if="promptPreview" class="prompt-content">
      <el-input
        v-model="promptPreview"
        type="textarea"
        :rows="15"
        readonly
        resize="none"
      />
    </div>
    <template #footer>
      <el-button @click="copyPrompt">
        <el-icon><CopyDocument /></el-icon>
        复制
      </el-button>
      <el-button type="primary" @click="showPromptDialog = false">确定</el-button>
    </template>
  </el-dialog>
</template>

<script setup>
import { ref, computed, inject, watch } from 'vue'
import { ElMessage } from 'element-plus'
import {
  DataAnalysis,
  Close,
  Setting,
  Cpu,
  Connection,
  Document,
  View,
  Loading,
  CopyDocument,
  Warning
} from '@element-plus/icons-vue'

// Props和Emits
const emit = defineEmits(['close', 'analysis-complete'])

// 注入依赖
const globalSettings = inject('globalSettings')

// 响应式数据
const connectionTesting = ref(false)
const promptGenerating = ref(false)
const analyzing = ref(false)
const showPromptDialog = ref(false)
const promptPreview = ref('')
const dataPreview = ref(null)

// 优化配置
const optimizationConfig = ref({
  timeRangeMonths: 6,
  maxRecords: 50,
  smartSampling: true
})

// 计算属性
const aiModeText = computed(() => {
  return globalSettings?.aiMode === 'cloud' ? '云端API模式' : 'WebLLM模式'
})

const aiModeType = computed(() => {
  return globalSettings?.aiMode === 'cloud' ? 'success' : 'warning'
})

const connectionStatus = ref('disconnected')
const connectionStatusText = computed(() => {
  if (connectionTesting.value) return '测试中...'
  switch (connectionStatus.value) {
    case 'connected': return '已连接'
    case 'disconnected': return '未连接'
    default: return '未测试'
  }
})

const connectionStatusType = computed(() => {
  switch (connectionStatus.value) {
    case 'connected': return 'success'
    case 'disconnected': return 'danger'
    default: return 'info'
  }
})

const currentProvider = computed(() => {
  return globalSettings?.selectedProvider || '通义千问'
})

const isConfigured = computed(() => {
  return globalSettings?.selectedProvider && globalSettings?.apiKey
})

const estimatedTokens = computed(() => {
  if (!dataPreview.value) return 0
  return Math.ceil(JSON.stringify(dataPreview.value.optimizedData).length / 4)
})

// 方法
const testConnection = async () => {
  connectionTesting.value = true
  try {
    // 模拟连接测试
    await new Promise(resolve => setTimeout(resolve, 1500))
    connectionStatus.value = 'connected'
    ElMessage.success('连接测试成功')
  } catch (error) {
    connectionStatus.value = 'disconnected'
    ElMessage.error('连接测试失败')
  } finally {
    connectionTesting.value = false
  }
}

const generatePromptPreview = async () => {
  promptGenerating.value = true
  try {
    // 模拟生成Prompt
    await new Promise(resolve => setTimeout(resolve, 1000))
    promptPreview.value = '这是生成的AI分析提示词...'
    ElMessage.success('Prompt生成成功')
  } catch (error) {
    ElMessage.error('Prompt生成失败')
  } finally {
    promptGenerating.value = false
  }
}

const startAnalysis = async () => {
  analyzing.value = true
  try {
    // 模拟AI分析
    await new Promise(resolve => setTimeout(resolve, 2000))
    ElMessage.success('AI分析完成')
    emit('analysis-complete')
    emit('close')
  } catch (error) {
    ElMessage.error('AI分析失败')
  } finally {
    analyzing.value = false
  }
}

const updateOptimization = () => {
  // 模拟数据预览更新
  dataPreview.value = {
    metadata: {
      originalCount: 21,
      optimizedCount: 21,
      compressionRatio: 0
    },
    optimizedData: {}
  }
}

const copyPrompt = async () => {
  try {
    await navigator.clipboard.writeText(promptPreview.value)
    ElMessage.success('已复制到剪贴板')
  } catch (error) {
    ElMessage.error('复制失败')
  }
}

const handlePromptDialogClose = () => {
  showPromptDialog.value = false
}

// 初始化
updateOptimization()
</script>

<style scoped>
/* 遮罩层 */
.ai-config-overlay {
  position: fixed;
  top: 0;
  left: 0;
  right: 0;
  bottom: 0;
  background: rgba(0, 0, 0, 0.5);
  display: flex;
  align-items: center;
  justify-content: center;
  z-index: 2000;
  padding: 20px;
}

/* 面板容器 */
.ai-config-panel {
  background: white;
  border-radius: 12px;
  box-shadow: 0 8px 32px rgba(0, 0, 0, 0.15);
  width: 100%;
  max-width: 700px;
  max-height: 90vh;
  overflow: hidden;
  display: flex;
  flex-direction: column;
}

/* 标题栏 */
.panel-header {
  background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
  color: white;
  padding: 20px 24px;
  display: flex;
  justify-content: space-between;
  align-items: center;
  flex-shrink: 0;
}

.panel-title {
  margin: 0;
  font-size: 18px;
  font-weight: 600;
  display: flex;
  align-items: center;
  gap: 8px;
}

.close-btn {
  color: white !important;
  font-size: 18px;
  padding: 8px;
  border-radius: 6px;
  transition: background-color 0.3s ease;
}

.close-btn:hover {
  background: rgba(255, 255, 255, 0.2) !important;
}

/* 内容区域 */
.panel-content {
  flex: 1;
  overflow-y: auto;
  padding: 24px;
  display: flex;
  flex-direction: column;
  gap: 32px;
}

/* 区域样式 */
.status-section,
.config-section {
  background: white;
  border-radius: 12px;
  padding: 24px;
  box-shadow: 0 2px 12px rgba(0, 0, 0, 0.06);
  border: 1px solid var(--el-border-color-lighter);
  transition: all 0.3s ease;
}

.status-section:hover,
.config-section:hover {
  box-shadow: 0 4px 20px rgba(0, 0, 0, 0.1);
}

.section-title {
  display: flex;
  align-items: center;
  gap: 8px;
  font-size: 16px;
  font-weight: 600;
  color: var(--el-text-color-primary);
  margin: 0 0 20px 0;
}

/* 状态网格 */
.status-grid {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(200px, 1fr));
  gap: 16px;
}

.status-item {
  display: flex;
  justify-content: space-between;
  align-items: center;
  padding: 16px;
  background: var(--el-bg-color-page);
  border-radius: 8px;
  border: 1px solid var(--el-border-color-light);
  transition: all 0.2s ease;
}

.status-item:hover {
  background: var(--el-color-primary-light-9);
  border-color: var(--el-color-primary-light-7);
}

.connection-status {
  display: flex;
  align-items: center;
  gap: 8px;
}

/* 配置警告 */
.config-warning {
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 16px;
  background: linear-gradient(135deg, #fff3cd 0%, #ffeaa7 100%);
  border: 1px solid #ffc107;
  border-radius: 8px;
  color: #856404;
  font-size: 14px;
}

.config-warning .el-icon {
  color: #f39c12;
  font-size: 18px;
}

.label {
  font-size: 14px;
  color: var(--el-text-color-regular);
  font-weight: 500;
}

.value {
  font-size: 14px;
  color: var(--el-text-color-primary);
  font-weight: 600;
}

/* 配置表单 */
.config-form {
  display: flex;
  flex-direction: column;
  gap: 20px;
}

.form-row {
  display: grid;
  grid-template-columns: 1fr 1fr;
  gap: 20px;
}

.form-item {
  display: flex;
  flex-direction: column;
  gap: 8px;
}

.form-item label {
  font-size: 14px;
  color: var(--el-text-color-regular);
  font-weight: 500;
}

/* 数据预览 */
.data-preview {
  margin-top: 24px;
  padding: 20px;
  background: linear-gradient(135deg, #f8f9fa 0%, #e9ecef 100%);
  border-radius: 12px;
  border: 1px solid var(--el-border-color-light);
}

.preview-stats {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(120px, 1fr));
  gap: 16px;
}

.stat-card {
  text-align: center;
  padding: 16px 12px;
  background: white;
  border-radius: 8px;
  box-shadow: 0 2px 8px rgba(0, 0, 0, 0.04);
  border: 1px solid var(--el-border-color-lighter);
  transition: all 0.2s ease;
}

.stat-card:hover {
  transform: translateY(-2px);
  box-shadow: 0 4px 12px rgba(0, 0, 0, 0.08);
}

.stat-label {
  display: block;
  font-size: 12px;
  color: var(--el-text-color-secondary);
  margin-bottom: 6px;
  font-weight: 500;
}

.stat-value {
  display: block;
  font-size: 18px;
  font-weight: 700;
  color: var(--el-color-primary);
}

/* 底部操作区 */
.panel-footer {
  padding: 24px;
  background: linear-gradient(135deg, #f8f9fa 0%, #ffffff 100%);
  border-top: 1px solid var(--el-border-color-light);
  flex-shrink: 0;
}

.action-buttons {
  display: flex;
  gap: 16px;
  justify-content: center;
  margin-bottom: 16px;
}

.action-buttons .el-button {
  min-width: 120px;
  font-weight: 500;
}

.secondary-actions {
  display: flex;
  justify-content: center;
}

/* Prompt内容 */
.prompt-content {
  max-height: 400px;
  overflow-y: auto;
}

/* 响应式设计 */
@media (max-width: 768px) {
  .ai-config-overlay {
    padding: 8px;
  }

  .ai-config-panel {
    max-height: 95vh;
    border-radius: 8px;
  }

  .panel-header {
    padding: 16px 20px;
  }

  .panel-content {
    padding: 16px;
    gap: 24px;
  }

  .status-section,
  .config-section {
    padding: 20px;
  }

  .status-grid {
    grid-template-columns: 1fr;
    gap: 12px;
  }

  .form-row {
    grid-template-columns: 1fr;
    gap: 16px;
  }

  .action-buttons {
    flex-direction: column;
    gap: 12px;
  }

  .action-buttons .el-button {
    min-width: auto;
  }

  .panel-footer {
    padding: 20px 16px;
  }

  .preview-stats {
    grid-template-columns: repeat(2, 1fr);
    gap: 12px;
  }
}
</style>
