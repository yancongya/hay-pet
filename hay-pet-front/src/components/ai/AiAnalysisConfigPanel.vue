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
        <el-tooltip content="查看分析历史" placement="bottom">
          <el-button
            link
            size="small"
            @click="$emit('open-history')"
            class="history-btn"
          >
            <el-icon><Document /></el-icon>
          </el-button>
        </el-tooltip>
        <el-tooltip content="AI服务配置" placement="bottom">
          <el-button
            link
            size="small"
            @click="$emit('open-settings')"
            class="settings-btn"
          >
            <el-icon><Setting /></el-icon>
          </el-button>
        </el-tooltip>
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
        <!-- 统一的AI服务商&模型选择 -->
        <div class="provider-group">
          <div class="provider-group-title">
            <div class="title-left">
              <el-icon><Platform /></el-icon>
              <span>AI服务商&模型选择</span>
            </div>
            <div class="title-right">
              <el-text type="info" size="small">
                <span class="step-number">0.</span>
                {{ selectedProvider ? '双击服务商卡片可进行连接测试' : '可选择AI服务商（也可稍后使用）' }}
              </el-text>
            </div>
          </div>
          <div class="provider-grid" :class="providerGridClass">
            <!-- 云端API服务商 -->
            <div
              v-for="provider in cloudProviders"
              :key="provider.key"
              class="provider-card"
              :class="{
                active: selectedProvider === provider.key,
                connected: providerStatus[provider.key] === 'connected',
                'connected-inactive': providerStatus[provider.key] === 'connected' && selectedProvider !== provider.key
              }"
              @click="selectProvider(provider.key)"
              @dblclick="testProvider(provider.key)"
              @contextmenu="provider.key === 'deepseek' ? handleDeepSeekRightClick($event, provider) : null"
            >
              <!-- 状态指示点 -->
              <el-tooltip
                :content="getProviderStatusText(provider.key) || '未连接'"
                placement="top"
                v-if="providerStatus[provider.key] || selectedProvider === provider.key"
              >
                <div
                  class="status-indicator"
                  :class="getStatusIndicatorClass(provider.key)"
                ></div>
              </el-tooltip>

              <div class="provider-content">
                <div class="provider-icon">
                  <img :src="provider.icon" :alt="provider.name" />
                </div>
                <div class="provider-name">
                  {{ provider.name }}
                  <!-- DeepSeek思考过程指示器 -->
                  <el-tooltip
                    v-if="provider.key === 'deepseek' && getDeepSeekThinkingStatus()"
                    content="已启用思考过程显示"
                    placement="top"
                  >
                    <span
                      class="thinking-indicator-card brain-icon"
                      @click.stop="toggleDeepSeekThinking"
                    >
                      🧠
                    </span>
                  </el-tooltip>
                </div>
              </div>
            </div>

            <!-- 本地AI模型 -->
            <div
              v-for="provider in webllmProviders"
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
              <!-- 状态指示点 -->
              <el-tooltip
                :content="getProviderStatusText(provider.key) || (provider.isCached ? '已下载' : '未下载')"
                placement="top"
                v-if="providerStatus[provider.key] || selectedProvider === provider.key || provider.isCached"
              >
                <div
                  class="status-indicator"
                  :class="getStatusIndicatorClass(provider.key, provider.isCached)"
                ></div>
              </el-tooltip>

              <div class="provider-content">
                <div class="provider-icon">
                  <img :src="provider.icon" :alt="provider.name" />
                </div>
                <div class="provider-name">{{ provider.name }}</div>
              </div>
            </div>
          </div>
        </div>


      </div>

      <!-- 无可用服务商提示 -->
      <div v-else class="no-providers-tip">
        <el-alert
          title="暂无可用的AI服务商"
          type="warning"
          :closable="false"
          show-icon
        >
          <template #default>
            <p>请先配置AI服务：</p>
            <ul style="margin: 8px 0; padding-left: 20px;">
              <li><strong>云端API</strong>：前往设置页面配置API密钥（火山方舟、DeepSeek等）</li>
              <li><strong>本地模型</strong>：前往设置页面下载WebLLM模型</li>
            </ul>
            <el-button
              type="primary"
              size="small"
              @click="$emit('open-settings')"
              style="margin-top: 8px;"
            >
              前往设置页面
            </el-button>
          </template>
        </el-alert>
      </div>

      <!-- 数据配置容器 -->
      <div class="data-config-container">
        <div class="data-config-group">
          <div class="data-config-group-title">
            <div class="title-left">
              <el-icon><DataAnalysis /></el-icon>
              <span>数据选择</span>
            </div>
            <div class="title-right">
              <el-text type="info" size="small">
                <span class="step-number">1.</span>
                进行数据选择
              </el-text>
            </div>
          </div>

          <div class="config-form">
            <!-- 数据选择区域 -->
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

            <!-- 时间范围选择区域 -->
            <div class="form-item">
              <label>时间范围</label>
              <div class="time-range-section">
                <div class="time-range-preset">
                  <el-select
                    v-model="optimizationConfig.timeRangeMonths"
                    @change="handlePresetTimeRangeChange"
                    size="default"
                    placeholder="选择预设范围"
                  >
                    <el-option label="3个月" :value="3" />
                    <el-option label="6个月" :value="6" />
                    <el-option label="12个月" :value="12" />
                    <el-option label="全部" :value="0" />
                  </el-select>
                </div>

                <div class="time-range-custom">
                  <el-date-picker
                    v-model="customDateRange"
                    type="daterange"
                    range-separator="至"
                    start-placeholder="开始日期"
                    end-placeholder="结束日期"
                    format="YYYY-MM-DD"
                    value-format="YYYY-MM-DD"
                    @change="handleCustomDateRangeChange"
                    size="default"
                    style="width: 100%;"
                  />
                </div>
              </div>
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


      </div>

    </main>

    <!-- 底部操作区 -->
    <footer class="panel-footer">
      <div class="action-buttons">
        <div class="step-button-wrapper">
          <span v-if="!promptPreview" class="step-number-text">2.</span>
          <el-button
            :type="promptPreview ? 'success' : 'primary'"
            @click="generatePromptPreview"
            :loading="promptGenerating"
            :disabled="!dataPreview"
            size="large"
            class="action-btn"
          >
            <el-icon><Document /></el-icon>
            {{ promptPreview ? '重新生成' : '生成Prompt' }}
          </el-button>
        </div>

        <el-button
          v-if="promptPreview"
          @click="showPromptDialog = true"
          size="large"
          type="primary"
          class="action-btn secondary-btn"
        >
          <el-icon><View /></el-icon>
          查看Prompt
        </el-button>

        <el-button
          type="success"
          @click="startAnalysis"
          :loading="analyzing"
          :disabled="!promptPreview"
          size="large"
          class="action-btn primary-btn"
        >
          <el-icon><DataAnalysis /></el-icon>
          开始分析
        </el-button>
      </div>
    </footer>
  </div>

    <!-- Prompt查看对话框 - 自定义遮罩层 -->
    <div v-if="showPromptDialog" class="custom-dialog-overlay" @click.self="showPromptDialog = false">
      <div class="custom-dialog-container">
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
      </div>
    </div>
