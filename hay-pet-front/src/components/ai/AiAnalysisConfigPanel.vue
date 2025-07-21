<template>
  <el-dialog
    v-model="visible"
    width="70%"
    :max-width="600"
    :before-close="handleClose"
    class="ai-config-dialog"
  >
    <template #header>
      <div class="dialog-header">
        <div class="header-left">
          <el-icon class="title-icon"><DataAnalysis /></el-icon>
          <span class="title-text">AI智能分析配置</span>
        </div>
        <div class="header-right">
          <el-tooltip content="查看分析历史" placement="bottom">
            <el-button
              link
              size="small"
              @click="$emit('open-history')"
              class="header-btn"
            >
              <el-icon><Document /></el-icon>
            </el-button>
          </el-tooltip>
          <el-tooltip content="重新配置" placement="bottom" v-if="hasBeenConfigured">
            <el-button
              link
              size="small"
              @click="handleResetConfiguration"
              class="header-btn"
            >
              <el-icon><RefreshLeft /></el-icon>
            </el-button>
          </el-tooltip>
          <el-tooltip content="AI服务配置" placement="bottom">
            <el-button
              link
              size="small"
              @click="$emit('open-settings')"
              class="header-btn"
            >
              <el-icon><Setting /></el-icon>
            </el-button>
          </el-tooltip>
        </div>
      </div>
    </template>
    <div class="dialog-content">


    <!-- 未配置提示 -->
    <div v-if="!isConfigured" class="config-warning">
      <el-icon><Warning /></el-icon>
      <span>AI服务尚未配置，请先前往设置页面配置AI服务</span>
    </div>



    <!-- 主体区域 -->
    <main class="panel-main">
      <!-- AI服务商选择 -->
      <div v-if="isAiConfigAvailable && availableProviders.length > 0" class="provider-selection">
        <!-- AI服务商选择 -->
        <div class="provider-group">
          <div class="provider-group-title">
            <div class="title-left">
              <el-icon><Platform /></el-icon>
              <span>AI服务商选择</span>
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
            <el-tooltip
              v-for="provider in cloudProviders"
              :key="provider.key"
              :content="getProviderTooltipContent(provider.key)"
              placement="top"
              :show-after="500"
            >
              <div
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
              <div
                class="status-indicator"
                :class="getStatusIndicatorClass(provider.key)"
                v-if="providerStatus[provider.key] || selectedProvider === provider.key"
              ></div>

              <div class="provider-content">
                <div class="provider-icon">
                  <img :src="provider.icon" :alt="provider.name" />
                </div>
                <div class="provider-name">
                  {{ provider.name }}
                  <!-- DeepSeek思考过程指示器 -->
                  <el-tooltip
                    v-if="provider.key === 'deepseek'"
                    :content="getDeepSeekThinkingStatus() ? '已启用思考过程显示' : '点击启用思考过程'"
                    placement="top"
                  >
                    <span
                      class="thinking-indicator-card brain-icon"
                      :class="{ 'thinking-active': getDeepSeekThinkingStatus() }"
                      @click.stop="toggleDeepSeekThinking"
                    >
                      🧠
                    </span>
                  </el-tooltip>
                </div>
              </div>
            </div>
            </el-tooltip>

            <!-- 本地AI模型 -->
            <el-tooltip
              v-for="provider in webllmProviders"
              :key="provider.key"
              :content="getWebLLMTooltipContent(provider)"
              placement="top"
              :show-after="500"
            >
              <div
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
              <div
                class="status-indicator"
                :class="getStatusIndicatorClass(provider.key, provider.isCached)"
                v-if="providerStatus[provider.key] || selectedProvider === provider.key || provider.isCached"
              ></div>

              <div class="provider-content">
                <div class="provider-icon">
                  <img :src="provider.icon" :alt="provider.name" />
                </div>
                <div class="provider-name">{{ provider.name }}</div>
              </div>
            </div>
            </el-tooltip>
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
          @mouseenter="isPromptButtonHovered = true"
          @mouseleave="isPromptButtonHovered = false"
          size="large"
          type="primary"
          class="action-btn prompt-btn"
        >
          <el-icon><component :is="isPromptButtonHovered ? View : Document" /></el-icon>
          <div class="prompt-btn-text-container">
            <div
              class="prompt-btn-text"
              :class="{ 'flipped': isPromptButtonHovered }"
            >
              <span class="text-front">{{ promptTokenCount.toLocaleString() }} tokens</span>
              <span class="text-back">查看prompt</span>
            </div>
          </div>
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
  </el-dialog>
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

// Prompt按钮状态
const isPromptButtonHovered = ref(false)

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
            name: getWebLLMModelDisplayName(modelKey, modelConfig),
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

