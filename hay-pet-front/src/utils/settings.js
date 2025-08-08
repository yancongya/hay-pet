// 设置管理工具
import { ref, reactive } from 'vue';
import { apiKeyStorage } from './apiKeyStorage';

// 默认设置
const defaultSettings = {
  theme: 'light',
  notificationsEnabled: true,
  weightUnit: 'kg', // 默认使用千克
  dateFormat: 'YYYY-MM-DD', // 默认日期格式

  // 存储配置
  storage: {
    provider: '123pan', // 统一使用123云盘

    // 123云盘配置
    cloudPan123: {
      clientId: '',
      clientSecret: '',
      baseUrl: 'https://open-api.123pan.com',
      basePath: '',
      enabled: false,
      useImageBed: true, // 默认启用图床功能
      maxFileSize: 50 * 1024 * 1024, // 50MB
      allowedTypes: ['image/jpeg', 'image/png', 'image/gif', 'image/webp']
    },

    // 缤纷云S3配置
    binfenS3: {
      accessKeyId: '',
      secretAccessKey: '',
      endpoint: '',
      region: 'us-east-1',
      bucket: '',
      enabled: false,
      maxFileSize: 50 * 1024 * 1024, // 50MB
      allowedTypes: ['image/jpeg', 'image/png', 'image/gif', 'image/webp']
    },

    // 保留Supabase配置用于兼容
    supabase: {
      enabled: true,
      bucket: 'pet-media',
      maxFileSize: 50 * 1024 * 1024 // 50MB
    }
  },

  // AI分析配置
  aiConfig: {
    // AI模式选择
    mode: 'webllm', // 'webllm' | 'cloud'

    // WebLLM本地模式配置
    webllm: {
      model: 'smollm2-360m', // 默认使用超轻量级模型
      autoLoad: false, // 是否自动加载模型
      enableCache: true // 是否启用模型缓存
    },

    // 云端API模式配置
    cloud: {
      provider: 'zhipu', // 'zhipu' | 'tongyi' | 'volcengine' | 'deepseek'

      // 智谱AI配置
      zhipu: {
        apiKey: '',
        model: 'glm-4',
        baseUrl: 'https://open.bigmodel.cn/api/paas/v4'
      },

      // 通义千问配置
      tongyi: {
        apiKey: '',
        model: 'qwen-turbo',
        baseUrl: '/tongyi-proxy/compatible-mode/v1' // 使用OpenAI兼容接口和代理避免CORS
      },

      // 火山方舟配置
      volcengine: {
        apiKey: '',
        model: '', // 模型由endpoint决定
        baseUrl: '/volcengine-proxy/api/v3', // 使用代理避免CORS
        endpoint: '' // 火山方舟endpoint ID（必需）
      },

      // DeepSeek配置
      deepseek: {
        apiKey: '',
        model: 'deepseek-chat',
        baseUrl: 'https://api.deepseek.com/v1',
        showThinking: false // 是否显示思考过程
      }
    },

    // AI服务商支持的模型列表
    supportedModels: {
      zhipu: [
        { value: 'glm-4', label: 'GLM-4', description: '智谱AI最新主力模型，综合能力强' },
        { value: 'glm-3-turbo', label: 'GLM-3-Turbo', description: '快速响应模型，速度优先' }
      ],
      tongyi: [
        { value: 'qwen-turbo', label: 'Qwen-Turbo', description: '快速版本，响应迅速' },
        { value: 'qwen-max', label: 'Qwen-Max', description: '最强性能模型，质量最高' },
        { value: 'qwen-plus', label: 'Qwen-Plus', description: '平衡版本，性能与速度兼顾' },
        { value: 'qwen-long', label: 'Qwen-Long', description: '长文档处理专用模型' }
      ],
      deepseek: [
        { value: 'deepseek-chat', label: 'DeepSeek-Chat', description: '通用对话模型，适合日常交流' },
        { value: 'deepseek-reasoner', label: 'DeepSeek-Reasoner', description: '推理模型，支持复杂逻辑思考' },
        { value: 'deepseek-coder', label: 'DeepSeek-Coder', description: '代码专用模型，编程任务首选' }
      ],
      volcengine: [
        { value: 'doubao-pro-4k', label: '豆包Pro-4K', description: '高性能模型，4K上下文' },
        { value: 'doubao-lite-4k', label: '豆包Lite-4K', description: '轻量级模型，快速响应' },
        { value: 'doubao-pro-32k', label: '豆包Pro-32K', description: '长文本模型，32K上下文' }
      ]
    },

    // 系统级基础Prompt（自动生成，基于宠物档案信息）
    // 注意：此字段已改为自动生成，不再支持用户编辑
    autoGenerateSystemPrompt: true,

    // 默认总结Prompt（作为第一层prompt的一部分）
    summaryPrompt: '请对以下内容进行专业分析和总结，使用丰富的Markdown格式输出，充分利用**加粗**、*斜体*、<u>下划线</u>、~~删除线~~、==高亮==等格式，重点突出关键信息和实用建议。',

    // 预设Prompt模板（用于页面级别的第二层prompt）
    promptTemplates: {
      brief: '请用简洁的Markdown格式总结核心要点，使用**加粗**突出最重要的信息',
      detailed: '请提供详细的Markdown格式分析报告，包含表格、背景信息、关键发现、具体建议和注意事项。使用**加粗**、*斜体*、<u>下划线</u>、==高亮==等格式丰富内容层次',
      bullet: '请用Markdown格式的清晰要点列表总结，每个要点简洁明了且具有实用价值。使用**加粗**标记重要要点，*斜体*标记次要信息',
      analysis: '请进行深入的专业分析，使用丰富的Markdown格式输出，包含趋势分析、见解和预测性建议。使用==高亮==标记关键发现，<u>下划线</u>强调重要建议',
      health: '请从宠物健康角度进行专业分析，使用丰富的Markdown格式，包含健康评估、风险提醒、预防措施和改善建议。使用**加粗**突出健康风险，<u>下划线</u>标记重要注意事项',
      behavior: '请从宠物行为学角度分析，使用丰富的Markdown格式，包含行为模式分析、心理状态评估、训练建议和行为改善计划。使用*斜体*描述行为特征，**加粗**标记训练要点',
      nutrition: '请从宠物营养学角度分析，使用丰富的Markdown格式，包含营养配比建议、摄入量建议、食谱推荐和饮食注意事项。使用**加粗**标记推荐食物，~~删除线~~标记不建议食物'
    },

    // 分析偏好设置
    preferences: {
      analysisDepth: 'comprehensive', // 'basic' | 'standard' | 'comprehensive'
      includeBreedSpecific: true, // 是否包含品种特异性分析
      autoAnalysis: false, // 是否自动分析新数据
      privacyMode: true // 隐私模式（本地优先）
    },

    // 数据传输优化设置
    dataOptimization: {
      maxRecords: 50,           // 最大记录数
      timeRangeMonths: 6,       // 时间范围（月）
      smartSampling: true,      // 智能采样
      includeStatistics: true   // 包含统计信息
    }
  }
};

