// AI服务抽象层 - 支持多种AI后端
import { globalSettings } from '@/utils/settings';

/**
 * AI服务提供商枚举
 */
export const AI_PROVIDERS = {
  WEBLLM: 'webllm',
  OPENAI: 'openai',
  ZHIPU: 'zhipu',
  TONGYI: 'tongyi',
  CLAUDE: 'claude',
  DEEPSEEK: 'deepseek',
  VOLCENGINE: 'volcengine'
};

/**
 * AI服务接口
 */
export class AIServiceInterface {
  constructor() {
    if (this.constructor === AIServiceInterface) {
      throw new Error('AIServiceInterface是抽象类，不能直接实例化');
    }
  }

  /**
   * 初始化AI服务
   * @param {Object} config - 配置参数
   */
  async initialize(config = {}) {
    throw new Error('initialize方法必须被实现');
  }

  /**
   * 检查服务是否可用
   * @returns {Promise<boolean>}
   */
  async isAvailable() {
    throw new Error('isAvailable方法必须被实现');
  }

  /**
   * 生成聊天完成
   * @param {Array} messages - 消息数组
   * @param {Object} options - 选项
   * @returns {Promise<Object>}
   */
  async chatCompletion(messages, options = {}) {
    throw new Error('chatCompletion方法必须被实现');
  }

  /**
   * 流式聊天完成
   * @param {Array} messages - 消息数组
   * @param {Object} options - 选项
   * @returns {AsyncGenerator}
   */
  async *streamChatCompletion(messages, options = {}) {
    throw new Error('streamChatCompletion方法必须被实现');
  }

  /**
   * 释放资源
   */
  async dispose() {
    // 默认实现，子类可以重写
  }
}

/**
 * AI服务工厂
 */
export class AIServiceFactory {
  static instances = new Map();

  /**
   * 创建AI服务实例
   * @param {string} provider - 提供商
   * @param {Object} config - 配置
   * @returns {Promise<AIServiceInterface>}
   */
  static async createService(provider, config = {}) {
    // 检查是否已有实例
    if (this.instances.has(provider)) {
      const instance = this.instances.get(provider);
      if (await instance.isAvailable()) {
        return instance;
      } else {
        // 实例不可用，移除并重新创建
        this.instances.delete(provider);
      }
    }

    let service;
    switch (provider) {
      case AI_PROVIDERS.WEBLLM:
        const { WebLLMService } = await import('./webllmService.js');
        service = new WebLLMService();
        break;
      case AI_PROVIDERS.OPENAI:
        const { OpenAIService } = await import('./openaiService.js');
        service = new OpenAIService();
        break;
      case AI_PROVIDERS.ZHIPU:
        const { ZhipuService } = await import('./zhipuService.js');
        service = new ZhipuService();
        break;
      case AI_PROVIDERS.TONGYI:
        const { TongyiService } = await import('./tongyiService.js');
        service = new TongyiService();
        break;
      case AI_PROVIDERS.CLAUDE:
        const { ClaudeService } = await import('./claudeService.js');
        service = new ClaudeService();
        break;
      case AI_PROVIDERS.DEEPSEEK:
        const { DeepSeekService } = await import('./deepseekService.js');
        service = new DeepSeekService();
        break;
      case AI_PROVIDERS.VOLCENGINE:
        const { VolcengineService } = await import('./volcengineService.js');
        service = new VolcengineService();
        break;
      default:
        throw new Error(`不支持的AI提供商: ${provider}`);
    }

    await service.initialize(config);
    this.instances.set(provider, service);
    return service;
  }

  /**
   * 获取当前配置的AI服务
   * @returns {Promise<AIServiceInterface>}
   */
  static async getCurrentService() {
    const aiConfig = globalSettings.aiConfig || {};
    const mode = aiConfig.mode || 'webllm';
    const provider = mode === 'webllm' ? AI_PROVIDERS.WEBLLM : AI_PROVIDERS.OPENAI;

    return await this.createService(provider, aiConfig);
  }

  /**
   * 释放所有服务实例
   */
  static async disposeAll() {
    for (const [provider, service] of this.instances) {
      try {
        await service.dispose();
      } catch (error) {
        console.error(`释放${provider}服务失败:`, error);
      }
    }
    this.instances.clear();
  }
}

/**
 * 统一的AI分析接口
 */
export class AIAnalysisService {
  constructor() {
    this.currentService = null;
  }

  /**
   * 初始化AI分析服务
   */
  async initialize() {
    try {
      this.currentService = await AIServiceFactory.getCurrentService();
      return true;
    } catch (error) {
      console.error('AI分析服务初始化失败:', error);
      return false;
    }
  }

  /**
   * 检查AI服务是否可用
   */
  async isReady() {
    if (!this.currentService) {
      await this.initialize();
    }
    return this.currentService && await this.currentService.isAvailable();
  }