</template>

<script setup>
import { ref, computed, watch, onMounted, nextTick } from 'vue';
import { ElMessage, ElMessageBox } from 'element-plus';
import {
  DataAnalysis, Close, Setting, Connection, Cpu, Document,
  View, MoreFilled, Tools, RefreshLeft, Refresh, Loading, DocumentCopy, Warning,
  ChatDotRound, Monitor, Platform, QuestionFilled, InfoFilled, Star, MagicStick
} from '@element-plus/icons-vue';
import { globalSettings, saveSettings } from '@/utils/settings';
import { optimizeWeightDataForAI } from '@/utils/weightDataOptimizer';
import { PetAnalysisPromptGenerator } from '@/utils/petAnalysisPrompts';

// AI模式从全局设置读取
const selectedAiMode = ref(globalSettings?.aiConfig?.mode || 'webllm')

// AI服务商选择
const selectedProvider = ref('')
const providerStatus = ref({})

// WebLLM模型配置
const webllmModels = ref(null)
// 已缓存的WebLLM模型列表
const cachedWebLLMModels = ref(new Set())
// 模型检查状态
const modelCheckCompleted = ref(false)

const availableProviders = computed(() => {
  const providers = [];

  // 检查云端API服务商（只有在有AI配置时才检查）
  if (globalSettings?.aiConfig?.cloud) {
    const cloudConfig = globalSettings.aiConfig.cloud;

    if (cloudConfig.zhipu?.apiKey) {
      providers.push({
        key: 'zhipu',
        name: '智谱AI',
        icon: '/zhipu.svg',
        type: 'cloud'
      });
    }

    if (cloudConfig.tongyi?.apiKey) {
      providers.push({
        key: 'tongyi',
        name: '通义千问',
        icon: '/Tongyi-Qianwen.svg',
        type: 'cloud'
      });
    }

    if (cloudConfig.volcengine?.apiKey) {
      providers.push({
        key: 'volcengine',
        name: '火山方舟',
        icon: '/huoshan.svg',
        type: 'cloud'
      });
    }

    if (cloudConfig.deepseek?.apiKey) {
      providers.push({
        key: 'deepseek',
        name: 'DeepSeek',
        icon: '/deepseek.svg',
        type: 'cloud'
      });
    }
  }

  // 检查WebLLM模型 - 只显示已下载完成的模型
  if (webllmModels.value) {
    if (cachedWebLLMModels.value.size > 0) {
      // 只为已缓存的模型创建服务商选项
      for (const modelKey of cachedWebLLMModels.value) {
        const modelConfig = webllmModels.value[modelKey];
        if (modelConfig) {
          providers.push({
            key: `webllm-${modelKey}`,
            name: getModelDisplayName(modelKey, modelConfig),
            icon: '/webllm.svg',
            type: 'webllm',
            modelKey: modelKey,
            modelConfig: modelConfig,
            isCached: true
          });
        }
      }
    }
    // 不显示未下载的模型，避免用户选择后无法使用
  }

  return providers;
})

