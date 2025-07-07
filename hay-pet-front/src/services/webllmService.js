// WebLLM服务实现 - 基于官方WebLLM项目
import * as webllm from '@mlc-ai/web-llm';

/**
 * WebLLM模型配置 - 使用官方预设模型
 */
export const WEBLLM_MODELS = {
  // 超轻量级模型 - 适合存储空间有限的情况
  'qwen2.5-0.5b': {
    model_id: 'Qwen2.5-0.5B-Instruct-q4f16_1-MLC',
    size: '500MB',
    description: '超轻量模型，中文优化，适合基础数据分析',
    minMemory: 1,
    recommended: true,
    category: 'ultra-light'
  },

  'smollm2-360m': {
    model_id: 'SmolLM2-360M-Instruct-q0f16-MLC',
    size: '360MB',
    description: '极轻量模型，快速响应，适合简单分析',
    minMemory: 1,
    recommended: true,
    category: 'ultra-light'
  },

  'qwen2-0.5b': {
    model_id: 'Qwen2-0.5B-Instruct-q4f16_1-MLC',
    size: '500MB',
    description: '轻量模型，中文优化，快速分析',
    minMemory: 1,
    recommended: true,
    category: 'ultra-light'
  },

  // 轻量级模型 - 平衡性能与大小
  'qwen2.5-1.5b': {
    model_id: 'Qwen2.5-1.5B-Instruct-q4f16_1-MLC',
    size: '1.5GB',
    description: '平衡模型，中文优化，性能与大小兼顾',
    minMemory: 2,
    recommended: true,
    category: 'light'
  },

  'phi-3-mini': {
    model_id: 'Phi-3-mini-4k-instruct-q4f16_1-MLC',
    size: '2.4GB',
    description: '轻量级模型，快速响应，适合基础分析',
    minMemory: 4,
    recommended: false,
    category: 'light'
  },


};

/**
 * 格式化字节数显示
 */
function formatBytes(bytes) {
  if (bytes === 0) return '0 B';
  const k = 1024;
  const sizes = ['B', 'KB', 'MB', 'GB'];
  const i = Math.floor(Math.log(bytes) / Math.log(k));
  return parseFloat((bytes / Math.pow(k, i)).toFixed(1)) + ' ' + sizes[i];
}

/**
 * 获取WebLLM预设模型列表
 */
export function getAvailableModels() {
  return webllm.prebuiltAppConfig.model_list.filter(model =>
    Object.values(WEBLLM_MODELS).some(config => config.model_id === model.model_id)
  );
}

/**
 * 按类别获取模型列表
 */
export function getModelsByCategory() {
  const categories = {
    'ultra-light': { name: '超轻量级 (≤500MB)', models: [] },
    'light': { name: '轻量级 (500MB-3GB)', models: [] }
  };

  Object.entries(WEBLLM_MODELS).forEach(([key, config]) => {
    const category = config.category || 'standard';
    if (categories[category]) {
      categories[category].models.push({
        key,
        ...config
      });
    }
  });

  return categories;
}

/**
 * 获取推荐的轻量级模型（适合存储空间有限的情况）
 */
export function getRecommendedLightModels() {
  return Object.entries(WEBLLM_MODELS)
    .filter(([key, config]) => config.category === 'ultra-light' && config.recommended)
    .map(([key, config]) => ({ key, ...config }));
}

/**
 * WebLLM服务类
 */
export class WebLLMService {
  constructor() {
    this.engine = null;
    this.isInitialized = false;
    this.currentModel = null;
    this.initializationPromise = null;
    this.loadingProgress = 0;
    this.loadingCallbacks = new Set();
  }

  /**
   * 注册进度回调
   */
  onProgress(callback) {
    this.loadingCallbacks.add(callback);
    return () => this.loadingCallbacks.delete(callback);
  }

  /**
   * 检查WebGPU支持 - 使用WebLLM内置检测
   */
  static async checkWebGPUSupport() {
    try {
      // 检查基础WebGPU支持
      if (typeof navigator === 'undefined' || !navigator.gpu) {
        return { supported: false, reason: 'WebGPU不受支持' };
      }

      // 尝试获取GPU适配器 - 移除powerPreference以避免Windows警告
      const adapter = await navigator.gpu.requestAdapter({
        // 不指定powerPreference，让浏览器自动选择最佳适配器
        // 这样可以避免在Windows上的powerPreference警告
      });
      if (!adapter) {
        return { supported: false, reason: '无法获取GPU适配器' };
      }

      return { supported: true, adapter };
    } catch (error) {
      return { supported: false, reason: `WebGPU检查失败: ${error.message}` };
    }
  }

