// 宠物分析提示词生成器 - 个性化AI分析
import { globalSettings, convertWeight } from './settings';
import { optimizeWeightDataForAI } from './weightDataOptimizer';
import { optimizeExpenseDataForAI } from './expenseDataOptimizer';

/**
 * 品种特异性健康标准数据库
 */
export const BREED_HEALTH_STANDARDS = {
  // 大型犬品种
  '金毛': {
    type: 'dog',
    size: 'large',
    idealWeight: { min: 25000, max: 34000 }, // 克
    lifeStages: {
      puppy: { months: [0, 18], weightGrowthRate: 'rapid' },
      adult: { months: [18, 84], weightGrowthRate: 'stable' },
      senior: { months: [84, 180], weightGrowthRate: 'declining' }
    },
    healthConcerns: ['髋关节发育不良', '肥胖倾向', '心脏病'],
    exerciseNeeds: 'high',
    feedingNotes: '容易过食，需要控制饮食量'
  },
  
  '拉布拉多': {
    type: 'dog',
    size: 'large',
    idealWeight: { min: 25000, max: 36000 },
    lifeStages: {
      puppy: { months: [0, 18], weightGrowthRate: 'rapid' },
      adult: { months: [18, 84], weightGrowthRate: 'stable' },
      senior: { months: [84, 168], weightGrowthRate: 'declining' }
    },
    healthConcerns: ['肥胖', '关节问题', '眼部疾病'],
    exerciseNeeds: 'high',
    feedingNotes: '食欲旺盛，容易肥胖，需要严格控制饮食'
  },

  // 中型犬品种
  '柯基': {
    type: 'dog',
    size: 'medium',
    idealWeight: { min: 10000, max: 14000 },
    lifeStages: {
      puppy: { months: [0, 12], weightGrowthRate: 'rapid' },
      adult: { months: [12, 96], weightGrowthRate: 'stable' },
      senior: { months: [96, 180], weightGrowthRate: 'declining' }
    },
    healthConcerns: ['椎间盘疾病', '肥胖', '髋关节发育不良'],
    exerciseNeeds: 'medium',
    feedingNotes: '腿短身长，容易发胖，需要控制体重保护脊椎'
  },

  '边牧': {
    type: 'dog',
    size: 'medium-large',
    idealWeight: { min: 14000, max: 20000 },
    lifeStages: {
      puppy: { months: [0, 15], weightGrowthRate: 'rapid' },
      adult: { months: [15, 84], weightGrowthRate: 'stable' },
      senior: { months: [84, 168], weightGrowthRate: 'declining' }
    },
    healthConcerns: ['髋关节发育不良', '眼部疾病', '癫痫'],
    exerciseNeeds: 'very_high',
    feedingNotes: '高智商高运动量，需要充足的精神和体力刺激'
  },

  // 小型犬品种
  '泰迪': {
    type: 'dog',
    size: 'small',
    idealWeight: { min: 3000, max: 7000 },
    lifeStages: {
      puppy: { months: [0, 12], weightGrowthRate: 'rapid' },
      adult: { months: [12, 96], weightGrowthRate: 'stable' },
      senior: { months: [96, 192], weightGrowthRate: 'declining' }
    },
    healthConcerns: ['髌骨脱位', '牙齿问题', '低血糖'],
    exerciseNeeds: 'medium',
    feedingNotes: '新陈代谢快，需要少食多餐，注意血糖稳定'
  },

  '比熊': {
    type: 'dog',
    size: 'small',
    idealWeight: { min: 3000, max: 6000 },
    lifeStages: {
      puppy: { months: [0, 12], weightGrowthRate: 'rapid' },
      adult: { months: [12, 96], weightGrowthRate: 'stable' },
      senior: { months: [96, 180], weightGrowthRate: 'declining' }
    },
    healthConcerns: ['髌骨脱位', '白内障', '皮肤过敏'],
    exerciseNeeds: 'medium',
    feedingNotes: '容易出现关节问题，需要控制体重'
  },

  // 猫咪品种
  '英短': {
    type: 'cat',
    size: 'medium',
    idealWeight: { min: 4000, max: 8000 },
    lifeStages: {
      kitten: { months: [0, 12], weightGrowthRate: 'rapid' },
      adult: { months: [12, 84], weightGrowthRate: 'stable' },
      senior: { months: [84, 180], weightGrowthRate: 'declining' }
    },
    healthConcerns: ['肥胖', '心脏病', '多囊肾'],
    exerciseNeeds: 'low',
    feedingNotes: '容易肥胖，需要控制饮食，鼓励运动'
  },

  '美短': {
    type: 'cat',
    size: 'medium',
    idealWeight: { min: 3000, max: 7000 },
    lifeStages: {
      kitten: { months: [0, 12], weightGrowthRate: 'rapid' },
      adult: { months: [12, 84], weightGrowthRate: 'stable' },
      senior: { months: [84, 192], weightGrowthRate: 'declining' }
    },
    healthConcerns: ['心脏病', '髋关节发育不良'],
    exerciseNeeds: 'medium',
    feedingNotes: '活泼好动，新陈代谢较快'
  },

  '布偶': {
    type: 'cat',
    size: 'large',
    idealWeight: { min: 4000, max: 9000 },
    lifeStages: {
      kitten: { months: [0, 18], weightGrowthRate: 'slow' }, // 布偶猫成熟较慢
      adult: { months: [18, 84], weightGrowthRate: 'stable' },
      senior: { months: [84, 180], weightGrowthRate: 'declining' }
    },
    healthConcerns: ['肥厚性心肌病', '多囊肾', '肥胖'],
    exerciseNeeds: 'low',
    feedingNotes: '温顺，运动量少，容易肥胖，需要鼓励活动'
  }
};

