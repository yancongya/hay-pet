import 'acquisition_expense.dart';
import '../models/event_record.dart';
import '../models/expense_record.dart';
import '../models/pet.dart';
import '../models/pet_config.dart';
import '../models/weight_record.dart';
import '../providers/event_providers.dart';
import '../providers/expense_providers.dart';
import '../providers/weight_providers.dart';
import '../repositories/default_pet_config.dart';
import '../utils/taxonomy_resolver.dart';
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
    this.baseline,
  });

  final List<WeightRecord> records;
  final double latest;
  final double max;
  final double min;
  final double average;
  final double change;
  final List<InsightTrendPoint> trend;
  final WeightUnit unit;
  final WeightBaseline? baseline;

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
    this.benchmark,
    this.acquisitionAmount,
  });

  final List<ExpenseRecord> records;
  final double total;
  final double dailyAverage;
  final double transactionAverage;
  final List<InsightRankItem> categoryRanking;
  final List<InsightTrendPoint> trend;
  final ExpenseBenchmark? benchmark;
  final double? acquisitionAmount;

  bool get hasData => records.isNotEmpty || acquisitionAmount != null;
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
    required this.commonEventHits,
  });

  final List<EventRecord> records;
  final List<InsightRankItem> typeRanking;
  final int taskCount;
  final int totalCheckins;
  final int averageStreak;
  final int? completionRate;
  final List<InsightTrendPoint> trend;
  final List<String> commonEventHits;

  bool get hasData => records.isNotEmpty;
  int get typeCount => typeRanking.length;
}

class WeightBaseline {
  const WeightBaseline({
    required this.stage,
    required this.min,
    required this.max,
    required this.average,
    required this.inRange,
    required this.deviationPercent,
  });

  final String stage;
  final double min;
  final double max;
  final double average;
  final bool inRange;
  final double deviationPercent;

  String get rangeText =>
      '${min.toStringAsFixed(0)}-${max.toStringAsFixed(0)}g';
}

class ExpenseBenchmark {
  const ExpenseBenchmark({
    required this.min,
    required this.max,
    required this.average,
  });

  final double min;
  final double max;
  final double average;

  String get rangeText =>
      '¥${min.toStringAsFixed(0)}-${max.toStringAsFixed(0)}';
}

class InsightRankItem {
  const InsightRankItem({
    required this.label,
    required this.value,
    required this.percent,
    this.count = 0,
  });

  final String label;
  final double value;
  final double percent;
  final int count;
}

class InsightTrendPoint {
  const InsightTrendPoint({required this.label, required this.value});

  final String label;
  final double value;
}

/// The latest real record date for this pet, using the same inclusion rules
/// as the period metrics (never a different pet or a system/task placeholder).
DateTime? latestInsightRecordDate({
  required WeightState weightState,
  required ExpenseState expenseState,
  required EventState eventState,
  required String petId,
  InsightType? type,
  Pet? pet,
}) {
  final dates = <String>[
    if (type == null || type == InsightType.weight)
      for (final record in weightState.records)
        if (record.petId == petId) record.date,
    if (type == null || type == InsightType.expense)
      for (final record in expenseState.records)
        if (record.petId == petId) record.date,
    if (type == null || type == InsightType.event)
      for (final record in eventState.records)
        if (record.petId == petId && !record.isCheckinTask && !record.isSystem)
          _eventDateText(record),
  ];
  DateTime? latest = (type == null || type == InsightType.expense) &&
          pet?.id == petId &&
          acquisitionExpense(pet) != null
      ? acquisitionDate(pet)
      : null;
  for (final text in dates) {
    final date = _parseMetricDate(text);
    if (date != null && (latest == null || date.isAfter(latest))) latest = date;
  }
  return latest;
}