  /**
   * 检查设备兼容性
   */
  static async checkDeviceCompatibility() {
    const webgpuCheck = await this.checkWebGPUSupport();
    
    const deviceInfo = {
      webgpu: webgpuCheck.supported,
      webgpuReason: webgpuCheck.reason,
      memory: navigator.deviceMemory || 4, // GB
      cores: navigator.hardwareConcurrency || 4,
      userAgent: navigator.userAgent
    };

    // 推荐模型
    let recommendedModel = null;
    if (deviceInfo.webgpu) {
      if (deviceInfo.memory >= 4) {
        recommendedModel = WEBLLM_MODELS['phi-3-mini'];
      } else {
        recommendedModel = WEBLLM_MODELS['qwen2.5-0.5b'];
      }
    }

    return {
      ...deviceInfo,
      compatible: deviceInfo.webgpu && deviceInfo.memory >= 4,
      recommendedModel
    };
  }

  /**
   * 获取推荐的模型
   */
  static getRecommendedModel() {
    const memory = navigator.deviceMemory || 4;

    if (memory >= 4) {
      return WEBLLM_MODELS['phi-3-mini'];
    } else {
      return WEBLLM_MODELS['qwen2.5-0.5b'];
    }
  }

  /**
   * 初始化WebLLM服务
   */
  async initialize(config = {}) {
    if (this.isInitialized) {
      return true;
    }

    if (this.initializationPromise) {
      return await this.initializationPromise;
    }

    this.initializationPromise = this._doInitialize(config);
    return await this.initializationPromise;
  }

  /**
   * 检查指定模型是否已就绪
   */
  static async isReady(modelKey = null) {
    try {
      // 如果没有指定模型，使用默认模型
      if (!modelKey) {
        // 从设置中获取当前选择的模型
        const { globalSettings } = await import('@/utils/settings');
        modelKey = globalSettings.aiConfig?.webllm?.model || 'phi-3-mini';
      }

      // 获取模型配置
      const modelConfig = WEBLLM_MODELS[modelKey];
      if (!modelConfig) {
        console.error('未知的模型:', modelKey);
        return false;
      }

      // 检查是否有缓存的模型
      const hasCache = await webllm.hasModelInCache(modelConfig.model_id);
      console.log(`检查模型 ${modelConfig.model_id} 缓存状态:`, hasCache);
      return hasCache;
    } catch (error) {
      console.error('检查模型缓存失败:', error);
      return false;
    }
  }

  async _doInitialize(config) {
    try {
      // 检查设备兼容性
      const compatibility = await WebLLMService.checkDeviceCompatibility();
      if (!compatibility.compatible) {
        throw new Error(`设备不兼容: ${compatibility.webgpuReason}`);
      }

      // 选择模型
      const modelKey = config.model || 'qwen2.5-0.5b'; // 默认使用轻量模型
      const modelConfig = WEBLLM_MODELS[modelKey];
      if (!modelConfig) {
        throw new Error(`不支持的模型: ${modelKey}`);
      }

      // 检查存储空间（根据模型大小），允许跳过检查
      const skipStorageCheck = config.skipStorageCheck || false;
      await this.checkStorageSpace(modelKey, skipStorageCheck);

      this.currentModel = modelConfig;

      // 简化的进度回调 - 直接使用WebLLM原生信息并本地化
      const initProgressCallback = (report) => {
        console.log('📊 WebLLM进度回调:', report);

        // 直接使用WebLLM提供的进度信息
        const progress = (report.progress || 0) * 100;
        const originalText = report.text || 'Loading model...';

        // 本地化进度文本
        const localizedText = this.localizeProgressText(originalText, report.progress);

        this.loadingProgress = report.progress || 0;

        // 通知所有监听器
        this.loadingCallbacks.forEach(callback => {
          try {
            callback({
              progress: Math.round(progress * 100) / 100, // 保留两位小数
              text: localizedText
            });
          } catch (error) {
            console.error('进度回调执行失败:', error);
          }
        });
      };

      // 使用WebLLM官方的CreateMLCEngine工厂函数
      console.log('🚀 使用CreateMLCEngine创建引擎并加载模型');
      console.log('🎯 模型ID:', modelConfig.model_id);

      // 尝试创建引擎，如果失败则尝试清理缓存后重试
      try {
        this.engine = await webllm.CreateMLCEngine(
          modelConfig.model_id,
          { initProgressCallback }
        );
      } catch (error) {
        console.warn('首次创建引擎失败，尝试清理缓存后重试:', error.message);

        if (error.message.includes('Cache') || error.message.includes('add')) {
          // 清理相关缓存
          await this.clearModelCache();

          // 重试创建引擎
          console.log('🔄 清理缓存后重试创建引擎');
          this.engine = await webllm.CreateMLCEngine(
            modelConfig.model_id,
            { initProgressCallback }
          );
        } else {
          throw error;
        }
      }

      console.log('✅ WebLLM引擎创建和模型加载完成');

      this.isInitialized = true;
      this.loadingProgress = 1;

      console.log(`WebLLM服务初始化成功，使用模型: ${modelConfig.model_id}`);
      return true;

    } catch (error) {
      console.error('WebLLM服务初始化失败:', error);
      this.isInitialized = false;
      this.engine = null;
      throw error;
    } finally {
      this.initializationPromise = null;
    }
  }

