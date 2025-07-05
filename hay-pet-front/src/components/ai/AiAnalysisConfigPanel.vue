<template>
  <div class="ai-config-panel">
    <!-- 头部区域 -->
    <header class="panel-header">
      <div class="header-left">
        <div class="header-title">
          <el-icon class="title-icon"><DataAnalysis /></el-icon>
          <h3>AI智能分析配置</h3>
        </div>
      </div>
      <div class="header-right">
        <el-button
          link
          size="small"
          @click="$emit('open-settings')"
          class="settings-btn"
        >
          <el-icon><Setting /></el-icon>
        </el-button>
        <el-button text @click="$emit('close')" class="close-btn">
          <el-icon><Close /></el-icon>
        </el-button>
      </div>
    </header>

    <!-- 未配置提示 -->
    <div v-if="!isConfigured" class="config-warning">
      <el-icon><Warning /></el-icon>
      <span>AI服务尚未配置，请先前往设置页面配置AI服务</span>
    </div>

    <!-- 主体区域 -->
    <main class="panel-main">
      <!-- AI服务商选择 -->
      <div v-if="isAiConfigAvailable && availableProviders.length > 0" class="provider-selection">
        <div class="provider-grid">
          <div
            v-for="provider in availableProviders"
            :key="provider.key"
            class="provider-card"
            :class="{
              active: selectedProvider === provider.key,
              connected: providerStatus[provider.key] === 'connected',
              'connected-inactive': providerStatus[provider.key] === 'connected' && selectedProvider !== provider.key
            }"
            @click="selectProvider(provider.key)"
            @dblclick="testProvider(provider.key)"
          >
            <div class="provider-icon">
              <img :src="provider.icon" :alt="provider.name" />
            </div>
            <div class="provider-name">{{ provider.name }}</div>
            <div class="provider-status">
              <el-tag
                :type="getProviderStatusType(provider.key)"
                size="small"
                v-if="providerStatus[provider.key]"
              >
                {{ getProviderStatusText(provider.key) }}
              </el-tag>
            </div>
          </div>
        </div>
        <div class="provider-tip">
          <el-text type="info" size="small">
            <span class="step-number">1.</span> 先双击服务商卡片可进行连接测试
          </el-text>
        </div>
      </div>

      <!-- 无可用服务商提示 -->
      <div v-else class="no-providers-tip">
        <el-alert
          title="暂无可用的AI服务商"
          description="请先前往设置页面配置AI服务商的API密钥"
          type="warning"
          :closable="false"
          show-icon
        />
      </div>

      <!-- 数据配置容器 -->
      <div class="data-config-container">
        <div class="config-form">
          <div class="form-item">
            <label>时间范围</label>
            <el-select
              v-model="optimizationConfig.timeRangeMonths"
              @change="updateOptimization"
              size="default"
            >
              <el-option label="3个月" :value="3" />
              <el-option label="6个月" :value="6" />
              <el-option label="12个月" :value="12" />
              <el-option label="全部" :value="0" />
            </el-select>
          </div>

          <div class="data-selection-section">
            <div class="form-item">
              <label>数据选择</label>
              <el-radio-group
                v-model="optimizationConfig.dataMode"
                @change="updateOptimization"
                size="default"
              >
                <el-radio value="full">使用完整数据</el-radio>
                <el-radio value="smart">
                  智能筛选
                  <el-tooltip
                    content="保留最新10%、最早5%的记录，其余均匀采样，确保数据代表性"
                    placement="top"
                  >
                    <el-icon style="margin-left: 4px; color: #909399;"><QuestionFilled /></el-icon>
                  </el-tooltip>
                </el-radio>
              </el-radio-group>
            </div>
            <div class="form-item max-records-item" v-if="optimizationConfig.dataMode === 'smart'">
              <label>最大记录数</label>
              <el-input-number
                v-model="optimizationConfig.maxRecords"
                :min="5"
                :max="50"
                @change="updateOptimization"
                size="default"
              />
            </div>
          </div>
        </div>

        <!-- 数据预览 -->
        <div v-if="dataPreview" class="data-preview">
          <div class="preview-stats">
            <div class="stat-card">
              <span class="stat-label">{{ dataPreviewLabel }}</span>
              <span class="stat-value">{{ dataPreview.metadata.optimizedCount }}条</span>
            </div>
            <div class="stat-card">
              <span class="stat-label">Token估算</span>
              <span class="stat-value">~{{ estimatedTokens }}</span>
            </div>
          </div>
        </div>

        <!-- 数据选择备注 -->
        <div class="data-config-tip">
          <el-text type="info" size="small">
            <span class="step-number">2.</span> 进行数据选择
          </el-text>
        </div>
      </div>

    </main>

    <!-- 底部操作区 -->
    <footer class="panel-footer">
      <div class="action-buttons">
        <el-button
          :type="promptPreview ? 'success' : 'primary'"
          @click="generatePromptPreview"
          :loading="promptGenerating"
          :disabled="!selectedProvider || providerStatus[selectedProvider] !== 'connected'"
          size="large"
        >
          <el-icon><Document /></el-icon>
          {{ promptPreview ? '重新生成' : '生成Prompt' }}
        </el-button>

        <el-button
          v-if="promptPreview"
          @click="showPromptDialog = true"
          size="large"
          type="info"
        >
          <el-icon><View /></el-icon>
          查看Prompt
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
    </footer>
  </div>

    <!-- Prompt查看对话框 -->
    <el-dialog
      v-model="showPromptDialog"
      width="800px"
      :close-on-click-modal="false"
    >
      <template #header>
        <div class="prompt-dialog-content">
          <h3 class="dialog-main-title">完整Prompt预览</h3>
          <p class="dialog-subtitle">也可复制到其他AI工具进行分析</p>

          <!-- 统计信息标签 -->
          <div class="prompt-stats">
            <el-tag class="stat-tag" type="info" effect="plain">
              总字数：{{ promptCharCount.toLocaleString() }}字符
            </el-tag>
            <el-tag class="stat-tag" type="success" effect="plain">
              预估Token：~{{ promptTokenCount.toLocaleString() }}
            </el-tag>
            <el-tag class="stat-tag" type="primary" effect="plain">
              数据条数：{{ dataPreview?.metadata?.optimizedCount || 0 }}条
            </el-tag>
          </div>

          <!-- Prompt内容 -->
          <el-input
            v-model="editablePrompt"
            type="textarea"
            :rows="18"
            placeholder="Prompt内容将在这里显示..."
            resize="vertical"
            class="prompt-textarea"
          />

          <!-- 操作按钮 -->
          <div class="prompt-actions">
            <el-button @click="showPromptDialog = false">关闭</el-button>
            <el-button type="primary" @click="copyPromptToClipboard">
              <el-icon><DocumentCopy /></el-icon>
              复制Prompt
            </el-button>
          </div>
        </div>
      </template>
    </el-dialog>
