// 体重数据优化器测试脚本
import { WeightDataOptimizer } from '../src/utils/weightDataOptimizer.js';

// 模拟体重记录数据
function generateMockWeightRecords(count = 100) {
  const records = [];
  const startDate = new Date();
  startDate.setMonth(startDate.getMonth() - 12); // 12个月前开始

  for (let i = 0; i < count; i++) {
    const date = new Date(startDate);
    date.setDate(date.getDate() + i * 3); // 每3天一条记录

    // 模拟体重变化（基础体重25kg，随机波动）
    const baseWeight = 25000; // 25kg in grams
    const variation = (Math.random() - 0.5) * 2000; // ±1kg变化
    const trend = i * 10; // 轻微上升趋势
    const weight = baseWeight + variation + trend;

    records.push({
      id: `record_${i}`,
      date: date.toISOString().split('T')[0],
      weight: Math.round(weight),
      notes: i % 10 === 0 ? `第${i}次检查` : null
    });
  }

  return records;
}

// 测试函数
function testWeightDataOptimizer() {
  console.log('🧪 开始测试体重数据优化器...\n');

  // 生成测试数据
  const mockRecords = generateMockWeightRecords(100);
  console.log(`📊 生成了 ${mockRecords.length} 条模拟体重记录`);
  console.log(`📅 时间范围: ${mockRecords[0].date} 至 ${mockRecords[mockRecords.length - 1].date}\n`);

  // 测试1: 默认优化
  console.log('🔧 测试1: 默认优化设置');
  const result1 = WeightDataOptimizer.optimizeForAI(mockRecords);
  console.log(`原始记录: ${result1.metadata.originalCount} 条`);
  console.log(`优化后: ${result1.metadata.optimizedCount} 条`);
  console.log(`压缩比: ${(result1.metadata.compressionRatio * 100).toFixed(1)}%`);
  console.log(`时间范围: ${result1.metadata.timeRange.start} 至 ${result1.metadata.timeRange.end}`);
  console.log(`应用的优化: 时间过滤=${result1.metadata.optimizationApplied.timeFilter}, 智能采样=${result1.metadata.optimizationApplied.sampling}\n`);

  // 测试2: 严格限制
  console.log('🔧 测试2: 严格限制设置');
  const result2 = WeightDataOptimizer.optimizeForAI(mockRecords, {
    maxRecords: 20,
    timeRangeMonths: 3,
    smartSampling: true
  });
  console.log(`原始记录: ${result2.metadata.originalCount} 条`);
  console.log(`优化后: ${result2.metadata.optimizedCount} 条`);
  console.log(`压缩比: ${(result2.metadata.compressionRatio * 100).toFixed(1)}%`);
  console.log(`时间范围: ${result2.metadata.timeRange.start} 至 ${result2.metadata.timeRange.end}\n`);

  // 测试3: 无限制
  console.log('🔧 测试3: 无限制设置');
  const result3 = WeightDataOptimizer.optimizeForAI(mockRecords, {
    maxRecords: 200,
    timeRangeMonths: 0,
    smartSampling: false
  });
  console.log(`原始记录: ${result3.metadata.originalCount} 条`);
  console.log(`优化后: ${result3.metadata.optimizedCount} 条`);
  console.log(`压缩比: ${(result3.metadata.compressionRatio * 100).toFixed(1)}%\n`);

  // 测试4: Token消耗估算
  console.log('🔧 测试4: Token消耗估算');
  const tokenUsage = WeightDataOptimizer.estimateTokenUsage(
    result1.optimizedData,
    result1.statistics
  );
  console.log(`数据Token: ${tokenUsage.dataTokens}`);
  console.log(`统计Token: ${tokenUsage.statsTokens}`);
  console.log(`总Token: ${tokenUsage.totalTokens}`);
  console.log(`数据大小: ${tokenUsage.dataSize} 字符\n`);

  // 测试5: 统计信息
  console.log('🔧 测试5: 统计信息');
  if (result1.statistics) {
    console.log(`记录数量: ${result1.statistics.count}`);
    console.log(`最新体重: ${result1.statistics.latest.weight} ${result1.statistics.unit} (${result1.statistics.latest.date})`);
    console.log(`最早体重: ${result1.statistics.earliest.weight} ${result1.statistics.unit} (${result1.statistics.earliest.date})`);
    console.log(`体重范围: ${result1.statistics.range.min} - ${result1.statistics.range.max} ${result1.statistics.unit}`);
    console.log(`平均体重: ${result1.statistics.range.avg} ${result1.statistics.unit}`);
    console.log(`整体趋势: ${result1.statistics.trend}\n`);
  }

  // 测试6: 优化数据格式
  console.log('🔧 测试6: 优化数据格式示例');
  console.log('前5条优化后的数据:');
  result1.optimizedData.slice(0, 5).forEach((record, index) => {
    console.log(`${index + 1}. ${record.date}: ${record.weight}kg${record.notes ? ` (${record.notes})` : ''}`);
  });

  console.log('\n✅ 体重数据优化器测试完成！');
}

// 运行测试
if (typeof window === 'undefined') {
  // Node.js环境
  testWeightDataOptimizer();
} else {
  // 浏览器环境
  window.testWeightDataOptimizer = testWeightDataOptimizer;
  console.log('💡 在浏览器控制台中运行 testWeightDataOptimizer() 来执行测试');
}