/**
 * 宠物分析提示词生成器
 */
export class PetAnalysisPromptGenerator {

  /**
   * 自动生成宠物档案系统prompt（第一层prompt）
   * 替代用户手动编辑的systemPrompt
   * @param {Object} petInfo - 宠物基础信息
   * @returns {String} 生成的系统prompt
   */
  static generatePetProfileSystemPrompt(petInfo) {
    if (!petInfo) {
      return '你是专业的宠物健康分析师。请分析体重数据并提供健康建议。';
    }

    // 获取品种特异性信息
    const breedStandard = this.getBreedStandard(petInfo.species || petInfo.type);
    const ageInfo = this.calculateDetailedAge(petInfo.birth_date);

    // 构建宠物档案信息
    const petProfile = this.buildPetProfileText(petInfo, breedStandard, ageInfo);

    return `你是专业的宠物健康分析师。

宠物档案：
${petProfile}

请根据这只宠物的具体情况分析体重数据，提供专业的健康评估和建议。`;
  }

  /**
   * 构建宠物档案文本
   */
  static buildPetProfileText(petInfo, breedStandard, ageInfo) {
    let profileText = `- 姓名：${petInfo.name || '未知'}`;

    // 添加种类信息
    if (petInfo.type) {
      profileText += `\n- 种类：${petInfo.type}`;
    }

    // 添加品种信息
    if (petInfo.species) {
      profileText += `\n- 品种：${petInfo.species}`;
    }

    if (petInfo.gender) {
      const genderMap = {
        'male': '雄性',
        'female': '雌性',
        'unknown': '未知'
      };
      profileText += `\n- 性别：${genderMap[petInfo.gender] || petInfo.gender}`;
    }

    // 添加饲养时长信息
    if (petInfo.contract_date) {
      const contractInfo = this.calculateDetailedAge(petInfo.contract_date);
      if (contractInfo) {
        profileText += `\n- 饲养时长：${contractInfo.years}年${contractInfo.months % 12}个月`;
      }
    }

    return profileText;
  }

  /**
   * 获取生命阶段文本
   */
  static getLifeStageText(stage) {
    const stageMap = {
      'young': '幼体期',
      'adult': '成年期',
      'senior': '老年期'
    };
    return stageMap[stage] || '未知阶段';
  }

  /**
   * 获取运动需求文本
   */
  static getExerciseNeedsText(needs) {
    const needsMap = {
      'low': '低运动需求',
      'moderate': '中等运动需求',
      'high': '高运动需求'
    };
    return needsMap[needs] || needs;
  }

  /**
   * 格式化体重用于prompt显示
   */
  static formatWeightForPrompt(weightInGrams) {
    const unit = globalSettings.weightUnit || 'kg';
    const convertedWeight = convertWeight(weightInGrams, 'g', unit);

    if (unit === 'kg') {
      return `${convertedWeight.toFixed(1)}kg`;
    } else if (unit === 'g') {
      return `${Math.round(convertedWeight)}g`;
    } else if (unit === 'lb') {
      return `${convertedWeight.toFixed(1)}lb`;
    }
    return `${convertedWeight}${unit}`;
  }

