// ModelFusion AI服务实现
import { globalSettings } from '@/utils/settings';

/**
 * ModelFusion AI总结服务
 */
export class ModelFusionService {
  constructor() {
    this.models = new Map();
    this.initialized = false;
  }

  /**
   * 初始化服务
   */
  async initialize() {
    try {
      // 动态导入ModelFusion
      this.modelfusion = await import('modelfusion');

      this.initialized = true;
      // 只在开发环境输出详细日志
      if (process.env.NODE_ENV === 'development') {
        console.log('🔧 ModelFusion服务初始化成功');
      }
      return true;
    } catch (error) {
      console.error('❌ ModelFusion服务初始化失败:', error);
      this.initialized = false;
      return false;
    }
  }

  /**
   * 检查服务是否可用
   */
  async isAvailable() {
    return this.initialized;
  }

  /**
   * 根据提供商和配置初始化模型
   */
  initializeModel(provider, config) {
    try {
      if (!this.modelfusion) {
        throw new Error('ModelFusion未初始化');
      }

      let model;
      const { openai } = this.modelfusion;

      switch (provider) {
        case 'openai':
          if (!openai || !openai.CompletionTextGenerator) {
            throw new Error('OpenAI模型生成器不可用');
          }
          model = openai.CompletionTextGenerator({
            model: config.model || 'gpt-3.5-turbo-instruct',
            apiKey: config.apiKey,
            baseURL: config.baseUrl
          });
          break;

        // 注意：当前版本的ModelFusion可能不直接支持所有提供商
        // 对于不支持的提供商，我们回退到原有的实现
        default:
          throw new Error(`ModelFusion暂不支持提供商: ${provider}`);
      }

      this.models.set(provider, model);
      return model;
    } catch (error) {
      console.error(`❌ 初始化${provider}模型失败:`, error.message);
      throw error;
    }
  }

  /**
   * 获取当前配置的模型
   */
  getCurrentModel() {
    const cloudConfig = globalSettings.aiConfig.cloud;
    const provider = cloudConfig.provider;
    const config = cloudConfig[provider];
    
    if (!config || !config.apiKey) {
      throw new Error(`${provider}配置不完整，请检查API Key`);
    }
    
    if (!this.models.has(provider)) {
      this.initializeModel(provider, config);
    }
    
    return this.models.get(provider);
  }

  /**
   * 执行AI总结
   * @param {string} text - 要总结的文本
   * @param {Object} options - 选项
   * @returns {Promise<string>} 总结结果
   */
  async summarize(text, options = {}) {
    if (!await this.isAvailable()) {
      throw new Error('ModelFusion服务未初始化');
    }

    if (!text || !text.trim()) {
      throw new Error('输入文本不能为空');
    }

    try {
      const model = this.getCurrentModel();
      const cloudConfig = globalSettings.aiConfig.cloud;
      
      // 构建prompt
      const promptTemplate = options.template || cloudConfig.summaryPrompt || '请总结以下内容：\n\n{text}';
      const prompt = promptTemplate.replace('{text}', text);
      
      // 执行总结
      const { generateText } = this.modelfusion;
      if (!generateText) {
        throw new Error('generateText函数不可用');
      }

      const result = await generateText({
        model: model,
        prompt: prompt,
        temperature: options.temperature || 0.3,
        maxTokens: options.maxTokens || 1000
      });
      
      return result;
    } catch (error) {
      // 只在开发环境输出详细错误日志
      if (process.env.NODE_ENV === 'development') {
        console.error('❌ AI总结失败:', error);
      }

      // 如果是API Key相关错误，提供更友好的错误信息
      if (error.message.includes('API key') || error.message.includes('401')) {
        throw new Error('API Key无效或已过期，请检查配置');
      }

      if (error.message.includes('quota') || error.message.includes('limit')) {
        throw new Error('API配额不足，请检查账户余额');
      }

      throw new Error(`AI总结失败: ${error.message}`);
    }
  }

  /**
   * 批量总结
   * @param {Array<string>} texts - 文本数组
   * @param {Object} options - 选项
   * @returns {Promise<Array<string>>} 总结结果数组
   */
  async batchSummarize(texts, options = {}) {
    const results = [];
    
    for (const text of texts) {
      try {
        const summary = await this.summarize(text, options);
        results.push(summary);
      } catch (error) {
        if (process.env.NODE_ENV === 'development') {
          console.error(`❌ 批量总结失败 (文本: ${text.substring(0, 50)}...):`, error.message);
        }
        results.push(`总结失败: ${error.message}`);
      }
    }
    
    return results;
  }

  /**
   * 使用自定义prompt进行分析
   * @param {string} text - 要分析的文本
   * @param {string} customPrompt - 自定义prompt
   * @param {Object} options - 选项
   * @returns {Promise<string>} 分析结果
   */
  async analyze(text, customPrompt, options = {}) {
    if (!customPrompt) {
      throw new Error('自定义prompt不能为空');
    }
    
    return await this.summarize(text, {
      ...options,
      template: customPrompt
    });
  }

  /**
   * 获取支持的提供商列表
   */
  getSupportedProviders() {
    return [
      {
        id: 'openai',
        name: 'OpenAI',
        description: 'GPT系列模型',
        supported: true
      },
      {
        id: 'claude',
        name: 'Anthropic Claude',
        description: 'Claude系列模型',
        supported: false,
        reason: '当前版本ModelFusion暂不支持'
      },
      {
        id: 'zhipu',
        name: '智谱AI',
        description: 'GLM系列模型',
        supported: false,
        reason: 'ModelFusion暂不支持'
      },
      {
        id: 'tongyi',
        name: '通义千问',
        description: 'Qwen系列模型',
        supported: false,
        reason: 'ModelFusion暂不支持'
      },
      {
        id: 'cohere',
        name: 'Cohere',
        description: 'Command系列模型',
        supported: false,
        reason: 'ModelFusion暂不支持'
      },
      {
        id: 'mistral',
        name: 'Mistral AI',
        description: 'Mistral系列模型',
        supported: false,
        reason: 'ModelFusion暂不支持'
      },
      {
        id: 'volcengine',
        name: '火山方舟',
        description: '豆包系列模型',
        supported: false,
        reason: 'ModelFusion暂不支持'
      },
      {
        id: 'deepseek',
        name: 'DeepSeek',
        description: 'DeepSeek系列模型',
        supported: false,
        reason: 'ModelFusion暂不支持'
      }
    ];
  }

  /**
   * 检查提供商是否被ModelFusion支持
   */
  isProviderSupported(provider) {
    const supportedProviders = ['openai']; // 当前版本只支持OpenAI
    return supportedProviders.includes(provider);
  }

  /**
   * 释放资源
   */
  async dispose() {
    this.models.clear();
    this.initialized = false;
  }
}

// 创建单例实例
export const modelFusionService = new ModelFusionService();

// 自动初始化
modelFusionService.initialize();
