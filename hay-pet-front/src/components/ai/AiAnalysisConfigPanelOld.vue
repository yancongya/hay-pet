<template>
  <div class="ai-config-panel">
    <!-- 面板标题 -->
    <div class="panel-header">
      <h3 class="panel-title">
        <el-icon><DataAnalysis /></el-icon>
        AI智能分析配置
      </h3>
      <el-button text @click="$emit('close')" class="close-btn">
        <el-icon><Close /></el-icon>
      </el-button>
    </div>

    <!-- AI服务状态卡片 -->
    <el-card class="config-card" shadow="never">
      <template #header>
        <div class="card-header">
          <el-icon><Setting /></el-icon>
          <span>AI服务状态</span>
        </div>
      </template>

      <div class="status-grid">
        <div class="status-item">
          <span class="label">当前模式</span>
          <el-tag :type="aiModeType" size="small">{{ aiModeText }}</el-tag>
        </div>
        <div class="status-item">
          <span class="label">连接状态</span>
          <el-tag :type="connectionStatusType" size="small">
            <el-icon v-if="connectionTesting"><Loading /></el-icon>
            {{ connectionStatusText }}
          </el-tag>
        </div>
        <div class="status-item">
          <span class="label">提供商</span>
          <span class="value">{{ currentProvider }}</span>
        </div>
      </div>
    </el-card>

    <!-- 数据优化配置卡片 -->
    <el-card class="config-card" shadow="never">
      <template #header>
        <div class="card-header">
          <el-icon><Cpu /></el-icon>
          <span>数据传输优化</span>
        </div>
      </template>

      <div class="config-form">
        <div class="form-row">
          <div class="form-item">
            <label class="form-label">时间范围</label>
            <el-select
              v-model="optimizationConfig.timeRangeMonths"
              size="default"
              @change="updateOptimization"
            >
              <el-option label="3个月" :value="3" />
              <el-option label="6个月" :value="6" />
              <el-option label="12个月" :value="12" />
              <el-option label="全部" :value="0" />
            </el-select>
          </div>
          <div class="form-item">
            <label class="form-label">最大记录数</label>
            <el-input-number
              v-model="optimizationConfig.maxRecords"
              :min="20"
              :max="100"
              size="default"
              @change="updateOptimization"
            />
          </div>
        </div>
        <div class="form-row">
          <el-checkbox
            v-model="optimizationConfig.smartSampling"
            @change="updateOptimization"
          >
            智能采样（保留关键变化点）
          </el-checkbox>
        </div>
      </div>

      <!-- 数据预览 -->
      <div v-if="dataPreview" class="data-preview">
        <div class="preview-stats">
          <div class="stat-item">
            <span class="stat-label">原始记录</span>
            <span class="stat-value">{{ dataPreview.metadata.originalCount }}条</span>
          </div>
          <div class="stat-item">
            <span class="stat-label">优化后</span>
            <span class="stat-value">{{ dataPreview.metadata.optimizedCount }}条</span>
          </div>
          <div class="stat-item">
            <span class="stat-label">压缩比</span>
            <span class="stat-value">{{ (dataPreview.metadata.compressionRatio * 100).toFixed(1) }}%</span>
          </div>
          <div class="stat-item">
            <span class="stat-label">Token估算</span>
            <span class="stat-value">~{{ estimatedTokens }}</span>
          </div>
        </div>
      </div>
    </el-card>





    <!-- 操作流程 -->
    <div class="action-panel">
      <div class="workflow-buttons">
        <el-button
          :type="connectionStatus === 'connected' ? 'success' : 'primary'"
          @click="testConnection"
          :loading="connectionTesting"
          :disabled="!isConfigured"
          size="large"
        >
          <el-icon><Connection /></el-icon>
          连接测试
        </el-button>

        <el-button
          :type="promptPreview ? 'success' : 'primary'"
          @click="generatePromptPreview"
          :loading="promptGenerating"
          :disabled="connectionStatus !== 'connected'"
          size="large"
        >
          <el-icon><Document /></el-icon>
          Prompt生成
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
        <el-button
          @click="showPromptDialog = true"
          size="default"
        >
          <el-icon><View /></el-icon>
          查看Prompt
        </el-button>
      </div>
    </div>

    <!-- Prompt查看对话框 -->
    <el-dialog
      v-model="showPromptDialog"
      title="完整Prompt预览"
      width="800px"
      :close-on-click-modal="false"
    >
      <div class="prompt-display">
        <el-input
          :model-value="combinedPrompt"
          type="textarea"
          :rows="20"
          readonly
          placeholder="Prompt内容将在这里显示..."
        />
      </div>

      <template #footer>
        <div class="dialog-footer">
          <el-button @click="showPromptDialog = false">关闭</el-button>
          <el-button type="primary" @click="copyPromptToClipboard">
            <el-icon><DocumentCopy /></el-icon>
            复制Prompt
          </el-button>
        </div>
      </template>
    </el-dialog>
  </div>
