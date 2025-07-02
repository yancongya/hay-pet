// 智谱AI服务实现
import { AIServiceInterface } from './aiService';
import { globalSettings } from '@/utils/settings';

/**
 * 智谱AI模型配置
 */
export const ZHIPU_MODELS = {
  'glm-4': {
    model_id: 'glm-4',
    description: '智谱AI最新模型',
    max_tokens: 8192,
    recommended: true
  },
  'glm-3-turbo': {
    model_id: 'glm-3-turbo',
    description: '快速响应模型',
    max_tokens: 4096,
    recommended: false
  }
};

/**
 * 智谱AI服务实现
 */
export class ZhipuService extends AIServiceInterface {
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
      const zhipuConfig = config.zhipu || globalSettings.aiConfig?.cloud?.zhipu || {};
      
      this.apiKey = zhipuConfig.apiKey || '';
      this.baseURL = zhipuConfig.baseUrl || 'https://open.bigmodel.cn/api/paas/v4';
      this.model = zhipuConfig.model || 'glm-4';

      if (!this.apiKey) {
        throw new Error('智谱AI API密钥未配置');
      }

      this.initialized = true;
      console.log('智谱AI服务初始化成功');
      return true;
    } catch (error) {
      console.error('智谱AI服务初始化失败:', error);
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
      throw new Error('智谱AI服务未初始化或配置不完整');
    }

    try {
      const requestBody = {
        model: options.model || this.model,
        messages: messages,
        temperature: options.temperature || 0.3,
        max_tokens: options.max_tokens || 2048,
        ...options
      };

      // 处理response_format
      if (options.response_format?.type === 'json_object') {
        // 智谱AI可能需要特殊处理JSON格式
        requestBody.response_format = { type: 'json_object' };
      }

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
        throw new Error(errorData.error?.message || `智谱AI API请求失败: ${response.status}`);
      }

      const data = await response.json();
      return data;
    } catch (error) {
      console.error('智谱AI聊天完成失败:', error);
      throw error;
    }
  }

  /**
   * 流式聊天完成
   */
  async *streamChatCompletion(messages, options = {}) {
    if (!await this.isAvailable()) {
      throw new Error('智谱AI服务未初始化或配置不完整');
    }

    try {
      const requestBody = {
        model: options.model || this.model,
        messages: messages,
        temperature: options.temperature || 0.3,
        max_tokens: options.max_tokens || 2048,
        stream: true,
        ...options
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
        throw new Error(errorData.error?.message || `智谱AI API请求失败: ${response.status}`);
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
            if (line.startsWith('data: ')) {
              const data = line.slice(6);
              if (data === '[DONE]') {
                return;
              }

              try {
                const parsed = JSON.parse(data);
                if (parsed.choices && parsed.choices[0]?.delta?.content) {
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
      console.error('智谱AI流式聊天失败:', error);
      throw error;
    }
  }

  /**
   * 获取支持的模型列表
   */
  getSupportedModels() {
    return Object.values(ZHIPU_MODELS);
  }

  /**
   * 获取模型信息
   */
  getModelInfo(modelId) {
    return ZHIPU_MODELS[modelId] || null;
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
export const zhipuService = new ZhipuService();