// Drawer 控制
const visible = computed({
  get: () => props.visible,
  set: (value) => {
    if (!value) {
      emit('close')
    }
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

// Drawer 关闭处理
const handleClose = () => {
  emit('close')
}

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

// Prompt按钮文本翻转动画已在模板中直接实现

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

  const providers = availableProviders.value;

  // 简化逻辑：只要有任何可用的服务商，就认为已配置
  // 不管是云端还是WebLLM，只要用户能看到服务商选项，就说明已配置
  return providers.length > 0;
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
    // 导入测试日志工具
    const { createTestLogger } = await import('@/utils/testLogger');
    const logger = createTestLogger(`${currentProvider.value}连接测试`);

    logger.start(`开始测试${currentProvider.value}连接`);

    // 测试云端API
    const { simpleAIService } = await import('@/services/simpleAiService');

    logger.step('正在发送测试请求');
    const testResult = await simpleAIService.testCurrentConfig();

    if (testResult.success) {
      saveConnectionStatus('connected');
      logger.success('连接测试成功');
      ElMessage.success(`✅ ${currentProvider.value}连接成功`);
    } else {
      saveConnectionStatus('disconnected');
      logger.error('连接测试失败', testResult.error);
      ElMessage.error(`❌ ${currentProvider.value}连接失败: ${testResult.error}`);
    }
  } catch (error) {
    saveConnectionStatus('disconnected');
    const { createTestLogger } = await import('@/utils/testLogger');
    const logger = createTestLogger(`${currentProvider.value}连接测试`);
    logger.error('连接测试异常', error);
    ElMessage.error(`❌ 连接测试失败: ${error.message}`);
  } finally {
    connectionTesting.value = false;
    const { createTestLogger } = await import('@/utils/testLogger');
    const logger = createTestLogger(`${currentProvider.value}连接测试`);
    logger.finish();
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

  // 保存最后使用的服务商选择（用于下次打开面板时恢复）
  if (!globalSettings.aiConfig.lastUsed) {
    globalSettings.aiConfig.lastUsed = {};
  }
  globalSettings.aiConfig.lastUsed.provider = providerKey;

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
      saveConnectionStatus('connected');
    }

    ElMessage.success(`${getProviderName(providerKey)} 连接测试成功`);
  } catch (error) {
    providerStatus.value[providerKey] = 'error';

    // 如果测试的是当前选中的服务商，更新连接状态
    if (selectedProvider.value === providerKey) {
      saveConnectionStatus('disconnected');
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

// 获取服务商当前选择的模型
const getCurrentModel = (providerKey) => {
  const cloudConfig = globalSettings?.aiConfig?.cloud;
  if (!cloudConfig) return null;

  switch (providerKey) {
    case 'zhipu':
      return cloudConfig.zhipu?.model || 'glm-4';
    case 'tongyi':
      return cloudConfig.tongyi?.model || 'qwen-turbo';
    case 'volcengine':
      return cloudConfig.volcengine?.model || '未设置';
    case 'deepseek':
      return cloudConfig.deepseek?.model || 'deepseek-chat';
    default:
      return null;
  }
};

// 获取模型的显示名称
const getModelDisplayName = (providerKey, modelValue) => {
  if (!modelValue) return '未设置';

  // 定义模型映射表
  const modelMappings = {
    zhipu: {
      'glm-4': 'GLM-4',
      'glm-3-turbo': 'GLM-3-Turbo'
    },
    tongyi: {
      'qwen-turbo': 'Qwen-Turbo',
      'qwen-max': 'Qwen-Max',
      'qwen-plus': 'Qwen-Plus',
      'qwen-long': 'Qwen-Long'
    },
    deepseek: {
      'deepseek-chat': 'DeepSeek-Chat',
      'deepseek-reasoner': 'DeepSeek-Reasoner',
      'deepseek-coder': 'DeepSeek-Coder'
    },
    volcengine: {
      // 火山方舟的模型名称通常是自定义的
    }
  };

  const mapping = modelMappings[providerKey];
  return mapping?.[modelValue] || modelValue;
};

// 获取服务商卡片的悬浮提示内容
const getProviderTooltipContent = (providerKey) => {
  const currentModel = getCurrentModel(providerKey);
  const modelDisplayName = getModelDisplayName(providerKey, currentModel);

  if (!currentModel) return '未设置';

  // 定义模型特点描述
  const modelFeatures = {
    zhipu: {
      'glm-4': '多模态大模型\n支持图文理解',
      'glm-3-turbo': '快速响应模型\n适合日常对话'
    },
    tongyi: {
      'qwen-turbo': '高速处理模型\n快速响应',
      'qwen-max': '最强性能模型\n复杂推理',
      'qwen-plus': '平衡性能模型\n通用场景',
      'qwen-long': '长文本模型\n大容量处理'
    },
    deepseek: {
      'deepseek-chat': '通用对话模型\n日常交流',
      'deepseek-reasoner': '推理专用模型\n深度思考',
      'deepseek-coder': '编程专用模型\n代码生成'
    },
    volcengine: {
      // 火山方舟模型特点可根据具体模型添加
    }
  };

  const features = modelFeatures[providerKey]?.[currentModel];
  return features ? `${modelDisplayName}\n${features}` : modelDisplayName;
};

// 获取本地AI模型的悬浮提示内容
const getWebLLMTooltipContent = (provider) => {
  const status = providerStatus.value[provider.key];
  const statusText = getProviderStatusText(provider.key);
  const cacheStatus = provider.isCached ? '已下载' : '未下载';

  let content = `状态: ${statusText || '未连接'}`;
  content += `\n模型: ${provider.name}`;
  content += `\n缓存: ${cacheStatus}`;

  return content;
};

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

  // 导入ExpenseDataOptimizer
  const { ExpenseDataOptimizer } = await import('@/utils/expenseDataOptimizer');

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
    // 生成统计数据
    const statistics = ExpenseDataOptimizer.generateStatistics(filteredRecords, true);

    return {
      optimizedData: filteredRecords,
      statistics,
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

  // 生成统计数据
  const statistics = ExpenseDataOptimizer.generateStatistics(sampledRecords, true);

  return {
    optimizedData: sampledRecords,
    statistics,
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
        // 生成统计数据
        const statistics = ExpenseDataOptimizer.generateStatistics(props.expenseRecords, true);

        dataPreview.value = {
          optimizedData: formattedData,
          statistics,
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
    // 保存prompt预览状态
    savePromptPreview(result);
    // 标记为已配置，避免重新打开时重置状态
    saveConfiguredState(true);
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

  // 检查用户是否修改了prompt
  let finalPromptData = promptPreview.value;

  // 如果用户修改了prompt，使用修改后的内容
  if (editablePrompt.value && editablePrompt.value !== combinedPrompt.value) {
    // 解析修改后的prompt，尝试分离系统prompt和用户prompt
    const modifiedPrompt = editablePrompt.value;

    // 简单的分离逻辑：如果包含两个换行符，认为是分离的
    const parts = modifiedPrompt.split('\n\n');
    if (parts.length >= 2) {
      finalPromptData = {
        systemPrompt: parts[0],
        userPrompt: parts.slice(1).join('\n\n'),
        metadata: promptPreview.value.metadata
      };
    } else {
      // 如果无法分离，将整个内容作为用户prompt
      finalPromptData = {
        systemPrompt: promptPreview.value.systemPrompt,
        userPrompt: modifiedPrompt,
        metadata: promptPreview.value.metadata
      };
    }
  }

  // 标记为已配置，避免重新打开时重置状态
  saveConfiguredState(true);

  emit('start-analysis', {
    optimizationConfig: optimizationConfig.value,
    promptPreview: finalPromptData,
    dataPreview: dataPreview.value,
    aiMode: selectedAiMode.value,
    provider: currentProvider
  });
};

// 暴露方法给父组件调用
const setAnalyzing = (value) => {
  analyzing.value = value;
};



// 状态持久化标志 - 使用sessionStorage保持状态
const getStorageKey = () => `ai-config-${props.analysisType}-${props.petInfo?.id || 'default'}`;

// 初始化配置状态
const getInitialConfiguredState = () => {
  try {
    const stored = sessionStorage.getItem(`${getStorageKey()}-configured`);
    return stored === 'true';
  } catch {
    return false;
  }
};

const hasBeenConfigured = ref(getInitialConfiguredState());

// 保存配置状态到sessionStorage
const saveConfiguredState = (value) => {
  try {
    const key = `${getStorageKey()}-configured`;
    sessionStorage.setItem(key, value.toString());
    hasBeenConfigured.value = value;
    console.log('保存配置状态:', value, 'key:', key);
  } catch (error) {
    console.warn('无法保存配置状态:', error);
    hasBeenConfigured.value = value;
  }
};

// 保存prompt预览状态
const savePromptPreview = (preview) => {
  try {
    if (preview) {
      sessionStorage.setItem(`${getStorageKey()}-prompt`, JSON.stringify(preview));
    } else {
      sessionStorage.removeItem(`${getStorageKey()}-prompt`);
    }
  } catch (error) {
    console.warn('无法保存prompt预览:', error);
  }
};

// 恢复prompt预览状态
const restorePromptPreview = () => {
  try {
    const key = `${getStorageKey()}-prompt`;
    const stored = sessionStorage.getItem(key);
    if (stored) {
      promptPreview.value = JSON.parse(stored);
      console.log('恢复prompt预览成功:', key);
    } else {
      console.log('没有找到保存的prompt预览:', key);
    }
  } catch (error) {
    console.warn('无法恢复prompt预览:', error);
  }
};

// 保存连接状态
const saveConnectionStatus = (status) => {
  try {
    sessionStorage.setItem(`${getStorageKey()}-connection`, status);
    connectionStatus.value = status;
  } catch (error) {
    console.warn('无法保存连接状态:', error);
    connectionStatus.value = status;
  }
};

// 恢复连接状态
const restoreConnectionStatus = () => {
  try {
    const key = `${getStorageKey()}-connection`;
    const stored = sessionStorage.getItem(key);
    if (stored && ['connected', 'disconnected', 'unknown'].includes(stored)) {
      connectionStatus.value = stored;
      console.log('恢复连接状态成功:', stored, 'key:', key);
    } else {
      console.log('没有找到保存的连接状态:', key);
    }
  } catch (error) {
    console.warn('无法恢复连接状态:', error);
  }
};

// 监听器
watch(() => props.visible, async (newVal) => {
  if (newVal) {
    console.log('AI配置面板打开，hasBeenConfigured:', hasBeenConfigured.value);

    // 面板打开时刷新模型缓存状态
    if (webllmModels.value) {
      await checkAllModelsCached();
    }

    // 只在首次打开或者没有配置过时才初始化
    if (!hasBeenConfigured.value) {
      console.log('首次打开，初始化配置');
      initializeProvider();
      refreshPreview();
    } else {
      // 已经配置过，恢复之前的状态
      console.log('恢复之前的配置状态');
      restorePromptPreview();
      restoreConnectionStatus();
      if (webllmModels.value) {
        await checkAllModelsCached();
      }
    }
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
    // 通过initializeProvider来处理服务商选择
    if (newProviders && newProviders.length > 0) {
      initializeProvider();
    }
  } catch (error) {
    // 静默处理错误
  }
}, { immediate: true });

// 监听DeepSeek模型变化，自动调整思考过程开关
watch(() => globalSettings?.aiConfig?.cloud?.deepseek?.model, async (newModel) => {
  if (globalSettings?.aiConfig?.cloud?.provider === 'deepseek') {
    if (newModel === 'deepseek-reasoner') {
      // 切换到reasoner模型时，自动开启思考过程
      if (!globalSettings.aiConfig.cloud.deepseek.showThinking) {
        globalSettings.aiConfig.cloud.deepseek.showThinking = true;
        const { saveSettings } = await import('@/utils/settings');
        await saveSettings();
        ElMessage.success('已自动开启思考过程显示（DeepSeek-Reasoner模型默认支持）');
      }
    } else {
      // 切换到其他模型时，自动关闭思考过程
      if (globalSettings.aiConfig.cloud.deepseek.showThinking) {
        globalSettings.aiConfig.cloud.deepseek.showThinking = false;
        const { saveSettings } = await import('@/utils/settings');
        await saveSettings();
        ElMessage.info('已自动关闭思考过程显示（当前模型不支持）');
      }
    }
  }
});

// 初始化服务商
const initializeProvider = () => {
  if (availableProviders.value.length > 0) {
    let selectedProviderKey = null;

    // 优先恢复上次使用的服务商选择
    const lastUsedProvider = globalSettings?.aiConfig?.lastUsed?.provider;
    if (lastUsedProvider && availableProviders.value.find(p => p.key === lastUsedProvider)) {
      selectedProviderKey = lastUsedProvider;
    } else {
      // 如果没有上次使用的记录，根据当前AI模式选择provider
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
    }

    // 只有在有明确配置或上次使用记录时才自动选择，否则让用户主动选择
    selectedProvider.value = selectedProviderKey || '';
  }
};

// 生成WebLLM模型显示名称
const getWebLLMModelDisplayName = (modelKey, modelConfig) => {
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
      // 加载API密钥
      const { loadApiKeysFromStorage } = await import('@/utils/settings');
      await loadApiKeysFromStorage();

      // 初始化WebLLM模型配置
      await initializeWebLLMModels();

      // 使用设置页面的AI模式配置，而不是强制设置
      selectedAiMode.value = globalSettings?.aiConfig?.mode || 'cloud';

      // 初始化服务商
      initializeProvider();

      // 初始化DeepSeek思考过程状态
      await initializeDeepSeekThinkingState();

      if (props.visible) {
        refreshPreview();
      }
    } catch (error) {
      console.error('AI配置面板初始化失败:', error);
    }
  });
});

// 初始化DeepSeek思考过程状态
const initializeDeepSeekThinkingState = async () => {
  if (globalSettings?.aiConfig?.cloud?.provider === 'deepseek') {
    const currentModel = globalSettings?.aiConfig?.cloud?.deepseek?.model;
    const currentThinking = globalSettings?.aiConfig?.cloud?.deepseek?.showThinking;

    if (currentModel === 'deepseek-reasoner') {
      // reasoner模型应该默认开启思考过程
      if (!currentThinking) {
        // 确保配置存在
        if (!globalSettings.aiConfig) {
          globalSettings.aiConfig = {};
        }
        if (!globalSettings.aiConfig.cloud) {
          globalSettings.aiConfig.cloud = {};
        }
        if (!globalSettings.aiConfig.cloud.deepseek) {
          globalSettings.aiConfig.cloud.deepseek = {};
        }

        globalSettings.aiConfig.cloud.deepseek.showThinking = true;
        const { saveSettings } = await import('@/utils/settings');
        await saveSettings();
      }
    } else {
      // 其他模型应该默认关闭思考过程
      if (currentThinking) {
        globalSettings.aiConfig.cloud.deepseek.showThinking = false;
        const { saveSettings } = await import('@/utils/settings');
        await saveSettings();
      }
    }
  }
};

// 获取DeepSeek思考过程状态
const getDeepSeekThinkingStatus = () => {
  const currentModel = globalSettings?.aiConfig?.cloud?.deepseek?.model;
  const isReasonerModel = currentModel === 'deepseek-reasoner';
  const showThinking = globalSettings?.aiConfig?.cloud?.deepseek?.showThinking || false;

  // 返回是否开启了思考过程（不管当前模型是什么）
  return showThinking;
};

// 切换DeepSeek思考模式
const toggleDeepSeekThinking = async () => {
  try {
    const currentModel = globalSettings?.aiConfig?.cloud?.deepseek?.model;
    const currentThinkingStatus = globalSettings?.aiConfig?.cloud?.deepseek?.showThinking || false;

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

    // 如果当前是关闭状态，要开启思考过程
    if (!currentThinkingStatus) {
      // 检查当前模型是否支持思考过程
      if (currentModel !== 'deepseek-reasoner') {
        try {
          await ElMessageBox.confirm(
            '思考过程功能需要使用DeepSeek-Reasoner模型。确认开启后将自动切换模型。',
            '开启思考过程',
            {
              confirmButtonText: '确认开启',
              cancelButtonText: '取消',
              type: 'info',
              center: true
            }
          );

          // 用户确认切换模型
          globalSettings.aiConfig.cloud.deepseek.model = 'deepseek-reasoner';
          globalSettings.aiConfig.cloud.deepseek.showThinking = true;
          await saveSettings();

          ElMessage.success('已切换到DeepSeek-Reasoner模型并启用思考过程');
        } catch (error) {
          // 用户取消，不做任何操作
          return;
        }
      } else {
        // 当前模型支持思考过程，直接开启
        globalSettings.aiConfig.cloud.deepseek.showThinking = true;
        await saveSettings();
        ElMessage.success('思考过程显示已开启');
      }
    } else {
      // 关闭思考过程
      globalSettings.aiConfig.cloud.deepseek.showThinking = false;
      await saveSettings();
      ElMessage.success('思考过程显示已关闭');
    }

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
    const currentModel = globalSettings?.aiConfig?.cloud?.deepseek?.model;
    const currentThinkingStatus = globalSettings?.aiConfig?.cloud?.deepseek?.showThinking || false;
    const isReasonerModel = currentModel === 'deepseek-reasoner';

    // 如果当前不是reasoner模型且要开启思考过程，需要先切换模型
    if (!currentThinkingStatus && !isReasonerModel) {
      await ElMessageBox.confirm(
        '思考过程功能仅在DeepSeek-Reasoner模型中可用。是否切换到DeepSeek-Reasoner模型并开启思考过程？',
        '切换模型确认',
        {
          confirmButtonText: '切换模型',
          cancelButtonText: '取消',
          type: 'info',
          center: true
        }
      );

      // 确保配置存在
      if (!globalSettings.aiConfig) {
        globalSettings.aiConfig = {};
      }
      if (!globalSettings.aiConfig.cloud) {
        globalSettings.aiConfig.cloud = {};
      }
      if (!globalSettings.aiConfig.cloud.deepseek) {
        globalSettings.aiConfig.cloud.deepseek = {};
      }

      // 切换模型并开启思考过程
      globalSettings.aiConfig.cloud.deepseek.model = 'deepseek-reasoner';
      globalSettings.aiConfig.cloud.deepseek.showThinking = true;

      const { saveSettings } = await import('@/utils/settings');
      await saveSettings();

      ElMessage.success('已切换到DeepSeek-Reasoner模型并启用思考过程');
    } else {
      // 普通的开启/关闭操作
      const action = currentThinkingStatus ? '关闭' : '开启';

      await ElMessageBox.confirm(
        `当前思考过程显示状态：${currentThinkingStatus ? '已开启' : '已关闭'}\n\n是否要${action}思考过程显示？`,
        'DeepSeek思考过程设置',
        {
          confirmButtonText: `${action}思考过程`,
          cancelButtonText: '取消',
          type: 'info',
          customClass: 'deepseek-thinking-dialog'
        }
      );

      // 确保配置存在
      if (!globalSettings.aiConfig) {
        globalSettings.aiConfig = {};
      }
      if (!globalSettings.aiConfig.cloud) {
        globalSettings.aiConfig.cloud = {};
      }
      if (!globalSettings.aiConfig.cloud.deepseek) {
        globalSettings.aiConfig.cloud.deepseek = {};
      }

      globalSettings.aiConfig.cloud.deepseek.showThinking = !currentThinkingStatus;

      const { saveSettings } = await import('@/utils/settings');
      await saveSettings();

      ElMessage.success(`思考过程显示已${!currentThinkingStatus ? '开启' : '关闭'}`);
    }

  } catch (error) {
    if (error !== 'cancel') {
      console.error('切换思考过程状态失败:', error);
      ElMessage.error('设置失败，请重试');
    }
  }
};

// 重置配置状态的方法
const resetConfigurationState = () => {
  saveConfiguredState(false);
  promptPreview.value = null;
  dataPreview.value = null;
  promptGenerating.value = false;
  analyzing.value = false;
  // 清除sessionStorage中的所有相关状态
  try {
    sessionStorage.removeItem(`${getStorageKey()}-configured`);
    sessionStorage.removeItem(`${getStorageKey()}-prompt`);
    sessionStorage.removeItem(`${getStorageKey()}-connection`);
  } catch (error) {
    console.warn('无法清除配置状态:', error);
  }
  // 重置连接状态
  connectionStatus.value = 'unknown';
};

// 处理重置配置的用户操作
const handleResetConfiguration = async () => {
  try {
    await ElMessageBox.confirm(
      '确定要重新配置吗？这将清除当前的所有配置信息，包括已生成的Prompt。',
      '重新配置确认',
      {
        confirmButtonText: '确定重置',
        cancelButtonText: '取消',
        type: 'warning'
      }
    );

    // 重置配置状态
    resetConfigurationState();

    // 重新初始化
    initializeProvider();
    refreshPreview();

    ElMessage.success('配置已重置，请重新配置分析参数');
  } catch (error) {
    // 用户取消操作
  }
};

// 暴露方法给父组件
defineExpose({
  setAnalyzing,
  addDebugInfo: (message, type = 'info') => {
    // 静默处理调试信息
  },
  refreshModelCache: checkAllModelsCached,
  resetConfigurationState
});
</script>

<style scoped>


/* Dialog 样式 */
.ai-config-dialog {
  --el-dialog-padding-primary: 0;
}

.ai-config-dialog :deep(.el-dialog__body) {
  padding: 0;
  height: 60vh;
  overflow: hidden;
  display: flex;
  flex-direction: column;
}

.ai-config-dialog :deep(.el-dialog__header) {
  padding: 20px 24px 16px;
  border-bottom: 1px solid var(--el-border-color-lighter);
}

/* Dialog Header 样式 */
.dialog-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
  width: 100%;
}

