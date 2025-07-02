// 火山方舟AI服务实现 - 使用OpenAI兼容接口
import { AIServiceInterface } from './aiService.js';
import { globalSettings } from '@/utils/settings';

/**
 * 火山方舟API错误类
 */
export class VolcengineAPIError extends Error {
  constructor(message, status, code) {
    super(message);
    this.name = 'VolcengineAPIError';
    this.status = status;
    this.code = code;
  }
}

/**
 * 火山方舟服务实现
 */
export class VolcengineService extends AIServiceInterface {
  constructor() {
    super();
    this.apiKey = '';
    this.baseURL = '';
    this.model = '';
    this.endpoint = '';
    this.initialized = false;
  }

  /**
   * 初始化服务
   */
  async initialize(config = {}) {
    try {
      const volcengineConfig = config.volcengine || globalSettings.aiConfig?.cloud?.volcengine || {};
      
      this.apiKey = volcengineConfig.apiKey || '';
      // 使用代理避免CORS问题
      this.baseURL = volcengineConfig.baseUrl || '/volcengine-proxy/api/v3';
      this.endpoint = volcengineConfig.endpoint || '';
      this.model = this.endpoint || volcengineConfig.model || ''; // 使用endpoint作为模型

      if (!this.apiKey) {
        throw new Error('火山方舟API密钥未配置');
      }

      if (!this.endpoint) {
        throw new Error('火山方舟需要配置Endpoint ID');
      }

      this.initialized = true;
      console.log('火山方舟服务初始化成功');
      return true;
    } catch (error) {
      console.error('火山方舟服务初始化失败:', error);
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
   * 聊天完成
   */
  async chatCompletion(messages, options = {}) {
    if (!this.initialized) {
      throw new Error('火山方舟服务未初始化');
    }

    try {
      // 使用OpenAI兼容的请求格式
      const requestBody = {
        model: this.model,
        messages: messages,
        temperature: options.temperature || 0.3,
        max_tokens: options.max_tokens || options.maxTokens || 1000,
        top_p: options.top_p || 1,
        frequency_penalty: options.frequency_penalty || 0,
        presence_penalty: options.presence_penalty || 0
      };

      // 使用标准的OpenAI兼容头部
      const headers = {
        'Authorization': `Bearer ${this.apiKey}`,
        'Content-Type': 'application/json'
      };

      const response = await fetch(`${this.baseURL}/chat/completions`, {
        method: 'POST',
        headers,
        body: JSON.stringify(requestBody)
      });

      if (!response.ok) {
        const errorData = await response.json().catch(() => ({}));
        throw new VolcengineAPIError(
          errorData.error?.message || `火山方舟API请求失败: ${response.status}`,
          response.status,
          errorData.error?.code
        );
      }

      const data = await response.json();
      
      if (!data.choices || !data.choices[0]) {
        throw new Error('火山方舟API返回数据格式错误');
      }

      return data;
    } catch (error) {
      console.error('火山方舟聊天完成失败:', error);
      if (error instanceof VolcengineAPIError) {
        throw error;
      }
      throw new Error(`火山方舟聊天完成失败: ${error.message}`);
    }
  }

  /**
   * 流式聊天完成
   */
  async *streamChatCompletion(messages, options = {}) {
    if (!this.initialized) {
      throw new Error('火山方舟服务未初始化');
    }

    try {
      const requestBody = {
        model: this.model,
        messages: messages,
        temperature: options.temperature || 0.3,
        max_tokens: options.max_tokens || options.maxTokens || 1000,
        top_p: options.top_p || 1,
        frequency_penalty: options.frequency_penalty || 0,
        presence_penalty: options.presence_penalty || 0,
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
        throw new VolcengineAPIError(
          errorData.error?.message || `火山方舟API请求失败: ${response.status}`,
          response.status,
          errorData.error?.code
        );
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
                if (parsed.choices && parsed.choices[0] && parsed.choices[0].delta) {
                  yield parsed;
                }
              } catch (e) {
                // 忽略解析错误
              }
            }
          }
        }
      } finally {
        reader.releaseLock();
      }
    } catch (error) {
      console.error('火山方舟流式聊天完成失败:', error);
      if (error instanceof VolcengineAPIError) {
        throw error;
      }
      throw new Error(`火山方舟流式聊天完成失败: ${error.message}`);
    }
  }

  /**
   * 获取模型列表
   */
  async getModels() {
    if (!this.initialized) {
      throw new Error('火山方舟服务未初始化');
    }

    try {
      const response = await fetch(`${this.baseURL}/models`, {
        headers: {
          'Authorization': `Bearer ${this.apiKey}`
        }
      });

      if (!response.ok) {
        throw new Error(`获取模型列表失败: ${response.status}`);
      }

      const data = await response.json();
      return data.data || [];
    } catch (error) {
      console.error('获取火山方舟模型列表失败:', error);
      throw error;
    }
  }

  /**
   * 释放资源
   */
  async dispose() {
    this.initialized = false;
    this.apiKey = '';
    this.baseURL = '';
    this.model = '';
    this.endpoint = '';
  }
}