  /**
   * 生成体重分析的完整prompt（双prompt系统）
   * @param {Object} petInfo - 宠物信息
   * @param {Array} weightRecords - 体重记录
   * @param {Object} options - 分析选项
   * @returns {Object} 包含systemPrompt和userPrompt的对象
   */
  static async generateWeightAnalysisPrompts(petInfo, weightRecords, options = {}) {
    // 第一层prompt：宠物档案系统prompt
    const systemPrompt = this.generatePetProfileSystemPrompt(petInfo);

    let optimizedResult;

    if (options.useFullData) {
      // 使用完整数据，但需要进行格式化处理
      const { WeightDataOptimizer } = await import('./weightDataOptimizer');
      const formattedData = WeightDataOptimizer.simplifyDataFormat(weightRecords);

      optimizedResult = {
        optimizedData: formattedData,
        statistics: null,
        metadata: {
          originalCount: weightRecords.length,
          optimizedCount: formattedData.length,
          compressionRatio: 1.0,
          optimizationApplied: {
            timeFilter: false,
            sampling: false,
            formatSimplification: true // 仍然需要格式化
          }
        }
      };
    } else {
      // 优化体重数据
      optimizedResult = optimizeWeightDataForAI(weightRecords, {
        maxRecords: options.maxRecords || 50,
        timeRangeMonths: options.timeRangeMonths || 6,
        includeStatistics: true,
        smartSampling: options.smartSampling !== false
      });
    }

    // 第二层prompt：体重数据分析请求
    const userPrompt = this.generateWeightAnalysisUserPrompt(
      optimizedResult.optimizedData,
      optimizedResult.statistics,
      optimizedResult.metadata,
      options
    );

    return {
      systemPrompt,
      userPrompt,
      metadata: {
        dataOptimization: optimizedResult.metadata,
        tokenEstimate: optimizedResult.metadata.optimizedCount * 10, // 粗略估算
        useFullData: options.useFullData || false
      }
    };
  }

  /**
   * 生成体重分析的用户prompt
   */
  static generateWeightAnalysisUserPrompt(optimizedData, statistics, metadata, options) {
    // 为小模型简化数据格式，避免复杂的JSON
    let prompt = `体重记录数据：\n`;

    // 根据是否使用完整数据决定显示方式
    if (optimizedData && optimizedData.length > 0) {
      let recordsToShow;

      if (options.useFullData) {
        // 使用完整数据时，显示所有记录
        recordsToShow = optimizedData;
        prompt += `（完整数据 - 共${optimizedData.length}条记录）\n`;
      } else {
        // 智能筛选模式时，显示所有筛选后的数据
        recordsToShow = optimizedData;
        prompt += `（智能筛选数据 - 共${optimizedData.length}条记录）\n`;
      }

      recordsToShow.forEach(record => {
        const weight = record.weight || record.weight_value || record.value;
        // 从全局设置获取单位，优化后的数据已经转换为正确单位
        const unit = globalSettings.weightUnit || 'kg';
        const notes = record.notes ? ` (${record.notes})` : '';
        prompt += `${record.date}: ${weight}${unit}${notes}\n`;
      });
    }



    prompt += `

请分析以上体重数据，提供健康评估报告。包括：体重趋势、健康状况、饮食建议、运动建议、注意事项。

请用简单易懂的语言直接开始分析：`;

    return prompt;
  }

  /**
   * 获取趋势文本描述
   */
  static getTrendText(trend) {
    const trendMap = {
      'increasing': '上升趋势',
      'decreasing': '下降趋势',
      'stable': '稳定',
      'insufficient_data': '数据不足'
    };
    return trendMap[trend] || trend;
  }
  /**
   * 生成体重分析提示词
   * @param {Object} petInfo - 宠物信息
   * @param {Array} weightRecords - 体重记录
   * @param {Object} options - 选项
   * @returns {Object} 包含systemPrompt和userPrompt的对象
   */
  static generateWeightAnalysisPrompt(petInfo, weightRecords, options = {}) {
    const breedStandard = this.getBreedStandard(petInfo.species, petInfo.type);
    const ageInfo = this.calculateDetailedAge(petInfo.birth_date);
    const weightStats = this.calculateWeightStatistics(weightRecords);
    
    const systemPrompt = this.generateSystemPrompt(petInfo, breedStandard, ageInfo);
    const userPrompt = this.generateUserPrompt(petInfo, weightRecords, weightStats, breedStandard, options);
    
    return { systemPrompt, userPrompt };
  }