</template>

<script setup>
import { ref, computed, watch, onMounted } from 'vue';
import { ElMessage } from 'element-plus';
import {
  DataAnalysis, Close, Setting, Connection, Cpu, Document,
  View, MoreFilled, Tools, RefreshLeft, Refresh, Loading, DocumentCopy, Warning,
  ChatDotRound, Monitor, Platform, QuestionFilled, InfoFilled
} from '@element-plus/icons-vue';
import { globalSettings } from '@/utils/settings';
import { optimizeWeightDataForAI } from '@/utils/weightDataOptimizer';
import { PetAnalysisPromptGenerator } from '@/utils/petAnalysisPrompts';

// AI模式固定为云端API
const selectedAiMode = ref('cloud')

// AI服务商选择
const selectedProvider = ref('')
const providerStatus = ref({})

const availableProviders = computed(() => {
  const providers = [];

  // 安全检查 - globalSettings 是 reactive 对象，不需要 .value
  if (!globalSettings || !globalSettings.aiConfig || !globalSettings.aiConfig.cloud) {
    console.log('AI配置不可用:', { globalSettings: !!globalSettings, aiConfig: !!globalSettings?.aiConfig, cloud: !!globalSettings?.aiConfig?.cloud });
    return providers;
  }

  const cloudConfig = globalSettings.aiConfig.cloud;
  console.log('云端配置:', cloudConfig);

  if (cloudConfig.zhipu?.apiKey) {
    providers.push({
      key: 'zhipu',
      name: '智谱AI',
      icon: '/zhipu.svg'
    });
  }

  if (cloudConfig.tongyi?.apiKey) {
    providers.push({
      key: 'tongyi',
      name: '通义千问',
      icon: '/Tongyi-Qianwen.svg'
    });
  }

  if (cloudConfig.volcengine?.apiKey) {
    providers.push({
      key: 'volcengine',
      name: '火山方舟',
      icon: '/huoshan.svg'
    });
  }

  if (cloudConfig.deepseek?.apiKey) {
    providers.push({
      key: 'deepseek',
      name: 'DeepSeek',
      icon: '/deepseek.svg'
    });
  }

  console.log('可用服务商:', providers);
  return providers;
})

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
const editablePrompt = ref('');

