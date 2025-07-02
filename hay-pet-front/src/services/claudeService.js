// Claude服务实现
import { AIServiceInterface } from './aiService';
import { globalSettings } from '@/utils/settings';

/**
 * Claude模型配置
 */
export const CLAUDE_MODELS = {
  'claude-3-sonnet-20240229': {
    model_id: 'claude-3-sonnet-20240229',
    description: 'Claude-3 Sonnet - 平衡性能和成本',
    max_tokens: 4096,
    recommended: true
  },
  'claude-3-opus-20240229': {
    model_id: 'claude-3-opus-20240229',
    description: 'Claude-3 Opus - 最高性能',
    max_tokens: 4096,
    recommended: false
  },
  'claude-3-haiku-20240307': {
    model_id: 'claude-3-haiku-20240307',
    description: 'Claude-3 Haiku - 快速响应',
    max_tokens: 4096,
    recommended: false
  }
};

/**
 * Claude服务实现
 */
export class ClaudeService extends AIServiceInterface {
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
      const claudeConfig = config.claude || globalSettings.aiConfig?.cloud?.claude || {};
      
      this.apiKey = claudeConfig.apiKey || '';
      this.baseURL = claudeConfig.baseUrl || 'https://api.anthropic.com';
      this.model = claudeConfig.model || 'claude-3-sonnet-20240229';

      if (!this.apiKey) {
        throw new Error('Claude API密钥未配置');
      }

      this.initialized = true;
      console.log('Claude服务初始化成功');
      return true;
    } catch (error) {
      console.error('Claude服务初始化失败:', error);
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
      throw new Error('Claude服务未初始化或配置不完整');
    }

    try {
      // 转换消息格式 - Claude API格式与OpenAI略有不同
      const claudeMessages = this.convertMessages(messages);
      
      const requestBody = {
        model: options.model || this.model,
        max_tokens: options.max_tokens || 2048,
        temperature: options.temperature || 0.3,
        messages: claudeMessages,
        ...options
      };

      const response = await fetch(`${this.baseURL}/v1/messages`, {
        method: 'POST',
        headers: {
          'x-api-key': this.apiKey,
          'Content-Type': 'application/json',
          'anthropic-version': '2023-06-01'
        },
        body: JSON.stringify(requestBody)
      });

      if (!response.ok) {
        const errorData = await response.json().catch(() => ({}));
        throw new Error(errorData.error?.message || `Claude API请求失败: ${response.status}`);
      }

      const data = await response.json();
      
      // 转换为OpenAI格式
      return {
        choices: [{
          message: {
            role: 'assistant',
            content: data.content?.[0]?.text || ''
          },
          finish_reason: data.stop_reason || 'stop'
        }],
        usage: data.usage || {}
      };
    } catch (error) {
      console.error('Claude聊天完成失败:', error);
      throw error;
    }
  }

  /**
   * 流式聊天完成
   */
  async *streamChatCompletion(messages, options = {}) {
    if (!await this.isAvailable()) {
      throw new Error('Claude服务未初始化或配置不完整');
    }

    try {
      const claudeMessages = this.convertMessages(messages);
      
      const requestBody = {
        model: options.model || this.model,
        max_tokens: options.max_tokens || 2048,
        temperature: options.temperature || 0.3,
        messages: claudeMessages,
        stream: true,
        ...options
      };

      const response = await fetch(`${this.baseURL}/v1/messages`, {
        method: 'POST',
        headers: {
          'x-api-key': this.apiKey,
          'Content-Type': 'application/json',
          'anthropic-version': '2023-06-01'
        },
        body: JSON.stringify(requestBody)
      });

      if (!response.ok) {
        const errorData = await response.json().catch(() => ({}));
        throw new Error(errorData.error?.message || `Claude API请求失败: ${response.status}`);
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
                if (parsed.type === 'content_block_delta' && parsed.delta?.text) {
                  yield parsed.delta.text;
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
      console.error('Claude流式聊天失败:', error);
      throw error;
    }
  }

  /**
   * 转换消息格式
   */
  convertMessages(messages) {
    return messages.map(msg => {
      // Claude不支持system角色，需要转换为user消息
      if (msg.role === 'system') {
        return {
          role: 'user',
          content: `System: ${msg.content}`
        };
      }
      return {
        role: msg.role,
        content: msg.content
      };
    });
  }

  /**
   * 获取支持的模型列表
   */
  getSupportedModels() {
    return Object.values(CLAUDE_MODELS);
  }

  /**
   * 获取模型信息
   */
  getModelInfo(modelId) {
    return CLAUDE_MODELS[modelId] || null;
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
export const claudeService = new ClaudeService();
