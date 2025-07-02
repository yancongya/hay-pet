// 体重数据优化工具 - 用于AI分析的数据传输优化
import { globalSettings } from './settings';

/**
 * 体重数据优化器
 * 用于优化发送给AI的体重数据，减少token消耗同时保持分析准确性
 */
export class WeightDataOptimizer {
  
  /**
   * 优化体重记录数据用于AI分析
   * @param {Array} weightRecords - 原始体重记录数组
   * @param {Object} options - 优化选项
   * @returns {Object} 优化后的数据和统计信息
   */
  static optimizeForAI(weightRecords, options = {}) {
    const {
      maxRecords = 50,           // 最大记录数
      timeRangeMonths = 6,       // 时间范围（月）
      includeStatistics = true,  // 是否包含统计信息
      smartSampling = true       // 是否启用智能采样
    } = options;

    if (!weightRecords || weightRecords.length === 0) {
      return {
        optimizedData: [],
        statistics: null,
        metadata: {
          originalCount: 0,
          optimizedCount: 0,
          compressionRatio: 0,
          timeRange: null
        }
      };
    }

    // 1. 时间范围过滤
    const filteredByTime = this.filterByTimeRange(weightRecords, timeRangeMonths);
    
    // 2. 智能采样（如果启用且数据量超过限制）
    let sampledData = filteredByTime;
    if (smartSampling && filteredByTime.length > maxRecords) {
      sampledData = this.smartSample(filteredByTime, maxRecords);
    }

    // 3. 数据格式简化
    const optimizedData = this.simplifyDataFormat(sampledData);

    // 4. 生成统计信息
    const statistics = includeStatistics ? this.generateStatistics(filteredByTime) : null;

    // 5. 元数据
    const metadata = {
      originalCount: weightRecords.length,
      optimizedCount: optimizedData.length,
      compressionRatio: weightRecords.length > 0 ? (optimizedData.length / weightRecords.length) : 0,
      timeRange: this.getTimeRange(sampledData),
      optimizationApplied: {
        timeFilter: filteredByTime.length < weightRecords.length,
        sampling: sampledData.length < filteredByTime.length,
        formatSimplification: true
      }
    };

    return {
      optimizedData,
      statistics,
      metadata
    };
  }

  /**
   * 按时间范围过滤数据
   */
  static filterByTimeRange(records, months) {
    if (months <= 0) return records;

    const cutoffDate = new Date();
    cutoffDate.setMonth(cutoffDate.getMonth() - months);

    return records.filter(record => {
      const recordDate = new Date(record.date);
      return recordDate >= cutoffDate;
    });
  }

  /**
   * 智能采样 - 保留关键变化点和最新数据
   */
  static smartSample(records, maxCount) {
    if (records.length <= maxCount) return records;

    // 按日期排序（最新在前）
    const sortedRecords = [...records].sort((a, b) => new Date(b.date) - new Date(a.date));
    
    // 1. 保留最新的数据（占30%）
    const recentCount = Math.floor(maxCount * 0.3);
    const recentRecords = sortedRecords.slice(0, recentCount);
    
    // 2. 从剩余数据中选择关键变化点（占70%）
    const remainingRecords = sortedRecords.slice(recentCount);
    const keyPointsCount = maxCount - recentCount;
    const keyPoints = this.selectKeyChangePoints(remainingRecords, keyPointsCount);
    
    // 3. 合并并重新排序
    const sampledRecords = [...recentRecords, ...keyPoints];
    return sampledRecords.sort((a, b) => new Date(a.date) - new Date(b.date));
  }

  /**
   * 选择关键变化点
   */
  static selectKeyChangePoints(records, count) {
    if (records.length <= count) return records;

    // 计算体重变化率
    const recordsWithChange = records.map((record, index) => {
      if (index === 0) return { ...record, changeRate: 0 };
      
      const prevWeight = records[index - 1].weight;
      const changeRate = Math.abs((record.weight - prevWeight) / prevWeight);
      return { ...record, changeRate };
    });

    // 按变化率排序，选择变化最大的点
    return recordsWithChange
      .sort((a, b) => b.changeRate - a.changeRate)
      .slice(0, count)
      .map(({ changeRate, ...record }) => record);
  }