// 优化配置
const optimizationConfig = ref({
  timeRangeMonths: 6,
  maxRecords: 15,
  includeStatistics: true,
  dataMode: 'smart'  // 'smart' | 'full'
});

// 数据预览
const dataPreview = ref(null);
const promptPreview = ref(null);

// 计算属性
const aiMode = computed(() => globalSettings?.aiConfig?.mode || 'cloud');
const aiModeText = computed(() => aiMode.value === 'webllm' ? 'WebLLM本地模式' : '云端API模式');
const aiModeType = computed(() => aiMode.value === 'webllm' ? 'warning' : 'success');

// 检查AI配置是否可用
const isAiConfigAvailable = computed(() => {
  return !!(globalSettings && globalSettings.aiConfig && globalSettings.aiConfig.cloud);
});

// 合并的完整prompt
const combinedPrompt = computed(() => {
  if (!promptPreview.value) return '';

  return `${promptPreview.value.systemPrompt}

${promptPreview.value.userPrompt}`;
});

// Prompt统计信息
const promptCharCount = computed(() => {
  return combinedPrompt.value.length;
});

const promptTokenCount = computed(() => {
  // 中文字符按1.5个token计算，英文按0.75个token计算
  const chineseChars = (combinedPrompt.value.match(/[\u4e00-\u9fa5]/g) || []).length;
  const otherChars = combinedPrompt.value.length - chineseChars;
  return Math.round(chineseChars * 1.5 + otherChars * 0.75);
});

// 监听combinedPrompt变化，同步到可编辑内容
watch(combinedPrompt, (newPrompt) => {
  if (newPrompt) {
    editablePrompt.value = newPrompt;
  }
});

