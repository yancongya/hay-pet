// Prompt构建工具类
import { globalSettings } from '@/utils/settings';

/**
 * Prompt构建器类
 * 负责组合系统级prompt和页面级prompt
 */
export class PromptBuilder {
  constructor() {
    this.systemPrompt = '';
    this.taskPrompt = '';
    this.contextPrompt = '';
  }

  /**
   * 设置系统级prompt（第一层）
   * @param {string} systemPrompt - 系统级基础prompt
   * @returns {PromptBuilder} 链式调用
   */
  setSystemPrompt(systemPrompt) {
    this.systemPrompt = systemPrompt || this.getDefaultSystemPrompt();
    return this;
  }

  /**
   * 设置任务级prompt（第二层）
   * @param {string} taskPrompt - 页面级具体任务prompt
   * @returns {PromptBuilder} 链式调用
   */
  setTaskPrompt(taskPrompt) {
    this.taskPrompt = taskPrompt || '';
    return this;
  }

  /**
   * 设置上下文prompt（可选的第三层）
   * @param {string} contextPrompt - 上下文相关的prompt
   * @returns {PromptBuilder} 链式调用
   */
  setContextPrompt(contextPrompt) {
    this.contextPrompt = contextPrompt || '';
    return this;
  }

  /**
   * 构建最终的prompt
   * @param {string} content - 要处理的内容
   * @param {Object} options - 构建选项
   * @returns {string} 最终的prompt
   */
  build(content, options = {}) {
    const parts = [];

    // 第一层：系统级prompt
    if (this.systemPrompt) {
      parts.push(this.systemPrompt);
    }

    // 第二层：任务级prompt
    if (this.taskPrompt) {
      parts.push(this.taskPrompt);
    }

    // 第三层：上下文prompt（可选）
    if (this.contextPrompt) {
      parts.push(this.contextPrompt);
    }

    // 添加内容分隔符
    if (content) {
      parts.push('\n--- 需要处理的内容 ---');
      parts.push(content);
    }

    // 添加输出要求（可选）
    if (options.outputFormat) {
      parts.push(`\n--- 输出要求 ---`);
      parts.push(options.outputFormat);
    }

    return parts.join('\n\n');
  }

  /**
   * 获取默认系统prompt
   */
  getDefaultSystemPrompt() {
    const cloudConfig = globalSettings.aiConfig?.cloud;
    return cloudConfig?.systemPrompt || '你是一位专业的AI分析师，具备丰富的数据分析和咨询经验。请基于提供的信息进行准确、实用的分析，并使用Markdown格式输出。';
  }

  /**
   * 获取默认总结prompt
   */
  getDefaultSummaryPrompt() {
    const cloudConfig = globalSettings.aiConfig?.cloud;
    return cloudConfig?.summaryPrompt || '请对以下内容进行专业分析和总结，使用Markdown格式输出，重点突出关键信息和实用建议。';
  }

  /**
   * 重置所有prompt
   */
  reset() {
    this.systemPrompt = '';
    this.taskPrompt = '';
    this.contextPrompt = '';
    return this;
  }
}

/**
 * Prompt模板管理器
 */
export class PromptTemplateManager {
  /**
   * 获取预设的prompt模板
   * @param {string} templateKey - 模板键名
   * @returns {string} prompt模板
   */
  static getTemplate(templateKey) {
    const cloudConfig = globalSettings.aiConfig?.cloud;
    const templates = cloudConfig?.promptTemplates || {};
    
    return templates[templateKey] || this.getDefaultTemplates()[templateKey] || '';
  }

  /**
   * 获取所有可用的模板
   * @returns {Object} 模板对象
   */
  static getAllTemplates() {
    const cloudConfig = globalSettings.aiConfig?.cloud;
    const userTemplates = cloudConfig?.promptTemplates || {};
    const defaultTemplates = this.getDefaultTemplates();
    
    return { ...defaultTemplates, ...userTemplates };
  }

  /**
   * 获取默认模板
   */
  static getDefaultTemplates() {
    return {
      brief: '请用简洁的Markdown格式总结核心要点，突出最重要的信息',
      detailed: '请提供详细的Markdown格式分析报告，包含表格、背景信息、关键发现、具体建议和注意事项',
      bullet: '请用Markdown格式的清晰要点列表总结，每个要点简洁明了且具有实用价值',
      analysis: '请进行深入的专业分析，使用Markdown格式输出，包含趋势分析、见解和预测性建议',
      health: '请从宠物健康角度进行专业分析，使用Markdown格式，包含健康评估、风险提醒、预防措施和改善建议',
      behavior: '请从宠物行为学角度分析，使用Markdown格式，包含行为模式分析、心理状态评估、训练建议和行为改善计划',
      nutrition: '请从宠物营养学角度分析，使用Markdown格式，包含营养配比建议、摄入量建议、食谱推荐和饮食注意事项'
    };
  }

  /**
   * 根据页面类型获取推荐的模板
   * @param {string} pageType - 页面类型
   * @returns {Array} 推荐的模板列表
   */
  static getRecommendedTemplates(pageType) {
    const recommendations = {
      'health': ['health', 'analysis', 'detailed'],
      'behavior': ['behavior', 'analysis', 'detailed'],
      'nutrition': ['nutrition', 'analysis', 'detailed'],
      'expense': ['analysis', 'detailed', 'brief'],
      'timeline': ['brief', 'bullet', 'analysis'],
      'general': ['brief', 'detailed', 'analysis']
    };

    return recommendations[pageType] || recommendations['general'];
  }
}

/**
 * 快速构建器函数
 */
export const createPrompt = {
  /**
   * 创建总结prompt
   * @param {string} content - 内容
   * @param {string} taskType - 任务类型
   * @param {Object} options - 选项
   */
  forSummary(content, taskType = 'brief', options = {}) {
    const builder = new PromptBuilder();
    const systemPrompt = builder.getDefaultSystemPrompt();
    const taskPrompt = PromptTemplateManager.getTemplate(taskType);
    
    return builder
      .setSystemPrompt(systemPrompt)
      .setTaskPrompt(taskPrompt)
      .build(content, options);
  },

  /**
   * 创建分析prompt
   * @param {string} content - 内容
   * @param {string} analysisType - 分析类型
   * @param {Object} context - 上下文信息
   */
  forAnalysis(content, analysisType = 'analysis', context = {}) {
    const builder = new PromptBuilder();
    const systemPrompt = builder.getDefaultSystemPrompt();
    const taskPrompt = PromptTemplateManager.getTemplate(analysisType);
    
    let contextPrompt = '';
    if (context.petInfo) {
      contextPrompt = `宠物信息：${JSON.stringify(context.petInfo, null, 2)}`;
    }
    
    return builder
      .setSystemPrompt(systemPrompt)
      .setTaskPrompt(taskPrompt)
      .setContextPrompt(contextPrompt)
      .build(content);
  },

  /**
   * 创建自定义prompt
   * @param {string} content - 内容
   * @param {string} customTask - 自定义任务prompt
   * @param {Object} options - 选项
   */
  custom(content, customTask, options = {}) {
    const builder = new PromptBuilder();
    const systemPrompt = options.systemPrompt || builder.getDefaultSystemPrompt();
    
    return builder
      .setSystemPrompt(systemPrompt)
      .setTaskPrompt(customTask)
      .setContextPrompt(options.context)
      .build(content, options);
  }
};

/**
 * 导出单例实例
 */
export const promptBuilder = new PromptBuilder();
export const promptTemplates = PromptTemplateManager;