InsightMetrics buildInsightMetrics({
  required WeightState weightState,
  required ExpenseState expenseState,
  required EventState eventState,
  required InsightScope scope,
  required DateTime focusDate,
  Pet? pet,
  PetConfig? petConfig,
}) {
  final period = buildInsightPeriod(scope, focusDate);
  bool belongsToPet(String petId) => pet == null || petId == pet.id;
  final weights = weightState.records
      .where((record) => belongsToPet(record.petId))
      .where((record) => _containsTextDate(period, record.date))
      .toList()
    ..sort((a, b) => b.date.compareTo(a.date));
  final expenses = expenseState.records
      .where((record) => belongsToPet(record.petId))
      .where((record) => _containsTextDate(period, record.date))
      .toList()
    ..sort((a, b) => b.date.compareTo(a.date));
  final petEvents =
      eventState.records.where((record) => belongsToPet(record.petId)).toList();
  final events = petEvents
      .where((record) => !record.isCheckinTask)
      .where((record) => !record.isSystem)
      .where((record) => _containsTextDate(period, _eventDateText(record)))
      .toList()
    ..sort((a, b) => _eventDateText(b).compareTo(_eventDateText(a)));
  final tasks = petEvents
      .where((record) => record.isCheckinTask)
      .where((record) => _containsTextDate(period, record.date))
      .toList();

  final allDates = <String>{};
  for (final record in [...weights, ...expenses, ...events]) {
    final dateText = switch (record) {
      WeightRecord() => record.date,
      ExpenseRecord() => record.date,
      EventRecord() => _eventDateText(record),
      _ => '',
    };
    final date = _parseMetricDate(dateText);
    if (date != null) {
      allDates.add(_dateKey(date));
    }
  }

  final breed = petConfig?.breedById(pet?.species);
  final taxonomy = TaxonomyResolver(petConfig ?? defaultPetConfig);
  return InsightMetrics(
    period: period,
    weight: _buildWeightMetrics(
      weights,
      weightState.unit,
      scope,
      pet: pet,
      breed: breed,
    ),
    expense: _buildExpenseMetrics(
      expenses,
      period,
      scope,
      breed: breed,
      taxonomy: taxonomy,
      pet: pet,
    ),
    event: _buildEventMetrics(
      events,
      tasks,
      scope,
      breed: breed,
      taxonomy: taxonomy,
    ),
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

DateTime shiftInsightFocus(DateTime focus, InsightScope scope, int direction) {
  return switch (scope) {
    InsightScope.month => DateTime(focus.year, focus.month + direction, 1),
    InsightScope.quarter => DateTime(
        focus.year,
        focus.month + direction * 3,
        1,
      ),
    InsightScope.year => DateTime(focus.year + direction, 1, 1),
    InsightScope.all => focus,
  };
}

WeightInsightMetrics _buildWeightMetrics(
  List<WeightRecord> records,
  WeightUnit unit,
  InsightScope scope, {
  Pet? pet,
  PetBreedConfig? breed,
}) {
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
      baseline: null,
    );
  }
  final weights = records.map((record) => record.grams).toList();
  final ascending = List<WeightRecord>.of(records)
    ..sort((a, b) => a.date.compareTo(b.date));
  return WeightInsightMetrics(
    records: records,
    latest: records.first.grams,
    max: weights.reduce((a, b) => a > b ? a : b),
    min: weights.reduce((a, b) => a < b ? a : b),
    average: weights.fold<double>(0, (total, value) => total + value) /
        weights.length,
    change:
        ascending.length < 2 ? 0 : ascending.last.grams - ascending.first.grams,
    trend: _weightTrend(ascending, unit, scope),
    unit: unit,
    baseline: _buildWeightBaseline(
      currentWeight: records.first.grams,
      pet: pet,
      breed: breed,
    ),
  );
}