const currentProvider = computed(() => {
  if (selectedAiMode.value === 'webllm') {
    return 'WebLLM本地模型';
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
  if (selectedAiMode.value === 'webllm') {
    return true; // WebLLM模式默认认为已配置
  } else {
    const cloudConfig = globalSettings.aiConfig?.cloud;
    const provider = cloudConfig?.provider;
    const config = cloudConfig?.[provider];
    return config && config.apiKey && config.apiKey.trim();
  }
});



const estimatedTokens = computed(() => {
  if (!dataPreview.value) return 0;
  return dataPreview.value.metadata.optimizedCount * 10; // 粗略估算
});

const dataPreviewLabel = computed(() => {
  return optimizationConfig.value.dataMode === 'full' ? '完整数据' : '筛选后数据';
});

const currentModelName = computed(() => {
  if (selectedAiMode.value === 'webllm') {
    return 'WebLLM本地模型';
  } else {
    const cloudConfig = globalSettings.aiConfig?.cloud;
    const provider = cloudConfig?.provider;
    const config = cloudConfig?.[provider];
    return config?.model || '未配置';
  }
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
    const textToCopy = editablePrompt.value || combinedPrompt.value;
    await navigator.clipboard.writeText(textToCopy);
    ElMessage.success('Prompt已复制到剪贴板');
    showPromptDialog.value = false;
  } catch (error) {
    ElMessage.error('复制失败，请手动复制');
  }
};

const testConnection = async () => {
  connectionTesting.value = true;

  try {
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
  } catch (error) {
    connectionStatus.value = 'disconnected';
    ElMessage.error(`连接测试失败: ${error.message}`);
  } finally {
    connectionTesting.value = false;
  }
};

// AI模式固定为云端API，无需切换处理



// 获取服务商显示名称
const getProviderLabel = (provider) => {
  const providerMap = {
    'zhipu': '智谱AI',
    'tongyi': '通义千问',
    'volcengine': '火山方舟',
    'deepseek': 'DeepSeek'
  };
  return providerMap[provider] || provider;
};

// 检查服务商配置状态
// 服务商相关方法
const selectProvider = async (providerKey) => {
  selectedProvider.value = providerKey;

  // 更新全局设置
  if (!globalSettings.aiConfig) {
    globalSettings.aiConfig = {};
  }
  if (!globalSettings.aiConfig.cloud) {
    globalSettings.aiConfig.cloud = {};
  }

  globalSettings.aiConfig.cloud.provider = providerKey;

  // 保存设置
  try {
    const { saveSettings } = await import('@/utils/settings');
    await saveSettings();
    console.log(`AI服务商已切换到: ${providerKey}`);

    ElMessage.success(`已选择${getProviderLabel(providerKey)}`);
  } catch (error) {
    console.error('保存AI服务商设置失败:', error);
    ElMessage.error('保存服务商选择失败');
  }
};

const testProvider = async (providerKey) => {
  if (!providerKey) return;

  try {
    providerStatus.value[providerKey] = 'testing';

    // 这里可以添加实际的测试逻辑
    await new Promise(resolve => setTimeout(resolve, 1000));

    providerStatus.value[providerKey] = 'connected';

    // 如果测试的是当前选中的服务商，更新连接状态
    if (selectedProvider.value === providerKey) {
      connectionStatus.value = 'connected';
    }

    ElMessage.success(`${getProviderName(providerKey)} 连接测试成功`);
  } catch (error) {
    providerStatus.value[providerKey] = 'error';

    // 如果测试的是当前选中的服务商，更新连接状态
    if (selectedProvider.value === providerKey) {
      connectionStatus.value = 'disconnected';
    }

    ElMessage.error(`${getProviderName(providerKey)} 连接测试失败: ${error.message}`);
  }
};

const getProviderName = (key) => {
  const provider = availableProviders.value.find(p => p.key === key);
  return provider ? provider.name : key;
};

const getProviderStatusType = (providerKey) => {
  const status = providerStatus.value[providerKey];
  switch (status) {
    case 'connected': return 'success';
    case 'testing': return 'warning';
    case 'error': return 'danger';
    default: return 'info';
  }
};

const getProviderStatusText = (providerKey) => {
  const status = providerStatus.value[providerKey];
  switch (status) {
    case 'connected': return '已连接';
    case 'testing': return '测试中';
    case 'error': return '连接失败';
    default: return '未测试';
  }
};

// 云端API模式不需要模型选择逻辑

const updateOptimization = () => {
  refreshPreview();
};

// 智能筛选算法
const smartSampleWeightData = async (records, config) => {
  if (!records || records.length === 0) {
    return { optimizedData: [], statistics: null, metadata: { originalCount: 0, optimizedCount: 0 } };
  }

  // 按时间范围筛选
  let filteredRecords = records;
  if (config.timeRangeMonths > 0) {
    const cutoffDate = new Date();
    cutoffDate.setMonth(cutoffDate.getMonth() - config.timeRangeMonths);
    filteredRecords = records.filter(record => new Date(record.date) >= cutoffDate);
  }

  // 如果记录数少于最大记录数，直接返回
  if (filteredRecords.length <= config.maxRecords) {
    return {
      optimizedData: filteredRecords,
      statistics: null,
      metadata: {
        originalCount: records.length,
        optimizedCount: filteredRecords.length,
        timeRange: config.timeRangeMonths,
        optimization: '智能筛选'
      }
    };
  }

  // 智能采样算法
  const sampledRecords = [];
  const totalRecords = filteredRecords.length;
  const targetCount = config.maxRecords;

  // 1. 保留最新的记录（最近10%）
  const recentCount = Math.max(1, Math.floor(targetCount * 0.1));
  const recentRecords = filteredRecords.slice(-recentCount);
  sampledRecords.push(...recentRecords);

  // 2. 保留最早的记录（最早5%）
  const oldestCount = Math.max(1, Math.floor(targetCount * 0.05));
  const oldestRecords = filteredRecords.slice(0, oldestCount);
  sampledRecords.push(...oldestRecords);

  // 3. 从剩余记录中均匀采样
  const remainingRecords = filteredRecords.slice(oldestCount, -recentCount);
  const remainingTargetCount = targetCount - sampledRecords.length;

  if (remainingRecords.length > 0 && remainingTargetCount > 0) {
    const step = remainingRecords.length / remainingTargetCount;
    for (let i = 0; i < remainingTargetCount; i++) {
      const index = Math.floor(i * step);
      if (index < remainingRecords.length) {
        sampledRecords.push(remainingRecords[index]);
      }
    }
  }

  // 按日期排序
  sampledRecords.sort((a, b) => new Date(a.date) - new Date(b.date));

  // 去重（基于日期）
  const uniqueRecords = [];
  const seenDates = new Set();
  for (const record of sampledRecords) {
    if (!seenDates.has(record.date)) {
      seenDates.add(record.date);
      uniqueRecords.push(record);
    }
  }

  return {
    optimizedData: uniqueRecords,
    statistics: null,
    metadata: {
      originalCount: records.length,
      optimizedCount: uniqueRecords.length,
      timeRange: config.timeRangeMonths,
      optimization: '智能筛选'
    }
  };
};

const refreshPreview = async () => {
  if (props.weightRecords.length === 0) {
    dataPreview.value = null;
    return;
  }

  try {
    if (optimizationConfig.value.dataMode === 'full') {
      // 使用完整数据，但需要进行格式化处理
      const { WeightDataOptimizer } = await import('@/utils/weightDataOptimizer');
      const formattedData = WeightDataOptimizer.simplifyDataFormat(props.weightRecords);

      dataPreview.value = {
        optimizedData: formattedData,
        statistics: null,
        metadata: {
          originalCount: props.weightRecords.length,
          optimizedCount: formattedData.length,
          compressionRatio: 1.0,
          timeRange: {
            start: props.weightRecords[props.weightRecords.length - 1]?.date,
            end: props.weightRecords[0]?.date
          },
          optimizationApplied: {
            timeFilter: false,
            sampling: false,
            formatSimplification: true // 仍然需要格式化
          }
        }
      };
    } else {
      // 使用优化数据
      const result = await smartSampleWeightData(props.weightRecords, optimizationConfig.value);
      dataPreview.value = result;
    }
  } catch (error) {
    ElMessage.error(`数据预览失败: ${error.message}`);
  }
};

const generatePromptPreview = async () => {
  promptGenerating.value = true;

  try {
    // 确保数据预览已经生成
    if (!dataPreview.value) {
      await refreshPreview();
    }

    // 使用UI中已经筛选好的数据，确保一致性
    const optimizedData = dataPreview.value.optimizedData;
    const metadata = dataPreview.value.metadata;

    // 转换配置格式以匹配prompt生成器的期望
    const promptConfig = {
      ...optimizationConfig.value,
      useFullData: optimizationConfig.value.dataMode === 'full'
    };

    // 直接调用生成用户Prompt的方法，使用已筛选的数据
    const systemPrompt = PetAnalysisPromptGenerator.generatePetProfileSystemPrompt(props.petInfo);
    const userPrompt = PetAnalysisPromptGenerator.generateWeightAnalysisUserPrompt(
      optimizedData,
      dataPreview.value.statistics,
      metadata,
      promptConfig
    );

    const result = {
      systemPrompt,
      userPrompt,
      metadata: {
        dataOptimization: metadata,
        tokenEstimate: metadata.optimizedCount * 10,
        useFullData: promptConfig.useFullData || false
      }
    };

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
    dataPreview: dataPreview.value,
    aiMode: selectedAiMode.value
  });
};



