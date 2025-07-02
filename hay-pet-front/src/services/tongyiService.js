// 通义千问服务实现
import { AIServiceInterface } from './aiService';
import { globalSettings } from '@/utils/settings';

/**
 * 通义千问模型配置
 */
export const TONGYI_MODELS = {
  'qwen-turbo': {
    model_id: 'qwen-turbo',
    description: '通义千问快速模型',
    max_tokens: 8192,
    recommended: true
  },
  'qwen-plus': {
    model_id: 'qwen-plus',
    description: '通义千问增强模型',
    max_tokens: 8192,
    recommended: false
  },
  'qwen-max': {
    model_id: 'qwen-max',
    description: '通义千问最强模型',
    max_tokens: 8192,
    recommended: false
  }
};

/**
 * 通义千问服务实现
 */
export class TongyiService extends AIServiceInterface {
  constructor() {
    super();
    this.apiKey = '';
    this.baseURL = '';
    this.model = '';
    this.initialized = false;
  }

  /**
   * 初始化服务
   */
  async initialize(config = {}) {
    try {
      const tongyiConfig = config.tongyi || globalSettings.aiConfig?.cloud?.tongyi || {};
      
      this.apiKey = tongyiConfig.apiKey || '';
      this.baseURL = tongyiConfig.baseUrl || '/tongyi-proxy/compatible-mode/v1';
      this.model = tongyiConfig.model || 'qwen-turbo';

      if (!this.apiKey) {
        throw new Error('通义千问API密钥未配置');
      }

      this.initialized = true;
      console.log('通义千问服务初始化成功');
      return true;
    } catch (error) {
      console.error('通义千问服务初始化失败:', error);
      this.initialized = false;
      throw error;
    }
  }

  /**
   * 检查服务是否可用
   */
  async isAvailable() {
    return this.initialized && !!this.apiKey;
  }

  /**
   * 生成聊天完成
   */
  async chatCompletion(messages, options = {}) {
    if (!await this.isAvailable()) {
      throw new Error('通义千问服务未初始化或配置不完整');
    }

    try {
      const requestBody = {
        model: options.model || this.model,
        messages: messages,
        temperature: options.temperature || 0.3,
        max_tokens: options.max_tokens || 2048
      };

      const response = await fetch(`${this.baseURL}/chat/completions`, {
        method: 'POST',
        headers: {
          'Authorization': `Bearer ${this.apiKey}`,
          'Content-Type': 'application/json'
        },
        body: JSON.stringify(requestBody)
      });

      if (!response.ok) {
        const errorData = await response.json().catch(() => ({}));
        throw new Error(errorData.message || `通义千问API请求失败: ${response.status}`);
      }

      const data = await response.json();

      // 已经是OpenAI兼容格式，直接返回
      return data;
    } catch (error) {
      console.error('通义千问聊天完成失败:', error);
      throw error;
    }
  }

  /**
   * 流式聊天完成
   */
  async *streamChatCompletion(messages, options = {}) {
    if (!await this.isAvailable()) {
      throw new Error('通义千问服务未初始化或配置不完整');
    }

    try {
      const requestBody = {
        model: options.model || this.model,
        messages: messages,
        temperature: options.temperature || 0.3,
        max_tokens: options.max_tokens || 2048,
        stream: true
      };

      const response = await fetch(`${this.baseURL}/chat/completions`, {
        method: 'POST',
        headers: {
          'Authorization': `Bearer ${this.apiKey}`,
          'Content-Type': 'application/json'
        },
        body: JSON.stringify(requestBody)
      });

      if (!response.ok) {
        const errorData = await response.json().catch(() => ({}));
        throw new Error(errorData.message || `通义千问API请求失败: ${response.status}`);
      }

      const reader = response.body.getReader();
      const decoder = new TextDecoder();

      try {
        while (true) {
          const { done, value } = await reader.read();
          if (done) break;

          const chunk = decoder.decode(value);
          const lines = chunk.split('\n');

          for (const line of lines) {
            if (line.startsWith('data:')) {
              const data = line.slice(5).trim();
              if (data === '[DONE]') {
                return;
              }

              try {
                const parsed = JSON.parse(data);
                if (parsed.choices && parsed.choices[0] && parsed.choices[0].delta && parsed.choices[0].delta.content) {
                  yield parsed.choices[0].delta.content;
                }
              } catch (parseError) {
                // 忽略解析错误，继续处理下一行
                continue;
              }
            }
          }
        }
      } finally {
        reader.releaseLock();
      }
    } catch (error) {
      console.error('通义千问流式聊天失败:', error);
      throw error;
    }
  }

  /**
   * 获取支持的模型列表
   */
  getSupportedModels() {
    return Object.values(TONGYI_MODELS);
  }

  /**
   * 获取模型信息
   */
  getModelInfo(modelId) {
    return TONGYI_MODELS[modelId] || null;
  }

  /**
   * 释放资源
   */
  async dispose() {
    this.initialized = false;
    this.apiKey = '';
    this.baseURL = '';
    this.model = '';
  }
}

// 导出默认实例
export const tongyiService = new TongyiService();
