// 简化版AI服务 - 直接使用原有服务，不依赖ModelFusion
import { globalSettings } from '@/utils/settings';
import { createPrompt, promptTemplates } from '@/utils/promptBuilder';
import { aiLogger } from '@/utils/logger';

/**
 * 简化版AI总结服务
 */
export class SimpleAIService {
  constructor() {
    this.initialized = false;
  }

  /**
   * 初始化服务
   */
  async initialize() {
    try {
      this.initialized = true;
      return true;
    } catch (error) {
      aiLogger.error('简化AI服务初始化失败:', error);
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
      return await this.callAIAPI(text, options);
    } catch (error) {
      aiLogger.error(`${provider}总结失败:`, error);
      throw new Error(`总结失败: ${error.message}`);
    }
  }

  /**
   * 页面级AI分析功能
   * @param {string} content - 要分析的内容
   * @param {string} pageType - 页面类型 (health, behavior, nutrition, expense等)
   * @param {string} taskType - 任务类型 (brief, detailed, analysis等)
   * @param {Object} context - 上下文信息 (宠物信息等)
   * @returns {Promise<string>} 分析结果
   */
  async analyzeForPage(content, pageType, taskType = 'analysis', context = {}) {
    if (!content || !content.trim()) {
      throw new Error('输入内容不能为空');
    }

    try {
      // 使用prompt构建器创建组合prompt
      const finalPrompt = createPrompt.forAnalysis(content, taskType, context);

      // 调用AI API
      return await this.callAIAPIWithPrompt(finalPrompt);
    } catch (error) {
      aiLogger.error(`分析失败:`, error);
      throw new Error(`分析失败: ${error.message}`);
    }
  }

  /**
   * 自定义prompt分析
   * @param {string} content - 内容
   * @param {string} customPrompt - 自定义的第二层prompt
   * @param {Object} options - 选项
   * @returns {Promise<string>} 分析结果
   */
  async analyzeWithCustomPrompt(content, customPrompt, options = {}) {
    if (!content || !content.trim()) {
      throw new Error('输入内容不能为空');
    }

    try {
      // 使用自定义prompt构建器
      const finalPrompt = createPrompt.custom(content, customPrompt, options);

      return await this.callAIAPIWithPrompt(finalPrompt);
    } catch (error) {
      aiLogger.error(`分析失败:`, error);
      throw new Error(`分析失败: ${error.message}`);
    }
  }

  /**
   * 调用AI API（兼容旧版本）
   */
  async callAIAPI(text, options = {}) {
    const cloudConfig = globalSettings.aiConfig.cloud;

    // 如果有自定义template，使用新的prompt构建系统
    if (options.template) {
      const taskPrompt = options.template.replace('{text}', '');
      const finalPrompt = createPrompt.custom(text, taskPrompt, options);
      return await this.callAIAPIWithPrompt(finalPrompt);
    }

    // 否则使用默认的总结prompt
    const finalPrompt = createPrompt.forSummary(text, 'brief', options);
    return await this.callAIAPIWithPrompt(finalPrompt);
  }

  /**
   * 流式调用AI API
   * @param {Array} messages - 消息数组
   * @param {Object} options - 选项
   * @returns {AsyncGenerator} 流式响应生成器
   */
  async *streamChatCompletion(messages, options = {}) {
    const cloudConfig = globalSettings.aiConfig.cloud;
    const provider = cloudConfig.provider;
    const config = cloudConfig[provider];

    if (!config || !config.apiKey) {
      throw new Error(`${provider}配置不完整`);
    }

    // 参数名兼容性处理
    if (options.max_tokens && !options.maxTokens) {
      options.maxTokens = options.max_tokens;
    }

    // 根据提供商调用不同的流式API
    switch (provider) {
      case 'zhipu':
        yield* this.streamZhipu(messages, config, options);
        break;
      case 'tongyi':
        yield* this.streamTongyi(messages, config, options);
        break;
      case 'deepseek':
        yield* this.streamDeepSeek(messages, config, options);
        break;
      case 'volcengine':
        yield* this.streamVolcengine(messages, config, options);
        break;
      default:
        throw new Error(`${provider}暂不支持流式输出`);
    }
  }