// 全局设置状态
export const globalSettings = reactive({ ...defaultSettings });

// 获取设置的函数
export const getSettings = () => {
  return globalSettings;
};

// Supabase 实例（延迟导入避免循环依赖）
let supabaseInstance = null;
export const getSupabase = async () => {
  if (!supabaseInstance) {
    try {
      // 延迟导入 supabase
      const module = await import('./supabase.js');
      supabaseInstance = module.supabase;
    } catch (error) {
      console.error('导入 Supabase 失败:', error);
      return null;
    }
  }
  return supabaseInstance;
};

// 体重单位转换函数
export const convertWeight = (weight, fromUnit, toUnit) => {
  if (fromUnit === toUnit) return weight;
  if (!weight || isNaN(weight)) return weight;
  
  // 先转换为克作为基准单位
  let weightInGrams;
  switch (fromUnit) {
    case 'kg':
      weightInGrams = weight * 1000;
      break;
    case 'lb':
      weightInGrams = weight * 453.592;
      break;
    case 'g':
    default:
      weightInGrams = weight;
      break;
  }
  
  // 从克转换为目标单位
  switch (toUnit) {
    case 'kg':
      return parseFloat((weightInGrams / 1000).toFixed(2));
    case 'lb':
      return parseFloat((weightInGrams / 453.592).toFixed(2));
    case 'g':
    default:
      return Math.round(weightInGrams);
  }
};

