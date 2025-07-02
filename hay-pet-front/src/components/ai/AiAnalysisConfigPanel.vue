<template>
  <div class="ai-analysis-config-panel">
    <!-- 面板标题 -->
    <div class="panel-header">
      <h3 class="panel-title">
        <el-icon><DataAnalysis /></el-icon>
        AI智能分析配置
      </h3>
      <el-button
        type="text"
        @click="$emit('close')"
        class="close-btn"
      >
        <el-icon><Close /></el-icon>
      </el-button>
    </div>

    <!-- AI服务状态区域 -->
    <div class="config-section">
      <div class="section-header">
        <el-icon><Setting /></el-icon>
        <span class="section-title">AI服务状态</span>
      </div>
      <div class="status-grid">
        <div class="status-item">
          <span class="status-label">当前模式：</span>
          <el-tag :type="aiModeType" size="small">
            {{ aiModeText }}
          </el-tag>
        </div>
        <div class="status-item">
          <span class="status-label">连接状态：</span>
          <el-tag :type="connectionStatusType" size="small">
            <el-icon v-if="connectionTesting"><Loading /></el-icon>
            {{ connectionStatusText }}
          </el-tag>
        </div>
        <div class="status-item">
          <span class="status-label">提供商：</span>
          <span class="status-value">{{ currentProvider }}</span>
        </div>
      </div>
      <div class="status-actions">
        <el-button
          size="small"
          @click="testConnection"
          :loading="connectionTesting"
          :disabled="!isConfigured"
        >
          <el-icon><Connection /></el-icon>
          连接测试
        </el-button>
        <el-button
          size="small"
          type="primary"
          @click="$emit('open-settings')"
        >
          <el-icon><Setting /></el-icon>
          配置设置
        </el-button>
      </div>
    </div>

    <!-- 数据优化配置区域 -->
    <div class="config-section">
      <div class="section-header">
        <el-icon><Cpu /></el-icon>
        <span class="section-title">数据传输优化</span>
      </div>
      <div class="optimization-config">
        <div class="config-row">
          <span class="config-label">时间范围：</span>
          <el-select
            v-model="optimizationConfig.timeRangeMonths"
            size="small"
            style="width: 120px"
            @change="updateOptimization"
          >
            <el-option label="3个月" :value="3" />
            <el-option label="6个月" :value="6" />
            <el-option label="12个月" :value="12" />
            <el-option label="全部" :value="0" />
          </el-select>
        </div>
        <div class="config-row">
          <span class="config-label">最大记录数：</span>
          <el-input-number
            v-model="optimizationConfig.maxRecords"
            :min="20"
            :max="100"
            size="small"
            style="width: 120px"
            @change="updateOptimization"
          />
        </div>
        <div class="config-row">
          <el-checkbox
            v-model="optimizationConfig.smartSampling"
            size="small"
            @change="updateOptimization"
          >
            智能采样（保留关键变化点）
          </el-checkbox>
        </div>
      </div>
      
      <!-- 数据预览 -->
      <div v-if="dataPreview" class="data-preview">
        <div class="preview-header">
          <span class="preview-title">数据优化预览</span>
          <el-button size="small" @click="refreshPreview">
            <el-icon><Refresh /></el-icon>
            刷新
          </el-button>
        </div>
        <div class="preview-stats">
          <div class="stat-item">
            <span class="stat-label">原始记录：</span>
            <span class="stat-value">{{ dataPreview.metadata.originalCount }}条</span>
          </div>
          <div class="stat-item">
            <span class="stat-label">优化后：</span>
            <span class="stat-value">{{ dataPreview.metadata.optimizedCount }}条</span>
          </div>
          <div class="stat-item">
            <span class="stat-label">压缩比：</span>
            <span class="stat-value">{{ (dataPreview.metadata.compressionRatio * 100).toFixed(1) }}%</span>
          </div>
          <div class="stat-item">
            <span class="stat-label">Token估算：</span>
            <span class="stat-value">~{{ estimatedTokens }}</span>
          </div>
        </div>
      </div>
    </div>

    <!-- Prompt预览区域 -->
    <div class="config-section">
      <div class="section-header">
        <el-icon><Document /></el-icon>
        <span class="section-title">Prompt预览</span>
      </div>
      <div class="prompt-actions">
        <el-button
          size="small"
          @click="generatePromptPreview"
          :loading="promptGenerating"
          :disabled="!petInfo"
        >
          <el-icon><View /></el-icon>
          生成预览
        </el-button>
        <el-button
          size="small"
          @click="showPromptDetails = !showPromptDetails"
          :disabled="!promptPreview"
        >
          <el-icon><MoreFilled /></el-icon>
          {{ showPromptDetails ? '隐藏' : '显示' }}详情
        </el-button>
      </div>
      
      <div v-if="promptPreview" class="prompt-preview">
        <div class="prompt-summary">
          <div class="summary-item">
            <span class="summary-label">宠物档案：</span>
            <span class="summary-value">{{ petInfo?.name }} ({{ petInfo?.species || petInfo?.type }})</span>
          </div>
          <div class="summary-item">
            <span class="summary-label">Prompt长度：</span>
            <span class="summary-value">{{ promptPreview.systemPrompt.length }}字符</span>
          </div>
        </div>
        
        <div v-if="showPromptDetails" class="prompt-details">
          <el-input
            :model-value="combinedPrompt"
            type="textarea"
            :rows="15"
            readonly
            placeholder="完整Prompt预览将在这里显示..."
          />
        </div>
      </div>
    </div>

    <!-- 调试信息区域 -->
    <div v-if="debugInfo.length > 0" class="config-section">
      <div class="section-header">
        <el-icon><Tools /></el-icon>
        <span class="section-title">调试信息</span>
      </div>
      <div class="debug-info">
        <div
          v-for="(info, index) in debugInfo"
          :key="index"
          :class="['debug-item', `debug-${info.type}`]"
        >
          <span class="debug-time">{{ info.time }}</span>
          <span class="debug-message">{{ info.message }}</span>
        </div>
      </div>
    </div>

    <!-- 操作按钮区域 -->
    <div class="panel-footer">
      <div class="footer-actions">
        <el-button @click="resetConfig" size="small">
          <el-icon><RefreshLeft /></el-icon>
          重置配置
        </el-button>
        <el-button
          type="primary"
          @click="startAnalysis"
          :loading="analyzing"
          :disabled="!canStartAnalysis"
          size="small"
        >
          <el-icon><DataAnalysis /></el-icon>
          开始分析
        </el-button>
      </div>
    </div>
  </div>
