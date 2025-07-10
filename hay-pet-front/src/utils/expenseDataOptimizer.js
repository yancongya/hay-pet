// 花费数据优化工具 - 用于AI分析的数据传输优化
import { globalSettings } from './settings';

/**
 * 花费数据优化器
 * 用于优化发送给AI的花费数据，减少token消耗同时保持分析准确性
 */
export class ExpenseDataOptimizer {
  
  /**
   * 优化花费记录数据用于AI分析
   * @param {Array} expenseRecords - 原始花费记录数组
   * @param {Object} options - 优化选项
   * @returns {Object} 优化后的数据和统计信息
   */
  static optimizeForAI(expenseRecords, options = {}) {
    const {
      maxRecords = 100,           // 最大记录数（花费记录通常比体重记录更多）
      timeRangeMonths = 12,       // 时间范围（月）- 花费分析需要更长时间范围
      includeStatistics = true,   // 是否包含统计信息
      smartSampling = true,       // 是否启用智能采样
      includeCategories = true,   // 是否包含类别分析
      minAmount = 0               // 最小金额过滤
    } = options;

    if (!expenseRecords || expenseRecords.length === 0) {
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
    const filteredByTime = this.filterByTimeRange(expenseRecords, timeRangeMonths);
    
    // 2. 金额过滤
    const filteredByAmount = this.filterByAmount(filteredByTime, minAmount);
    
    // 3. 智能采样（如果启用且数据量超过限制）
    let sampledData = filteredByAmount;
    if (smartSampling && filteredByAmount.length > maxRecords) {
      sampledData = this.smartSample(filteredByAmount, maxRecords);
    }

    // 4. 数据格式简化
    const optimizedData = this.simplifyDataFormat(sampledData);

    // 5. 生成统计信息
    const statistics = includeStatistics ? this.generateStatistics(filteredByAmount, includeCategories) : null;

    // 6. 元数据
    const metadata = {
      originalCount: expenseRecords.length,
      optimizedCount: optimizedData.length,
      compressionRatio: expenseRecords.length > 0 ? (optimizedData.length / expenseRecords.length) : 0,
      timeRange: this.getTimeRange(sampledData),
      optimizationApplied: {
        timeFilter: filteredByTime.length < expenseRecords.length,
        amountFilter: filteredByAmount.length < filteredByTime.length,
        sampling: sampledData.length < filteredByAmount.length,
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
      const recordDate = new Date(record.date || record.created_at);
      return recordDate >= cutoffDate;
    });
  }

  /**
   * 按金额过滤数据
   */
  static filterByAmount(records, minAmount) {
    if (minAmount <= 0) return records;

    return records.filter(record => {
      const amount = parseFloat(record.amount || 0);
      return amount >= minAmount;
    });
  }

  /**
   * 智能采样 - 保留高金额、异常支出和最新数据
   */
  static smartSample(records, maxCount) {
    if (records.length <= maxCount) return records;

    // 按日期排序（最新在前）
    const sortedRecords = [...records].sort((a, b) => new Date(b.date || b.created_at) - new Date(a.date || a.created_at));
    
    // 1. 保留最新的数据（占30%）
    const recentCount = Math.floor(maxCount * 0.3);
    const recentRecords = sortedRecords.slice(0, recentCount);
    
    // 2. 保留高金额支出（占40%）
    const highAmountCount = Math.floor(maxCount * 0.4);
    const highAmountRecords = this.selectHighAmountRecords(sortedRecords.slice(recentCount), highAmountCount);
    
    // 3. 保留异常支出（占30%）
    const anomalyCount = maxCount - recentCount - highAmountRecords.length;
    const anomalyRecords = this.selectAnomalyRecords(sortedRecords, anomalyCount, [...recentRecords, ...highAmountRecords]);
    
    // 4. 合并并重新排序
    const sampledRecords = [...recentRecords, ...highAmountRecords, ...anomalyRecords];
    return sampledRecords.sort((a, b) => new Date(a.date || a.created_at) - new Date(b.date || b.created_at));
  }

  /**
   * 选择高金额记录
   */
  static selectHighAmountRecords(records, count) {
    if (records.length <= count) return records;

    return records
      .sort((a, b) => parseFloat(b.amount || 0) - parseFloat(a.amount || 0))
      .slice(0, count);
  }

  /**
   * 选择异常支出记录
   */
  static selectAnomalyRecords(allRecords, count, excludeRecords) {
    if (count <= 0) return [];

    const excludeIds = new Set(excludeRecords.map(r => r.id));
    const availableRecords = allRecords.filter(r => !excludeIds.has(r.id));
    
    if (availableRecords.length <= count) return availableRecords;

    // 计算平均金额
    const amounts = availableRecords.map(r => parseFloat(r.amount || 0));
    const avgAmount = amounts.reduce((sum, amount) => sum + amount, 0) / amounts.length;
    const stdDev = Math.sqrt(amounts.reduce((sum, amount) => sum + Math.pow(amount - avgAmount, 2), 0) / amounts.length);

    // 选择偏离平均值较大的记录
    const recordsWithDeviation = availableRecords.map(record => {
      const amount = parseFloat(record.amount || 0);
      const deviation = Math.abs(amount - avgAmount) / stdDev;
      return { ...record, deviation };
    });

    return recordsWithDeviation
      .sort((a, b) => b.deviation - a.deviation)
      .slice(0, count)
      .map(({ deviation, ...record }) => record);
  }

  /**
   * 简化数据格式
   */
  static simplifyDataFormat(records) {
    return records.map(record => {
      const simplified = {
        date: record.date || record.created_at,
        amount: this.formatAmount(record.amount),
        category: record.category || '未分类'
      };

      // 只在有描述时才包含description字段
      if (record.description && record.description.trim()) {
        simplified.description = record.description.trim();
      }

      return simplified;
    });
  }

  /**
   * 格式化金额数据
   */
  static formatAmount(amount) {
    const numAmount = parseFloat(amount || 0);
    return Math.round(numAmount * 100) / 100; // 保留2位小数
  }

  /**
   * 生成统计信息
   */
  static generateStatistics(records, includeCategories = true) {
    if (records.length === 0) return null;

    const amounts = records.map(r => parseFloat(r.amount || 0));
    const sortedAmounts = [...amounts].sort((a, b) => a - b);
    
    const latest = records[records.length - 1];
    const earliest = records[0];
    
    const statistics = {
      count: records.length,
      latest: {
        amount: this.formatAmount(latest.amount),
        date: latest.date || latest.created_at,
        category: latest.category || '未分类'
      },
      earliest: {
        amount: this.formatAmount(earliest.amount),
        date: earliest.date || earliest.created_at,
        category: earliest.category || '未分类'
      },
      range: {
        min: this.formatAmount(sortedAmounts[0]),
        max: this.formatAmount(sortedAmounts[sortedAmounts.length - 1]),
        avg: this.formatAmount(amounts.reduce((sum, a) => sum + a, 0) / amounts.length),
        total: this.formatAmount(amounts.reduce((sum, a) => sum + a, 0))
      },
      trend: this.calculateTrend(records)
    };

    // 添加类别统计
    if (includeCategories) {
      statistics.categories = this.generateCategoryStatistics(records);
    }

    return statistics;
  }

  /**
   * 生成类别统计
   */
  static generateCategoryStatistics(records) {
    const categoryStats = {};
    
    records.forEach(record => {
      const category = record.category || '未分类';
      const amount = parseFloat(record.amount || 0);
      
      if (!categoryStats[category]) {
        categoryStats[category] = {
          count: 0,
          total: 0,
          avg: 0,
          percentage: 0
        };
      }
      
      categoryStats[category].count++;
      categoryStats[category].total += amount;
    });

    const totalAmount = Object.values(categoryStats).reduce((sum, cat) => sum + cat.total, 0);
    
    // 计算平均值和百分比
    Object.keys(categoryStats).forEach(category => {
      const stats = categoryStats[category];
      stats.avg = this.formatAmount(stats.total / stats.count);
      stats.total = this.formatAmount(stats.total);
      stats.percentage = totalAmount > 0 ? Math.round((stats.total / totalAmount) * 100 * 100) / 100 : 0;
    });

    // 按总金额排序
    return Object.entries(categoryStats)
      .sort(([,a], [,b]) => b.total - a.total)
      .reduce((sorted, [category, stats]) => {
        sorted[category] = stats;
        return sorted;
      }, {});
  }

  /**
   * 计算花费趋势
   */
  static calculateTrend(records) {
    if (records.length < 2) return 'insufficient_data';

    // 按时间分组计算月度趋势
    const monthlyData = this.groupByMonth(records);
    const monthlyAmounts = Object.values(monthlyData).map(month => month.total);
    
    if (monthlyAmounts.length < 2) return 'insufficient_data';

    const firstMonth = monthlyAmounts[0];
    const lastMonth = monthlyAmounts[monthlyAmounts.length - 1];
    const changePercent = ((lastMonth - firstMonth) / firstMonth) * 100;

    if (Math.abs(changePercent) < 5) return 'stable';
    if (changePercent > 0) return 'increasing';
    return 'decreasing';
  }

  /**
   * 按月分组数据
   */
  static groupByMonth(records) {
    const monthlyData = {};
    
    records.forEach(record => {
      const date = new Date(record.date || record.created_at);
      const monthKey = `${date.getFullYear()}-${String(date.getMonth() + 1).padStart(2, '0')}`;
      const amount = parseFloat(record.amount || 0);
      
      if (!monthlyData[monthKey]) {
        monthlyData[monthKey] = {
          count: 0,
          total: 0
        };
      }
      
      monthlyData[monthKey].count++;
      monthlyData[monthKey].total += amount;
    });

    return monthlyData;
  }

  /**
   * 获取时间范围
   */
  static getTimeRange(records) {
    if (records.length === 0) return null;

    const dates = records.map(r => new Date(r.date || r.created_at));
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
export function optimizeExpenseDataForAI(expenseRecords, customOptions = {}) {
  const defaultOptions = {
    maxRecords: 100,
    timeRangeMonths: 12,
    includeStatistics: true,
    smartSampling: true,
    includeCategories: true,
    minAmount: 0
  };

  const options = { ...defaultOptions, ...customOptions };
  return ExpenseDataOptimizer.optimizeForAI(expenseRecords, options);
}