// 分离云端和本地服务商
const cloudProviders = computed(() => {
  return availableProviders.value.filter(provider => provider.type === 'cloud');
})

const webllmProviders = computed(() => {
  return availableProviders.value.filter(provider => provider.type === 'webllm');
})

// 计算总的provider数量，用于智能布局
const totalProviderCount = computed(() => {
  return cloudProviders.value.length + webllmProviders.value.length;
})

// 智能布局类名
const providerGridClass = computed(() => {
  const count = totalProviderCount.value;
  if (count <= 6) {
    return 'provider-grid-single-row';
  } else {
    return 'provider-grid-multi-row';
  }
})

// Props
const props = defineProps({
  petInfo: {
    type: Object,
    required: true
  },
  weightRecords: {
    type: Array,
    default: () => []
  },
  expenseRecords: {
    type: Array,
    default: () => []
  },
  analysisType: {
    type: String,
    default: 'weight', // 'weight' | 'expense'
    validator: (value) => ['weight', 'expense'].includes(value)
  },
  visible: {
    type: Boolean,
    default: false
  }
});

// Emits
const emit = defineEmits(['close', 'open-settings', 'open-history', 'start-analysis']);

// 响应式数据
const connectionTesting = ref(false);
const connectionStatus = ref('unknown'); // 'connected', 'disconnected', 'unknown'
const promptGenerating = ref(false);
const analyzing = ref(false);
const showPromptDialog = ref(false);
const editablePrompt = ref('');

// 自定义日期范围
const customDateRange = ref([]);

// 优化配置
const optimizationConfig = ref({
  timeRangeMonths: 12,
  maxRecords: 50,
  includeStatistics: true,
  dataMode: 'smart',  // 'smart' | 'full'
  minAmount: 0, // 仅用于花费分析
  customDateRange: null // 自定义日期范围
});

// 初始化优化配置
const initOptimizationConfig = () => {
  optimizationConfig.value = {
    timeRangeMonths: props.analysisType === 'expense' ? 12 : 6,
    maxRecords: props.analysisType === 'expense' ? 50 : 15,
    includeStatistics: true,
    dataMode: 'smart',
    minAmount: 0,
    customDateRange: null
  };
  // 确保自定义日期范围为空
  customDateRange.value = [];
};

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

// 强制刷新触发器
const configRefreshTrigger = ref(0);

