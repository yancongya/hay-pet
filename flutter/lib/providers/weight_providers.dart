import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/saved_record_creation.dart';
import '../models/weight_record.dart';
import '../repositories/weight_repository.dart';
import '../repositories/weight_repository_provider.dart'
    if (dart.library.io) '../repositories/weight_repository_provider_io.dart';
import '../utils/weight_units.dart';
import '../utils/user_facing_error.dart';
import 'pet_providers.dart';

final weightRepositoryProvider = Provider<WeightRepository>((ref) {
  return createWeightRepository(ref);
});

class WeightState {
  final List<WeightRecord> records;
  final WeightUnit unit;
  final WeightRange range;
  final bool loading;
  final String? error;

  const WeightState({
    this.records = const [],
    this.unit = WeightUnit.gram,
    this.range = WeightRange.month,
    this.loading = false,
    this.error,
  });

  List<WeightRecord> get filteredRecords {
    final cutoff = range.cutoff;
    if (cutoff == null) return records;
    return records.where((record) {
      final date = DateTime.tryParse(record.date);
      return date == null || !date.isBefore(cutoff);
    }).toList();
  }

  WeightRecord? get latest => filteredRecords.firstOrNull;

  double? get latestWeight => latest?.grams;

  /// The dashboard and recent records use all dated records, independent of
  /// the optional historical-chart range. Notifier records are newest-first.
  WeightRecord? get latestAcrossHistory => records.firstOrNull;
  double? get latestWeightAcrossHistory => latestAcrossHistory?.grams;
  double get changeAcrossHistory =>
      records.length < 2 ? 0 : records[0].grams - records[1].grams;

  double get change {
    final visible = filteredRecords;
    if (visible.length < 2) return 0;
    return visible[0].grams - visible[1].grams;
  }

  double get average {
    final visible = filteredRecords;
    if (visible.isEmpty) return 0;
    final sum =
        visible.fold<double>(0, (total, record) => total + record.grams);
    return sum / visible.length;
  }

  WeightState copyWith({
    List<WeightRecord>? records,
    WeightUnit? unit,
    WeightRange? range,
    bool? loading,
    String? error,
  }) {
    return WeightState(
      records: records ?? this.records,
      unit: unit ?? this.unit,
      range: range ?? this.range,
      loading: loading ?? this.loading,
      error: error,
    );
  }
}

enum WeightRange {
  month('Month'),
  year('Year'),
  all('All');

  const WeightRange(this.label);

  final String label;

  DateTime? get cutoff {
    final now = DateTime.now();
    return switch (this) {
      WeightRange.month => now.subtract(const Duration(days: 31)),
      WeightRange.year => DateTime(now.year - 1, now.month, now.day),
      WeightRange.all => null,
    };
  }
}

class WeightNotifier extends StateNotifier<WeightState> {
  WeightNotifier(this._repository, this._ref) : super(const WeightState()) {
    loadWeights();
  }

  final WeightRepository _repository;
  final Ref _ref;

  String? get _activePetId => _ref.read(petStateProvider).activePet?.id;

  Future<void> loadWeights() async {
    final petId = _activePetId;
    if (petId == null) {
      state = const WeightState();
      return;
    }
    state = state.copyWith(loading: true);
    try {
      final records = await _repository.listWeights(petId);
      state = state.copyWith(
        records: [...records]..sort(_sortDesc),
        loading: false,
      );
    } catch (error) {
      state = state.copyWith(
        loading: false,
        error: userFacingError(error, fallback: '体重记录加载失败，请稍后重试'),
      );
    }
  }

  Future<void> addWeight(WeightDraft draft) async {
    final petId = _activePetId;
    if (petId == null) return;
    final saved = await recoverSavedRecord<WeightRecord>(
        () => _repository.createWeight(petId, draft));
    final record = saved.record;
    state = state.copyWith(
      records: [
        record,
        ...state.records.where((current) => current.id != record.id),
      ]..sort(_sortDesc),
      error: saved.warning,
    );
  }

  Future<void> updateWeight(String id, WeightDraft draft) async {
    final petId = _activePetId;
    if (petId == null) return;
    final updated = await _repository.updateWeight(petId, id, draft);
    state = state.copyWith(
      records: [
        for (final record in state.records) record.id == id ? updated : record,
      ]..sort(_sortDesc),
    );
  }

  Future<void> deleteWeight(String id) async {
    final petId = _activePetId;
    if (petId == null) return;
    await _repository.deleteWeight(petId, id);
    state = state.copyWith(
      records: state.records.where((record) => record.id != id).toList(),
    );
  }

  void setUnit(WeightUnit unit) {
    state = state.copyWith(unit: unit);
  }

  void setRange(WeightRange range) {
    state = state.copyWith(range: range);
  }
}

int _sortDesc(WeightRecord a, WeightRecord b) {
  final dateOrder = b.date.compareTo(a.date);
  if (dateOrder != 0) return dateOrder;
  final createdAtOrder = b.createdAt.compareTo(a.createdAt);
  if (createdAtOrder != 0) return createdAtOrder;
  return b.id.compareTo(a.id);
}

final StateNotifierProvider<WeightNotifier, WeightState> weightStateProvider =
    StateNotifierProvider<WeightNotifier, WeightState>((ref) {
  ref.listen(petStateProvider.select((state) => state.activePet?.id), (_, __) {
    ref.read(weightStateProvider.notifier).loadWeights();
  });
  return WeightNotifier(ref.watch(weightRepositoryProvider), ref);
});