// 格式化体重显示
export const formatWeight = (weight, unit = null) => {
  const targetUnit = unit || globalSettings.weightUnit;
  if (!weight || isNaN(weight)) return `0 ${targetUnit}`;
  
  // 数据库存储的体重单位是克，需要从克转换为目标单位
  const formattedWeight = convertWeight(weight, 'g', targetUnit);
  return `${formattedWeight} ${targetUnit}`;
};

// 获取体重单位标签
export const getWeightUnitLabel = (unit = null) => {
  const targetUnit = unit || globalSettings.weightUnit;
  switch (targetUnit) {
    case 'kg':
      return '千克';
    case 'g':
      return '克';
    case 'lb':
      return '磅';
    default:
      return '千克';
  }
};

// 保存设置到本地存储和数据库
export const saveSettings = async () => {
  try {
    // 保存到本地存储
    localStorage.setItem('hay-pet-settings', JSON.stringify(globalSettings));

    // 保存到数据库
    await saveSettingsToDatabase();

    return true;
  } catch (error) {
    console.error('保存设置失败:', error);
    return false;
  }
};

// 保存设置到数据库
export const saveSettingsToDatabase = async () => {
  try {
    const supabase = await getSupabase();
    if (!supabase) {
      console.warn('Supabase 未初始化，跳过数据库保存');
      return;
    }

    const { data: { user } } = await supabase.auth.getUser();
    if (!user) {
      console.warn('用户未登录，跳过数据库保存');
      return;
    }



    const { error } = await supabase
      .from('user_configs')
      .upsert({
        user_id: user.id,
        config_type: 'general',
        config_data: globalSettings,
        updated_at: new Date().toISOString()
      }, {
        onConflict: 'user_id,config_type',
        ignoreDuplicates: false
      });

    if (error) {
      console.error('保存设置到数据库失败:', error);
      throw error;
    }


  } catch (error) {
    console.error('保存设置到数据库失败:', error);
    // 不重新抛出错误，避免影响用户体验
  }
};

// 从数据库加载设置
export const loadSettingsFromDatabase = async () => {
  try {
    const supabase = await getSupabase();
    if (!supabase) {
      console.warn('Supabase 未初始化，跳过数据库加载');
      return null;
    }

    const { data: { user } } = await supabase.auth.getUser();
    if (!user) {
      console.warn('用户未登录，跳过数据库加载');
      return null;
    }



    const { data, error } = await supabase
      .from('user_configs')
      .select('config_data')
      .eq('user_id', user.id)
      .eq('config_type', 'general')
      .maybeSingle();

    if (error) {
      console.error('查询用户设置时出错:', error);
      return null;
    }

    if (!data) {
      return null;
    }
    return data.config_data;
  } catch (error) {
    console.error('从数据库加载设置失败:', error);
    return null;
  }
};

// 深度合并对象的辅助函数
const deepMerge = (target, source) => {
  const result = { ...target };

  for (const key in source) {
    if (source[key] && typeof source[key] === 'object' && !Array.isArray(source[key])) {
      result[key] = deepMerge(target[key] || {}, source[key]);
    } else {
      result[key] = source[key];
    }
  }

  return result;
};