  /**
   * 检查服务是否可用
   */
  async isAvailable() {
    try {
      // 检查基础兼容性
      const compatibility = await WebLLMService.checkDeviceCompatibility();
      if (!compatibility.compatible) {
        return false;
      }

      // 如果已初始化，检查引擎状态
      if (this.isInitialized && this.engine) {
        return true;
      }

      return true; // 兼容但未初始化
    } catch (error) {
      console.error('检查WebLLM可用性失败:', error);
      return false;
    }
  }

  /**
   * 获取服务名称
   */
  getName() {
    return 'WebLLM本地AI';
  }

  /**
   * 获取服务描述
   */
  getDescription() {
    return '完全本地化的AI分析，保护数据隐私，无需网络连接';
  }

  /**
   * 是否为本地服务
   */
  isLocal() {
    return true;
  }

  /**
   * 添加加载进度监听器
   */
  onLoadingProgress(callback) {
    this.loadingCallbacks.add(callback);
    
    // 返回取消监听的函数
    return () => {
      this.loadingCallbacks.delete(callback);
    };
  }

  /**
   * 获取当前加载进度
   */
  getLoadingProgress() {
    return {
      progress: this.loadingProgress,
      isInitialized: this.isInitialized,
      currentModel: this.currentModel
    };
  }

  /**
   * 本地化进度文本
   */
  localizeProgressText(originalText, progress) {
    // 常见的WebLLM进度文本模式
    const textMappings = {
      // 基础状态
      'Loading model...': '正在加载模型...',
      'Start to fetch params': '开始获取参数',
      'Fetching param cache': '获取参数缓存',
      'Loading model weights': '正在加载模型权重',
      'Initializing WebGPU': '正在初始化WebGPU',
      'Model loaded successfully': '模型加载成功',
      'Preparing model': '正在准备模型',
      'Loading tokenizer': '正在加载分词器',
      'Compiling shaders': '正在编译着色器',
      'Allocating memory': '正在分配内存',

      // 带百分比的状态
      'Fetching param cache[0/108]: 28MB fetched. 0% complete the cache. Later refreshes will become faster.': '获取参数缓存[0/108]: 已获取28MB。缓存完成0%。后续刷新将更快。',
      'Fetching param cache[1/108]: 50MB fetched. 1% complete the cache. Later refreshes will become faster.': '获取参数缓存[1/108]: 已获取50MB。缓存完成1%。后续刷新将更快。'
    };

    // 直接匹配
    if (textMappings[originalText]) {
      return textMappings[originalText];
    }

    // 模式匹配
    // 匹配 "Fetching param cache[x/y]: zMB fetched. n% complete the cache..."
    const fetchingParamMatch = originalText.match(/Fetching param cache\[(\d+)\/(\d+)\]: (\d+)MB fetched\. (\d+)% complete the cache\. Later refreshes will become faster\./);
    if (fetchingParamMatch) {
      const [, current, total, mb, percent] = fetchingParamMatch;
      return `获取参数缓存[${current}/${total}]: 已获取${mb}MB。缓存完成${percent}%。后续刷新将更快。`;
    }

    // 匹配带百分比的通用模式 "xxx... n%"
    const percentMatch = originalText.match(/^(.+?)\s*(\d+)%$/);
    if (percentMatch) {
      const [, baseText, percent] = percentMatch;
      const localizedBase = textMappings[baseText.trim()] || baseText;
      return `${localizedBase} ${percent}%`;
    }

    // 如果没有匹配到，尝试基于进度值生成中文描述
    if (progress !== undefined) {
      const progressPercent = Math.round(progress * 100);

      if (progressPercent === 0) {
        return '开始下载模型...';
      } else if (progressPercent < 10) {
        return `正在初始化... ${progressPercent}%`;
      } else if (progressPercent < 50) {
        return `正在下载模型... ${progressPercent}%`;
      } else if (progressPercent < 90) {
        return `正在加载权重... ${progressPercent}%`;
      } else if (progressPercent < 100) {
        return `即将完成... ${progressPercent}%`;
      } else {
        return '模型加载完成';
      }
    }

    // 最后的回退：返回原文本
    return originalText;
  }