</template>

<script setup>
import { ref, computed, watch, onMounted } from 'vue';
import { ElMessage } from 'element-plus';
import {
  DataAnalysis, Close, Setting, Connection, Cpu, Document,
  View, MoreFilled, Tools, RefreshLeft, Refresh, Loading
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
const showPromptDetails = ref(false);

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
const debugInfo = ref([]);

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
const addDebugInfo = (message, type = 'info') => {
  debugInfo.value.unshift({
    time: new Date().toLocaleTimeString(),
    message,
    type
  });
  // 保持最多10条调试信息
  if (debugInfo.value.length > 10) {
    debugInfo.value = debugInfo.value.slice(0, 10);
  }
};

const testConnection = async () => {
  connectionTesting.value = true;
  addDebugInfo('开始测试AI服务连接...', 'info');
  
  try {
    if (aiMode.value === 'webllm') {
      // 测试WebLLM
      const { WebLLMService } = await import('@/services/webllmService');
      const isReady = await WebLLMService.isReady();
      
      if (isReady) {
        connectionStatus.value = 'connected';
        addDebugInfo('WebLLM模型已就绪', 'success');
      } else {
        connectionStatus.value = 'disconnected';
        addDebugInfo('WebLLM模型未下载或未就绪', 'error');
      }
    } else {
      // 测试云端API
      const { simpleAIService } = await import('@/services/simpleAiService');
      const testResult = await simpleAIService.testCurrentConfig();
      
      if (testResult.success) {
        connectionStatus.value = 'connected';
        addDebugInfo(`${currentProvider.value}连接成功`, 'success');
      } else {
        connectionStatus.value = 'disconnected';
        addDebugInfo(`${currentProvider.value}连接失败: ${testResult.error}`, 'error');
      }
    }
  } catch (error) {
    connectionStatus.value = 'disconnected';
    addDebugInfo(`连接测试失败: ${error.message}`, 'error');
  } finally {
    connectionTesting.value = false;
  }
};

const updateOptimization = () => {
  refreshPreview();
  addDebugInfo('数据优化配置已更新', 'info');
};

const refreshPreview = () => {
  if (props.weightRecords.length === 0) {
    dataPreview.value = null;
    return;
  }

  try {
    const result = optimizeWeightDataForAI(props.weightRecords, optimizationConfig.value);
    dataPreview.value = result;
    addDebugInfo(`数据优化完成: ${result.metadata.originalCount} → ${result.metadata.optimizedCount}条`, 'success');
  } catch (error) {
    addDebugInfo(`数据优化失败: ${error.message}`, 'error');
  }
};

const generatePromptPreview = async () => {
  promptGenerating.value = true;
  addDebugInfo('开始生成Prompt预览...', 'info');
  
  try {
    const result = PetAnalysisPromptGenerator.generateWeightAnalysisPrompts(
      props.petInfo,
      props.weightRecords,
      optimizationConfig.value
    );
    
    promptPreview.value = result;
    addDebugInfo(`Prompt生成成功，长度: ${result.systemPrompt.length}字符`, 'success');
  } catch (error) {
    addDebugInfo(`Prompt生成失败: ${error.message}`, 'error');
  } finally {
    promptGenerating.value = false;
  }
};

const startAnalysis = () => {
  analyzing.value = true;
  addDebugInfo('开始AI分析...', 'info');
  
  emit('start-analysis', {
    optimizationConfig: optimizationConfig.value,
    promptPreview: promptPreview.value,
    dataPreview: dataPreview.value
  });
};

const resetConfig = () => {
  optimizationConfig.value = {
    timeRangeMonths: 6,
    maxRecords: 50,
    smartSampling: true,
    includeStatistics: true
  };
  
  dataPreview.value = null;
  promptPreview.value = null;
  connectionStatus.value = 'unknown';
  debugInfo.value = [];
  
  addDebugInfo('配置已重置', 'info');
  refreshPreview();
};

// 监听器
watch(() => props.visible, (newVal) => {
  if (newVal) {
    refreshPreview();
    // 自动测试连接
    if (isConfigured.value) {
      setTimeout(testConnection, 500);
    }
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
  },
  addDebugInfo
});
</script>

<style scoped>
.ai-analysis-config-panel {
  background: var(--el-bg-color);
  border-radius: 12px;
  box-shadow: 0 4px 20px rgba(0, 0, 0, 0.1);
  overflow: hidden;
  max-height: 80vh;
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

/* 配置区域 */
.config-section {
  padding: 20px 24px;
  border-bottom: 1px solid var(--el-border-color-lighter);
}

.config-section:last-child {
  border-bottom: none;
}

.section-header {
  display: flex;
  align-items: center;
  gap: 8px;
  margin-bottom: 16px;
  font-weight: 600;
  color: var(--el-text-color-primary);
}

.section-title {
  font-size: 16px;
}

/* 状态网格 */
.status-grid {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(200px, 1fr));
  gap: 12px;
  margin-bottom: 16px;
}

.status-item {
  display: flex;
  align-items: center;
  gap: 8px;
}

.status-label {
  font-size: 14px;
  color: var(--el-text-color-regular);
  min-width: 80px;
}

.status-value {
  font-size: 14px;
  color: var(--el-text-color-primary);
  font-weight: 500;
}

.status-actions {
  display: flex;
  gap: 12px;
}

/* 优化配置 */
.optimization-config {
  display: flex;
  flex-direction: column;
  gap: 16px;
  margin-bottom: 16px;
}

.config-row {
  display: flex;
  align-items: center;
  gap: 12px;
}

.config-label {
  font-size: 14px;
  color: var(--el-text-color-regular);
  min-width: 100px;
}

/* 数据预览 */
.data-preview {
  background: var(--el-bg-color-page);
  border-radius: 8px;
  padding: 16px;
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
  display: flex;
  flex-direction: column;
  gap: 4px;
}

.stat-label {
  font-size: 12px;
  color: var(--el-text-color-regular);
}

.stat-value {
  font-size: 14px;
  font-weight: 600;
  color: var(--el-color-primary);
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

.prompt-section {
  margin-bottom: 20px;
}

.prompt-section h4 {
  margin: 0 0 8px 0;
  font-size: 14px;
  font-weight: 600;
  color: var(--el-text-color-primary);
}

/* 调试信息 */
.debug-info {
  max-height: 200px;
  overflow-y: auto;
  background: var(--el-bg-color-page);
  border-radius: 8px;
  padding: 12px;
  border: 1px solid var(--el-border-color-lighter);
}

.debug-item {
  display: flex;
  gap: 12px;
  padding: 6px 0;
  border-bottom: 1px solid var(--el-border-color-lighter);
  font-size: 13px;
}

.debug-item:last-child {
  border-bottom: none;
}

.debug-time {
  color: var(--el-text-color-placeholder);
  min-width: 80px;
  font-family: monospace;
}

.debug-message {
  flex: 1;
  color: var(--el-text-color-regular);
}

.debug-success .debug-message {
  color: var(--el-color-success);
}

.debug-error .debug-message {
  color: var(--el-color-danger);
}

.debug-warning .debug-message {
  color: var(--el-color-warning);
}

/* 面板底部 */
.panel-footer {
  padding: 20px 24px;
  background: var(--el-bg-color-page);
  border-top: 1px solid var(--el-border-color-lighter);
}

.footer-actions {
  display: flex;
  justify-content: space-between;
  align-items: center;
}

/* 响应式设计 */
@media (max-width: 768px) {
  .ai-analysis-config-panel {
    max-height: 90vh;
  }

  .panel-header {
    padding: 16px 20px;
  }

  .config-section {
    padding: 16px 20px;
  }

  .status-grid {
    grid-template-columns: 1fr;
  }

  .footer-actions {
    flex-direction: column;
    gap: 12px;
  }
}
</style>
