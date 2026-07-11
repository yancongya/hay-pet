import 'dart:math' as math;

import 'insights_metrics.dart';
import 'pet_utils.dart';
import 'weight_units.dart';

class WeightReportSummary {
  const WeightReportSummary({
    required this.status,
    required this.headline,
    required this.analysis,
    required this.latestText,
    required this.averageText,
    required this.rangeText,
    required this.changeText,
    required this.sampleText,
    required this.trend,
  });

  final String status;
  final String headline;
  final String analysis;
  final String latestText;
  final String averageText;
  final String rangeText;
  final String changeText;
  final String sampleText;
  final List<InsightTrendPoint> trend;
}

class ExpenseReportSummary {
  const ExpenseReportSummary({
    required this.receiptNo,
    required this.totalText,
    required this.dailyAverageText,
    required this.transactionAverageText,
    required this.topCategory,
    required this.topCategoryPercent,
    required this.headline,
    required this.analysis,
    required this.rows,
    required this.trend,
  });

  final String receiptNo;
  final String totalText;
  final String dailyAverageText;
  final String transactionAverageText;
  final String topCategory;
  final String topCategoryPercent;
  final String headline;
  final String analysis;
  final List<ExpenseReportRow> rows;
  final List<InsightTrendPoint> trend;
}

class ExpenseReportRow {
  const ExpenseReportRow({
    required this.label,
    required this.count,
    required this.amountText,
    required this.amount,
    required this.percent,
  });

  final String label;
  final int count;
  final String amountText;
  final double amount;
  final double percent;
}

class EventReportSummary {
  const EventReportSummary({
    required this.headline,
    required this.analysis,
    required this.topEvent,
    required this.topEventCount,
    required this.eventCountText,
    required this.taskText,
    required this.checkinText,
    required this.completionText,
    required this.rows,
    required this.trend,
  });

  final String headline;
  final String analysis;
  final String topEvent;
  final String topEventCount;
  final String eventCountText;
  final String taskText;
  final String checkinText;
  final String completionText;
  final List<EventReportRow> rows;
  final List<InsightTrendPoint> trend;
}

class EventReportRow {
  const EventReportRow({
    required this.label,
    required this.countText,
    required this.percent,
  });

  final String label;
  final String countText;
  final double percent;
}

WeightReportSummary buildWeightReportSummary(InsightMetrics metrics) {
  final weight = metrics.weight;
  final delta = weight.change;
  final absDelta = delta.abs();
  final baseline = weight.baseline;
  final status = weight.records.isEmpty
      ? '暂无样本'
      : baseline != null && !baseline.inRange
          ? '建议复核'
          : absDelta < 0.6
              ? '状态稳定'
              : delta > 0
                  ? '缓慢上升'
                  : '轻微下降';
  final directionText = delta == 0
      ? '几乎没有变化'
      : '${delta > 0 ? '增加' : '减少'} ${formatWeight(absDelta, weight.unit)}';
  final headline = weight.records.isEmpty
      ? '还没有体重记录'
      : '${metrics.period.label} 记录了 ${weight.records.length} 次体重';
  final analysis = weight.records.isEmpty
      ? '补充一次体重后，报告会自动生成趋势和健康区间。'
      : baseline != null && !baseline.inRange
          ? '当前体重超出品种基准 ${baseline.rangeText}，偏差 ${baseline.deviationPercent >= 0 ? '+' : ''}${baseline.deviationPercent.toStringAsFixed(1)}%，建议结合食量、精神状态和连续称重复核。'
          : '本周期体重$directionText，均值 ${formatWeight(weight.average, weight.unit)}，波动区间 ${formatWeight(weight.min, weight.unit)} - ${formatWeight(weight.max, weight.unit)}。';
  return WeightReportSummary(
    status: status,
    headline: headline,
    analysis: analysis,
    latestText: formatWeight(weight.latest, weight.unit),
    averageText: formatWeight(weight.average, weight.unit),
    rangeText: baseline?.rangeText ??
        '${formatWeight(weight.min, weight.unit)} - ${formatWeight(weight.max, weight.unit)}',
    changeText:
        '${delta >= 0 ? '+' : '-'}${formatWeight(absDelta, weight.unit)}',
    sampleText: '${weight.records.length} 次',
    trend: weight.trend,
  );
}