  /**
   * 聊天完成 - 使用WebLLM官方API
   */
  async chatCompletion(messages, options = {}) {
    if (!this.isInitialized) {
      await this.initialize();
    }

    if (!this.engine) {
      throw new Error('WebLLM引擎未初始化');
    }

    try {
      // 使用WebLLM的chat.completions.create方法
      const response = await this.engine.chat.completions.create({
        messages,
        temperature: options.temperature || 0.3,
        max_tokens: options.max_tokens || 2048,
        response_format: options.response_format,
        ...options
      });

      return response;
    } catch (error) {
      console.error('WebLLM聊天完成失败:', error);
      throw new Error(`WebLLM分析失败: ${error.message}`);
    }
  }

  /**
   * 流式聊天完成
   */
  async *streamChatCompletion(messages, options = {}) {
    if (!this.isInitialized) {
      await this.initialize();
    }

    if (!this.engine) {
      throw new Error('WebLLM引擎未初始化');
    }

    try {
      const stream = await this.engine.chat.completions.create({
        messages,
        temperature: options.temperature || 0.3,
        max_tokens: options.max_tokens || 2048,
        stream: true,
        ...options
      });

      for await (const chunk of stream) {
        yield chunk;
      }
    } catch (error) {
      console.error('WebLLM流式聊天失败:', error);
      throw new Error(`WebLLM流式分析失败: ${error.message}`);
    }
  }

  /**
   * 专门的体重分析方法
   */
  async analyzeWeight(analysisData, options = {}) {
    const messages = [
      {
        role: 'system',
        content: this.generateSystemPrompt(analysisData.petInfo)
      },
      {
        role: 'user',
        content: this.generateUserPrompt(analysisData)
      }
    ];

    const analysisOptions = {
      temperature: 0.3,
      response_format: { type: "json_object" },
      ...options
    };

    return await this.chatCompletion(messages, analysisOptions);
  }

  /**
   * 生成系统提示词
   */
  generateSystemPrompt(petInfo) {
    return `你是一个专业的宠物健康分析师，专门分析宠物体重数据。

宠物信息：
- 名称：${petInfo.name}
- 类型：${petInfo.type}
- 品种：${petInfo.species || '未知'}
- 性别：${petInfo.gender || '未知'}
- 年龄：${petInfo.age ? `${petInfo.age.years}岁${petInfo.age.months % 12}个月` : '未知'}

请基于提供的体重数据进行专业分析，返回JSON格式的结果。`;
  }

  /**
   * 生成用户提示词
   */
  generateUserPrompt(analysisData) {
    const { weightData, petInfo } = analysisData;
    
    return `请分析以下体重数据：

${JSON.stringify(weightData, null, 2)}

请返回包含以下字段的JSON分析结果：
- trend: 体重趋势 (increasing/decreasing/stable/fluctuating)
- health_score: 健康评分 (0-100)
- key_insights: 关键洞察数组
- recommendations: 专业建议数组
- risk_factors: 风险因素数组
- ideal_weight_range: 理想体重范围 {min, max, unit}
- next_checkup: 建议下次检查时间
- breed_specific_notes: 品种特异性注意事项数组`;
  }

  /**
   * 删除指定模型的缓存
   */
  static async deleteModelCache(modelKey) {
    try {
      // 获取模型配置
      const modelConfig = WEBLLM_MODELS[modelKey];
      if (!modelConfig) {
        throw new Error(`未知的模型: ${modelKey}`);
      }

      console.log(`🗑️ 开始删除模型 ${modelConfig.model_id} 的缓存...`);

      // 使用WebLLM官方API删除模型缓存
      await webllm.deleteModelInCache(modelConfig.model_id);

      console.log(`✅ 模型 ${modelConfig.model_id} 缓存删除成功`);
      return true;
    } catch (error) {
      console.error(`删除模型 ${modelKey} 缓存失败:`, error);
      throw error;
    }
  }

