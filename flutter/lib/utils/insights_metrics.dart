import '../models/event_record.dart';
import '../models/expense_record.dart';
import '../models/weight_record.dart';
import '../providers/event_providers.dart';
import '../providers/expense_providers.dart';
import '../providers/weight_providers.dart';
import '../utils/pet_utils.dart';
import '../utils/weight_units.dart';

enum InsightType {
  weight('体重'),
  expense('花费'),
  event('事件');

  const InsightType(this.label);

  final String label;
}

enum InsightScope {
  month('月'),
  quarter('季'),
  year('年'),
  all('全部');

  const InsightScope(this.label);

  final String label;
}

class InsightPeriod {
  const InsightPeriod({
    required this.scope,
    required this.focusDate,
    required this.start,
    required this.end,
    required this.label,
  });

  final InsightScope scope;
  final DateTime focusDate;
  final DateTime? start;
  final DateTime? end;
  final String label;

  bool contains(DateTime date) {
    final day = DateTime(date.year, date.month, date.day);
    final startDate = start;
    final endDate = end;
    if (startDate != null && day.isBefore(startDate)) return false;
    if (endDate != null && !day.isBefore(endDate)) return false;
    return true;
  }
}

class InsightMetrics {
  const InsightMetrics({
    required this.period,
    required this.weight,
    required this.expense,
    required this.event,
    required this.totalRecords,
    required this.activeDays,
  });

  final InsightPeriod period;
  final WeightInsightMetrics weight;
  final ExpenseInsightMetrics expense;
  final EventInsightMetrics event;
  final int totalRecords;
  final int activeDays;
}

class WeightInsightMetrics {
  const WeightInsightMetrics({
    required this.records,
    required this.latest,
    required this.max,
    required this.min,
    required this.average,
    required this.change,
    required this.trend,
    required this.unit,
  });

  final List<WeightRecord> records;
  final double latest;
  final double max;
  final double min;
  final double average;
  final double change;
  final List<InsightTrendPoint> trend;
  final WeightUnit unit;

  bool get hasData => records.isNotEmpty;
}

class ExpenseInsightMetrics {
  const ExpenseInsightMetrics({
    required this.records,
    required this.total,
    required this.dailyAverage,
    required this.transactionAverage,
    required this.categoryRanking,
    required this.trend,
  });

  final List<ExpenseRecord> records;
  final double total;
  final double dailyAverage;
  final double transactionAverage;
  final List<InsightRankItem> categoryRanking;
  final List<InsightTrendPoint> trend;

  bool get hasData => records.isNotEmpty;
}

class EventInsightMetrics {
  const EventInsightMetrics({
    required this.records,
    required this.typeRanking,
    required this.taskCount,
    required this.totalCheckins,
    required this.averageStreak,
    required this.completionRate,
    required this.trend,
  });

  final List<EventRecord> records;
  final List<InsightRankItem> typeRanking;
  final int taskCount;
  final int totalCheckins;
  final int averageStreak;
  final int completionRate;
  final List<InsightTrendPoint> trend;

  bool get hasData => records.isNotEmpty;
  int get typeCount => typeRanking.length;
}

class InsightRankItem {
  const InsightRankItem({
    required this.label,
    required this.value,
    required this.percent,
  });

  final String label;
  final double value;
  final double percent;
}

class InsightTrendPoint {
  const InsightTrendPoint({
    required this.label,
    required this.value,
  });

  final String label;
  final double value;
}