  /**
   * 使用完整prompt调用AI API
   * @param {string} finalPrompt - 最终组合的prompt
   * @param {Object} options - 选项
   */
  async callAIAPIWithPrompt(finalPrompt, options = {}) {
    const cloudConfig = globalSettings.aiConfig.cloud;
    const provider = cloudConfig.provider;
    const config = cloudConfig[provider];

    if (!config || !config.apiKey) {
      throw new Error(`${provider}配置不完整，请检查API Key`);
    }

    // 参数名兼容性处理
    if (options.max_tokens && !options.maxTokens) {
      options.maxTokens = options.max_tokens;
    }

    const messages = [
      {
        role: 'user',
        content: finalPrompt
      }
    ];

    // 根据提供商调用不同的API
    switch (provider) {
      case 'openai':
        return await this.callOpenAI(messages, config, options);
      case 'claude':
        return await this.callClaude(messages, config, options);
      case 'zhipu':
        return await this.callZhipu(messages, config, options);
      case 'tongyi':
        return await this.callTongyi(messages, config, options);
      case 'cohere':
        return await this.callCohere(messages, config, options);
      case 'mistral':
        return await this.callMistral(messages, config, options);
      case 'volcengine':
        return await this.callVolcengine(messages, config, options);
      case 'deepseek':
        return await this.callDeepSeek(messages, config, options);
      default:
        throw new Error(`不支持的提供商: ${provider}`);
    }
  }

  /**
   * 调用OpenAI API
   */
  async callOpenAI(messages, config, options) {
    const requestBody = {
      model: config.model || 'gpt-3.5-turbo',
      messages: messages,
      temperature: options.temperature || 0.3,
      max_tokens: options.maxTokens || 1000
    };

    const response = await fetch(`${config.baseUrl || 'https://api.openai.com/v1'}/chat/completions`, {
      method: 'POST',
      headers: {
        'Authorization': `Bearer ${config.apiKey}`,
        'Content-Type': 'application/json'
      },
      body: JSON.stringify(requestBody)
    });

    if (!response.ok) {
      const errorData = await response.json().catch(() => ({}));
      throw new Error(errorData.error?.message || `OpenAI API请求失败: ${response.status}`);
    }

    const data = await response.json();
    return data.choices?.[0]?.message?.content || '总结失败';
  }

