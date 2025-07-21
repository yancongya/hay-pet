// 混合AI服务 - 结合ModelFusion和原有服务
import { modelFusionService } from './modelFusionService';
import { AIServiceFactory } from './aiService';
import { globalSettings } from '@/utils/settings';

/**
 * 混合AI服务类
 * 优先使用ModelFusion，回退到原有服务
 */
export class HybridAIService {
  constructor() {
    this.initialized = false;
  }

  /**
   * 初始化服务
   */
  async initialize() {
    try {
      // 初始化ModelFusion服务
      await modelFusionService.initialize();
      this.initialized = true;
      if (process.env.NODE_ENV === 'development') {
        console.log('🔧 混合AI服务初始化成功');
      }
      return true;
    } catch (error) {
      console.error('❌ 混合AI服务初始化失败:', error.message);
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
   * 智能总结功能
   * @param {string} text - 要总结的文本
   * @param {Object} options - 选项
   * @returns {Promise<string>} 总结结果
   */
  async summarize(text, options = {}) {
    if (!text || !text.trim()) {
      throw new Error('输入文本不能为空');
    }

    const cloudConfig = globalSettings.aiConfig.cloud;
    const provider = cloudConfig.provider;

    try {
      // 检查是否支持ModelFusion
      if (modelFusionService.isProviderSupported(provider)) {
        if (process.env.NODE_ENV === 'development') {
          console.log(`🔧 使用ModelFusion进行总结 (${provider})`);
        }
        return await modelFusionService.summarize(text, options);
      } else {
        if (process.env.NODE_ENV === 'development') {
          console.log(`🔧 使用原有服务进行总结 (${provider})`);
        }
        return await this.fallbackSummarize(text, options);
      }
    } catch (error) {
      if (process.env.NODE_ENV === 'development') {
        console.error(`❌ ${provider}总结失败，尝试回退:`, error.message);
      }

      // 如果ModelFusion失败，尝试回退到原有服务
      if (modelFusionService.isProviderSupported(provider)) {
        try {
          if (process.env.NODE_ENV === 'development') {
            console.log('🔄 回退到原有服务');
          }
          return await this.fallbackSummarize(text, options);
        } catch (fallbackError) {
          console.error('❌ 回退服务也失败:', fallbackError.message);
          throw new Error(`总结失败: ${error.message}`);
        }
      } else {
        throw error;
      }
    }
  }

  /**
   * 回退总结方法（使用原有服务）
   */
  async fallbackSummarize(text, options = {}) {
    const cloudConfig = globalSettings.aiConfig.cloud;
    const provider = cloudConfig.provider;
    
    try {
      // 使用原有的AI服务，传递正确的配置结构
      const providerConfig = cloudConfig[provider] || {};
      const aiService = await AIServiceFactory.createService(provider, { [provider]: providerConfig });

      // 构建消息
      const promptTemplate = options.template || cloudConfig.summaryPrompt || '请对以下内容进行专业分析和总结，使用Markdown格式输出，重点突出关键信息和实用建议：\n\n{text}';
      const prompt = promptTemplate.replace('{text}', text);
      
      const messages = [
        {
          role: 'user',
          content: prompt
        }
      ];

      const response = await aiService.chatCompletion(messages, {
        temperature: options.temperature || 0.3,
        max_tokens: options.maxTokens || 1000
      });

      // 提取响应内容
      if (response.choices && response.choices[0]?.message?.content) {
        return response.choices[0].message.content;
      } else {
        throw new Error('AI返回结果为空');
      }
    } catch (error) {
      console.error('❌ 回退总结失败:', error.message);
      throw new Error(`回退总结失败: ${error.message}`);
    }
  }

  /**
   * 使用自定义prompt进行分析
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
   * 批量总结
   */
  async batchSummarize(texts, options = {}) {
    const results = [];
    
    for (const text of texts) {
      try {
        const summary = await this.summarize(text, options);
        results.push(summary);
      } catch (error) {
        if (process.env.NODE_ENV === 'development') {
          console.error(`❌ 批量总结失败:`, error.message);
        }
        results.push(`总结失败: ${error.message}`);
      }
    }
    
    return results;
  }

  /**
   * 获取当前提供商信息
   */
  getCurrentProviderInfo() {
    const cloudConfig = globalSettings.aiConfig.cloud;
    const provider = cloudConfig.provider;
    const isModelFusionSupported = modelFusionService.isProviderSupported(provider);
    
    return {
      provider,
      isModelFusionSupported,
      service: isModelFusionSupported ? 'ModelFusion' : '原有服务',
      config: cloudConfig[provider]
    };
  }

  /**
   * 获取所有支持的提供商
   */
  getSupportedProviders() {
    const modelFusionProviders = modelFusionService.getSupportedProviders();
    
    // 添加原有服务支持的提供商
    const allProviders = [
      ...modelFusionProviders,
      {
        id: 'zhipu',
        name: '智谱AI',
        description: 'GLM系列模型',
        supported: true,
        service: '原有服务'
      },
      {
        id: 'tongyi',
        name: '通义千问',
        description: 'Qwen系列模型',
        supported: true,
        service: '原有服务'
      },
      {
        id: 'cohere',
        name: 'Cohere',
        description: 'Command系列模型',
        supported: true,
        service: '原有服务'
      },
      {
        id: 'mistral',
        name: 'Mistral AI',
        description: 'Mistral系列模型',
        supported: true,
        service: '原有服务'
      },
      {
        id: 'volcengine',
        name: '火山方舟',
        description: '豆包系列模型',
        supported: true,
        service: '原有服务'
      },
      {
        id: 'deepseek',
        name: 'DeepSeek',
        description: 'DeepSeek系列模型',
        supported: true,
        service: '原有服务'
      }
    ];

    // 去重并标记服务类型
    const uniqueProviders = allProviders.reduce((acc, provider) => {
      const existing = acc.find(p => p.id === provider.id);
      if (existing) {
        // 如果ModelFusion支持，优先使用ModelFusion
        if (provider.supported && provider.service !== '原有服务') {
          existing.service = 'ModelFusion';
          existing.supported = true;
        }
      } else {
        acc.push({
          ...provider,
          service: provider.service || (provider.supported ? 'ModelFusion' : '原有服务')
        });
      }
      return acc;
    }, []);

    return uniqueProviders;
  }

  /**
   * 测试当前配置
   */
  async testCurrentConfig() {
    try {
      const testText = "这是一个测试文本，用于验证AI服务配置是否正确。";
      const result = await this.summarize(testText);
      return {
        success: true,
        result,
        provider: this.getCurrentProviderInfo()
      };
    } catch (error) {
      return {
        success: false,
        error: error.message,
        provider: this.getCurrentProviderInfo()
      };
    }
  }

  /**
   * 释放资源
   */
  async dispose() {
    await modelFusionService.dispose();
    await AIServiceFactory.disposeAll();
    this.initialized = false;
  }
}

// 创建单例实例
export const hybridAIService = new HybridAIService();

// 自动初始化
hybridAIService.initialize();