</template>

<script setup>
import { ref, computed, watch, onMounted } from 'vue';
import { ElMessage } from 'element-plus';
import {
  DataAnalysis, Close, Setting, Connection, Cpu, Document,
  View, MoreFilled, Tools, RefreshLeft, Refresh, Loading, DocumentCopy
} from '@element-plus/icons-vue';
import { globalSettings } from '@/utils/settings';
import { optimizeWeightDataForAI } from '@/utils/weightDataOptimizer';
import { PetAnalysisPromptGenerator } from '@/utils/petAnalysisPrompts';

// Props
const props = defineProps({
  petInfo: {
    type: Object,
    required: true
  },
  weightRecords: {
    type: Array,
    required: true
  },
  visible: {
    type: Boolean,
    default: false
  }
});

// Emits
const emit = defineEmits(['close', 'open-settings', 'start-analysis']);

// 响应式数据
const connectionTesting = ref(false);
const connectionStatus = ref('unknown'); // 'connected', 'disconnected', 'unknown'
const promptGenerating = ref(false);
const analyzing = ref(false);
const showPromptDialog = ref(false);

// 优化配置
const optimizationConfig = ref({
  timeRangeMonths: 6,
  maxRecords: 50,
  smartSampling: true,
  includeStatistics: true
});

// 数据预览
const dataPreview = ref(null);
const promptPreview = ref(null);

// 计算属性
const aiMode = computed(() => globalSettings.aiConfig?.mode || 'webllm');
const aiModeText = computed(() => aiMode.value === 'webllm' ? 'WebLLM本地模式' : '云端API模式');
const aiModeType = computed(() => aiMode.value === 'webllm' ? 'warning' : 'success');

// 合并的完整prompt
const combinedPrompt = computed(() => {
  if (!promptPreview.value) return '';

  return `${promptPreview.value.systemPrompt}

${promptPreview.value.userPrompt}`;
});

const currentProvider = computed(() => {
  if (aiMode.value === 'webllm') {
    return globalSettings.aiConfig?.webllm?.model || 'phi-3-mini';
  } else {
    const provider = globalSettings.aiConfig?.cloud?.provider || 'openai';
    const providerNames = {
      openai: 'OpenAI',
      claude: 'Claude',
      zhipu: '智谱AI',
      tongyi: '通义千问',
      cohere: 'Cohere',
      mistral: 'Mistral AI',
      volcengine: '火山方舟',
      deepseek: 'DeepSeek'
    };
    return providerNames[provider] || provider;
  }
});

const isConfigured = computed(() => {
  if (aiMode.value === 'webllm') {
    return true; // WebLLM模式默认认为已配置
  } else {
    const cloudConfig = globalSettings.aiConfig?.cloud;
    const provider = cloudConfig?.provider;
    const config = cloudConfig?.[provider];
    return config && config.apiKey && config.apiKey.trim();
  }
});

const connectionStatusText = computed(() => {
  if (connectionTesting.value) return '测试中...';
  switch (connectionStatus.value) {
    case 'connected': return '已连接';
    case 'disconnected': return '连接失败';
    default: return '未测试';
  }
});

const connectionStatusType = computed(() => {
  switch (connectionStatus.value) {
    case 'connected': return 'success';
    case 'disconnected': return 'danger';
    default: return 'info';
  }
});

const estimatedTokens = computed(() => {
  if (!dataPreview.value) return 0;
  return dataPreview.value.metadata.optimizedCount * 10; // 粗略估算
});