  /**
   * 清除模型缓存（保留WASM和配置）
   */
  static async clearModels() {
    try {
      console.log('🗑️ 开始清理模型缓存...');

      // 清理IndexedDB中的模型数据
      if ('indexedDB' in window) {
        try {
          const databases = await indexedDB.databases();
          for (const db of databases) {
            if (db.name && (db.name.includes('webllm-model') || db.name.includes('mlc-model'))) {
              console.log('🗑️ 删除模型数据库:', db.name);
              indexedDB.deleteDatabase(db.name);
            }
          }
        } catch (error) {
          console.warn('清理模型IndexedDB时出错:', error);
        }
      }

      // 清理模型相关的缓存存储
      if ('caches' in window) {
        try {
          const cacheNames = await caches.keys();
          for (const cacheName of cacheNames) {
            if (cacheName.includes('model') && (cacheName.includes('webllm') || cacheName.includes('mlc'))) {
              console.log('🗑️ 删除模型缓存:', cacheName);
              await caches.delete(cacheName);
            }
          }
        } catch (error) {
          console.warn('清理模型缓存时出错:', error);
        }
      }

      console.log('✅ 模型缓存清理完成');
      return true;
    } catch (error) {
      console.error('清理模型缓存失败:', error);
      throw error;
    }
  }

  /**
   * 清除WASM缓存（保留模型和配置）
   */
  static async clearWasm() {
    try {
      console.log('🗑️ 开始清理WASM缓存...');

      // 清理IndexedDB中的WASM数据
      if ('indexedDB' in window) {
        try {
          const databases = await indexedDB.databases();
          for (const db of databases) {
            if (db.name && (db.name.includes('tvmjs') || db.name.includes('wasm'))) {
              console.log('🗑️ 删除WASM数据库:', db.name);
              indexedDB.deleteDatabase(db.name);
            }
          }
        } catch (error) {
          console.warn('清理WASM IndexedDB时出错:', error);
        }
      }

      // 清理WASM相关的缓存存储
      if ('caches' in window) {
        try {
          const cacheNames = await caches.keys();
          for (const cacheName of cacheNames) {
            if (cacheName.includes('wasm') || cacheName.includes('tvmjs')) {
              console.log('🗑️ 删除WASM缓存:', cacheName);
              await caches.delete(cacheName);
            }
          }
        } catch (error) {
          console.warn('清理WASM缓存时出错:', error);
        }
      }

      console.log('✅ WASM缓存清理完成');
      return true;
    } catch (error) {
      console.error('清理WASM缓存失败:', error);
      throw error;
    }
  }

  /**
   * 清除所有WebLLM缓存（危险操作）
   */
  static async clearAllCache() {
    try {
      console.log('🧹 开始清理所有WebLLM缓存...');

      // 清理IndexedDB中的WebLLM数据
      if ('indexedDB' in window) {
        try {
          const databases = await indexedDB.databases();
          for (const db of databases) {
            if (db.name && (db.name.includes('webllm') || db.name.includes('mlc') || db.name.includes('tvmjs'))) {
              console.log('🗑️ 删除数据库:', db.name);
              indexedDB.deleteDatabase(db.name);
            }
          }
        } catch (error) {
          console.warn('清理IndexedDB时出错:', error);
        }
      }

      // 清理缓存存储
      if ('caches' in window) {
        try {
          const cacheNames = await caches.keys();
          for (const cacheName of cacheNames) {
            if (cacheName.includes('webllm') || cacheName.includes('mlc') || cacheName.includes('tvmjs')) {
              console.log('🗑️ 删除缓存:', cacheName);
              await caches.delete(cacheName);
            }
          }
        } catch (error) {
          console.warn('清理缓存时出错:', error);
        }
      }

      // 清理localStorage中的相关数据
      try {
        const keysToRemove = [];
        for (let i = 0; i < localStorage.length; i++) {
          const key = localStorage.key(i);
          if (key && (key.includes('webllm') || key.includes('mlc') || key.includes('tvmjs'))) {
            keysToRemove.push(key);
          }
        }
        keysToRemove.forEach(key => {
          console.log('🗑️ 删除localStorage:', key);
          localStorage.removeItem(key);
        });
      } catch (error) {
        console.warn('清理localStorage时出错:', error);
      }

      console.log('✅ 所有WebLLM缓存清理完成');
      return true;
    } catch (error) {
      console.error('清理所有缓存失败:', error);
      throw error;
    }
  }

  /**
   * 获取存储使用情况
   */
  static async getStorageUsage() {
    try {
      // 获取总存储配额
      const estimate = await navigator.storage.estimate();
      const totalQuota = estimate.quota || 0;
      const totalUsed = estimate.usage || 0;

      // 获取WebLLM特定的存储使用情况
      const webllmUsage = await this.getWebLLMSpecificUsage();

      return {
        // 总存储信息
        used: totalUsed,
        quota: totalQuota,
        usedMB: Math.round(totalUsed / 1024 / 1024),
        quotaMB: Math.round(totalQuota / 1024 / 1024),
        availableMB: Math.round((totalQuota - totalUsed) / 1024 / 1024),
        usagePercent: totalQuota ? Math.round((totalUsed / totalQuota) * 100) : 0,

        // WebLLM特定存储信息
        webllmUsed: webllmUsage.used,
        webllmUsedMB: Math.round(webllmUsage.used / 1024 / 1024),
        webllmModels: webllmUsage.models,
        webllmDatabases: webllmUsage.databases
      };
    } catch (error) {
      console.error('获取存储使用情况失败:', error);
      return {
        used: 0,
        quota: 0,
        usedMB: 0,
        quotaMB: 0,
        availableMB: 0,
        usagePercent: 0,
        webllmUsed: 0,
        webllmUsedMB: 0,
        webllmModels: [],
        webllmDatabases: []
      };
    }
  }