// 确保配置完整性的函数
const ensureConfigIntegrity = (settings) => {
  // 只确保激活的provider配置存在
  const activeProviders = ['zhipu', 'tongyi', 'volcengine', 'deepseek'];

  if (!settings.aiConfig) {
    settings.aiConfig = { ...defaultSettings.aiConfig };
  }

  if (!settings.aiConfig.cloud) {
    settings.aiConfig.cloud = { ...defaultSettings.aiConfig.cloud };
  }

  activeProviders.forEach(provider => {
    if (!settings.aiConfig.cloud[provider]) {
      // 只有当配置不存在时才创建新的，避免覆盖现有配置
      settings.aiConfig.cloud[provider] = { ...defaultSettings.aiConfig.cloud[provider] };
    } else {
      // 确保现有配置有必要的字段，但保留现有值
      const defaultConfig = defaultSettings.aiConfig.cloud[provider];
      const existingConfig = settings.aiConfig.cloud[provider];

      // 只添加缺失的字段，不覆盖现有值
      Object.keys(defaultConfig).forEach(key => {
        if (!(key in existingConfig)) {
          existingConfig[key] = defaultConfig[key];
        }
      });
    }
  });

  return settings;
};

// 从本地存储和数据库加载设置
export const loadSettings = async () => {
  try {
    // 先尝试从数据库加载
    const dbSettings = await loadSettingsFromDatabase();
    if (dbSettings) {
      const mergedSettings = deepMerge(defaultSettings, dbSettings);
      const completeSettings = ensureConfigIntegrity(mergedSettings);
      Object.assign(globalSettings, completeSettings);
      // 同步到本地存储
      localStorage.setItem('hay-pet-settings', JSON.stringify(globalSettings));
      return true;
    }

    // 如果数据库没有，从本地存储加载
    const savedSettings = localStorage.getItem('hay-pet-settings');
    if (savedSettings) {
      const parsed = JSON.parse(savedSettings);
      const mergedSettings = deepMerge(defaultSettings, parsed);
      const completeSettings = ensureConfigIntegrity(mergedSettings);
      Object.assign(globalSettings, completeSettings);

      // 如果用户已登录，将本地设置同步到数据库
      const supabase = await getSupabase();
      if (supabase) {
        const { data: { user } } = await supabase.auth.getUser();
        if (user) {
          await saveSettingsToDatabase();
        }
      }
    } else {
      // 如果没有保存的设置，确保使用完整的默认设置
      const completeSettings = ensureConfigIntegrity({ ...defaultSettings });
      Object.assign(globalSettings, completeSettings);
    }

    return true;
  } catch (error) {
    console.error('加载设置失败:', error);
    // 发生错误时，确保使用完整的默认设置
    const completeSettings = ensureConfigIntegrity({ ...defaultSettings });
    Object.assign(globalSettings, completeSettings);
    return false;
  }
};

// 重置设置为默认值
export const resetSettings = async () => {
  Object.assign(globalSettings, defaultSettings);
  await saveSettings();
};

// 更新单个设置项
export const updateSetting = async (key, value) => {
  if (key in globalSettings) {
    globalSettings[key] = value;
    await saveSettings();
    return true;
  }
  return false;
};

// 初始化设置（应用启动时调用）
export const initSettings = async () => {
  await loadSettings();
  await loadApiKeysFromStorage();
};

// API Key管理功能
export const loadApiKeysFromStorage = async () => {
  try {
    const providers = ['zhipu', 'tongyi', 'volcengine', 'deepseek'];

    providers.forEach(provider => {
      const apiKey = apiKeyStorage.getApiKey(provider);
      if (apiKey && globalSettings.aiConfig?.cloud?.[provider]) {
        globalSettings.aiConfig.cloud[provider].apiKey = apiKey;
      }
    });

    console.log('API Keys已从本地缓存加载');
    
    // 加载123云盘凭证
    await load123PanCredentials();
  } catch (error) {
    console.error('加载API Keys失败:', error);
  }
};

// 加载123云盘凭证
export const load123PanCredentials = async () => {
  try {
    // 尝试从localStorage直接读取
    const credential123 = localStorage.getItem('credential_123pan');
    if (credential123) {
      const credentials = JSON.parse(credential123);
      if (credentials.clientId && credentials.clientSecret) {
        // 更新到globalSettings
        if (globalSettings.storage?.cloudPan123) {
          globalSettings.storage.cloudPan123.clientId = credentials.clientId;
          globalSettings.storage.cloudPan123.clientSecret = credentials.clientSecret;
          console.log('123云盘凭证已从本地存储加载到全局设置');
          
          // 触发全局事件，通知其他组件凭证已加载
          if (typeof window !== 'undefined' && window.dispatchEvent) {
            window.dispatchEvent(new CustomEvent('credentialsLoaded', {
              detail: { type: '123pan', credentials }
            }));
          }
        }
      }
    }
  } catch (error) {
    console.error('加载123云盘凭证失败:', error);
  }
};