const canStartAnalysis = computed(() => {
  return isConfigured.value && 
         connectionStatus.value === 'connected' && 
         props.weightRecords.length > 0 &&
         !analyzing.value;
});

// 方法
const copyPromptToClipboard = async () => {
  try {
    await navigator.clipboard.writeText(combinedPrompt.value);
    ElMessage.success('Prompt已复制到剪贴板');
    showPromptDialog.value = false;
  } catch (error) {
    ElMessage.error('复制失败，请手动复制');
  }
};

const testConnection = async () => {
  connectionTesting.value = true;

  try {
    if (aiMode.value === 'webllm') {
      // 测试WebLLM
      const { WebLLMService } = await import('@/services/webllmService');
      const isReady = await WebLLMService.isReady();

      if (isReady) {
        connectionStatus.value = 'connected';
        ElMessage.success('WebLLM模型连接成功');
      } else {
        connectionStatus.value = 'disconnected';
        ElMessage.error('WebLLM模型未下载或未就绪');
      }
    } else {
      // 测试云端API
      const { simpleAIService } = await import('@/services/simpleAiService');
      const testResult = await simpleAIService.testCurrentConfig();

      if (testResult.success) {
        connectionStatus.value = 'connected';
        ElMessage.success(`${currentProvider.value}连接成功`);
      } else {
        connectionStatus.value = 'disconnected';
        ElMessage.error(`${currentProvider.value}连接失败: ${testResult.error}`);
      }
    }
  } catch (error) {
    connectionStatus.value = 'disconnected';
    ElMessage.error(`连接测试失败: ${error.message}`);
  } finally {
    connectionTesting.value = false;
  }
};

const updateOptimization = () => {
  refreshPreview();
};

const refreshPreview = () => {
  if (props.weightRecords.length === 0) {
    dataPreview.value = null;
    return;
  }

  try {
    const result = optimizeWeightDataForAI(props.weightRecords, optimizationConfig.value);
    dataPreview.value = result;
  } catch (error) {
    ElMessage.error(`数据优化失败: ${error.message}`);
  }
};

const generatePromptPreview = async () => {
  promptGenerating.value = true;

  try {
    const result = await PetAnalysisPromptGenerator.generateWeightAnalysisPrompts(
      props.petInfo,
      props.weightRecords,
      optimizationConfig.value
    );

    promptPreview.value = result;
    ElMessage.success(`Prompt生成成功，长度: ${combinedPrompt.value.length}字符`);
  } catch (error) {
    ElMessage.error(`Prompt生成失败: ${error.message}`);
  } finally {
    promptGenerating.value = false;
  }
};

const startAnalysis = () => {
  analyzing.value = true;

  emit('start-analysis', {
    optimizationConfig: optimizationConfig.value,
    promptPreview: promptPreview.value,
    dataPreview: dataPreview.value
  });
};



// 监听器
watch(() => props.visible, (newVal) => {
  if (newVal) {
    refreshPreview();
  }
});

watch(() => props.weightRecords, () => {
  if (props.visible) {
    refreshPreview();
  }
});

// 生命周期
onMounted(() => {
  if (props.visible) {
    refreshPreview();
  }
});

// 暴露方法给父组件
defineExpose({
  setAnalyzing: (value) => {
    analyzing.value = value;
  }
});
</script>

<style scoped>
.ai-config-panel {
  background: var(--el-bg-color);
  border-radius: 12px;
  box-shadow: 0 4px 20px rgba(0, 0, 0, 0.08);
  overflow: hidden;
  max-width: 800px;
  width: 100%;
  max-height: 90vh;
  overflow-y: auto;
}

/* 面板标题 */
.panel-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
  padding: 20px 24px;
  background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
  color: white;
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
}

.close-btn:hover {
  background: rgba(255, 255, 255, 0.1) !important;
}

/* 配置卡片 */
.config-card {
  margin: 24px;
  border: none;
  border-radius: 12px;
  box-shadow: 0 2px 12px rgba(0, 0, 0, 0.1);
  transition: all 0.3s ease;
}

.config-card:hover {
  transform: translateY(-2px);
  box-shadow: 0 8px 25px rgba(0, 0, 0, 0.15);
}