  /**
   * 获取WebLLM特定的存储使用情况
   */
  static async getWebLLMSpecificUsage() {
    try {
      let totalWebLLMUsage = 0;
      const modelInfo = [];
      const databaseInfo = [];

      // 1. 检查已下载的模型
      for (const [modelKey, modelConfig] of Object.entries(WEBLLM_MODELS)) {
        try {
          const hasCache = await webllm.hasModelInCache(modelConfig.model_id);
          if (hasCache) {
            // 估算模型大小（从配置中获取）
            const sizeStr = modelConfig.size;
            const sizeGB = parseFloat(sizeStr.replace('GB', ''));
            const sizeBytes = sizeGB * 1024 * 1024 * 1024;

            totalWebLLMUsage += sizeBytes;
            modelInfo.push({
              key: modelKey,
              id: modelConfig.model_id,
              size: sizeStr,
              sizeBytes: sizeBytes,
              cached: true
            });
          } else {
            modelInfo.push({
              key: modelKey,
              id: modelConfig.model_id,
              size: modelConfig.size,
              sizeBytes: 0,
              cached: false
            });
          }
        } catch (error) {
          console.warn(`检查模型 ${modelKey} 缓存状态失败:`, error);
          modelInfo.push({
            key: modelKey,
            id: modelConfig.model_id,
            size: modelConfig.size,
            sizeBytes: 0,
            cached: false,
            error: error.message
          });
        }
      }

      // 2. 检查IndexedDB中的WebLLM相关数据库
      if ('indexedDB' in window) {
        try {
          const databases = await indexedDB.databases();
          for (const db of databases) {
            if (db.name && (
              db.name.includes('webllm') ||
              db.name.includes('mlc') ||
              db.name.includes('tvmjs')
            )) {
              // 尝试估算数据库大小
              const dbSize = await this.estimateIndexedDBSize(db.name);
              databaseInfo.push({
                name: db.name,
                version: db.version,
                estimatedSize: dbSize,
                type: 'IndexedDB'
              });
              totalWebLLMUsage += dbSize;
            }
          }
        } catch (error) {
          console.warn('检查IndexedDB数据库失败:', error);
        }
      }

      // 3. 检查Cache Storage中的WebLLM相关缓存
      if ('caches' in window) {
        try {
          const cacheNames = await caches.keys();
          for (const cacheName of cacheNames) {
            if (cacheName.includes('webllm') ||
                cacheName.includes('mlc') ||
                cacheName.includes('tvmjs')) {
              const cacheSize = await this.estimateCacheSize(cacheName);
              databaseInfo.push({
                name: cacheName,
                estimatedSize: cacheSize,
                type: 'Cache Storage'
              });
              totalWebLLMUsage += cacheSize;
            }
          }
        } catch (error) {
          console.warn('检查Cache Storage失败:', error);
        }
      }

      return {
        used: totalWebLLMUsage,
        models: modelInfo,
        databases: databaseInfo
      };
    } catch (error) {
      console.error('获取WebLLM特定存储使用情况失败:', error);
      return {
        used: 0,
        models: [],
        databases: []
      };
    }
  }

  /**
   * 估算IndexedDB数据库大小
   */
  static async estimateIndexedDBSize(dbName) {
    return new Promise((resolve) => {
      try {
        const request = indexedDB.open(dbName);

        request.onsuccess = (event) => {
          const db = event.target.result;
          let totalSize = 0;
          let completedStores = 0;
          const storeNames = Array.from(db.objectStoreNames);

          if (storeNames.length === 0) {
            db.close();
            resolve(0);
            return;
          }

          const transaction = db.transaction(storeNames, 'readonly');

          storeNames.forEach(storeName => {
            const store = transaction.objectStore(storeName);
            const request = store.getAll();

            request.onsuccess = () => {
              const data = request.result;
              // 估算数据大小（简单的JSON序列化大小估算）
              try {
                const jsonStr = JSON.stringify(data);
                totalSize += new Blob([jsonStr]).size;
              } catch (e) {
                // 如果无法序列化，使用默认估算
                totalSize += data.length * 1024; // 假设每条记录1KB
              }

              completedStores++;
              if (completedStores === storeNames.length) {
                db.close();
                resolve(totalSize);
              }
            };

            request.onerror = () => {
              completedStores++;
              if (completedStores === storeNames.length) {
                db.close();
                resolve(totalSize);
              }
            };
          });
        };

        request.onerror = () => {
          console.warn(`无法打开数据库 ${dbName}`);
          resolve(0);
        };

        // 超时处理
        setTimeout(() => {
          resolve(0);
        }, 5000);

      } catch (error) {
        console.warn(`估算数据库 ${dbName} 大小失败:`, error);
        resolve(0);
      }
    });
  }