  /**
   * 获取品种标准
   */
  static getBreedStandard(species, type) {
    return BREED_HEALTH_STANDARDS[species] || this.getGenericStandard(type);
  }

  /**
   * 获取通用标准（当没有特定品种数据时）
   */
  static getGenericStandard(type) {
    const genericStandards = {
      '狗': {
        type: 'dog',
        size: 'medium',
        idealWeight: { min: 10000, max: 25000 },
        healthConcerns: ['肥胖', '关节问题'],
        exerciseNeeds: 'medium',
        feedingNotes: '根据体型和活动量调整饮食'
      },
      '猫': {
        type: 'cat',
        size: 'medium',
        idealWeight: { min: 3000, max: 6000 },
        healthConcerns: ['肥胖', '泌尿系统疾病'],
        exerciseNeeds: 'medium',
        feedingNotes: '控制饮食，鼓励运动'
      }
    };
    
    return genericStandards[type] || genericStandards['狗'];
  }

  /**
   * 计算详细年龄信息
   */
  static calculateDetailedAge(birthDate) {
    if (!birthDate) return null;
    
    const birth = new Date(birthDate);
    const now = new Date();
    const ageInMonths = (now.getFullYear() - birth.getFullYear()) * 12 + 
                       (now.getMonth() - birth.getMonth());
    
    return {
      months: ageInMonths,
      years: Math.floor(ageInMonths / 12),
      stage: this.getLifeStage(ageInMonths),
      isYoung: ageInMonths < 12,
      isAdult: ageInMonths >= 12 && ageInMonths < 84,
      isSenior: ageInMonths >= 84
    };
  }

  /**
   * 获取生命阶段
   */
  static getLifeStage(ageInMonths) {
    if (ageInMonths < 12) return 'young';
    if (ageInMonths < 84) return 'adult';
    return 'senior';
  }

  /**
   * 计算体重统计信息
   */
  static calculateWeightStatistics(records) {
    if (!records || records.length === 0) return null;

    const weights = records.map(r => r.weight).filter(w => w > 0);
    const sortedRecords = [...records].sort((a, b) => new Date(a.date) - new Date(b.date));
    
    const currentWeight = sortedRecords[sortedRecords.length - 1]?.weight;
    const previousWeight = sortedRecords[sortedRecords.length - 2]?.weight;
    const firstWeight = sortedRecords[0]?.weight;
    
    // 计算趋势
    const recentWeights = sortedRecords.slice(-5).map(r => r.weight);
    const trend = this.calculateTrend(recentWeights);
    
    return {
      recordCount: records.length,
      currentWeight,
      previousWeight,
      firstWeight,
      weightChange: currentWeight && previousWeight ? currentWeight - previousWeight : 0,
      totalWeightChange: currentWeight && firstWeight ? currentWeight - firstWeight : 0,
      averageWeight: weights.reduce((sum, w) => sum + w, 0) / weights.length,
      minWeight: Math.min(...weights),
      maxWeight: Math.max(...weights),
      trend,
      dateRange: {
        start: sortedRecords[0]?.date,
        end: sortedRecords[sortedRecords.length - 1]?.date,
        durationDays: Math.ceil((new Date(sortedRecords[sortedRecords.length - 1]?.date) - 
                                new Date(sortedRecords[0]?.date)) / (1000 * 60 * 60 * 24))
      }
    };
  }

  /**
   * 计算体重趋势
   */
  static calculateTrend(weights) {
    if (weights.length < 2) return 'insufficient_data';
    
    let increasing = 0;
    let decreasing = 0;
    
    for (let i = 1; i < weights.length; i++) {
      if (weights[i] > weights[i-1]) increasing++;
      else if (weights[i] < weights[i-1]) decreasing++;
    }
    
    const total = weights.length - 1;
    if (increasing / total > 0.6) return 'increasing';
    if (decreasing / total > 0.6) return 'decreasing';
    if (Math.abs(increasing - decreasing) / total < 0.3) return 'stable';
    return 'fluctuating';
  }

