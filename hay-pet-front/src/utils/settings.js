// 设置管理工具
import { ref, reactive } from 'vue';
import { apiKeyStorage } from './apiKeyStorage';

// 默认设置
const defaultSettings = {
  theme: 'light',
  notificationsEnabled: true,
  weightUnit: 'kg', // 默认使用千克
  dateFormat: 'YYYY-MM-DD', // 默认日期格式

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
      },

      // 系统级基础Prompt（自动生成，基于宠物档案信息）
      // 注意：此字段已改为自动生成，不再支持用户编辑
      autoGenerateSystemPrompt: true,

      // 默认总结Prompt（作为第一层prompt的一部分）
      summaryPrompt: '请对以下内容进行分析和总结，要求简洁明了、重点突出。',

      // 预设Prompt模板（用于页面级别的第二层prompt）
      promptTemplates: {
        brief: '请用一句话总结要点',
        detailed: '请详细总结，包括要点和关键信息',
        bullet: '请用要点形式总结',
        analysis: '请深入分析并提供见解',
        health: '请从宠物健康角度进行分析',
        behavior: '请从宠物行为角度进行分析',
        nutrition: '请从宠物营养角度进行分析'
      }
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

// Supabase 实例（延迟导入避免循环依赖）
let supabaseInstance = null;
const getSupabase = async () => {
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
  } catch (error) {
    console.error('加载API Keys失败:', error);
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