ExpenseInsightMetrics _buildExpenseMetrics(
  List<ExpenseRecord> records,
  InsightPeriod period,
  InsightScope scope, {
  PetBreedConfig? breed,
  required TaxonomyResolver taxonomy,
  Pet? pet,
}) {
  final acquisition = acquisitionExpense(pet,
      lifetime: scope == InsightScope.all,
      start: period.start,
      end: period.end);
  final recordedTotal =
      records.fold<double>(0, (sum, record) => sum + record.amount);
  final total = recordedTotal + (acquisition ?? 0);
  final days = _periodDays(period);
  final byCategory = <String, double>{};
  final byCategoryCount = <String, int>{};
  for (final record in records) {
    final label = taxonomy.expenseLabel(record.category);
    byCategory[label] = (byCategory[label] ?? 0) + record.amount;
    byCategoryCount[label] = (byCategoryCount[label] ?? 0) + 1;
  }
  if (acquisition != null) {
    const label = '身价';
    byCategory[label] = (byCategory[label] ?? 0) + acquisition;
  }
  final ranking = byCategory.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  return ExpenseInsightMetrics(
    records: records,
    total: total,
    dailyAverage: days == 0 ? 0 : total / days,
    transactionAverage: records.isEmpty ? 0 : recordedTotal / records.length,
    acquisitionAmount: acquisition,
    categoryRanking: [
      for (final entry in ranking)
        InsightRankItem(
          label: entry.key,
          value: entry.value,
          percent: total == 0 ? 0 : entry.value / total,
          count: byCategoryCount[entry.key] ?? 0,
        ),
    ],
    trend: _sumTrend(
      records,
      scope,
      (record) => record.date,
      (record) => record.amount,
      extraDate: acquisition != null ? acquisitionDate(pet) : null,
      extraAmount: acquisition ?? 0,
    ),
    benchmark: _buildExpenseBenchmark(breed),
  );
}

EventInsightMetrics _buildEventMetrics(
  List<EventRecord> records,
  List<EventRecord> tasks,
  InsightScope scope, {
  PetBreedConfig? breed,
  required TaxonomyResolver taxonomy,
}) {
  final byType = <String, int>{};
  for (final record in records) {
    final label =
        record.isCheckinRecord ? '打卡' : taxonomy.eventLabel(record.recordType);
    byType[label] = (byType[label] ?? 0) + 1;
  }
  final ranking = byType.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  final checkins = records.where((record) => record.isCheckinRecord).toList();
  final taskIds = <String>{
    ...tasks.map((task) => task.id),
    ...checkins.map((record) => record.parentTaskId).whereType<String>(),
  };
  final totalCheckins = checkins.length;
  final averageStreak = _averageObservedCheckinStreak(checkins);
  return EventInsightMetrics(
    records: records,
    typeRanking: [
      for (final entry in ranking)
        InsightRankItem(
          label: entry.key,
          value: entry.value.toDouble(),
          percent: records.isEmpty ? 0 : entry.value / records.length,
          count: entry.value,
        ),
    ],
    taskCount: taskIds.length,
    totalCheckins: totalCheckins,
    averageStreak: averageStreak,
    // The model has no period-scoped missed-occurrence records, so a real
    // completion percentage cannot be reconstructed from task lifetime totals.
    completionRate: null,
    trend: _sumTrend(records, scope, _eventDateText, (_) => 1),
    commonEventHits: _commonEventHits(records, breed, taxonomy),
  );
}

int _averageObservedCheckinStreak(List<EventRecord> records) {
  if (records.isEmpty) return 0;
  final datesByTask = <String, Set<DateTime>>{};
  for (final record in records) {
    final date = _parseMetricDate(record.checkinDate ?? record.date);
    if (date == null) continue;
    final key = record.parentTaskId ?? 'record:${record.id}';
    datesByTask
        .putIfAbsent(key, () => <DateTime>{})
        .add(DateTime.utc(date.year, date.month, date.day));
  }
  if (datesByTask.isEmpty) return 0;

  var totalLongest = 0;
  for (final dates in datesByTask.values) {
    final sorted = dates.toList()..sort();
    var longest = 1;
    var current = 1;
    for (var index = 1; index < sorted.length; index++) {
      if (sorted[index].difference(sorted[index - 1]).inDays == 1) {
        current++;
        if (current > longest) longest = current;
      } else {
        current = 1;
      }
    }
    totalLongest += longest;
  }
  return (totalLongest / datesByTask.length).round();
}

String _eventDateText(EventRecord record) {
  if (record.isCheckinRecord && record.checkinDate != null) {
    return record.checkinDate!;
  }
  return record.date;
}

