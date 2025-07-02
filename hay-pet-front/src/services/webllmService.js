// WebLLM服务实现 - 基于官方WebLLM项目
import * as webllm from '@mlc-ai/web-llm';

/**
 * WebLLM模型配置 - 使用官方预设模型
 */
export const WEBLLM_MODELS = {
  // 轻量级模型 - 推荐用于快速响应
  'phi-3-mini': {
    model_id: 'Phi-3-mini-4k-instruct-q4f16_1-MLC',
    size: '2.4GB',
    description: '轻量级模型，快速响应，适合基础分析',
    minMemory: 4,
    recommended: true
  },

  // 标准模型 - 平衡性能和质量
  'llama-3.1-8b': {
    model_id: 'Llama-3.1-8B-Instruct-q4f32_1-MLC',
    size: '4.8GB',
    description: '标准模型，更强的分析能力',
    minMemory: 8,
    recommended: false
  },

  // 中文优化模型
  'qwen2-7b': {
    model_id: 'Qwen2-7B-Instruct-q4f16_1-MLC',
    size: '4.2GB',
    description: '中文优化模型，适合中文分析',
    minMemory: 8,
    recommended: false
  }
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
      if (deviceInfo.memory >= 8) {
        recommendedModel = WEBLLM_MODELS['llama-3.1-8b'];
      } else {
        recommendedModel = WEBLLM_MODELS['phi-3-mini'];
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
    
    if (memory >= 8) {
      return WEBLLM_MODELS['llama-3.1-8b'];
    } else {
      return WEBLLM_MODELS['phi-3-mini'];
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
      const modelKey = config.model || 'phi-3-mini';
      const modelConfig = WEBLLM_MODELS[modelKey];
      if (!modelConfig) {
        throw new Error(`不支持的模型: ${modelKey}`);
      }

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

      this.engine = await webllm.CreateMLCEngine(
        modelConfig.model_id,
        { initProgressCallback }
      );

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
      const estimate = await navigator.storage.estimate();

      return {
        used: estimate.usage || 0,
        quota: estimate.quota || 0,
        usedMB: Math.round((estimate.usage || 0) / 1024 / 1024),
        quotaMB: Math.round((estimate.quota || 0) / 1024 / 1024),
        availableMB: Math.round(((estimate.quota || 0) - (estimate.usage || 0)) / 1024 / 1024),
        usagePercent: estimate.quota ? Math.round((estimate.usage / estimate.quota) * 100) : 0
      };
    } catch (error) {
      console.error('获取存储使用情况失败:', error);
      return {
        used: 0,
        quota: 0,
        usedMB: 0,
        quotaMB: 0,
        availableMB: 0,
        usagePercent: 0
      };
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

export default WebLLMService;
