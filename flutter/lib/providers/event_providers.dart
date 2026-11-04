import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/event_record.dart';
import '../models/saved_record_creation.dart';
import '../repositories/event_repository.dart';
import '../repositories/event_repository_provider.dart'
    if (dart.library.io) '../repositories/event_repository_provider_io.dart';
import '../utils/user_facing_error.dart';
import 'pet_providers.dart';

final eventRepositoryProvider = Provider<EventRepository>((ref) {
  return createEventRepository(ref);
});

class EventState {
  final List<EventRecord> records;
  final bool loading;
  final String? error;

  const EventState({
    this.records = const [],
    this.loading = false,
    this.error,
  });

  List<EventRecord> get checkinTasks =>
      records.where((r) => r.isCheckinTask).toList();

  List<EventRecord> get pendingTasks {
    final today = _dateOnly(DateTime.now());
    return checkinTasks
        .where((t) =>
            t.nextDueDate != null &&
            _dateOnly(DateTime.parse(t.nextDueDate!)).compareTo(today) <= 0)
        .toList()
      ..sort((a, b) => (a.nextDueDate ?? '').compareTo(b.nextDueDate ?? ''));
  }

  List<EventRecord> get upcomingTasks {
    final today = _dateOnly(DateTime.now());
    final weekLater = today.add(const Duration(days: 7));
    return checkinTasks.where((t) {
      if (t.nextDueDate == null) return false;
      final due = DateTime.tryParse(t.nextDueDate!);
      if (due == null) return false;
      final dueDate = _dateOnly(due);
      return dueDate.isAfter(today) && !dueDate.isAfter(weekLater);
    }).toList()
      ..sort((a, b) => (a.nextDueDate ?? '').compareTo(b.nextDueDate ?? ''));
  }

  List<EventRecord> get sortedRecords =>
      List.of(records)..sort((a, b) => b.date.compareTo(a.date));

  List<EventRecord> get checkinRecords =>
      records.where((r) => r.isCheckinRecord).toList();

  List<({String type, int count})> get byType {
    final map = <String, int>{};
    for (final r in records) {
      map[r.recordType] = (map[r.recordType] ?? 0) + 1;
    }
    final entries = map.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return entries.map((e) => (type: e.key, count: e.value)).toList();
  }

  int getCountdown(EventRecord task) {
    if (task.nextDueDate == null) return 0;
    final due = DateTime.tryParse(task.nextDueDate!);
    if (due == null) return 0;
    final today = _dateOnly(DateTime.now());
    final dueDate = _dateOnly(due);
    return dueDate.difference(today).inDays;
  }

  EventState copyWith({
    List<EventRecord>? records,
    bool? loading,
    String? error,
  }) {
    return EventState(
      records: records ?? this.records,
      loading: loading ?? this.loading,
      error: error,
    );
  }
}

