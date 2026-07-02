import '../models/event_record.dart';
import 'event_repository.dart';

class InMemoryEventRepository implements EventRepository {
  final List<EventRecord> _events = [];

  @override
  Future<List<EventRecord>> listEvents(String petId) async {
    if (_events.where((e) => e.petId == petId).isEmpty) {
      _events.addAll(_seed(petId));
    }
    return _events.where((e) => e.petId == petId).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
  }

  @override
  Future<EventRecord?> getEvent(String petId, String id) async {
    return _events.where((e) => e.petId == petId && e.id == id).firstOrNull;
  }

  @override
  Future<EventRecord> createEvent(String petId, EventDraft draft) async {
    final now = DateTime.now();
    final record = EventRecord(
      id: 'evt-${now.microsecondsSinceEpoch}',
      petId: petId,
      recordType: draft.recordType,
      description: draft.description,
      date: draft.date,
      notes: draft.notes,
      images: draft.images,
      eventCategory: draft.eventCategory,
      recurrenceType: draft.recurrenceType,
      recurrenceInterval: draft.recurrenceInterval,
      reminderTime: draft.reminderTime,
      nextDueDate: draft.nextDueDate,
      createdAt: now,
      updatedAt: now,
    );
    _events.add(record);
    return record;
  }

  @override
  Future<EventRecord> updateEvent(
      String petId, String id, EventDraft draft) async {
    final index = _events.indexWhere((e) => e.petId == petId && e.id == id);
    if (index == -1) throw StateError('Event not found: $id');
    final updated = _events[index].copyWith(
      recordType: draft.recordType,
      description: draft.description,
      date: draft.date,
      notes: draft.notes,
      images: draft.images,
      eventCategory: draft.eventCategory,
      recurrenceType: draft.recurrenceType,
      recurrenceInterval: draft.recurrenceInterval,
      reminderTime: draft.reminderTime,
      nextDueDate: draft.nextDueDate,
      updatedAt: DateTime.now(),
    );
    _events[index] = updated;
    return updated;
  }

  @override
  Future<void> deleteEvent(String petId, String id) async {
    _events.removeWhere((e) => e.petId == petId && e.id == id);
  }

  List<EventRecord> _seed(String petId) {
    final now = DateTime.now();
    return [
      EventRecord(
        id: '$petId-event-1',
        petId: petId,
        recordType: 'vaccination',
        description: '年度疫苗',
        date: '2026-06-28',
        notes: '状态正常',
        createdAt: now,
        updatedAt: now,
      ),
      EventRecord(
        id: '$petId-event-2',
        petId: petId,
        recordType: 'checkin',
        description: '早晨打卡',
        date: '2026-06-30',
        notes: '活力满满',
        eventCategory: 'checkin_record',
        parentTaskId: '$petId-task-1',
        checkinDate: '2026-06-30',
        createdAt: now,
        updatedAt: now,
      ),
      EventRecord(
        id: '$petId-event-3',
        petId: petId,
        recordType: 'checkup',
        description: '常规体检',
        date: '2026-06-15',
        notes: '注意体重变化',
        createdAt: now,
        updatedAt: now,
      ),
      EventRecord(
        id: '$petId-task-1',
        petId: petId,
        recordType: 'checkin',
        description: '晨间打卡',
        date: '2026-06-30',
        eventCategory: 'checkin_task',
        recurrenceType: 'daily',
        recurrenceInterval: 1,
        nextDueDate: '2026-07-01',
        createdAt: now,
        updatedAt: now,
      ),
    ];
  }
}