  /**
   * 调用Claude API
   */
  async callClaude(messages, config, options) {
    // Claude API的消息格式略有不同
    const claudeMessages = messages.map(msg => ({
      role: msg.role === 'system' ? 'user' : msg.role,
      content: msg.role === 'system' ? `System: ${msg.content}` : msg.content
    }));

    const requestBody = {
      model: config.model || 'claude-3-sonnet-20240229',
      max_tokens: options.maxTokens || 1000,
      temperature: options.temperature || 0.3,
      messages: claudeMessages
    };

    const response = await fetch(`${config.baseUrl || 'https://api.anthropic.com'}/v1/messages`, {
      method: 'POST',
      headers: {
        'x-api-key': config.apiKey,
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
    return data.content?.[0]?.text || '总结失败';
  }

  /**
   * 调用智谱AI API
   */
  async callZhipu(messages, config, options) {
    const requestBody = {
      model: config.model || 'glm-4',
      messages: messages,
      temperature: options.temperature || 0.3,
      max_tokens: options.maxTokens || 1000
    };

    const response = await fetch(`${config.baseUrl || 'https://open.bigmodel.cn/api/paas/v4'}/chat/completions`, {
      method: 'POST',
      headers: {
        'Authorization': `Bearer ${config.apiKey}`,
        'Content-Type': 'application/json'
      },
      body: JSON.stringify(requestBody)
    });

    if (!response.ok) {
      const errorData = await response.json().catch(() => ({}));
      throw new Error(errorData.error?.message || `智谱AI API请求失败: ${response.status}`);
    }

    const data = await response.json();
    return data.choices?.[0]?.message?.content || '总结失败';
  }

  /**
   * 流式调用智谱AI API
   */
  async *streamZhipu(messages, config, options) {
    const requestBody = {
      model: config.model || 'glm-4',
      messages: messages,
      temperature: options.temperature || 0.3,
      max_tokens: options.maxTokens || 2000,
      stream: true
    };

    const response = await fetch(`${config.baseUrl || 'https://open.bigmodel.cn/api/paas/v4'}/chat/completions`, {
      method: 'POST',
      headers: {
        'Authorization': `Bearer ${config.apiKey}`,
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
    let buffer = '';

    try {
      while (true) {
        const { done, value } = await reader.read();
        if (done) break;

        // 累积缓冲区内容
        buffer += decoder.decode(value, { stream: true });

        // 按行分割处理
        const lines = buffer.split('\n');
        // 保留最后一行（可能不完整）
        buffer = lines.pop() || '';

        for (const line of lines) {
          const trimmedLine = line.trim();
          if (trimmedLine.startsWith('data: ')) {
            const data = trimmedLine.slice(6);
            if (data === '[DONE]') return;

            try {
              const parsed = JSON.parse(data);
              const content = parsed.choices?.[0]?.delta?.content;
              if (content) {
                yield content;
              }
            } catch (e) {
              console.warn('解析流式数据失败:', data, e);
            }
          }
        }
      }

      // 处理剩余的缓冲区内容
      if (buffer.trim()) {
        const trimmedLine = buffer.trim();
        if (trimmedLine.startsWith('data: ')) {
          const data = trimmedLine.slice(6);
          if (data !== '[DONE]') {
            try {
              const parsed = JSON.parse(data);
              const content = parsed.choices?.[0]?.delta?.content;
              if (content) {
                yield content;
              }
            } catch (e) {
              console.warn('解析最后的流式数据失败:', data, e);
            }
          }
        }
      }
    } finally {
      reader.releaseLock();
    }
  }

  /**
   * 调用通义千问API (使用OpenAI兼容接口)
   */
  async callTongyi(messages, config, options) {
    const requestBody = {
      model: config.model || 'qwen-turbo',
      messages: messages,
      temperature: options.temperature || 0.3,
      max_tokens: options.maxTokens || 1000
    };

    const response = await fetch(`${config.baseUrl || '/tongyi-proxy/compatible-mode/v1'}/chat/completions`, {
      method: 'POST',
      headers: {
        'Authorization': `Bearer ${config.apiKey}`,
        'Content-Type': 'application/json'
      },
      body: JSON.stringify(requestBody)
    });

    if (!response.ok) {
      const errorData = await response.json().catch(() => ({}));
      throw new Error(errorData.error?.message || `通义千问API请求失败: ${response.status}`);
    }

    const data = await response.json();
    return data.choices?.[0]?.message?.content || '总结失败';
  }

  /**
   * 流式调用通义千问API
   */
  async *streamTongyi(messages, config, options) {
    const requestBody = {
      model: config.model || 'qwen-turbo',
      messages: messages,
      temperature: options.temperature || 0.3,
      max_tokens: options.maxTokens || 2000,
      stream: true
    };

    const response = await fetch(`${config.baseUrl || '/tongyi-proxy/compatible-mode/v1'}/chat/completions`, {
      method: 'POST',
      headers: {
        'Authorization': `Bearer ${config.apiKey}`,
        'Content-Type': 'application/json'
      },
      body: JSON.stringify(requestBody)
    });

    if (!response.ok) {
      const errorData = await response.json().catch(() => ({}));
      throw new Error(errorData.error?.message || `通义千问API请求失败: ${response.status}`);
    }

    const reader = response.body.getReader();
    const decoder = new TextDecoder();
    let buffer = '';

    try {
      while (true) {
        const { done, value } = await reader.read();
        if (done) break;

        // 累积缓冲区内容
        buffer += decoder.decode(value, { stream: true });

        // 按行分割处理
        const lines = buffer.split('\n');
        // 保留最后一行（可能不完整）
        buffer = lines.pop() || '';

        for (const line of lines) {
          const trimmedLine = line.trim();
          if (trimmedLine.startsWith('data: ')) {
            const data = trimmedLine.slice(6);
            if (data === '[DONE]') return;

            try {
              const parsed = JSON.parse(data);
              const content = parsed.choices?.[0]?.delta?.content;
              if (content) {
                yield content;
              }
            } catch (e) {
              console.warn('通义千问解析流式数据失败:', data, e);
            }
          }
        }
      }

      // 处理剩余的缓冲区内容
      if (buffer.trim()) {
        const trimmedLine = buffer.trim();
        if (trimmedLine.startsWith('data: ')) {
          const data = trimmedLine.slice(6);
          if (data !== '[DONE]') {
            try {
              const parsed = JSON.parse(data);
              const content = parsed.choices?.[0]?.delta?.content;
              if (content) {
                yield content;
              }
            } catch (e) {
              console.warn('通义千问解析最后的流式数据失败:', data, e);
            }
          }
        }
      }
    } finally {
      reader.releaseLock();
    }
  }

  /**
   * 调用Cohere API
   */
  async callCohere(messages, config, options) {
    // Cohere使用不同的消息格式
    const prompt = messages.map(msg => msg.content).join('\n');

    const requestBody = {
      model: config.model || 'command',
      prompt: prompt,
      temperature: options.temperature || 0.3,
      max_tokens: options.maxTokens || 1000
    };

    const response = await fetch(`${config.baseUrl || 'https://api.cohere.ai/v1'}/generate`, {
      method: 'POST',
      headers: {
        'Authorization': `Bearer ${config.apiKey}`,
        'Content-Type': 'application/json'
      },
      body: JSON.stringify(requestBody)
    });

    if (!response.ok) {
      const errorData = await response.json().catch(() => ({}));
      throw new Error(errorData.message || `Cohere API请求失败: ${response.status}`);
    }

    const data = await response.json();
    return data.generations?.[0]?.text || '总结失败';
  }

  /**
   * 调用Mistral API
   */
  async callMistral(messages, config, options) {
    const requestBody = {
      model: config.model || 'mistral-large-latest',
      messages: messages,
      temperature: options.temperature || 0.3,
      max_tokens: options.maxTokens || 1000
    };

    const response = await fetch(`${config.baseUrl || 'https://api.mistral.ai/v1'}/chat/completions`, {
      method: 'POST',
      headers: {
        'Authorization': `Bearer ${config.apiKey}`,
        'Content-Type': 'application/json'
      },
      body: JSON.stringify(requestBody)
    });

    if (!response.ok) {
      const errorData = await response.json().catch(() => ({}));
      throw new Error(errorData.message || `Mistral API请求失败: ${response.status}`);
    }

    const data = await response.json();
    return data.choices?.[0]?.message?.content || '总结失败';
  }

  /**
   * 调用火山方舟API - 使用OpenAI兼容接口
   */
  async callVolcengine(messages, config, options) {
    // 火山方舟使用endpoint作为模型标识符
    const model = config.endpoint || config.model;

    if (!model) {
      throw new Error('火山方舟需要配置Endpoint ID作为模型标识符');
    }

    const requestBody = {
      model: model, // 使用endpoint作为model ID
      messages: messages,
      temperature: options.temperature || 0.3,
      max_tokens: options.maxTokens || 1000
    };

    // 使用标准OpenAI兼容头部
    const headers = {
      'Authorization': `Bearer ${config.apiKey}`,
      'Content-Type': 'application/json'
    };

    const response = await fetch(`${config.baseUrl || '/volcengine-proxy/api/v3'}/chat/completions`, {
      method: 'POST',
      headers,
      body: JSON.stringify(requestBody)
    });

    if (!response.ok) {
      const errorData = await response.json().catch(() => ({}));
      throw new Error(errorData.error?.message || `火山方舟API请求失败: ${response.status}`);
    }

    const data = await response.json();
    return data.choices?.[0]?.message?.content || '总结失败';
  }

  /**
   * 流式调用火山方舟API
   */
  async *streamVolcengine(messages, config, options) {
    const model = config.endpoint || config.model;

    if (!model) {
      throw new Error('火山方舟需要配置Endpoint ID作为模型标识符');
    }

    const requestBody = {
      model: model,
      messages: messages,
      temperature: options.temperature || 0.3,
      max_tokens: options.maxTokens || 2000,
      stream: true
    };

    const headers = {
      'Authorization': `Bearer ${config.apiKey}`,
      'Content-Type': 'application/json'
    };

    const response = await fetch(`${config.baseUrl || '/volcengine-proxy/api/v3'}/chat/completions`, {
      method: 'POST',
      headers,
      body: JSON.stringify(requestBody)
    });

    if (!response.ok) {
      const errorData = await response.json().catch(() => ({}));
      throw new Error(errorData.error?.message || `火山方舟API请求失败: ${response.status}`);
    }

    const reader = response.body.getReader();
    const decoder = new TextDecoder();

    try {
      while (true) {
        const { done, value } = await reader.read();
        if (done) break;

        const chunk = decoder.decode(value);
        const lines = chunk.split('\n').filter(line => line.trim());

        for (const line of lines) {
          if (line.startsWith('data: ')) {
            const data = line.slice(6);
            if (data === '[DONE]') return;

            try {
              const parsed = JSON.parse(data);
              const content = parsed.choices?.[0]?.delta?.content;
              if (content) {
                yield content;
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
  }

  /**
   * 调用DeepSeek API
   */
  async callDeepSeek(messages, config, options) {
    const requestBody = {
      model: config.model || 'deepseek-chat',
      messages: messages,
      temperature: options.temperature || 0.3,
      max_tokens: Math.min(options.maxTokens || 1000, 8192) // DeepSeek API限制最大8192
    };

    const response = await fetch(`${config.baseUrl || 'https://api.deepseek.com/v1'}/chat/completions`, {
      method: 'POST',
      headers: {
        'Authorization': `Bearer ${config.apiKey}`,
        'Content-Type': 'application/json'
      },
      body: JSON.stringify(requestBody)
    });

    if (!response.ok) {
      const errorData = await response.json().catch(() => ({}));
      throw new Error(errorData.error?.message || `DeepSeek API请求失败: ${response.status}`);
    }

    const data = await response.json();
    const content = data.choices?.[0]?.message?.content || '总结失败';

    // 如果启用了思考过程显示，解析思考过程
    if (config.showThinking && content.includes('<think>')) {
      return this.parseDeepSeekThinking(content);
    }

    return content;
  }

  /**
   * 流式调用DeepSeek API
   */
  async *streamDeepSeek(messages, config, options) {
    // 根据是否启用思考过程选择模型
    const modelName = config.showThinking ? 'deepseek-reasoner' : (config.model || 'deepseek-chat');

    const requestBody = {
      model: modelName,
      messages: messages,
      max_tokens: Math.min(options.maxTokens || 4000, 8192), // DeepSeek API限制最大8192
      stream: true
    };

    // deepseek-reasoner不支持temperature等参数
    if (modelName !== 'deepseek-reasoner') {
      requestBody.temperature = options.temperature || 0.3;
    }

    const response = await fetch(`${config.baseUrl || 'https://api.deepseek.com/v1'}/chat/completions`, {
      method: 'POST',
      headers: {
        'Authorization': `Bearer ${config.apiKey}`,
        'Content-Type': 'application/json'
      },
      body: JSON.stringify(requestBody)
    });

    if (!response.ok) {
      const errorData = await response.json().catch(() => ({}));
      throw new Error(errorData.error?.message || `DeepSeek API请求失败: ${response.status}`);
    }

    const reader = response.body.getReader();
    const decoder = new TextDecoder();
    let fullContent = '';
    let fullReasoningContent = '';
    let isReasonerModel = modelName === 'deepseek-reasoner';



    try {
      while (true) {
        const { done, value } = await reader.read();
        if (done) {
          break;
        }

        const chunk = decoder.decode(value);
        const lines = chunk.split('\n').filter(line => line.trim());

        for (const line of lines) {
          if (line.startsWith('data: ')) {
            const data = line.slice(6);

            if (data === '[DONE]') {
              // 流式结束

              if (isReasonerModel && fullReasoningContent) {
                // deepseek-reasoner模型：返回结构化的思考过程和最终答案
                yield {
                  type: 'final',
                  content: {
                    type: 'deepseek_reasoning',
                    thinking: fullReasoningContent,
                    answer: fullContent,
                    hasThinking: true
                  }
                };
                return;
              }
              return;
            }

            try {
              const parsed = JSON.parse(data);
              if (parsed.choices && parsed.choices[0] && parsed.choices[0].delta) {
                const delta = parsed.choices[0].delta;

                // 处理推理内容（思考过程）- 仅在deepseek-reasoner模型中存在
                if (delta.reasoning_content) {
                  const reasoningContent = delta.reasoning_content;
                  fullReasoningContent += reasoningContent;

                  // 实时输出思考过程
                  yield {
                    type: 'reasoning',
                    content: reasoningContent,
                    isThinking: true
                  };

                  // 让出控制权，避免阻塞事件循环
                  await new Promise(resolve => setTimeout(resolve, 0));
                }

                // 处理最终回答内容
                if (delta.content) {
                  const content = delta.content;
                  fullContent += content;

                  if (isReasonerModel) {
                    // 推理模型：标记为最终答案
                    yield {
                      type: 'content',
                      content: content,
                      isThinking: false
                    };

                    // 让出控制权，避免阻塞事件循环
                    await new Promise(resolve => setTimeout(resolve, 0));
                  } else {
                    // 普通模型：直接输出
                    yield content;
                  }
                }
              }
            } catch (e) {
              console.warn('解析DeepSeek响应失败:', e, 'Data:', data);
            }
          }
        }
      }
    } finally {
      reader.releaseLock();
    }
  }

  /**
   * 聊天接口 - 兼容chat调用
   * @param {Array} messages - 消息数组
   * @param {Object} options - 选项
   * @returns {Promise<Object>} AI响应
   */
  async chat(messages, options = {}) {
    if (!messages || !Array.isArray(messages) || messages.length === 0) {
      throw new Error('消息数组不能为空');
    }

    const cloudConfig = globalSettings.aiConfig.cloud;
    const provider = cloudConfig.provider;
    const config = cloudConfig[provider];

    if (!config || !config.apiKey) {
      throw new Error(`${provider}配置不完整，请检查API Key`);
    }

    // 根据提供商调用不同的API，并包装成标准格式
    let content;
    switch (provider) {
      case 'openai':
        content = await this.callOpenAI(messages, config, options);
        break;
      case 'claude':
        content = await this.callClaude(messages, config, options);
        break;
      case 'zhipu':
        content = await this.callZhipu(messages, config, options);
        break;
      case 'tongyi':
        content = await this.callTongyi(messages, config, options);
        break;
      case 'cohere':
        content = await this.callCohere(messages, config, options);
        break;
      case 'mistral':
        content = await this.callMistral(messages, config, options);
        break;
      case 'volcengine':
        content = await this.callVolcengine(messages, config, options);
        break;
      case 'deepseek':
        content = await this.callDeepSeek(messages, config, options);
        break;
      default:
        throw new Error(`不支持的AI提供商: ${provider}`);
    }

    // 包装成标准的OpenAI格式响应
    return {
      choices: [
        {
          message: {
            content: content,
            role: 'assistant'
          },
          finish_reason: 'stop',
          index: 0
        }
      ],
      usage: {
        prompt_tokens: 0,
        completion_tokens: 0,
        total_tokens: 0
      },
      model: config.model || provider,
      object: 'chat.completion',
      created: Math.floor(Date.now() / 1000)
    };
  }

  /**
   * 获取当前提供商信息
   */
  getCurrentProviderInfo() {
    const cloudConfig = globalSettings.aiConfig.cloud;
    const provider = cloudConfig.provider;

    return {
      provider,
      isModelFusionSupported: false, // 简化版不使用ModelFusion
      service: '原有服务',
      config: cloudConfig[provider]
    };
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
   * 测试chat方法的响应格式
   */
  async testChatResponseFormat() {
    try {
      // 创建一个模拟的测试响应
      const mockContent = '{"test": "这是一个测试响应", "format": "standard"}';

      // 模拟标准格式响应
      const mockResponse = {
        choices: [
          {
            message: {
              content: mockContent,
              role: 'assistant'
            },
            finish_reason: 'stop',
            index: 0
          }
        ],
        usage: {
          prompt_tokens: 10,
          completion_tokens: 20,
          total_tokens: 30
        },
        model: 'test-model',
        object: 'chat.completion',
        created: Math.floor(Date.now() / 1000)
      };

      // 响应格式测试（静默）

      return mockResponse;
    } catch (error) {
      console.error('响应格式测试失败:', error);
      throw error;
    }
  }

  /**
   * 释放资源
   */
  async dispose() {
    this.initialized = false;
  }

  /**
   * 解析DeepSeek思考过程
   */
  parseDeepSeekThinking(content) {
    try {
      // 查找思考过程标签（保留兼容性，但现在主要使用deepseek-reasoner模型）
      const thinkMatch = content.match(/<think>([\s\S]*?)<\/think>/);
      const thinking = thinkMatch ? thinkMatch[1].trim() : '';

      // 提取最终答案（思考过程标签之外的内容）
      let answer = content;
      if (thinkMatch) {
        answer = content.replace(/<think>[\s\S]*?<\/think>/, '').trim();
      }

      return {
        type: 'deepseek_thinking',
        thinking: thinking,
        answer: answer,
        hasThinking: !!thinking
      };
    } catch (error) {
      console.error('解析DeepSeek思考过程失败:', error);
      return {
        type: 'deepseek_thinking',
        thinking: '',
        answer: content,
        hasThinking: false
      };
    }
  }
}

// 创建单例实例
export const simpleAIService = new SimpleAIService();

// 自动初始化
simpleAIService.initialize();