  /**
   * 生成系统提示词
   */
  static generateSystemPrompt(petInfo, breedStandard, ageInfo) {
    // 移除品种特异性信息，专注于体重分析
    const breedInfo = '';

    const ageStageInfo = ageInfo ? `
年龄阶段分析：
- 当前年龄：${ageInfo.years}岁${ageInfo.months % 12}个月
- 生命阶段：${ageInfo.stage === 'young' ? '幼体期' : ageInfo.stage === 'adult' ? '成年期' : '老年期'}
- 阶段特点：${this.getStageCharacteristics(ageInfo.stage, petInfo.type)}` : '';

    return `你是一位专业的宠物健康分析师和兽医顾问，拥有丰富的宠物营养学和健康管理经验。

宠物档案：
- 姓名：${petInfo.name}
- 类型：${petInfo.type}
- 品种：${petInfo.species || '混种'}
- 性别：${petInfo.gender || '未知'}
${ageStageInfo}
${breedInfo}

分析要求：
1. 基于该品种的标准体重范围和生长模式进行评估
2. 考虑宠物当前的生命阶段特点
3. 识别潜在的健康风险和异常模式
4. 提供个性化的饮食、运动和健康管理建议
5. 建议适当的健康检查频率和注意事项

请以专业、准确、关怀的语调提供分析，确保建议具有可操作性。`;
  }

  /**
   * 获取生命阶段特点
   */
  static getStageCharacteristics(stage, type) {
    const characteristics = {
      young: {
        dog: '快速生长期，需要高营养密度食物，体重增长应稳定',
        cat: '快速生长期，需要高蛋白质食物，体重增长应稳定'
      },
      adult: {
        dog: '体重应保持稳定，注意控制饮食防止肥胖',
        cat: '体重应保持稳定，注意控制饮食防止肥胖'
      },
      senior: {
        dog: '新陈代谢减缓，可能出现体重下降，需要易消化食物',
        cat: '新陈代谢减缓，可能出现体重下降，需要易消化食物'
      }
    };
    
    return characteristics[stage]?.[type] || characteristics[stage]?.dog || '需要根据具体情况调整饮食和运动';
  }

  /**
   * 生成用户提示词
   */
  static generateUserPrompt(petInfo, weightRecords, weightStats, breedStandard, options) {
    const analysisDepth = options.analysisDepth || 'comprehensive';
    
    return `请分析以下体重数据并提供专业的健康评估：

体重记录数据：
${JSON.stringify(weightRecords.map(r => ({
  date: r.date,
  weight: this.formatWeightForPrompt(r.weight),
  notes: r.notes || ''
})), null, 2)}

统计摘要：
- 记录总数：${weightStats?.recordCount || 0}
- 当前体重：${weightStats?.currentWeight ? this.formatWeightForPrompt(weightStats.currentWeight) : '无数据'}
- 体重变化趋势：${weightStats?.trend || '无法确定'}
- 记录时间跨度：${weightStats?.dateRange?.durationDays || 0}天

请返回以下JSON格式的分析结果：
{
  "trend": "体重趋势 (increasing/decreasing/stable/fluctuating)",
  "health_score": "健康评分 (0-100的整数)",
  "key_insights": ["关键洞察1", "关键洞察2", "关键洞察3"],
  "recommendations": ["专业建议1", "专业建议2", "专业建议3"],
  "risk_factors": ["风险因素1", "风险因素2"],
  "ideal_weight_range": {
    "min": ${breedStandard?.idealWeight?.min || 'null'},
    "max": ${breedStandard?.idealWeight?.max || 'null'},
    "unit": "g"
  },
  "next_checkup": "建议下次检查时间描述",
  "breed_specific_notes": ["品种特异性注意事项1", "品种特异性注意事项2"]
}

请确保分析结果：
1. 基于该宠物的具体品种特点和年龄阶段
2. 考虑体重变化的合理性和健康影响
3. 提供具体可行的建议
4. 突出任何需要关注的健康风险`;
  }

  /**
   * 生成花费分析的系统prompt
   * @param {Object} petInfo - 宠物信息
   * @param {Object} options - 选项（保留兼容性，但不再需要showThinking）
   * @returns {String} 系统prompt
   */
  static generateExpenseAnalysisSystemPrompt(petInfo, options = {}) {
    if (!petInfo) {
      return '你是专业的宠物消费分析师。请分析花费数据并提供消费建议。';
    }

    // 构建简化的宠物档案信息
    const petProfile = this.buildPetProfileText(petInfo, null, null);

    return `你是专业的宠物消费分析师，请根据宠物的花费数据提供消费分析和建议。

宠物信息：
${petProfile}

请分析花费数据，提供简洁实用的消费评估和建议。`;
  }