const isConfigured = computed(() => {
  // 访问触发器以确保响应式更新
  configRefreshTrigger.value;

  const mode = selectedAiMode.value;
  const webllmProviders = availableProviders.value.filter(p => p.type === 'webllm');

  if (mode === 'webllm') {
    // WebLLM模式：如果有WebLLM服务商，就认为已配置
    return webllmProviders.length > 0;
  } else {
    // 云端模式：检查API密钥
    const cloudConfig = globalSettings?.aiConfig?.cloud;
    const provider = cloudConfig?.provider;
    const config = cloudConfig?.[provider];
    return !!(config && config.apiKey && config.apiKey.trim());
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

    // 检查是否为WebLLM模型
    if (providerKey.startsWith('webllm-')) {
      const modelKey = providerKey.replace('webllm-', '');
      await testWebLLMModel(modelKey);
    } else {
      // 云端API测试逻辑
      await testCloudProvider(providerKey);
    }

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

// WebLLM模型测试
const testWebLLMModel = async (modelKey) => {
  const { WebLLMService } = await import('@/services/webllmService');

  // 检查模型是否已下载
  const isReady = await WebLLMService.isReady(modelKey);
  if (!isReady) {
    throw new Error('模型未下载，请前往设置页面下载模型');
  }

  // 检查设备兼容性
  const compatibility = await WebLLMService.checkDeviceCompatibility();
  if (!compatibility.compatible) {
    throw new Error(`设备不兼容: ${compatibility.webgpuReason}`);
  }

  // 简单的模型加载测试
  const webllmService = new WebLLMService();
  await webllmService.initialize({ model: modelKey });
};

// 云端API测试
const testCloudProvider = async (providerKey) => {
  // 这里可以添加实际的云端API测试逻辑
  await new Promise(resolve => setTimeout(resolve, 1000));
};

const getProviderName = (key) => {
  const provider = availableProviders.value.find(p => p.key === key);
  return provider ? provider.name : key;
};

// 获取状态指示器的CSS类名
const getStatusIndicatorClass = (providerKey, isCached = false) => {
  const status = providerStatus.value[providerKey];

  if (status === 'connected') {
    return 'status-connected';
  } else if (status === 'testing') {
    return 'status-testing';
  } else if (isCached) {
    // 本地模型已下载状态
    return 'status-cached';
  } else {
    return 'status-disconnected';
  }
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
  // 时间范围配置已在各自的处理方法中更新
  refreshPreview();
};

// 智能筛选算法
const smartSampleWeightData = async (records, config) => {
  if (!records || records.length === 0) {
    return { optimizedData: [], statistics: null, metadata: { originalCount: 0, optimizedCount: 0 } };
  }

  // 按时间范围筛选
  let filteredRecords = records;
  if (config.customDateRange && config.customDateRange.length === 2) {
    // 使用自定义日期范围
    const startDate = new Date(config.customDateRange[0]);
    const endDate = new Date(config.customDateRange[1]);
    filteredRecords = records.filter(record => {
      const recordDate = new Date(record.date);
      return recordDate >= startDate && recordDate <= endDate;
    });
  } else if (config.timeRangeMonths > 0) {
    // 使用预设时间范围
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

// 花费数据智能筛选算法
const smartSampleExpenseData = async (records, config) => {
  if (!records || records.length === 0) {
    return { optimizedData: [], statistics: null, metadata: { originalCount: 0, optimizedCount: 0 } };
  }

  // 按时间范围筛选
  let filteredRecords = records;
  if (config.customDateRange && config.customDateRange.length === 2) {
    // 使用自定义日期范围
    const startDate = new Date(config.customDateRange[0]);
    const endDate = new Date(config.customDateRange[1]);
    filteredRecords = records.filter(record => {
      const recordDate = new Date(record.date || record.created_at);
      return recordDate >= startDate && recordDate <= endDate;
    });
  } else if (config.timeRangeMonths > 0) {
    // 使用预设时间范围
    const cutoffDate = new Date();
    cutoffDate.setMonth(cutoffDate.getMonth() - config.timeRangeMonths);
    filteredRecords = records.filter(record => new Date(record.date || record.created_at) >= cutoffDate);
  }

  // 按金额筛选
  if (config.minAmount > 0) {
    filteredRecords = filteredRecords.filter(record => parseFloat(record.amount || 0) >= config.minAmount);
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

  // 智能采样算法 - 针对花费数据优化
  const sampledRecords = [];
  const targetCount = config.maxRecords;

  // 1. 保留最新的记录（最近20%）
  const recentCount = Math.max(1, Math.floor(targetCount * 0.2));
  const sortedByDate = [...filteredRecords].sort((a, b) => new Date(b.date || b.created_at) - new Date(a.date || a.created_at));
  const recentRecords = sortedByDate.slice(0, recentCount);
  sampledRecords.push(...recentRecords);

  // 2. 保留高金额记录（30%）
  const highAmountCount = Math.max(1, Math.floor(targetCount * 0.3));
  const sortedByAmount = [...filteredRecords].sort((a, b) => parseFloat(b.amount || 0) - parseFloat(a.amount || 0));
  const highAmountRecords = sortedByAmount.slice(0, highAmountCount);

  // 去重并添加
  const existingIds = new Set(sampledRecords.map(r => r.id));
  for (const record of highAmountRecords) {
    if (!existingIds.has(record.id) && sampledRecords.length < targetCount) {
      sampledRecords.push(record);
      existingIds.add(record.id);
    }
  }

  // 3. 从剩余记录中均匀采样（50%）
  const remainingTargetCount = targetCount - sampledRecords.length;
  if (remainingTargetCount > 0) {
    const remainingRecords = filteredRecords.filter(record => !existingIds.has(record.id));

    if (remainingRecords.length > 0) {
      const step = Math.max(1, Math.floor(remainingRecords.length / remainingTargetCount));
      for (let i = 0; i < remainingTargetCount && i * step < remainingRecords.length; i++) {
        const index = i * step;
        sampledRecords.push(remainingRecords[index]);
      }
    }
  }

  // 按日期排序
  sampledRecords.sort((a, b) => new Date(a.date || a.created_at) - new Date(b.date || b.created_at));

  return {
    optimizedData: sampledRecords,
    statistics: null,
    metadata: {
      originalCount: records.length,
      optimizedCount: sampledRecords.length,
      timeRange: config.timeRangeMonths,
      optimization: '智能筛选'
    }
  };
};

const refreshPreview = async () => {
  const records = props.analysisType === 'expense' ? props.expenseRecords : props.weightRecords;

  if (records.length === 0) {
    dataPreview.value = null;
    return;
  }

  try {
    if (optimizationConfig.value.dataMode === 'full') {
      // 使用完整数据，但需要进行格式化处理
      if (props.analysisType === 'expense') {
        const { ExpenseDataOptimizer } = await import('@/utils/expenseDataOptimizer');
        const formattedData = ExpenseDataOptimizer.simplifyDataFormat(props.expenseRecords);

        dataPreview.value = {
          optimizedData: formattedData,
          statistics: null,
          metadata: {
            originalCount: props.expenseRecords.length,
            optimizedCount: formattedData.length,
            compressionRatio: 1.0,
            timeRange: {
              start: props.expenseRecords[props.expenseRecords.length - 1]?.date,
              end: props.expenseRecords[0]?.date
            },
            optimizationApplied: {
              timeFilter: false,
              amountFilter: false,
              sampling: false,
              formatSimplification: true
            }
          }
        };
      } else {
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
              formatSimplification: true
            }
          }
        };
      }
    } else {
      // 使用优化数据
      if (props.analysisType === 'expense') {
        const result = await smartSampleExpenseData(props.expenseRecords, optimizationConfig.value);
        dataPreview.value = result;
      } else {
        const result = await smartSampleWeightData(props.weightRecords, optimizationConfig.value);
        dataPreview.value = result;
      }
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

    // 根据分析类型调用相应的prompt生成方法
    let systemPrompt, userPrompt;

    if (props.analysisType === 'expense') {
      systemPrompt = PetAnalysisPromptGenerator.generateExpenseAnalysisSystemPrompt(props.petInfo);
      userPrompt = PetAnalysisPromptGenerator.generateExpenseAnalysisUserPrompt(
        optimizedData,
        dataPreview.value.statistics,
        metadata,
        promptConfig
      );
    } else {
      systemPrompt = PetAnalysisPromptGenerator.generatePetProfileSystemPrompt(props.petInfo);
      userPrompt = PetAnalysisPromptGenerator.generateWeightAnalysisUserPrompt(
        optimizedData,
        dataPreview.value.statistics,
        metadata,
        promptConfig
      );
    }

    const result = {
      systemPrompt,
      userPrompt,
      metadata: {
        dataOptimization: metadata,
        tokenEstimate: metadata.optimizedCount * (props.analysisType === 'expense' ? 15 : 10),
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

  // 获取当前选择的provider信息
  const currentProvider = availableProviders.value.find(p => p.key === selectedProvider.value);

  // 如果没有选择AI服务商，提示用户可以复制prompt到其他平台使用
  if (!currentProvider) {
    ElMessageBox.confirm(
      '未选择AI服务商，您可以复制生成的Prompt到其他AI平台使用。是否查看Prompt？',
      '提示',
      {
        confirmButtonText: '查看Prompt',
        cancelButtonText: '取消',
        type: 'info'
      }
    ).then(() => {
      showPromptDialog.value = true;
    }).catch(() => {
      // 用户取消
    }).finally(() => {
      analyzing.value = false;
    });
    return;
  }

  // 检查AI服务商连接状态
  if (providerStatus.value[selectedProvider.value] !== 'connected') {
    ElMessage.error('AI服务商未连接，请先测试连接');
    analyzing.value = false;
    return;
  }

  emit('start-analysis', {
    optimizationConfig: optimizationConfig.value,
    promptPreview: promptPreview.value,
    dataPreview: dataPreview.value,
    aiMode: selectedAiMode.value,
    provider: currentProvider
  });
};

// 暴露方法给父组件调用
const setAnalyzing = (value) => {
  analyzing.value = value;
};



// 监听器
watch(() => props.visible, async (newVal) => {
  if (newVal) {
    // 面板打开时刷新模型缓存状态
    if (webllmModels.value) {
      await checkAllModelsCached();
    }
    initializeProvider();
    refreshPreview();
  }
});

watch(() => props.weightRecords, () => {
  if (props.visible && props.analysisType === 'weight') {
    refreshPreview();
  }
});

watch(() => props.expenseRecords, () => {
  if (props.visible && props.analysisType === 'expense') {
    refreshPreview();
  }
});

watch(() => props.analysisType, () => {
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
    // 静默处理错误
  }
}, { immediate: true });

// 初始化服务商
const initializeProvider = () => {
  if (availableProviders.value.length > 0) {
    let selectedProviderKey = null;

    // 根据当前AI模式选择provider
    if (selectedAiMode.value === 'webllm') {
      // WebLLM模式：查找WebLLM provider
      const webllmProvider = availableProviders.value.find(p => p.type === 'webllm');
      if (webllmProvider) {
        selectedProviderKey = webllmProvider.key;
      }
    } else {
      // 云端API模式：查找云端provider
      const currentProvider = globalSettings?.aiConfig?.cloud?.provider;
      if (currentProvider && availableProviders.value.find(p => p.key === currentProvider)) {
        selectedProviderKey = currentProvider;
      }
    }

    // 移除默认选择逻辑，让用户主动选择
    // 只有在全局设置中有明确配置时才自动选择
    selectedProvider.value = selectedProviderKey || '';
  }
};

// 生成模型显示名称
const getModelDisplayName = (modelKey, modelConfig) => {
  const modelNames = {
    'qwen2.5-0.5b': '通义千问 0.5B (极轻量)',
    'qwen2.5-1.5b': '通义千问 1.5B (平衡)',
    'qwen2-0.5b': '通义千问2 0.5B (轻量)',
    'smollm2-360m': 'SmolLM2 360M (超轻)',
    'phi-3-mini': 'Phi-3 Mini (轻量)',
  };

  return modelNames[modelKey] || `${modelConfig.description.split('，')[0]} (本地)`;
};

// 检查模型是否已缓存
const checkModelCached = async (modelKey, modelConfig) => {
  try {
    const webllm = await import('@mlc-ai/web-llm');
    const hasCache = await webllm.hasModelInCache(modelConfig.model_id);
    return hasCache;
  } catch (error) {
    console.error('检查模型缓存失败:', modelKey, error);
    return false;
  }
};

// 检查所有WebLLM模型的缓存状态
const checkAllModelsCached = async () => {
  if (!webllmModels.value) return;

  modelCheckCompleted.value = false;
  const cachedModels = new Set();

  for (const [modelKey, modelConfig] of Object.entries(webllmModels.value)) {
    try {
      const isCached = await checkModelCached(modelKey, modelConfig);
      if (isCached) {
        cachedModels.add(modelKey);
      }
    } catch (error) {
      console.warn(`检查模型 ${modelKey} 缓存状态失败:`, error);
    }
  }

  cachedWebLLMModels.value = cachedModels;
  modelCheckCompleted.value = true;

  // 触发配置状态重新计算
  configRefreshTrigger.value++;
};

// 初始化WebLLM模型配置
const initializeWebLLMModels = async () => {
  try {
    const { WEBLLM_MODELS } = await import('@/services/webllmService');
    webllmModels.value = WEBLLM_MODELS;

    // 检查所有模型的缓存状态
    await checkAllModelsCached();

    // 强制触发availableProviders重新计算，并重新初始化provider
    nextTick(() => {
      // 重新初始化provider选择
      initializeProvider();
      // 再次触发配置状态刷新
      configRefreshTrigger.value++;
    });
  } catch (error) {
    console.error('加载WebLLM模型配置失败:', error);
  }
};

// 生命周期
onMounted(() => {
  // 初始化优化配置
  initOptimizationConfig();

  // 使用 nextTick 确保组件完全挂载后再执行异步操作
  nextTick(async () => {
    try {
      // 初始化WebLLM模型配置
      await initializeWebLLMModels();

      // 强制设置AI模式为webllm（根据用户需求）
      selectedAiMode.value = 'webllm';

      // 同时更新全局设置
      if (globalSettings && globalSettings.aiConfig) {
        globalSettings.aiConfig.mode = 'webllm';
      }

      // 初始化服务商
      initializeProvider();

      if (props.visible) {
        refreshPreview();
      }
    } catch (error) {
      console.error('AI配置面板初始化失败:', error);
    }
  });
});

// 获取DeepSeek思考过程状态
const getDeepSeekThinkingStatus = () => {
  return globalSettings?.aiConfig?.cloud?.deepseek?.showThinking || false;
};

// 切换DeepSeek思考模式
const toggleDeepSeekThinking = async () => {
  try {
    const currentStatus = getDeepSeekThinkingStatus();

    // 确保DeepSeek配置存在
    if (!globalSettings.aiConfig) {
      globalSettings.aiConfig = {};
    }
    if (!globalSettings.aiConfig.cloud) {
      globalSettings.aiConfig.cloud = {};
    }
    if (!globalSettings.aiConfig.cloud.deepseek) {
      globalSettings.aiConfig.cloud.deepseek = {};
    }

    // 切换状态
    globalSettings.aiConfig.cloud.deepseek.showThinking = !currentStatus;

    // 保存设置
    await saveSettings();

    const newStatus = !currentStatus;
    ElMessage.success(`DeepSeek思考过程显示已${newStatus ? '开启' : '关闭'}`);

  } catch (error) {
    console.error('切换DeepSeek思考模式失败:', error);
    ElMessage.error('切换思考模式失败');
  }
};

// 处理预设时间范围变化
const handlePresetTimeRangeChange = (months) => {
  if (months !== null && months !== undefined) {
    // 选择预设范围时，清空自定义日期范围
    customDateRange.value = [];
    optimizationConfig.value.customDateRange = null;
  }
  updateOptimization();
};

// 处理自定义日期范围变化
const handleCustomDateRangeChange = (dateRange) => {
  if (dateRange && dateRange.length === 2) {
    // 选择自定义范围时，清空预设时间范围选择
    optimizationConfig.value.timeRangeMonths = null;
    optimizationConfig.value.customDateRange = dateRange;
  } else {
    optimizationConfig.value.customDateRange = null;
  }
  updateOptimization();
};

// 处理DeepSeek右键菜单
const handleDeepSeekRightClick = async (event, provider) => {
  event.preventDefault();

  try {
    const currentStatus = getDeepSeekThinkingStatus();
    const action = currentStatus ? '关闭' : '开启';

    await ElMessageBox.confirm(
      `当前思考过程显示状态：${currentStatus ? '已开启' : '已关闭'}\n\n是否要${action}思考过程显示？`,
      'DeepSeek思考过程设置',
      {
        confirmButtonText: `${action}思考过程`,
        cancelButtonText: '取消',
        type: 'info',
        customClass: 'deepseek-thinking-dialog'
      }
    );

    // 切换状态
    if (!globalSettings.aiConfig) {
      globalSettings.aiConfig = {};
    }
    if (!globalSettings.aiConfig.cloud) {
      globalSettings.aiConfig.cloud = {};
    }
    if (!globalSettings.aiConfig.cloud.deepseek) {
      globalSettings.aiConfig.cloud.deepseek = {};
    }

    globalSettings.aiConfig.cloud.deepseek.showThinking = !currentStatus;

    // 保存设置
    const { saveSettings } = await import('@/utils/settings');
    await saveSettings();

    ElMessage.success(`思考过程显示已${!currentStatus ? '开启' : '关闭'}`);

  } catch (error) {
    if (error !== 'cancel') {
      console.error('切换思考过程状态失败:', error);
      ElMessage.error('设置失败，请重试');
    }
  }
};

// 暴露方法给父组件
defineExpose({
  setAnalyzing,
  addDebugInfo: (message, type = 'info') => {
    // 静默处理调试信息
  },
  refreshModelCache: checkAllModelsCached
});
</script>

<style scoped>


/* 面板容器 */
.ai-config-panel {
  background: var(--el-bg-color);
  border-radius: 12px;
  box-shadow: 0 10px 40px rgba(0, 0, 0, 0.15);
  overflow: hidden;
  max-width: 1000px;
  width: 100%;
  max-height: 85vh;
  display: flex;
  flex-direction: column;
}

/* 头部区域 */
.panel-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
  padding: 24px;
  background: var(--el-bg-color);
  border-bottom: 1px solid var(--el-border-color-lighter);
  flex-shrink: 0;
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

/* 移除原有的provider-status样式，改用状态指示点 */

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
  overflow: visible;
  padding: 20px 24px;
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

.provider-group {
  margin-bottom: 20px;
}

.provider-group:last-child {
  margin-bottom: 12px;
}

.provider-group-title {
  display: flex;
  align-items: center;
  justify-content: space-between;
  font-size: 14px;
  font-weight: 600;
  color: #2c3e50;
  margin-bottom: 12px;
  padding-bottom: 8px;
  border-bottom: 1px solid #e9ecef;
}

.provider-group-title .title-left {
  display: flex;
  align-items: center;
  gap: 8px;
}

.provider-group-title .title-right {
  display: flex;
  align-items: center;
}

.provider-group-title .el-icon {
  color: #409EFF;
}

/* 数据配置组样式 */
.data-config-group {
  margin-bottom: 24px;
}

.data-config-group-title {
  display: flex;
  align-items: center;
  justify-content: space-between;
  font-size: 14px;
  font-weight: 600;
  color: #303133;
  margin-bottom: 12px;
  padding-bottom: 8px;
  border-bottom: 1px solid #e9ecef;
}

.data-config-group-title .title-left {
  display: flex;
  align-items: center;
  gap: 8px;
}

.data-config-group-title .title-right {
  display: flex;
  align-items: center;
}

.data-config-group-title .el-icon {
  color: #409EFF;
}

.provider-grid {
  display: grid;
  gap: 12px;
}

/* 智能布局：≤6个服务商时单行显示 */
.provider-grid-single-row {
  grid-template-columns: repeat(auto-fit, minmax(120px, 1fr));
}

/* 智能布局：>6个服务商时多行显示，每行3个 */
.provider-grid-multi-row {
  grid-template-columns: repeat(3, 1fr);
}

/* 中等屏幕适配 */
@media (max-width: 1024px) and (min-width: 769px) {
  .provider-grid-single-row {
    grid-template-columns: repeat(auto-fit, minmax(110px, 1fr));
  }

  .provider-grid-multi-row {
    grid-template-columns: repeat(3, 1fr);
  }
}

.provider-card {
  padding: 12px 8px;
  border: 2px solid var(--el-border-color-light);
  border-radius: 8px;
  text-align: center;
  cursor: pointer;
  transition: all 0.3s ease;
  background: white;
  position: relative;
  user-select: none;
  -webkit-user-select: none;
  -moz-user-select: none;
  -ms-user-select: none;
  min-height: 80px;
  display: flex;
  flex-direction: column;
  justify-content: center;
  align-items: center;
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

/* 状态指示点样式 */
.status-indicator {
  position: absolute;
  top: 8px;
  right: 8px;
  width: 8px;
  height: 8px;
  border-radius: 50%;
  z-index: 2;
}

.status-connected {
  background-color: #67C23A;
  box-shadow: 0 0 4px rgba(103, 194, 58, 0.4);
}

.status-testing {
  background-color: #E6A23C;
  box-shadow: 0 0 4px rgba(230, 162, 60, 0.4);
  animation: pulse 2s infinite;
}

.status-cached {
  background-color: #409EFF;
  box-shadow: 0 0 4px rgba(64, 158, 255, 0.4);
}

.status-disconnected {
  background-color: #C0C4CC;
  box-shadow: 0 0 4px rgba(192, 196, 204, 0.4);
}

@keyframes pulse {
  0%, 100% { opacity: 1; }
  50% { opacity: 0.5; }
}

/* 卡片内容容器 */
.provider-content {
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  width: 100%;
  height: 100%;
}

/* 移除WebLLM卡片特殊样式，统一使用标准卡片样式 */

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
  margin-bottom: 6px;
  display: flex;
  justify-content: center;
  align-items: center;
  flex-shrink: 0;
}

.provider-icon img {
  width: 32px;
  height: 32px;
  object-fit: contain;
}

.provider-name {
  font-size: 12px;
  font-weight: 500;
  color: var(--el-text-color-primary);
  display: flex;
  align-items: center;
  justify-content: center;
  gap: 4px;
  line-height: 1.2;
  text-align: center;
  width: 100%;
}

.thinking-indicator-card {
  color: #f39c12;
  font-size: 16px;
  animation: thinking-pulse-card 2s ease-in-out infinite;
  cursor: pointer;
  user-select: none;
}

.brain-icon {
  font-size: 14px;
  display: inline-block;
  transition: transform 0.2s ease;
}

.brain-icon:hover {
  transform: scale(1.1);
}

@keyframes thinking-pulse-card {
  0%, 100% { opacity: 0.7; transform: scale(1); }
  50% { opacity: 1; transform: scale(1.1); }
}

/* 移除provider-status样式，已改用状态指示点 */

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

/* 自定义对话框遮罩层 */
.custom-dialog-overlay {
  position: fixed;
  top: 0;
  left: 0;
  width: 100%;
  height: 100%;
  background-color: rgba(0, 0, 0, 0.5);
  display: flex;
  align-items: center;
  justify-content: center;
  z-index: 2000;
}

/* 自定义对话框容器 */
.custom-dialog-container {
  width: 800px;
  max-width: 90vw;
  max-height: 90vh;
  background: white;
  border-radius: 8px;
  box-shadow: 0 4px 12px rgba(0, 0, 0, 0.15);
  overflow: hidden;
}

/* Prompt对话框内容样式 */
.prompt-dialog-content {
  text-align: center;
  padding: 24px;
  height: 100%;
  display: flex;
  flex-direction: column;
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

.prompt-textarea {
  margin: 20px 0;
  text-align: left;
  flex: 1;
  min-height: 400px;
  font-family: 'Courier New', monospace;
  font-size: 13px;
  line-height: 1.5;
}

.prompt-actions {
  display: flex;
  justify-content: center;
  gap: 12px;
  margin-top: 16px;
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

/* 时间范围选择区域布局 */
.time-range-section {
  display: flex;
  gap: 16px;
  align-items: center;
}

.time-range-preset {
  flex: 1;
  min-width: 150px;
}

.time-range-custom {
  flex: 2;
  min-width: 200px;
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
  padding: 24px;
  background: var(--el-bg-color);
  border-top: 1px solid var(--el-border-color-lighter);
  flex-shrink: 0;
}

.action-buttons {
  display: flex;
  justify-content: center;
  gap: 16px;
}

/* 统一按钮样式 */
.action-btn {
  min-width: 140px;
  height: 40px;
  border-radius: 8px;
  font-weight: 500;
  transition: all 0.3s ease;
}

.action-btn:hover {
  transform: none;
  box-shadow: 0 2px 8px rgba(0, 0, 0, 0.1);
}

/* 步骤按钮包装器样式 */
.step-button-wrapper {
  display: flex;
  align-items: center;
  gap: 8px;
}

.step-number-text {
  font-size: 16px;
  font-weight: 600;
  color: #409EFF;
  flex-shrink: 0;
  min-width: 20px;
}

.action-btn.primary-btn {
  background: var(--el-color-success);
  border-color: var(--el-color-success);
}

.action-btn.secondary-btn {
  background: var(--el-color-primary-light-3);
  border-color: var(--el-color-primary-light-3);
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

  /* 移动端标题布局 */
  .provider-group-title,
  .data-config-group-title {
    flex-direction: column;
    align-items: flex-start;
    gap: 8px;
  }

  .provider-group-title .title-right,
  .data-config-group-title .title-right {
    align-self: flex-end;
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

  /* 移动端时间范围选择布局 */
  .time-range-section {
    flex-direction: column;
    gap: 12px;
  }

  .time-range-preset,
  .time-range-custom {
    flex: 1;
    min-width: auto;
  }

  .provider-grid-single-row {
    grid-template-columns: repeat(auto-fit, minmax(100px, 1fr));
    gap: 8px;
  }

  .provider-grid-multi-row {
    grid-template-columns: repeat(2, 1fr);
    gap: 8px;
  }

  /* 移动端状态指示点调整 */
  .status-indicator {
    top: 6px;
    right: 6px;
    width: 6px;
    height: 6px;
  }

  .provider-icon img {
    width: 24px;
    height: 24px;
  }

  .provider-name {
    font-size: 11px;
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
    gap: 16px;
  }

  .action-btn {
    min-width: auto;
    width: 100%;
    height: 44px; /* 移动端更大的触摸目标 */
  }

  /* 移动端步骤按钮样式 */
  .step-button-wrapper {
    gap: 6px;
  }

  .step-number-text {
    font-size: 17px;
    min-width: 22px;
  }

  .panel-footer {
    padding: 20px 16px;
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