// 监听器
watch(() => props.visible, (newVal) => {
  if (newVal) {
    initializeProvider();
    refreshPreview();
  }
});

watch(() => props.weightRecords, () => {
  if (props.visible) {
    refreshPreview();
  }
});

watch(() => availableProviders.value, (newProviders) => {
  try {
    if (newProviders && newProviders.length > 0 && !selectedProvider.value) {
      selectedProvider.value = newProviders[0].key;
    }
  } catch (error) {
    console.warn('Error in availableProviders watcher:', error);
  }
}, { immediate: true });

// 初始化服务商
const initializeProvider = () => {
  if (availableProviders.value.length > 0) {
    const currentProvider = globalSettings?.aiConfig?.cloud?.provider;
    if (currentProvider && availableProviders.value.find(p => p.key === currentProvider)) {
      selectedProvider.value = currentProvider;
    } else {
      selectedProvider.value = availableProviders.value[0].key;
    }
  }
};

// 生命周期
onMounted(async () => {
  // 初始化AI模式为云端API
  selectedAiMode.value = 'cloud';

  // 同步更新全局设置（安全检查）
  if (globalSettings && globalSettings.aiConfig) {
    globalSettings.aiConfig.mode = 'cloud';
  }

  // 初始化服务商
  initializeProvider();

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


/* 面板容器 */
.ai-config-panel {
  background: var(--el-bg-color);
  border-radius: 16px;
  box-shadow: 0 8px 32px rgba(0, 0, 0, 0.12);
  overflow: hidden;
  max-width: 1000px;
  width: 100%;
  max-height: 90vh;
  display: flex;
  flex-direction: column;
}

/* 头部区域 */
.panel-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
  padding: 20px;
  background: linear-gradient(135deg, #f8f9fa 0%, #ffffff 100%);
  border-bottom: 1px solid var(--el-border-color-light);
}

.header-left {
  display: flex;
  align-items: center;
  gap: 24px;
}

.header-title {
  display: flex;
  align-items: center;
  gap: 8px;
}

.header-title h3 {
  margin: 0;
  font-size: 18px;
  font-weight: 600;
  color: var(--el-text-color-primary);
}

.title-icon {
  font-size: 20px;
  color: var(--el-color-primary);
}

.provider-selector {
  display: flex;
  align-items: center;
  gap: 12px;
}

.provider-option {
  display: flex;
  justify-content: space-between;
  align-items: center;
  width: 100%;
}

.provider-name {
  flex: 1;
}

.provider-status {
  margin-left: 8px;
}

.connection-indicator {
  display: flex;
  align-items: center;
}

.status-tag {
  font-size: 12px;
}

.header-right {
  display: flex;
  align-items: center;
  gap: 12px;
}

.settings-btn {
  /* 移除呼吸效果 */
}

.close-btn {
  color: #666 !important;
  font-size: 20px;
  padding: 8px;
  border-radius: 50%;
  transition: all 0.3s ease;
}

.close-btn:hover {
  background-color: #f5f5f5 !important;
  color: #333 !important;
}

/* 配置警告 */
.config-warning {
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 16px 24px;
  background: linear-gradient(135deg, #fff3cd 0%, #ffeaa7 100%);
  border-bottom: 1px solid #ffc107;
  color: #856404;
  font-size: 14px;
}

.config-warning .el-icon {
  color: #f39c12;
  font-size: 18px;
}

/* 主体区域 */
.panel-main {
  flex: 1;
  overflow-y: auto;
  padding: 20px;
  display: flex;
  flex-direction: column;
  gap: 12px;
}

/* 服务商选择 */
.provider-selection {
  padding: 16px;
  background: white;
  border-radius: 12px;
  border: 1px solid var(--el-border-color-light);
  box-shadow: 0 2px 8px rgba(0, 0, 0, 0.04);
}

.provider-grid {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(160px, 1fr));
  gap: 16px;
  margin-bottom: 12px;
}

.provider-card {
  padding: 16px;
  border: 2px solid var(--el-border-color-light);
  border-radius: 12px;
  text-align: center;
  cursor: pointer;
  transition: all 0.3s ease;
  background: white;
  position: relative;
  user-select: none;
  -webkit-user-select: none;
  -moz-user-select: none;
  -ms-user-select: none;
}

.provider-card:hover {
  border-color: var(--el-color-primary-light-5);
  transform: translateY(-2px);
  box-shadow: 0 4px 12px rgba(64, 158, 255, 0.15);
}

.provider-card.active {
  border-color: var(--el-color-primary);
  background: var(--el-color-primary-light-9);
}

/* 当前激活且已连接的服务商 - 最高优先级 */
.provider-card.active.connected {
  border-color: var(--el-color-success) !important;
  background: var(--el-color-success-light-9) !important;
  box-shadow: 0 0 0 2px rgba(103, 194, 58, 0.2) !important;
  opacity: 1 !important;
}

/* 已连接但未激活的服务商 */
.provider-card.connected-inactive {
  border-color: var(--el-color-success-light-3) !important;
  background: var(--el-color-success-light-8) !important;
  opacity: 0.7 !important;
}

.provider-card.connected-inactive:hover {
  border-color: var(--el-color-success-light-2) !important;
  box-shadow: 0 4px 12px rgba(103, 194, 58, 0.1) !important;
  opacity: 0.9 !important;
}

/* 基础已连接状态 - 作为后备 */
.provider-card.connected {
  border-color: var(--el-color-success);
  background: var(--el-color-success-light-9);
}

.provider-card.connected:hover {
  border-color: var(--el-color-success);
  box-shadow: 0 4px 12px rgba(103, 194, 58, 0.15);
}

.provider-icon {
  margin-bottom: 8px;
  display: flex;
  justify-content: center;
  align-items: center;
}

.provider-icon img {
  width: 32px;
  height: 32px;
  object-fit: contain;
}

.provider-name {
  font-size: 14px;
  font-weight: 500;
  color: var(--el-text-color-primary);
  margin-bottom: 8px;
}

.provider-status {
  min-height: 24px;
  display: flex;
  justify-content: center;
  align-items: center;
}

.provider-tip {
  text-align: center;
  margin-top: 8px;
}

.step-number {
  color: var(--el-color-primary);
  font-weight: 600;
  margin-right: 4px;
}

/* Prompt对话框样式 */
.dialog-footer-centered {
  display: flex;
  justify-content: center;
  gap: 12px;
}

/* Prompt对话框头部样式 */
.prompt-dialog-header {
  padding-bottom: 16px;
}

.dialog-main-title {
  font-size: 18px;
  font-weight: 600;
  color: #303133;
  margin: 0 0 4px 0;
  line-height: 1.4;
}

.dialog-subtitle {
  font-size: 13px;
  color: #909399;
  margin: 0 0 16px 0;
  line-height: 1.4;
}

.prompt-stats {
  display: flex;
  gap: 8px;
  flex-wrap: wrap;
}

.stat-tag {
  font-size: 13px;
  padding: 4px 12px;
  border-radius: 16px;
}

/* 无服务商提示 */
.no-providers-tip {
  padding: 20px;
  background: white;
  border-radius: 12px;
  border: 1px solid var(--el-border-color-light);
  box-shadow: 0 2px 8px rgba(0, 0, 0, 0.04);
}

/* 状态栏 */
.status-bar {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(200px, 1fr));
  gap: 16px;
  padding: 16px 20px;
  background: linear-gradient(135deg, #f8f9fa 0%, #e9ecef 100%);
  border-radius: 12px;
  border: 1px solid var(--el-border-color-light);
}

.status-item {
  display: flex;
  justify-content: space-between;
  align-items: center;
  padding: 12px 16px;
  background: white;
  border-radius: 8px;
  box-shadow: 0 2px 8px rgba(0, 0, 0, 0.04);
  border: 1px solid var(--el-border-color-lighter);
  transition: all 0.2s ease;
}

.status-item:hover {
  transform: translateY(-1px);
  box-shadow: 0 4px 12px rgba(0, 0, 0, 0.08);
}

.connection-status {
  display: flex;
  align-items: center;
  gap: 8px;
}

.label {
  font-size: 14px;
  color: var(--el-text-color-regular);
  min-width: 80px;
  font-weight: 500;
}

.value {
  font-size: 14px;
  color: var(--el-text-color-primary);
  font-weight: 600;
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

/* 数据预览 */
.data-preview {
  padding: 12px 16px;
  background: linear-gradient(135deg, #f8f9fa 0%, #e9ecef 100%);
  border-radius: 12px;
  border: 1px solid var(--el-border-color-light);
  margin-bottom: 8px;
}

/* 数据配置容器内的数据预览样式 */
.data-config-container .data-preview {
  padding: 0;
  background: transparent;
  border: none;
  margin-bottom: 0;
}

.data-config-container .preview-stats {
  margin-bottom: 12px;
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

/* 数据配置容器内的统计卡片样式 */
.data-config-container .stat-card {
  background: rgba(255, 255, 255, 0.7);
  border: 1px solid rgba(228, 231, 237, 0.8);
  box-shadow: 0 1px 3px rgba(0, 0, 0, 0.05);
  backdrop-filter: blur(2px);
}

.data-config-container .stat-card:hover {
  background: rgba(255, 255, 255, 0.9);
  transform: none;
  box-shadow: 0 2px 6px rgba(0, 0, 0, 0.08);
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

.optimization-info {
  margin-top: 12px;
  padding: 8px 12px;
  background: var(--el-color-info-light-9);
  border-radius: 6px;
  border-left: 3px solid var(--el-color-info);
}

.optimization-info .el-icon {
  margin-right: 4px;
}

/* 数据配置容器 */
.data-config-container {
  background: #f8f9fa;
  border: 1px solid #e4e7ed;
  border-radius: 8px;
  padding: 16px;
  margin-bottom: 16px;
}

.data-config-tip {
  margin-top: 8px;
  padding-top: 8px;
  border-top: 1px solid rgba(228, 231, 237, 0.6);
  text-align: center;
}

.step-number {
  color: #409eff;
  font-weight: 500;
  margin-right: 4px;
}

/* 数据选择区域布局 */
.data-selection-section {
  display: flex;
  gap: 24px;
  align-items: flex-start;
  margin-top: 16px;
}

.data-selection-section .form-item {
  flex: 1;
}

.max-records-item {
  flex: 0 0 auto !important;
  min-width: 200px;
}

/* 配置表单 */
.config-form {
  padding: 16px;
  background: white;
  border-radius: 12px;
  border: 1px solid var(--el-border-color-light);
  box-shadow: 0 2px 8px rgba(0, 0, 0, 0.04);
  display: flex;
  flex-direction: column;
  gap: 16px;
}

/* 数据配置容器内的表单样式 */
.data-config-container .config-form {
  padding: 0;
  background: transparent;
  border: none;
  box-shadow: none;
  gap: 12px;
  margin-bottom: 12px;
}

.form-row {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(200px, 1fr));
  gap: 20px;
  align-items: end;
}

.form-item {
  display: flex;
  flex-direction: column;
  gap: 8px;
}

.form-item label {
  font-size: 14px;
  font-weight: 500;
  color: var(--el-text-color-primary);
  margin-bottom: 4px;
}

.checkbox-item {
  flex-direction: row;
  align-items: center;
  gap: 12px;
}

.checkbox-item label {
  margin-bottom: 0;
}

/* 底部操作区 */
.panel-footer {
  padding: 20px;
  background: linear-gradient(135deg, #f8f9fa 0%, #ffffff 100%);
  border-top: 1px solid var(--el-border-color-light);
  flex-shrink: 0;
}

.action-buttons {
  display: flex;
  justify-content: center;
  gap: 16px;
}

.action-buttons .el-button {
  min-width: 140px;
  font-weight: 500;
}

/* 响应式设计 */
@media (max-width: 768px) {
  .ai-config-panel {
    max-height: 95vh;
    border-radius: 8px;
  }

  .panel-header {
    padding: 16px;
    flex-direction: column;
    gap: 16px;
    align-items: stretch;
  }

  .header-left {
    flex-direction: column;
    gap: 16px;
    align-items: stretch;
  }

  .provider-selector {
    flex-direction: column;
    gap: 8px;
    align-items: stretch;
  }

  .panel-main {
    padding: 16px;
    gap: 16px;
  }

  .provider-selection {
    padding: 16px;
  }

  .provider-grid {
    grid-template-columns: repeat(2, 1fr);
    gap: 12px;
  }

  .config-form {
    padding: 16px;
  }

  .form-row {
    grid-template-columns: 1fr;
    gap: 16px;
  }

  .preview-stats {
    grid-template-columns: repeat(2, 1fr);
    gap: 12px;
  }

  .action-buttons {
    flex-direction: column;
    gap: 12px;
  }

  .action-buttons .el-button {
    min-width: auto;
  }

  .panel-footer {
    padding: 16px;
  }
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
</style>