  /**
   * 生成花费分析提示词（完整版本）
   * @param {Object} petInfo - 宠物信息
   * @param {Array} expenseRecords - 花费记录
   * @param {Object} options - 分析选项
   * @returns {Object} 包含systemPrompt和userPrompt的对象
   */
  static async generateExpenseAnalysisPrompts(petInfo, expenseRecords, options = {}) {
    // 第一层prompt：宠物档案系统prompt
    const systemPrompt = this.generateExpenseAnalysisSystemPrompt(petInfo, options);

    let optimizedResult;

    if (options.useFullData) {
      // 使用完整数据，但需要进行格式化处理
      const { ExpenseDataOptimizer } = await import('./expenseDataOptimizer');
      const formattedData = ExpenseDataOptimizer.simplifyDataFormat(expenseRecords);

      optimizedResult = {
        optimizedData: formattedData,
        statistics: null,
        metadata: {
          originalCount: expenseRecords.length,
          optimizedCount: formattedData.length,
          compressionRatio: 1.0,
          optimizationApplied: {
            timeFilter: false,
            amountFilter: false,
            sampling: false,
            formatSimplification: true
          }
        }
      };
    } else {
      // 优化花费数据
      optimizedResult = optimizeExpenseDataForAI(expenseRecords, {
        maxRecords: options.maxRecords || 100,
        timeRangeMonths: options.timeRangeMonths || 12,
        includeStatistics: true,
        smartSampling: options.smartSampling !== false,
        includeCategories: true,
        minAmount: options.minAmount || 0
      });
    }

    // 第二层prompt：花费数据分析请求
    const userPrompt = this.generateExpenseAnalysisUserPrompt(
      optimizedResult.optimizedData,
      optimizedResult.statistics,
      optimizedResult.metadata,
      options
    );

    return {
      systemPrompt,
      userPrompt,
      statistics: optimizedResult.statistics, // 添加统计数据
      metadata: {
        dataOptimization: optimizedResult.metadata,
        tokenEstimate: optimizedResult.metadata.optimizedCount * 15, // 花费数据比体重数据复杂
        useFullData: options.useFullData || false
      }
    };
  }

  /**
   * 生成花费分析的用户prompt
   */
  static generateExpenseAnalysisUserPrompt(optimizedData, statistics, metadata, options) {
    let prompt = `花费记录数据：\n`;

    // 根据是否使用完整数据决定显示方式
    if (optimizedData && optimizedData.length > 0) {
      let recordsToShow;

      if (options.useFullData) {
        recordsToShow = optimizedData;
        prompt += `（完整数据 - 共${optimizedData.length}条记录）\n`;
      } else {
        recordsToShow = optimizedData;
        prompt += `（智能筛选数据 - 共${optimizedData.length}条记录）\n`;
      }

      recordsToShow.forEach(record => {
        const amount = record.amount || 0;
        const category = record.category || '未分类';
        const description = record.description ? ` - ${record.description}` : '';
        prompt += `${record.date}: ¥${amount} [${category}]${description}\n`;
      });
    }

    // 添加统计信息（如果有）
    if (statistics) {
      prompt += `\n统计信息：\n`;
      prompt += `- 总记录数：${statistics.count}条\n`;
      prompt += `- 总花费：¥${statistics.range.total}\n`;
      prompt += `- 平均花费：¥${statistics.range.avg}\n`;
      prompt += `- 最高单笔：¥${statistics.range.max}\n`;
      prompt += `- 最低单笔：¥${statistics.range.min}\n`;
      prompt += `- 消费趋势：${this.getExpenseTrendText(statistics.trend)}\n`;

      // 添加类别统计
      if (statistics.categories) {
        prompt += `\n类别分布：\n`;
        Object.entries(statistics.categories).forEach(([category, stats]) => {
          prompt += `- ${category}：¥${stats.total} (${stats.count}次, ${stats.percentage}%)\n`;
        });
      }
    }

    prompt += `

请分析以上花费数据，提供简洁的消费分析报告，包括：
1. 消费模式分析
2. 预算建议
3. 节约建议

请用简洁明了的语言直接开始分析：`;

    return prompt;
  }

  /**
   * 获取花费趋势文本描述
   */
  static getExpenseTrendText(trend) {
    const trendMap = {
      'increasing': '上升趋势',
      'decreasing': '下降趋势',
      'stable': '稳定',
      'insufficient_data': '数据不足'
    };
    return trendMap[trend] || trend;
  }
}

export default PetAnalysisPromptGenerator;