export const saveApiKeyToStorage = (provider, apiKey) => {
  try {
    if (apiKey && apiKey.trim()) {
      apiKeyStorage.saveApiKey(provider, apiKey);
      // 同时更新内存中的设置
      if (globalSettings.aiConfig?.cloud?.[provider]) {
        globalSettings.aiConfig.cloud[provider].apiKey = apiKey;
      }
    }
  } catch (error) {
    console.error(`保存${provider} API Key失败:`, error);
    throw error;
  }
};

export const removeApiKeyFromStorage = (provider) => {
  try {
    apiKeyStorage.removeApiKey(provider);
    // 同时清空内存中的设置
    if (globalSettings.aiConfig?.cloud?.[provider]) {
      globalSettings.aiConfig.cloud[provider].apiKey = '';
    }
  } catch (error) {
    console.error(`删除${provider} API Key失败:`, error);
    throw error;
  }
};

export const clearAllApiKeys = () => {
  try {
    apiKeyStorage.clearAllApiKeys();
    // 同时清空内存中的所有API Keys
    const providers = ['zhipu', 'tongyi', 'volcengine', 'deepseek'];
    providers.forEach(provider => {
      if (globalSettings.aiConfig?.cloud?.[provider]) {
        globalSettings.aiConfig.cloud[provider].apiKey = '';
      }
    });
  } catch (error) {
    console.error('清空所有API Keys失败:', error);
    throw error;
  }
};

export const getApiKeyStatus = () => {
  return apiKeyStorage.getAllProvidersStatus();
};

// Provider使用历史管理
const PROVIDER_HISTORY_KEY = 'hay-pet-provider-history';

export const getProviderHistory = () => {
  try {
    const history = localStorage.getItem(PROVIDER_HISTORY_KEY);
    return history ? JSON.parse(history) : {};
  } catch (error) {
    console.error('获取provider使用历史失败:', error);
    return {};
  }
};

export const updateProviderHistory = (provider) => {
  try {
    const history = getProviderHistory();
    history[provider] = Date.now();
    localStorage.setItem(PROVIDER_HISTORY_KEY, JSON.stringify(history));
  } catch (error) {
    console.error('更新provider使用历史失败:', error);
  }
};

export const getSortedProviders = () => {
  const providers = [
    { value: 'zhipu', label: '智谱AI', apiUrl: 'https://open.bigmodel.cn/usercenter/apikeys' },
    { value: 'tongyi', label: '通义千问', apiUrl: 'https://dashscope.console.aliyun.com/apiKey' },
    { value: 'volcengine', label: '火山方舟', apiUrl: 'https://console.volcengine.com/ark/region:ark+cn-beijing/apiKey' },
    { value: 'deepseek', label: 'DeepSeek', apiUrl: 'https://platform.deepseek.com/api_keys' }
  ];

  const history = getProviderHistory();
  const apiKeyStatus = getApiKeyStatus();

  // 按使用时间排序，最近使用的在前
  return providers.sort((a, b) => {
    const aTime = history[a.value] || 0;
    const bTime = history[b.value] || 0;

    // 如果都有使用历史，按时间排序
    if (aTime && bTime) {
      return bTime - aTime;
    }

    // 有配置的API Key的排在前面
    const aHasKey = apiKeyStatus[a.value];
    const bHasKey = apiKeyStatus[b.value];

    if (aHasKey && !bHasKey) return -1;
    if (!aHasKey && bHasKey) return 1;

    // 有使用历史的排在前面
    if (aTime && !bTime) return -1;
    if (!aTime && bTime) return 1;

    // 默认按原顺序
    return 0;
  });
};