  /**
   * 分析宠物体重数据
   * @param {Object} petInfo - 宠物信息
   * @param {Array} weightRecords - 体重记录
   * @param {Object} options - 分析选项
   * @returns {Promise<Object>}
   */
  async analyzeWeightData(petInfo, weightRecords, options = {}) {
    if (!await this.isReady()) {
      throw new Error('AI服务未就绪');
    }

    // 生成个性化分析提示
    const prompt = this.generateWeightAnalysisPrompt(petInfo, weightRecords, options);
    
    const messages = [
      {
        role: 'system',
        content: prompt.systemPrompt
      },
      {
        role: 'user',
        content: prompt.userPrompt
      }
    ];

    const analysisOptions = {
      temperature: 0.3, // 降低随机性
      response_format: { 
        type: "json_object",
        schema: this.getAnalysisSchema()
      },
      ...options
    };

    return await this.currentService.chatCompletion(messages, analysisOptions);
  }

  /**
   * 流式分析宠物体重数据
   * @param {Object} petInfo - 宠物信息
   * @param {Array} weightRecords - 体重记录
   * @param {Object} options - 分析选项
   * @returns {AsyncGenerator}
   */
  async *streamAnalyzeWeightData(petInfo, weightRecords, options = {}) {
    if (!await this.isReady()) {
      throw new Error('AI服务未就绪');
    }

    const prompt = this.generateWeightAnalysisPrompt(petInfo, weightRecords, options);
    
    const messages = [
      {
        role: 'system',
        content: prompt.systemPrompt
      },
      {
        role: 'user',
        content: prompt.userPrompt
      }
    ];

    const analysisOptions = {
      temperature: 0.3,
      stream: true,
      ...options
    };

    yield* this.currentService.streamChatCompletion(messages, analysisOptions);
  }

  /**
   * 生成体重分析提示词
   * @param {Object} petInfo - 宠物信息
   * @param {Array} weightRecords - 体重记录
   * @param {Object} options - 选项
   * @returns {Object}
   */
  generateWeightAnalysisPrompt(petInfo, weightRecords, options = {}) {
    const systemPrompt = `你是一位经验丰富的宠物健康分析师和兽医顾问，专门从事宠物体重管理和营养健康评估。

宠物档案：
- 名称：${petInfo.name}
- 类型：${petInfo.type}
- 品种：${petInfo.species || '未知'}
- 性别：${petInfo.gender || '未知'}
- 年龄：${petInfo.age ? `${petInfo.age.years}岁${petInfo.age.months % 12}个月` : '未知'}

请基于该宠物的具体情况和提供的体重数据进行专业分析，返回结构化的JSON格式结果。分析应当科学准确、实用可行，并考虑宠物的品种特征和生命阶段。`;

    const userPrompt = `请对以下体重记录数据进行全面的健康分析：

${JSON.stringify(weightRecords, null, 2)}

请返回包含以下字段的详细JSON分析结果：
- trend: 体重变化趋势 (increasing/decreasing/stable/fluctuating)
- health_score: 综合健康评分 (0-100分，考虑体重状况、变化趋势等因素)
- key_insights: 关键发现和洞察 (数组，每项包含重要的分析结论)
- recommendations: 专业建议 (数组，包含饮食、运动、生活方式等具体建议)
- risk_factors: 健康风险因素 (数组，识别潜在的健康问题)
- ideal_weight_range: 理想体重范围 {min, max, unit} (基于品种和年龄)
- next_checkup: 建议下次体重检查时间 (考虑当前状况确定频率)
- breed_specific_notes: 品种特异性注意事项 (数组，针对该品种的特殊建议)`;

    return { systemPrompt, userPrompt };
  }

  /**
   * 获取分析结果的JSON Schema
   * @returns {Object}
   */
  getAnalysisSchema() {
    return {
      type: "object",
      properties: {
        trend: {
          type: "string",
          enum: ["increasing", "decreasing", "stable", "fluctuating"],
          description: "体重趋势"
        },
        health_score: {
          type: "number",
          minimum: 0,
          maximum: 100,
          description: "健康评分(0-100)"
        },
        key_insights: {
          type: "array",
          items: { type: "string" },
          description: "关键洞察"
        },
        recommendations: {
          type: "array",
          items: { type: "string" },
          description: "专业建议"
        },
        risk_factors: {
          type: "array",
          items: { type: "string" },
          description: "风险因素"
        },
        ideal_weight_range: {
          type: "object",
          properties: {
            min: { type: "number" },
            max: { type: "number" },
            unit: { type: "string" }
          },
          description: "理想体重范围"
        },
        next_checkup: {
          type: "string",
          description: "建议下次检查时间"
        },
        breed_specific_notes: {
          type: "array",
          items: { type: "string" },
          description: "品种特异性注意事项"
        }
      },
      required: ["trend", "health_score", "key_insights", "recommendations"]
    };
  }

  /**
   * 切换AI服务提供商
   * @param {string} provider - 新的提供商
   */
  async switchProvider(provider) {
    try {
      this.currentService = await AIServiceFactory.createService(provider);
      return true;
    } catch (error) {
      console.error('切换AI服务提供商失败:', error);
      return false;
    }
  }

  /**
   * 释放资源
   */
  async dispose() {
    if (this.currentService) {
      await this.currentService.dispose();
      this.currentService = null;
    }
  }
}

// 导出单例实例
export const aiAnalysisService = new AIAnalysisService();