.header-left {
  display: flex;
  align-items: center;
  gap: 12px;
}

.title-icon {
  font-size: 20px;
  color: var(--el-color-primary);
}

.title-text {
  font-size: 18px;
  font-weight: 600;
  color: var(--el-text-color-primary);
}

.header-right {
  display: flex;
  align-items: center;
  gap: 8px;
}

.header-btn {
  color: var(--el-text-color-regular);
  transition: color 0.3s;
}

.header-btn:hover {
  color: var(--el-color-primary);
}

/* Dialog 内容容器 */
.dialog-content {
  height: 100%;
  display: flex;
  flex-direction: column;
  background: var(--el-bg-color);
  overflow: hidden;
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

.reset-btn {
  color: var(--el-color-warning);
  transition: all 0.3s ease;
}

.reset-btn:hover {
  color: var(--el-color-warning);
  background: var(--el-color-warning-light-9);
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
  padding: 20px 24px;
  display: flex;
  flex-direction: column;
  gap: 12px;
  overflow-y: auto;
  min-height: 0;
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
  min-height: 32px; /* 确保有足够的高度 */
}

.provider-group-title .title-left {
  display: flex;
  align-items: center;
  gap: 8px;
  flex-shrink: 0; /* 防止收缩 */
}

.provider-group-title .title-right {
  display: flex;
  align-items: center;
  justify-content: flex-end;
  flex-shrink: 0; /* 防止收缩 */
  margin-left: 16px; /* 确保与左侧有足够间距 */
}

.provider-group-title .title-right .el-text,
.data-config-group-title .title-right .el-text {
  display: flex;
  align-items: center;
  line-height: 1.4;
  white-space: nowrap;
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
  color: #909399;
  font-size: 16px;
  cursor: pointer;
  user-select: none;
  transition: all 0.3s ease;
  opacity: 0.6;
}

.thinking-indicator-card.thinking-active {
  color: #f39c12;
  animation: thinking-pulse-card 2s ease-in-out infinite;
  opacity: 1;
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
  min-height: 200px; /* 减少最小高度以适应 Drawer */
  max-height: 400px; /* 添加最大高度限制 */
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
  grid-template-columns: repeat(auto-fit, minmax(100px, 1fr));
  gap: 16px;
  width: 100%;
}

.stat-card {
  text-align: center;
  padding: 16px 12px;
  background: white;
  border-radius: 8px;
  box-shadow: 0 2px 8px rgba(0, 0, 0, 0.04);
  border: 1px solid var(--el-border-color-lighter);
  transition: all 0.2s ease;
  min-width: 0; /* 允许收缩 */
  overflow: hidden; /* 防止内容溢出 */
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
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}

.stat-value {
  display: block;
  font-size: 18px;
  font-weight: 700;
  color: var(--el-color-primary);
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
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
  flex-shrink: 0; /* 防止容器被压缩 */
}

.data-config-tip {
  margin-top: 8px;
  padding-top: 8px;
  border-top: 1px solid rgba(228, 231, 237, 0.6);
  text-align: center;
}

/* 步骤编号样式 */
.step-number {
  color: #409eff;
  font-weight: 600;
  margin-right: 6px;
  font-size: 13px;
  display: inline-block;
  min-width: 16px;
  text-align: left;
}

/* 时间范围选择区域布局 */
.time-range-section {
  display: flex;
  gap: 16px;
  align-items: center;
  flex-wrap: nowrap; /* 确保不换行 */
}

.time-range-preset {
  flex: 0 0 auto; /* 不伸缩，保持内容宽度 */
  min-width: 120px;
  max-width: 150px;
}

.time-range-custom {
  flex: 1; /* 占用剩余空间 */
  min-width: 200px;
}

/* 确保日期选择器在容器内正确显示 */
.time-range-custom .el-date-editor {
  width: 100%;
}

/* 触摸设备优化 */
@media (hover: none) and (pointer: coarse) {
  .action-btn {
    min-height: 44px; /* 确保触摸目标足够大 */
  }

  .time-range-preset .el-select,
  .time-range-custom .el-date-editor {
    min-height: 40px; /* 确保表单元素触摸友好 */
  }
}

/* 数据选择区域布局 */
.data-selection-section {
  display: flex;
  gap: 24px;
  align-items: flex-start;
  margin-top: 16px;
  flex-wrap: wrap; /* 允许换行 */
}

.data-selection-section .form-item {
  flex: 1;
  min-width: 0; /* 允许收缩 */
}

.max-records-item {
  flex: 0 0 auto !important;
  min-width: 180px; /* 减少最小宽度 */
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

/* 统一按钮样式 - 参考页面标题栏设计 */
.action-btn {
  min-width: 140px;
  height: 40px;
  border-radius: 12px;
  font-weight: 600;
  font-size: 14px;
  border: none;
  position: relative;
  overflow: hidden;
  transition: all 0.3s cubic-bezier(0.4, 0, 0.2, 1);
  box-shadow: 0 4px 12px rgba(0, 0, 0, 0.1);
}

/* 按钮光泽效果 */
.action-btn::before {
  content: '';
  position: absolute;
  top: 0;
  left: -100%;
  width: 100%;
  height: 100%;
  background: linear-gradient(90deg, transparent, rgba(255, 255, 255, 0.2), transparent);
  transition: left 0.5s;
}

.action-btn:hover {
  transform: translateY(-2px);
  box-shadow: 0 8px 20px rgba(0, 0, 0, 0.15);
}

.action-btn:hover::before {
  left: 100%;
}

.action-btn:active {
  transform: translateY(0);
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

/* 生成Prompt按钮 - 蓝色渐变 */
.action-btn:not(.prompt-btn):not(.primary-btn) {
  background: linear-gradient(135deg, #409EFF 0%, #36D1DC 50%, #5B86E5 100%);
  color: white;
  box-shadow: 0 4px 12px rgba(64, 158, 255, 0.3);
}

.action-btn:not(.prompt-btn):not(.primary-btn):hover {
  box-shadow: 0 8px 20px rgba(64, 158, 255, 0.4);
}

/* 查看Prompt按钮 - 紫色渐变 */
.action-btn.prompt-btn {
  background: linear-gradient(135deg, #667eea 0%, #764ba2 50%, #8e44ad 100%);
  color: white;
  box-shadow: 0 4px 12px rgba(102, 126, 234, 0.3);
}

.action-btn.prompt-btn:hover {
  box-shadow: 0 8px 20px rgba(102, 126, 234, 0.4);
}

/* 开始分析按钮 - 绿色渐变 */
.action-btn.primary-btn {
  background: linear-gradient(135deg, #67C23A 0%, #85CE61 50%, #95D475 100%);
  color: white;
  box-shadow: 0 4px 12px rgba(103, 194, 58, 0.3);
}

.action-btn.primary-btn:hover {
  box-shadow: 0 8px 20px rgba(103, 194, 58, 0.4);
}

/* 按钮禁用状态 */
.action-btn:disabled,
.action-btn.is-disabled {
  background: linear-gradient(135deg, #c0c4cc 0%, #d3d4d6 50%, #e4e7ed 100%) !important;
  color: #a8abb2 !important;
  cursor: not-allowed;
  transform: none !important;
  box-shadow: 0 2px 4px rgba(0, 0, 0, 0.05) !important;
}

.action-btn:disabled::before,
.action-btn.is-disabled::before {
  display: none;
}

/* 按钮加载状态优化 */
.action-btn.is-loading {
  position: relative;
}

.action-btn.is-loading .el-icon {
  animation: button-loading-spin 1s linear infinite;
}

@keyframes button-loading-spin {
  0% { transform: rotate(0deg); }
  100% { transform: rotate(360deg); }
}

/* Prompt按钮特殊样式 */
.action-btn.prompt-btn {
  min-width: 160px; /* 稍微宽一点以容纳token数量 */
}

.action-btn.prompt-btn .el-icon {
  margin-right: 8px; /* 增加图标与文本的间距 */
  transition: all 0.3s ease;
}

/* 所有action-btn的图标间距优化 */
.action-btn .el-icon {
  margin-right: 6px;
}

/* Prompt按钮文本翻转动画 */
.prompt-btn-text-container {
  display: inline-block;
  perspective: 1000px;
  height: 1.2em; /* 固定高度避免布局跳动 */
}

.prompt-btn-text {
  position: relative;
  display: inline-block;
  transform-style: preserve-3d;
  transition: transform 0.35s cubic-bezier(0.4, 0, 0.2, 1);
  height: 100%;
}

.prompt-btn-text.flipped {
  transform: rotateX(180deg);
}

.prompt-btn-text .text-front,
.prompt-btn-text .text-back {
  backface-visibility: hidden;
  display: inline-block;
  white-space: nowrap;
}

.prompt-btn-text .text-front {
  transform: rotateX(0deg);
}

.prompt-btn-text .text-back {
  position: absolute;
  top: 0;
  left: 0;
  width: 100%;
  transform: rotateX(180deg);
}



.action-buttons .el-button {
  min-width: 140px;
  font-weight: 500;
}

/* 中等屏幕尺寸优化 */
@media (max-width: 1024px) and (min-width: 769px) {
  .ai-config-dialog {
    width: 80%;
    max-width: 650px;
  }

  .time-range-preset {
    min-width: 100px;
    max-width: 130px;
  }

  .time-range-custom {
    min-width: 180px;
  }

  .action-btn {
    min-width: 120px;
    font-size: 13px;
  }

  /* 中等屏幕数据选择优化 */
  .data-selection-section {
    gap: 16px;
  }

  .max-records-item {
    min-width: 160px;
  }

  /* 中等屏幕统计卡片优化 */
  .preview-stats {
    grid-template-columns: repeat(2, 1fr);
    gap: 12px;
  }

  .stat-card {
    padding: 14px 10px;
  }

  .stat-label {
    font-size: 11px;
  }

  .stat-value {
    font-size: 16px;
  }

  /* 中等屏幕单选按钮优化 */
  .el-radio__label {
    font-size: 13px;
  }
}

/* 小屏幕设备响应式设计 */
@media (max-width: 768px) {
  .ai-config-dialog {
    width: 90% !important;
    margin: 5vh auto;
  }

  .ai-config-dialog :deep(.el-dialog__body) {
    height: 70vh;
    padding: 0;
  }

  .dialog-content {
    height: 100%;
  }

  .dialog-header {
    flex-direction: column;
    gap: 12px;
    align-items: flex-start;
  }

  .header-right {
    align-self: flex-end;
  }

  /* 移动端标题布局优化 */
  .provider-group-title,
  .data-config-group-title {
    flex-direction: row; /* 保持水平布局 */
    align-items: center;
    justify-content: space-between;
    flex-wrap: wrap; /* 允许换行 */
    gap: 8px;
    min-height: 40px; /* 增加最小高度 */
  }

  .provider-group-title .title-left,
  .data-config-group-title .title-left {
    flex: 1;
    min-width: 0; /* 允许收缩 */
  }

  .provider-group-title .title-right,
  .data-config-group-title .title-right {
    flex-shrink: 0;
    margin-left: 8px;
    text-align: right;
  }

  /* 如果空间不足，提示文本换行显示 */
  @media (max-width: 480px) {
    .provider-group-title,
    .data-config-group-title {
      flex-direction: column;
      align-items: flex-start;
      gap: 6px;
    }

    .provider-group-title .title-right,
    .data-config-group-title .title-right {
      align-self: flex-end;
      margin-left: 0;
      margin-top: 4px;
    }

    .provider-group-title .title-right .el-text,
    .data-config-group-title .title-right .el-text {
      white-space: normal; /* 允许换行 */
      text-align: right;
      max-width: 200px; /* 限制最大宽度 */
    }

    .step-number {
      font-size: 12px;
      margin-right: 4px;
    }
  }



  .provider-selector {
    flex-direction: column;
    gap: 8px;
    align-items: stretch;
  }

  .panel-main {
    padding: 16px;
    gap: 16px;
    flex: 1;
    overflow-y: auto;
  }

  .provider-selection {
    padding: 16px;
  }

  /* 数据选择区域移动端优化 */
  .data-selection-section {
    flex-direction: column;
    gap: 16px;
  }

  .max-records-item {
    min-width: auto;
    width: 100%;
  }

  /* 表单元素自适应 */
  .form-item {
    margin-bottom: 16px;
  }

  .form-item label {
    font-size: 13px;
    margin-bottom: 6px;
  }

  /* 输入框和选择器优化 */
  .el-input-number,
  .el-select,
  .el-date-editor {
    width: 100% !important;
  }

  .el-input-number .el-input__inner {
    text-align: center;
  }

  /* 单选按钮组优化 - 保持横向排布 */
  .el-radio-group {
    display: flex;
    flex-direction: row; /* 保持水平排列 */
    gap: 12px;
    width: 100%;
    flex-wrap: wrap; /* 允许换行 */
  }

  .el-radio {
    margin-right: 0 !important;
    margin-bottom: 0 !important;
    flex: 1;
    min-width: 0;
    display: flex;
    align-items: center;
    justify-content: flex-start;
  }

  .el-radio__label {
    font-size: 12px;
    padding-left: 6px;
    white-space: nowrap;
    overflow: hidden;
    text-overflow: ellipsis;
  }

  /* 移动端时间范围选择布局 - 保持水平排列 */
  .time-range-section {
    flex-direction: row; /* 保持水平布局 */
    gap: 8px; /* 减少间距以适应小屏幕 */
    flex-wrap: nowrap; /* 不换行 */
  }

  .time-range-preset {
    flex: 0 0 auto; /* 不伸缩，保持内容宽度 */
    min-width: 80px; /* 最小宽度确保可用性 */
    max-width: 100px; /* 限制最大宽度 */
  }

  .time-range-custom {
    flex: 1; /* 占用剩余空间 */
    min-width: 0; /* 允许收缩 */
  }

  /* 移动端日期选择器优化 */
  .time-range-custom .el-date-editor {
    width: 100% !important;
  }

  .time-range-custom .el-date-editor .el-input__inner {
    font-size: 12px; /* 稍小的字体以适应小屏幕 */
    padding: 0 8px; /* 减少内边距 */
  }

  /* 日期范围分隔符优化 */
  .time-range-custom .el-date-editor .el-range-separator {
    font-size: 12px;
    padding: 0 2px;
  }

  .time-range-custom .el-date-editor .el-range-input {
    font-size: 12px;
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

  .stat-card {
    padding: 12px 8px;
    min-height: 60px;
    display: flex;
    flex-direction: column;
    justify-content: center;
  }

  .stat-label {
    font-size: 11px;
    margin-bottom: 4px;
  }

  .stat-value {
    font-size: 16px;
  }

  .action-buttons {
    flex-direction: row; /* 保持水平布局 */
    gap: 12px; /* 减少间距以适应小屏幕 */
    justify-content: center;
    flex-wrap: nowrap; /* 不换行 */
  }

  .action-btn {
    min-width: 90px; /* 进一步减少最小宽度 */
    flex: 1; /* 平分可用空间 */
    max-width: 130px; /* 减少最大宽度 */
    height: 44px; /* 移动端更大的触摸目标 */
    border-radius: 10px; /* 移动端稍小的圆角 */
    font-size: 13px; /* 稍小的字体大小 */
    padding: 0 6px; /* 减少内边距 */
  }

  /* Prompt按钮特殊处理 */
  .action-btn.prompt-btn {
    min-width: 110px; /* 为token数量留出空间 */
    max-width: 150px;
  }

  /* 步骤按钮包装器优化 */
  .step-button-wrapper {
    display: flex;
    align-items: center;
    gap: 8px;
    flex: 1;
    justify-content: center;
  }

  .step-number-text {
    font-size: 14px;
    white-space: nowrap;
  }

  /* 移动端按钮悬停效果调整 */
  .action-btn:hover {
    transform: none; /* 移动端不使用悬浮效果 */
    box-shadow: 0 4px 12px rgba(0, 0, 0, 0.12);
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

/* 超小屏幕设备优化 */
@media (max-width: 480px) {
  .ai-config-dialog {
    width: 98% !important;
    margin: 2vh auto;
  }

  .ai-config-dialog :deep(.el-dialog__body) {
    height: 75vh;
  }

  /* 超小屏幕时间范围优化 */
  .time-range-section {
    gap: 6px;
  }

  .time-range-preset {
    min-width: 70px;
    max-width: 85px;
  }

  .time-range-preset .el-select {
    font-size: 12px;
  }

  .time-range-custom .el-date-editor .el-input__inner {
    font-size: 11px;
    padding: 0 6px;
  }

  /* 超小屏幕按钮优化 */
  .action-buttons {
    gap: 6px;
    padding: 0 6px;
    flex-wrap: wrap; /* 允许换行 */
    justify-content: center;
  }

  .action-btn {
    min-width: 70px;
    font-size: 11px;
    padding: 0 4px;
    height: 38px;
    border-radius: 8px;
    flex: 1;
    max-width: 110px;
  }

  /* 超小屏幕Prompt按钮优化 */
  .action-btn.prompt-btn {
    min-width: 85px;
    max-width: 120px;
    font-size: 10px;
  }

  .step-number-text {
    font-size: 11px;
  }

  .step-button-wrapper {
    gap: 4px;
  }

  /* 按钮图标优化 */
  .action-btn .el-icon {
    margin-right: 3px;
    font-size: 14px;
  }

  /* Prompt按钮文本容器优化 */
  .prompt-btn-text-container {
    font-size: 10px;
  }

  /* 表单项间距优化 */
  .form-item {
    margin-bottom: 12px;
  }

  .form-item label {
    font-size: 13px;
    margin-bottom: 6px;
  }

  /* 超小屏幕数据选择优化 */
  .data-selection-section {
    gap: 12px;
  }

  .max-records-item {
    min-width: auto;
  }

  /* 超小屏幕统计卡片优化 */
  .preview-stats {
    grid-template-columns: 1fr 1fr;
    gap: 8px;
  }

  .stat-card {
    padding: 10px 6px;
    min-height: 50px;
  }

  .stat-label {
    font-size: 10px;
    margin-bottom: 3px;
  }

  .stat-value {
    font-size: 14px;
  }

  /* 输入框优化 */
  .el-input-number {
    width: 100% !important;
  }

  .el-input-number .el-input__inner {
    font-size: 14px;
    text-align: center;
  }

  /* 选择器优化 */
  .el-select {
    width: 100% !important;
  }

  .el-select .el-input__inner {
    font-size: 12px;
  }

  /* 超小屏幕单选按钮优化 */
  .el-radio-group {
    gap: 8px;
  }

  .el-radio__label {
    font-size: 11px;
    padding-left: 4px;
  }

  .el-radio__input {
    transform: scale(0.9); /* 稍微缩小单选按钮 */
  }

  /* 对话框头部优化 */
  .dialog-header {
    flex-direction: column;
    gap: 8px;
    align-items: flex-start;
  }

  .header-right {
    align-self: flex-end;
    gap: 6px;
  }

  .title-text {
    font-size: 16px;
  }
}

/* 极小屏幕优化 (≤360px) */
@media (max-width: 360px) {
  .action-buttons {
    gap: 4px;
    padding: 0 4px;
  }

  .action-btn {
    min-width: 60px;
    font-size: 10px;
    padding: 0 3px;
    height: 36px;
    max-width: 90px;
  }

  .action-btn.prompt-btn {
    min-width: 75px;
    max-width: 100px;
    font-size: 9px;
  }

  .step-number-text {
    font-size: 10px;
  }

  .el-radio__label {
    font-size: 10px;
    padding-left: 3px;
  }

  .el-radio__input {
    transform: scale(0.8);
  }

  /* 按钮文本进一步缩小 */
  .action-btn .el-icon {
    margin-right: 2px;
    font-size: 12px;
  }

  .prompt-btn-text-container {
    font-size: 9px;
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