WeightBaseline? _buildWeightBaseline({
  required double currentWeight,
  required Pet? pet,
  required PetBreedConfig? breed,
}) {
  if (breed == null) return null;
  final stage = _ageStage(pet?.birthDate);
  final range = breed.weightRanges[stage] ?? breed.adultWeightRange;
  if (range == null || (range.min == 0 && range.max == 0)) return null;
  final min = range.min.toDouble();
  final max = range.max.toDouble();
  final average = range.average.toDouble();
  final deviation =
      average == 0 ? 0 : ((currentWeight - average) / average) * 100;
  return WeightBaseline(
    stage: stage,
    min: min,
    max: max,
    average: average,
    inRange: currentWeight >= min && currentWeight <= max,
    deviationPercent: deviation.toDouble(),
  );
}

ExpenseBenchmark? _buildExpenseBenchmark(PetBreedConfig? breed) {
  if (breed == null || breed.monthlyExpense.isEmpty) return null;
  final min = (breed.monthlyExpense['min'] ?? 0).toDouble();
  final max = (breed.monthlyExpense['max'] ?? 0).toDouble();
  final average = (breed.monthlyExpense['average'] ?? 0).toDouble();
  if (min == 0 && max == 0) return null;
  return ExpenseBenchmark(min: min, max: max, average: average);
}

List<String> _commonEventHits(
  List<EventRecord> records,
  PetBreedConfig? breed,
  TaxonomyResolver taxonomy,
) {
  if (breed == null || breed.commonEvents.isEmpty) return const [];
  final common = breed.commonEvents.toSet();
  final hits = <String>{};
  for (final record in records) {
    if (common.contains(record.recordType)) {
      hits.add(
        record.isCheckinRecord ? '打卡' : taxonomy.eventLabel(record.recordType),
      );
    }
  }
  return hits.toList(growable: false);
}

String _ageStage(String? birthDate) {
  final birth = birthDate == null ? null : DateTime.tryParse(birthDate);
  if (birth == null) return 'adult';
  final now = DateTime.now();
  final months = (now.year - birth.year) * 12 + now.month - birth.month;
  if (months <= 3) return 'baby';
  if (months <= 12) return 'juvenile';
  if (months <= 84) return 'adult';
  return 'senior';
}

List<InsightTrendPoint> _weightTrend(
  List<WeightRecord> records,
  WeightUnit unit,
  InsightScope scope,
) {
  final map = <String, ({double sum, int count})>{};
  for (final record in records) {
    final date = _parseMetricDate(record.date);
    if (date == null) continue;
    final key = _bucketKey(date, scope);
    final existing = map[key] ?? (sum: 0.0, count: 0);
    map[key] = (
      sum: existing.sum + gramsToWeight(record.grams, unit),
      count: existing.count + 1,
    );
  }
  return _trendFromMap(
    map.map(
      (key, value) =>
          MapEntry(key, value.count == 0 ? 0 : value.sum / value.count),
    ),
  );
}

List<InsightTrendPoint> _sumTrend<T>(List<T> records, InsightScope scope,
    String Function(T record) dateOf, double Function(T record) valueOf,
    {DateTime? extraDate, double extraAmount = 0}) {
  final map = <String, double>{};
  for (final record in records) {
    final date = _parseMetricDate(dateOf(record));
    if (date == null) continue;
    final key = _bucketKey(date, scope);
    map[key] = (map[key] ?? 0) + valueOf(record);
  }
  if (extraDate != null) {
    final key = _bucketKey(extraDate, scope);
    map[key] = (map[key] ?? 0) + extraAmount;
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
  final date = _parseMetricDate(dateText);
  if (date == null) return false;
  return period.contains(date);
}

DateTime? _parseMetricDate(String value) {
  final calendarDate = value.length >= 10 ? value.substring(0, 10) : value;
  return DateTime.tryParse(calendarDate);
}

String _dateKey(DateTime date) =>
    '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

int _periodDays(InsightPeriod period) {
  if (period.start == null || period.end == null) return 30;
  return period.end!.difference(period.start!).inDays.clamp(1, 366);
}