.card-header {
  display: flex;
  align-items: center;
  gap: 8px;
  font-size: 16px;
  font-weight: 600;
  color: var(--el-text-color-primary);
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
  padding: 12px 16px;
  background: var(--el-bg-color-page);
  border-radius: 8px;
  border: 1px solid var(--el-border-color-lighter);
}

.label {
  font-size: 14px;
  color: var(--el-text-color-regular);
  min-width: 80px;
}

.value {
  font-size: 14px;
  color: var(--el-text-color-primary);
  font-weight: 500;
}

/* 配置表单 */
.config-form {
  display: flex;
  flex-direction: column;
  gap: 20px;
}

.form-row {
  display: flex;
  gap: 20px;
  align-items: flex-end;
}

.form-item {
  flex: 1;
  display: flex;
  flex-direction: column;
  gap: 8px;
}

.form-label {
  font-size: 14px;
  color: var(--el-text-color-regular);
  font-weight: 500;
}

/* 数据预览 */
.data-preview {
  margin-top: 20px;
  padding: 16px;
  background: var(--el-bg-color-page);
  border-radius: 8px;
  border: 1px solid var(--el-border-color-lighter);
}

.preview-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
  margin-bottom: 12px;
}

.preview-title {
  font-size: 14px;
  font-weight: 600;
  color: var(--el-text-color-primary);
}

.preview-stats {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(120px, 1fr));
  gap: 12px;
}

.stat-item {
  text-align: center;
  padding: 12px;
  background: white;
  border-radius: 6px;
  border: 1px solid var(--el-border-color-light);
}

.stat-label {
  display: block;
  font-size: 12px;
  color: var(--el-text-color-secondary);
  margin-bottom: 4px;
}

.stat-value {
  display: block;
  font-size: 16px;
  font-weight: 600;
  color: var(--el-text-color-primary);
}

/* Prompt预览 */
.prompt-actions {
  display: flex;
  gap: 12px;
  margin-bottom: 16px;
}

.prompt-preview {
  background: var(--el-bg-color-page);
  border-radius: 8px;
  padding: 16px;
  border: 1px solid var(--el-border-color-lighter);
}

.prompt-summary {
  display: flex;
  flex-direction: column;
  gap: 8px;
  margin-bottom: 12px;
}

.summary-item {
  display: flex;
  align-items: center;
  gap: 8px;
}

.summary-label {
  font-size: 14px;
  color: var(--el-text-color-regular);
  min-width: 80px;
}

.summary-value {
  font-size: 14px;
  color: var(--el-text-color-primary);
  font-weight: 500;
}

.prompt-details {
  margin-top: 12px;
}

/* 工作流程步骤 */
.workflow-steps {
  display: flex;
  gap: 16px;
  margin-bottom: 16px;
  justify-content: center;
}

.workflow-steps .el-button {
  min-width: 120px;
}

/* Prompt操作 */
.prompt-actions {
  display: flex;
  justify-content: center;
  margin-bottom: 16px;
}

/* 关闭操作 */
.close-actions {
  display: flex;
  justify-content: flex-end;
}

/* Prompt显示对话框 */
.prompt-display {
  margin-bottom: 16px;
}

.dialog-footer {
  display: flex;
  justify-content: flex-end;
  gap: 12px;
}

/* 操作面板 */
.action-panel {
  padding: 24px;
  background: var(--el-bg-color-page);
  border-top: 1px solid var(--el-border-color-lighter);
}

.workflow-buttons {
  display: flex;
  gap: 16px;
  justify-content: center;
  flex-wrap: wrap;
  margin-bottom: 16px;
}

.secondary-actions {
  display: flex;
  justify-content: center;
}

/* 响应式设计 */
@media (max-width: 768px) {
  .ai-config-panel {
    max-height: 95vh;
    margin: 0;
    border-radius: 0;
  }

  .panel-header {
    padding: 16px 20px;
  }

  .config-card {
    margin: 16px;
  }

  .status-grid {
    grid-template-columns: 1fr;
  }

  .form-row {
    flex-direction: column;
    gap: 16px;
  }

  .workflow-buttons {
    flex-direction: column;
    gap: 12px;
  }

  .action-panel {
    padding: 20px;
  }
}
</style>
