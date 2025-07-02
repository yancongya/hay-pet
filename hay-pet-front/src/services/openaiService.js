// OpenAI服务实现
import { AIServiceInterface } from './aiService';
import { globalSettings } from '@/utils/settings';

/**
 * OpenAI模型配置
 */
export const OPENAI_MODELS = {
  'gpt-3.5-turbo': {
    model_id: 'gpt-3.5-turbo',
    description: '快速响应，成本较低',
    cost_per_1k_tokens: 0.002,
    max_tokens: 4096,
    recommended: true
  },
  'gpt-4': {
    model_id: 'gpt-4',
    description: '最高质量分析，成本较高',
    cost_per_1k_tokens: 0.03,
    max_tokens: 8192,
    recommended: false
  },
  'gpt-4-turbo': {
    model_id: 'gpt-4-turbo-preview',
    description: '高质量分析，速度更快',
    cost_per_1k_tokens: 0.01,
    max_tokens: 128000,
    recommended: false
  }
};

/**
 * OpenAI服务类
 */
export class OpenAIService extends AIServiceInterface {
  constructor() {
    super();
    this.apiKey = null;
    this.baseURL = null;
    this.model = 'gpt-3.5-turbo';
    this.isConfigured = false;
  }

  /**
   * 初始化OpenAI服务
   */
  async initialize(config = {}) {
    try {
      // 从全局设置获取配置
      const aiConfig = globalSettings.aiConfig || {};
      
      this.apiKey = config.apiKey || aiConfig.openai_api_key || aiConfig.apiKey;
      this.baseURL = config.baseURL || aiConfig.openai_base_url || 'https://api.openai.com/v1';
      this.model = config.model || aiConfig.openai_model || 'gpt-3.5-turbo';

      if (!this.apiKey) {
        throw new Error('OpenAI API密钥未配置');
      }

      // 验证API密钥
      await this.validateApiKey();
      
      this.isConfigured = true;
      console.log('OpenAI服务初始化成功');
      return true;
    } catch (error) {
      console.error('OpenAI服务初始化失败:', error);
      this.isConfigured = false;
      throw error;
    }
  }

  /**
   * 验证API密钥
   */
  async validateApiKey() {
    try {
      const response = await fetch(`${this.baseURL}/models`, {
        method: 'GET',
        headers: {
          'Authorization': `Bearer ${this.apiKey}`,
          'Content-Type': 'application/json'
        }
      });

      if (!response.ok) {
        if (response.status === 401) {
          throw new Error('API密钥无效');
        } else if (response.status === 429) {
          throw new Error('API调用频率超限');
        } else {
          throw new Error(`API验证失败: ${response.status}`);
        }
      }

      return true;
    } catch (error) {
      if (error.message.includes('fetch')) {
        throw new Error('网络连接失败，请检查网络设置');
      }
      throw error;
    }
  }

  /**
   * 检查服务是否可用
   */
  async isAvailable() {
    try {
      if (!this.isConfigured) {
        // 尝试从设置中获取配置
        const aiConfig = globalSettings.aiConfig || {};
        if (!aiConfig.openai_api_key && !aiConfig.apiKey) {
          return false;
        }
        await this.initialize();
      }
      return this.isConfigured;
    } catch (error) {
      console.warn('OpenAI服务不可用:', error.message);
      return false;
    }
  }

  /**
   * 获取服务名称
   */
  getName() {
    return 'OpenAI GPT';
  }

  /**
   * 获取服务描述
   */
  getDescription() {
    return '高质量AI分析，需要API密钥和网络连接';
  }

  /**
   * 是否为本地服务
   */
  isLocal() {
    return false;
  }

  /**
   * 聊天完成
   */
  async chatCompletion(messages, options = {}) {
    if (!this.isConfigured) {
      await this.initialize();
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
      if (options.response_format) {
        if (options.response_format.type === 'json_object') {
          requestBody.response_format = { type: 'json_object' };
        }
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
        throw new Error(errorData.error?.message || `API请求失败: ${response.status}`);
      }

      const data = await response.json();
      return data;
    } catch (error) {
      console.error('OpenAI聊天完成失败:', error);
      throw new Error(`OpenAI分析失败: ${error.message}`);
    }
  }