ExpenseReportSummary buildExpenseReportSummary(InsightMetrics metrics) {
  final expense = metrics.expense;
  final counts = <String, int>{};
  for (final record in expense.records) {
    final label = displayExpenseCategory(record.category);
    counts[label] = (counts[label] ?? 0) + 1;
  }
  final top = expense.categoryRanking.isEmpty
      ? const InsightRankItem(label: '暂无分类', value: 0, percent: 0)
      : expense.categoryRanking.first;
  final rows = [
    for (final row in expense.categoryRanking.take(7))
      ExpenseReportRow(
        label: row.label,
        count: counts[row.label] ?? 0,
        amountText: '¥${row.value.toStringAsFixed(0)}',
        amount: row.value,
        percent: row.percent,
      ),
  ];
  final receiptNo =
      'HP${metrics.period.label.replaceAll(RegExp(r'[^0-9]'), '').padRight(6, '0')}${expense.records.length.toString().padLeft(3, '0')}';
  final benchmark = expense.benchmark;
  return ExpenseReportSummary(
    receiptNo: receiptNo,
    totalText: '¥${expense.total.toStringAsFixed(0)}',
    dailyAverageText: '¥${expense.dailyAverage.toStringAsFixed(1)}',
    transactionAverageText: '¥${expense.transactionAverage.toStringAsFixed(0)}',
    topCategory: top.label,
    topCategoryPercent: '${(top.percent * 100).round()}%',
    headline: expense.records.isEmpty
        ? '还没有花费记录'
        : '本期照顾投入 ${expense.total.toStringAsFixed(0)} 元',
    analysis: expense.records.isEmpty
        ? '添加花费后，收据会自动显示分类、总计和日均照顾成本。'
        : benchmark != null
            ? '最大支出是「${top.label}」，占本期预算 ${(top.percent * 100).round()}%；配置中心月均参考为 ${benchmark.rangeText}。'
            : '最大支出是「${top.label}」，占本期预算 ${(top.percent * 100).round()}%，共记录 ${expense.records.length} 笔。',
    rows: rows,
    trend: expense.trend,
  );
}

EventReportSummary buildEventReportSummary(InsightMetrics metrics) {
  final event = metrics.event;
  final top = event.typeRanking.isEmpty
      ? const InsightRankItem(label: '暂无事件', value: 0, percent: 0)
      : event.typeRanking.first;
  final rows = [
    for (final row in event.typeRanking.take(6))
      EventReportRow(
        label: row.label,
        countText: '${row.value.toInt()} 次',
        percent: row.percent,
      ),
  ];
  final commonHits = event.commonEventHits;
  return EventReportSummary(
    headline: event.records.isEmpty
        ? '还没有事件记录'
        : '${metrics.period.label} 记下 ${event.records.length} 件小事',
    analysis: event.records.isEmpty
        ? '记录一次体检、洗澡或打卡后，这里会生成生活事件回顾。'
        : commonHits.isNotEmpty
            ? '最常出现的是「${top.label}」，并命中常见护理项：${commonHits.take(3).join('、')}。'
            : '最常出现的是「${top.label}」，完成率 ${event.completionRate}%，这些记录串起了 ${metrics.activeDays} 个活跃日。',
    topEvent: top.label,
    topEventCount: '${top.value.toInt()} 次',
    eventCountText: '${event.records.length} 件',
    taskText: '${event.taskCount} 个',
    checkinText: '${event.totalCheckins} 次',
    completionText: '${event.completionRate}%',
    rows: rows,
    trend: event.trend,
  );
}

double normalizedPercent(double value) => math.max(0.0, math.min(1.0, value));