InsightMetrics buildInsightMetrics({
  required WeightState weightState,
  required ExpenseState expenseState,
  required EventState eventState,
  required InsightScope scope,
  required DateTime focusDate,
}) {
  final period = buildInsightPeriod(scope, focusDate);
  final weights = weightState.records
      .where((record) => _containsTextDate(period, record.date))
      .toList()
    ..sort((a, b) => b.date.compareTo(a.date));
  final expenses = expenseState.records
      .where((record) => _containsTextDate(period, record.date))
      .toList()
    ..sort((a, b) => b.date.compareTo(a.date));
  final events = eventState.records
      .where((record) => !record.isCheckinTask)
      .where((record) => !record.isSystem)
      .where((record) => _containsTextDate(period, record.date))
      .toList()
    ..sort((a, b) => b.date.compareTo(a.date));

  final allDates = <String>{};
  for (final record in [...weights, ...expenses, ...events]) {
    final dateText = switch (record) {
      WeightRecord() => record.date,
      ExpenseRecord() => record.date,
      EventRecord() => record.date,
      _ => '',
    };
    final date = DateTime.tryParse(dateText);
    if (date != null) {
      allDates.add(_dateKey(date));
    }
  }

  return InsightMetrics(
    period: period,
    weight: _buildWeightMetrics(weights, weightState.unit, scope),
    expense: _buildExpenseMetrics(expenses, period, scope),
    event: _buildEventMetrics(events, eventState.checkinTasks, scope),
    totalRecords: weights.length + expenses.length + events.length,
    activeDays: allDates.length,
  );
}

InsightPeriod buildInsightPeriod(InsightScope scope, DateTime focusDate) {
  final focus = DateTime(focusDate.year, focusDate.month, focusDate.day);
  switch (scope) {
    case InsightScope.month:
      final start = DateTime(focus.year, focus.month, 1);
      return InsightPeriod(
        scope: scope,
        focusDate: start,
        start: start,
        end: DateTime(start.year, start.month + 1, 1),
        label: '${start.year}-${start.month.toString().padLeft(2, '0')}',
      );
    case InsightScope.quarter:
      final quarter = ((focus.month - 1) ~/ 3) + 1;
      final startMonth = (quarter - 1) * 3 + 1;
      final start = DateTime(focus.year, startMonth, 1);
      return InsightPeriod(
        scope: scope,
        focusDate: start,
        start: start,
        end: DateTime(start.year, start.month + 3, 1),
        label: '${start.year} Q$quarter',
      );
    case InsightScope.year:
      final start = DateTime(focus.year, 1, 1);
      return InsightPeriod(
        scope: scope,
        focusDate: start,
        start: start,
        end: DateTime(start.year + 1, 1, 1),
        label: '${start.year}',
      );
    case InsightScope.all:
      return InsightPeriod(
        scope: scope,
        focusDate: focus,
        start: null,
        end: null,
        label: '全部记录',
      );
  }
}

DateTime shiftInsightFocus(
  DateTime focus,
  InsightScope scope,
  int direction,
) {
  return switch (scope) {
    InsightScope.month => DateTime(focus.year, focus.month + direction, 1),
    InsightScope.quarter =>
      DateTime(focus.year, focus.month + direction * 3, 1),
    InsightScope.year => DateTime(focus.year + direction, 1, 1),
    InsightScope.all => focus,
  };
}

WeightInsightMetrics _buildWeightMetrics(
  List<WeightRecord> records,
  WeightUnit unit,
  InsightScope scope,
) {
  if (records.isEmpty) {
    return WeightInsightMetrics(
      records: records,
      latest: 0,
      max: 0,
      min: 0,
      average: 0,
      change: 0,
      trend: const [],
      unit: unit,
    );
  }
  final weights = records.map((record) => record.weight).toList();
  final ascending = List<WeightRecord>.of(records)
    ..sort((a, b) => a.date.compareTo(b.date));
  return WeightInsightMetrics(
    records: records,
    latest: records.first.weight,
    max: weights.reduce((a, b) => a > b ? a : b),
    min: weights.reduce((a, b) => a < b ? a : b),
    average: weights.fold<double>(0, (total, value) => total + value) /
        weights.length,
    change: ascending.length < 2
        ? 0
        : ascending.last.weight - ascending.first.weight,
    trend: _weightTrend(ascending, unit, scope),
    unit: unit,
  );
}

ExpenseInsightMetrics _buildExpenseMetrics(
  List<ExpenseRecord> records,
  InsightPeriod period,
  InsightScope scope,
) {
  final total = records.fold<double>(0, (sum, record) => sum + record.amount);
  final days = _periodDays(period);
  final byCategory = <String, double>{};
  for (final record in records) {
    final label = displayExpenseCategory(record.category);
    byCategory[label] = (byCategory[label] ?? 0) + record.amount;
  }
  final ranking = byCategory.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  return ExpenseInsightMetrics(
    records: records,
    total: total,
    dailyAverage: days == 0 ? 0 : total / days,
    transactionAverage: records.isEmpty ? 0 : total / records.length,
    categoryRanking: [
      for (final entry in ranking)
        InsightRankItem(
          label: entry.key,
          value: entry.value,
          percent: total == 0 ? 0 : entry.value / total,
        ),
    ],
    trend: _sumTrend(
        records, scope, (record) => record.date, (record) => record.amount),
  );
}