  /**
   * 流式聊天完成
   */
  async *streamChatCompletion(messages, options = {}) {
    if (!this.isConfigured) {
      await this.initialize();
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
        throw new Error(errorData.error?.message || `API请求失败: ${response.status}`);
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
              if (data === '[DONE]') {
                return;
              }

              try {
                const parsed = JSON.parse(data);
                yield parsed;
              } catch (error) {
                console.warn('解析流式响应失败:', error);
              }
            }
          }
        }
      } finally {
        reader.releaseLock();
      }
    } catch (error) {
      console.error('OpenAI流式聊天失败:', error);
      throw new Error(`OpenAI流式分析失败: ${error.message}`);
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
    const breedInfo = this.getBreedSpecificInfo(petInfo.species, petInfo.type);
    
    return `你是一个专业的宠物健康分析师和兽医顾问，专门分析宠物体重数据并提供健康建议。

宠物档案信息：
- 名称：${petInfo.name}
- 类型：${petInfo.type}
- 品种：${petInfo.species || '未知品种'}
- 性别：${petInfo.gender || '未知'}
- 年龄：${petInfo.age ? `${petInfo.age.years}岁${petInfo.age.months % 12}个月 (${petInfo.age.stage})` : '未知'}

${breedInfo ? `品种特异性信息：\n${breedInfo}\n` : ''}

请基于以上宠物档案信息和提供的体重数据进行专业分析。你的分析应该：
1. 考虑该品种的标准体重范围和生长模式
2. 结合宠物的年龄阶段特点
3. 识别潜在的健康风险
4. 提供个性化的饮食和运动建议
5. 建议适当的健康检查频率

请以JSON格式返回结构化的分析结果。`;
  }

  /**
   * 生成用户提示词
   */
  generateUserPrompt(analysisData) {
    const { weightData, petInfo } = analysisData;
    
    return `请分析以下体重数据并提供专业建议：

体重记录数据：
${JSON.stringify(weightData, null, 2)}

请返回包含以下字段的JSON分析结果：
{
  "trend": "体重趋势 (increasing/decreasing/stable/fluctuating)",
  "health_score": "健康评分 (0-100的数字)",
  "key_insights": ["关键洞察1", "关键洞察2", "..."],
  "recommendations": ["专业建议1", "专业建议2", "..."],
  "risk_factors": ["风险因素1", "风险因素2", "..."],
  "ideal_weight_range": {
    "min": "最小理想体重(克)",
    "max": "最大理想体重(克)", 
    "unit": "g"
  },
  "next_checkup": "建议下次检查时间",
  "breed_specific_notes": ["品种特异性注意事项1", "品种特异性注意事项2", "..."]
}

请确保分析结果专业、准确，并针对该宠物的具体情况提供个性化建议。`;
  }

  /**
   * 获取品种特异性信息
   */
  getBreedSpecificInfo(species, type) {
    // 这里可以扩展为更详细的品种数据库
    const breedDatabase = {
      '金毛': '大型犬，成年体重通常在25-34kg，容易肥胖，需要充足运动',
      '拉布拉多': '大型犬，成年体重通常在25-36kg，食欲旺盛，需要控制饮食',
      '泰迪': '小型犬，成年体重通常在3-7kg，新陈代谢快，需要少食多餐',
      '比熊': '小型犬，成年体重通常在3-6kg，容易出现关节问题',
      '柯基': '中型犬，成年体重通常在10-14kg，腿短容易发胖，需要控制体重',
      '哈士奇': '大型犬，成年体重通常在20-27kg，运动需求大',
      '边牧': '中大型犬，成年体重通常在14-20kg，智商高，需要精神刺激',
      '英短': '中型猫，成年体重通常在4-8kg，容易肥胖',
      '美短': '中型猫，成年体重通常在3-7kg，活泼好动',
      '布偶': '大型猫，成年体重通常在4-9kg，温顺，运动量较少',
      '暹罗': '中型猫，成年体重通常在3-5kg，活跃，新陈代谢快'
    };

    return breedDatabase[species] || null;
  }

  /**
   * 获取估算成本
   */
  getEstimatedCost(messages, options = {}) {
    const model = options.model || this.model;
    const modelConfig = OPENAI_MODELS[model];
    
    if (!modelConfig) {
      return null;
    }

    // 简单估算token数量（实际应该更精确）
    const totalText = messages.map(m => m.content).join(' ');
    const estimatedTokens = Math.ceil(totalText.length / 4); // 粗略估算
    
    return {
      estimatedTokens,
      estimatedCost: (estimatedTokens / 1000) * modelConfig.cost_per_1k_tokens,
      currency: 'USD'
    };
  }

  /**
   * 释放资源
   */
  async dispose() {
    this.isConfigured = false;
    this.apiKey = null;
    console.log('OpenAI服务资源已释放');
  }
}

export default OpenAIService;