DateTime _dateOnly(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

String _dateStr(DateTime dt) =>
    '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';

int _sortDesc(EventRecord a, EventRecord b) => b.date.compareTo(a.date);

class EventNotifier extends StateNotifier<EventState> {
  EventNotifier(this._repository, this._ref) : super(const EventState()) {
    loadEvents();
  }

  final EventRepository _repository;
  final Ref _ref;

  String? get _activePetId => _ref.read(petStateProvider).activePet?.id;

  Future<void> loadEvents() async {
    final petId = _activePetId;
    if (petId == null) {
      state = const EventState();
      return;
    }
    state = state.copyWith(loading: true);
    try {
      final records = await _repository.listEvents(petId);
      state = state.copyWith(records: records, loading: false);
    } catch (error) {
      state = state.copyWith(
        loading: false,
        error: userFacingError(error, fallback: '事件记录加载失败，请稍后重试'),
      );
    }
  }

  Future<void> addRecord(EventDraft draft) async {
    final petId = _activePetId;
    if (petId == null) return;
    final saved = await recoverSavedRecord<EventRecord>(
        () => _repository.createEvent(petId, draft));
    final record = saved.record;
    state = state.copyWith(
      records: [
        record,
        ...state.records.where((current) => current.id != record.id),
      ]..sort(_sortDesc),
      error: saved.warning,
    );
  }

  Future<void> updateRecord(String id, EventDraft draft) async {
    final petId = _activePetId;
    if (petId == null) return;
    final updated = await _repository.updateEvent(petId, id, draft);
    state = state.copyWith(
      records: [
        for (final r in state.records) r.id == id ? updated : r,
      ]..sort(_sortDesc),
    );
  }

  Future<void> deleteRecord(String id) async {
    final petId = _activePetId;
    if (petId == null) return;
    await _repository.deleteEvent(petId, id);
    state = state.copyWith(
      records: state.records.where((r) => r.id != id).toList(),
    );
  }

  /// Complete a check-in for a recurring task.
  Future<bool> completeCheckin(String taskId) async {
    final task = state.records.where((r) => r.id == taskId).firstOrNull;
    if (task == null || !task.isCheckinTask) return false;

    final petId = _activePetId;
    if (petId == null) return false;

    final now = DateTime.now();
    final today = _dateStr(now);
    final checkinNum = (task.totalCheckins) + 1;

    final wasMissed =
        task.nextDueDate != null && today.compareTo(task.nextDueDate!) > 0;

    // 1. Create checkin record
    final checkinDraft = EventDraft(
      recordType: task.recordType,
      description: '${task.description} - 第$checkinNum次打卡',
      date: now.toIso8601String(),
      eventCategory: 'checkin_record',
      parentTaskId: taskId,
      checkinDate: today,
      tagIds: task.tagIds,
    );
    final saved = await recoverSavedRecord<EventRecord>(
        () => _repository.createEvent(petId, checkinDraft));
    final checkinRecord = saved.record;

    // 2. Update task stats
    final nextDue = _calculateNextDue(task);
    final updateDraft = EventDraft(
      recordType: task.recordType,
      description: task.description,
      date: task.date,
      notes: task.notes,
      images: task.images,
      metadata: task.metadata,
      tagIds: task.tagIds,
      eventCategory: task.eventCategory,
      recurrenceType: task.recurrenceType,
      recurrenceInterval: task.recurrenceInterval,
      reminderTime: task.reminderTime,
      totalCheckins: checkinNum,
      missedCount: wasMissed
          ? (task.missedCount - 1).clamp(0, task.missedCount)
          : task.missedCount,
      streak: task.streak + 1,
      lastCheckinDate: today,
      nextDueDate: nextDue,
      parentTaskId: task.parentTaskId,
      checkinDate: task.checkinDate,
    );
    final updatedTask =
        await _repository.updateEvent(petId, taskId, updateDraft);

    state = state.copyWith(
      records: [
        for (final r in state.records)
          if (r.id != checkinRecord.id) r.id == taskId ? updatedTask : r,
        checkinRecord,
      ]..sort(_sortDesc),
      error: saved.warning,
    );
    return true;
  }

  /// Calculate next due date from recurrence rules.
  String? _calculateNextDue(EventRecord task) {
    if (task.recurrenceType == 'none') return null;
    final last = task.nextDueDate ?? _dateStr(DateTime.now());
    final date = DateTime.tryParse(last);
    if (date == null) return null;
    final interval = task.recurrenceInterval;

    DateTime next;
    switch (task.recurrenceType) {
      case 'daily':
        next = date.add(Duration(days: interval));
      case 'weekly':
        next = date.add(Duration(days: 7 * interval));
      case 'monthly':
        next = DateTime(date.year, date.month + interval, date.day);
      case 'yearly':
        next = DateTime(date.year + interval, date.month, date.day);
      default:
        return null;
    }
    return _dateStr(next);
  }

  /// Create a new check-in task with defaults.
  Future<EventRecord?> createCheckinTask(EventDraft draft) async {
    final petId = _activePetId;
    if (petId == null) return null;

    final today = _dateStr(DateTime.now());
    final taskDraft = EventDraft(
      recordType: draft.recordType,
      description: draft.description,
      date: today,
      notes: draft.notes,
      images: draft.images,
      eventCategory: 'checkin_task',
      recurrenceType: draft.recurrenceType,
      recurrenceInterval: draft.recurrenceInterval,
      reminderTime: draft.reminderTime,
      tagIds: draft.tagIds,
      totalCheckins: 0,
      missedCount: 0,
      streak: 0,
      nextDueDate: today,
    );
    final saved = await recoverSavedRecord<EventRecord>(
        () => _repository.createEvent(petId, taskDraft));
    final record = saved.record;
    state = state.copyWith(
      records: [
        record,
        ...state.records.where((current) => current.id != record.id),
      ]..sort(_sortDesc),
      error: saved.warning,
    );
    return record;
  }
}

final StateNotifierProvider<EventNotifier, EventState> eventStateProvider =
    StateNotifierProvider<EventNotifier, EventState>((ref) {
  ref.listen(petStateProvider.select((state) => state.activePet?.id), (_, __) {
    ref.read(eventStateProvider.notifier).loadEvents();
  });
  return EventNotifier(ref.watch(eventRepositoryProvider), ref);
});