  /**
   * 估算Cache Storage大小
   */
  static async estimateCacheSize(cacheName) {
    try {
      const cache = await caches.open(cacheName);
      const requests = await cache.keys();
      let totalSize = 0;

      for (const request of requests) {
        try {
          const response = await cache.match(request);
          if (response) {
            const blob = await response.blob();
            totalSize += blob.size;
          }
        } catch (error) {
          console.warn(`估算缓存项大小失败:`, error);
        }
      }

      return totalSize;
    } catch (error) {
      console.warn(`估算缓存 ${cacheName} 大小失败:`, error);
      return 0;
    }
  }

  /**
   * 检查存储空间是否足够
   * @param {string} modelKey - 模型键名，用于计算所需空间
   * @param {boolean} skipCheck - 是否跳过存储空间检查
   */
  async checkStorageSpace(modelKey = 'qwen2.5-0.5b', skipCheck = false) {
    try {
      const estimate = await navigator.storage.estimate();
      const usedMB = Math.round((estimate.usage || 0) / 1024 / 1024);
      const quotaMB = Math.round((estimate.quota || 0) / 1024 / 1024);
      const availableMB = quotaMB - usedMB;

      console.log(`📊 存储空间检查: 已用 ${usedMB}MB / 总计 ${quotaMB}MB (可用 ${availableMB}MB)`);

      // 如果跳过检查，直接返回
      if (skipCheck) {
        console.log('⏭️ 跳过存储空间检查');
        return true;
      }

      // 根据模型大小计算所需空间，使用更宽松的要求
      const modelConfig = WEBLLM_MODELS[modelKey];
      let requiredMB = 512; // 默认512MB，更宽松

      if (modelConfig && modelConfig.size) {
        // 解析模型大小并添加较小的缓冲区
        const sizeStr = modelConfig.size.toLowerCase();
        if (sizeStr.includes('gb')) {
          const sizeGB = parseFloat(sizeStr);
          requiredMB = Math.ceil(sizeGB * 1024 * 1.2); // 只添加20%缓冲区
        } else if (sizeStr.includes('mb')) {
          const sizeMB = parseFloat(sizeStr);
          requiredMB = Math.ceil(sizeMB * 1.5); // 只添加50%缓冲区
        }
      }

      console.log(`📦 模型 ${modelKey} 预计需要 ${requiredMB}MB 存储空间`);

      if (availableMB < requiredMB) {
        console.warn(`⚠️ 存储空间可能不足: 需要至少 ${requiredMB}MB，当前可用 ${availableMB}MB`);

        // 尝试清理一些缓存
        await this.clearOldCaches();

        // 重新检查
        const newEstimate = await navigator.storage.estimate();
        const newAvailableMB = Math.round(((newEstimate.quota || 0) - (newEstimate.usage || 0)) / 1024 / 1024);

        if (newAvailableMB < requiredMB) {
          // 不再抛出错误，只是警告
          console.warn(`⚠️ 存储空间不足警告: 需要至少 ${requiredMB}MB，清理后仍只有 ${newAvailableMB}MB 可用。建议清理更多缓存或选择更小的模型。`);
          // 继续执行，让用户自己决定
        }
      }

      return true;
    } catch (error) {
      console.error('检查存储空间失败:', error);
      // 不再抛出错误，只是警告
      console.warn('存储空间检查失败，继续执行...');
      return true;
    }
  }