  /**
   * 简化数据格式
   */
  static simplifyDataFormat(records) {
    return records.map(record => {
      const simplified = {
        date: record.date,
        weight: this.formatWeight(record.weight)
      };

      // 只在有备注时才包含notes字段
      if (record.notes && record.notes.trim()) {
        simplified.notes = record.notes.trim();
      }

      return simplified;
    });
  }

  /**
   * 格式化体重数据
   */
  static formatWeight(weight) {
    // 转换为用户设置的单位并保留适当精度
    const unit = globalSettings.weightUnit || 'kg';
    
    if (unit === 'kg') {
      return Math.round((weight / 1000) * 10) / 10; // 保留1位小数
    } else if (unit === 'lb') {
      return Math.round((weight / 1000) * 2.20462 * 10) / 10; // 转换为磅并保留1位小数
    }
    
    return weight; // 默认返回克
  }

  /**
   * 生成统计信息
   */
  static generateStatistics(records) {
    if (records.length === 0) return null;

    const weights = records.map(r => r.weight);
    const sortedWeights = [...weights].sort((a, b) => a - b);
    
    const latest = records[records.length - 1];
    const earliest = records[0];
    
    return {
      count: records.length,
      latest: {
        weight: this.formatWeight(latest.weight),
        date: latest.date
      },
      earliest: {
        weight: this.formatWeight(earliest.weight),
        date: earliest.date
      },
      range: {
        min: this.formatWeight(sortedWeights[0]),
        max: this.formatWeight(sortedWeights[sortedWeights.length - 1]),
        avg: this.formatWeight(weights.reduce((sum, w) => sum + w, 0) / weights.length)
      },
      trend: this.calculateTrend(records),
      unit: globalSettings.weightUnit || 'kg'
    };
  }

  /**
   * 计算体重趋势
   */
  static calculateTrend(records) {
    if (records.length < 2) return 'insufficient_data';

    const first = records[0].weight;
    const last = records[records.length - 1].weight;
    const changePercent = ((last - first) / first) * 100;

    if (Math.abs(changePercent) < 2) return 'stable';
    if (changePercent > 0) return 'increasing';
    return 'decreasing';
  }

  /**
   * 获取时间范围
   */
  static getTimeRange(records) {
    if (records.length === 0) return null;

    const dates = records.map(r => new Date(r.date));
    const minDate = new Date(Math.min(...dates));
    const maxDate = new Date(Math.max(...dates));

    return {
      start: minDate.toISOString().split('T')[0],
      end: maxDate.toISOString().split('T')[0],
      days: Math.ceil((maxDate - minDate) / (1000 * 60 * 60 * 24))
    };
  }

  /**
   * 估算token消耗
   */
  static estimateTokenUsage(optimizedData, statistics = null) {
    const dataJson = JSON.stringify(optimizedData);
    const statsJson = statistics ? JSON.stringify(statistics) : '';
    
    // 粗略估算：1个token约等于4个字符
    const dataTokens = Math.ceil(dataJson.length / 4);
    const statsTokens = Math.ceil(statsJson.length / 4);
    
    return {
      dataTokens,
      statsTokens,
      totalTokens: dataTokens + statsTokens,
      dataSize: dataJson.length,
      statsSize: statsJson.length
    };
  }
}

/**
 * 快速优化函数 - 使用默认配置
 */
export function optimizeWeightDataForAI(weightRecords, customOptions = {}) {
  const defaultOptions = {
    maxRecords: 50,
    timeRangeMonths: 6,
    includeStatistics: true,
    smartSampling: true
  };

  const options = { ...defaultOptions, ...customOptions };
  return WeightDataOptimizer.optimizeForAI(weightRecords, options);
}