EventInsightMetrics _buildEventMetrics(
  List<EventRecord> records,
  List<EventRecord> tasks,
  InsightScope scope,
) {
  final byType = <String, int>{};
  for (final record in records) {
    final label =
        record.isCheckinRecord ? '打卡' : displayEventType(record.recordType);
    byType[label] = (byType[label] ?? 0) + 1;
  }
  final ranking = byType.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  final totalCheckins =
      tasks.fold<int>(0, (sum, task) => sum + task.totalCheckins);
  final missed = tasks.fold<int>(0, (sum, task) => sum + task.missedCount);
  final averageStreak = tasks.isEmpty
      ? 0
      : (tasks.fold<int>(0, (sum, task) => sum + task.streak) / tasks.length)
          .round();
  final completionBase = totalCheckins + missed;
  return EventInsightMetrics(
    records: records,
    typeRanking: [
      for (final entry in ranking)
        InsightRankItem(
          label: entry.key,
          value: entry.value.toDouble(),
          percent: records.isEmpty ? 0 : entry.value / records.length,
        ),
    ],
    taskCount: tasks.length,
    totalCheckins: totalCheckins,
    averageStreak: averageStreak,
    completionRate: completionBase == 0
        ? 0
        : (totalCheckins / completionBase * 100).round(),
    trend: _sumTrend(records, scope, (record) => record.date, (_) => 1),
  );
}

List<InsightTrendPoint> _weightTrend(
  List<WeightRecord> records,
  WeightUnit unit,
  InsightScope scope,
) {
  final map = <String, ({double sum, int count})>{};
  for (final record in records) {
    final date = DateTime.tryParse(record.date);
    if (date == null) continue;
    final key = _bucketKey(date, scope);
    final existing = map[key] ?? (sum: 0.0, count: 0);
    map[key] = (
      sum: existing.sum + gramsToWeight(record.weight, unit),
      count: existing.count + 1
    );
  }
  return _trendFromMap(map.map((key, value) =>
      MapEntry(key, value.count == 0 ? 0 : value.sum / value.count)));
}

List<InsightTrendPoint> _sumTrend<T>(
  List<T> records,
  InsightScope scope,
  String Function(T record) dateOf,
  double Function(T record) valueOf,
) {
  final map = <String, double>{};
  for (final record in records) {
    final date = DateTime.tryParse(dateOf(record));
    if (date == null) continue;
    final key = _bucketKey(date, scope);
    map[key] = (map[key] ?? 0) + valueOf(record);
  }
  return _trendFromMap(map);
}

List<InsightTrendPoint> _trendFromMap(Map<String, double> map) {
  final keys = map.keys.toList()..sort();
  final visible = keys.length > 12 ? keys.sublist(keys.length - 12) : keys;
  return [
    for (final key in visible)
      InsightTrendPoint(label: _compactLabel(key), value: map[key] ?? 0),
  ];
}

String _bucketKey(DateTime date, InsightScope scope) {
  return switch (scope) {
    InsightScope.month => _dateKey(date),
    InsightScope.quarter ||
    InsightScope.year =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}',
    InsightScope.all => '${date.year}',
  };
}

String _compactLabel(String key) {
  final parts = key.split('-');
  if (parts.length == 3) return '${int.parse(parts[2])}日';
  if (parts.length == 2) return '${int.parse(parts[1])}月';
  return key;
}

bool _containsTextDate(InsightPeriod period, String dateText) {
  final date = DateTime.tryParse(dateText);
  if (date == null) return false;
  return period.contains(date);
}

String _dateKey(DateTime date) =>
    '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

int _periodDays(InsightPeriod period) {
  if (period.start == null || period.end == null) return 30;
  return period.end!.difference(period.start!).inDays.clamp(1, 366);
}