  /**
   * 清理模型相关缓存（增强版）
   */
  async clearModelCache() {
    try {
      console.log('🧹 开始清理WebLLM相关缓存...');

      let clearedCaches = 0;
      let clearedDatabases = 0;

      // 1. 清理Cache Storage（更彻底的匹配）
      if ('caches' in window) {
        const cacheNames = await caches.keys();
        console.log(`📋 找到 ${cacheNames.length} 个缓存`);

        for (const cacheName of cacheNames) {
          // 更宽泛的匹配模式
          if (cacheName.toLowerCase().includes('webllm') ||
              cacheName.toLowerCase().includes('mlc') ||
              cacheName.toLowerCase().includes('tvmjs') ||
              cacheName.toLowerCase().includes('wasm') ||
              cacheName.includes('model') ||
              cacheName.includes('config')) {
            console.log(`🗑️ 删除缓存: ${cacheName}`);
            try {
              await caches.delete(cacheName);
              clearedCaches++;
            } catch (error) {
              console.warn(`删除缓存 ${cacheName} 失败:`, error);
            }
          }
        }
      }

      // 2. 清理IndexedDB（更彻底的匹配）
      if ('indexedDB' in window) {
        try {
          const databases = await indexedDB.databases();
          console.log(`📋 找到 ${databases.length} 个数据库`);

          for (const db of databases) {
            if (db.name && (
              db.name.toLowerCase().includes('webllm') ||
              db.name.toLowerCase().includes('mlc') ||
              db.name.toLowerCase().includes('tvmjs') ||
              db.name.toLowerCase().includes('wasm') ||
              db.name.includes('model') ||
              db.name.includes('cache')
            )) {
              console.log(`🗑️ 删除数据库: ${db.name}`);
              try {
                const deleteRequest = indexedDB.deleteDatabase(db.name);
                await new Promise((resolve, reject) => {
                  deleteRequest.onsuccess = () => {
                    clearedDatabases++;
                    resolve();
                  };
                  deleteRequest.onerror = () => {
                    console.warn(`删除数据库 ${db.name} 失败:`, deleteRequest.error);
                    resolve(); // 继续执行
                  };
                  deleteRequest.onblocked = () => {
                    console.warn(`数据库 ${db.name} 删除被阻塞，可能有其他标签页在使用`);
                    resolve(); // 继续执行，不阻塞整个流程
                  };
                  // 添加超时处理
                  setTimeout(() => {
                    console.warn(`删除数据库 ${db.name} 超时`);
                    resolve();
                  }, 5000);
                });
              } catch (error) {
                console.warn(`删除数据库 ${db.name} 失败:`, error);
              }
            }
          }
        } catch (error) {
          console.warn('清理IndexedDB时出错:', error);
        }
      }

      // 3. 清理LocalStorage中的WebLLM相关数据
      try {
        const keysToRemove = [];
        for (let i = 0; i < localStorage.length; i++) {
          const key = localStorage.key(i);
          if (key && (
            key.toLowerCase().includes('webllm') ||
            key.toLowerCase().includes('mlc') ||
            key.toLowerCase().includes('tvmjs')
          )) {
            keysToRemove.push(key);
          }
        }

        for (const key of keysToRemove) {
          console.log(`🗑️ 删除LocalStorage: ${key}`);
          localStorage.removeItem(key);
        }
      } catch (error) {
        console.warn('清理LocalStorage时出错:', error);
      }

      console.log(`✅ WebLLM缓存清理完成: 清理了 ${clearedCaches} 个缓存, ${clearedDatabases} 个数据库`);
    } catch (error) {
      console.error('清理模型缓存失败:', error);
      throw error;
    }
  }

  /**
   * 清理旧的缓存以释放空间
   */
  async clearOldCaches() {
    try {
      console.log('🧹 清理旧缓存以释放空间...');

      if ('caches' in window) {
        const cacheNames = await caches.keys();

        // 删除一些可能的旧缓存
        const oldCachePatterns = [
          'workbox-',
          'runtime-',
          'precache-',
          'sw-',
          'v1-',
          'v2-',
          'old-'
        ];

        for (const cacheName of cacheNames) {
          for (const pattern of oldCachePatterns) {
            if (cacheName.includes(pattern)) {
              console.log(`🗑️ 删除旧缓存: ${cacheName}`);
              await caches.delete(cacheName);
              break;
            }
          }
        }
      }

      console.log('✅ 旧缓存清理完成');
    } catch (error) {
      console.warn('清理旧缓存失败:', error);
    }
  }

  /**
   * 释放资源
   */
  async dispose() {
    try {
      if (this.engine) {
        // WebLLM引擎通常不需要显式释放
        this.engine = null;
      }
      this.isInitialized = false;
      this.loadingCallbacks.clear();
      console.log('WebLLM服务资源已释放');
    } catch (error) {
      console.error('释放WebLLM服务资源失败:', error);
    }
  }
}

// 创建全局WebLLM服务实例
let globalWebLLMService = null;

/**
 * 获取全局WebLLM服务实例
 */
export const getWebLLMService = () => {
  if (!globalWebLLMService) {
    globalWebLLMService = new WebLLMService();
  }
  return globalWebLLMService;
};

export default WebLLMService;
