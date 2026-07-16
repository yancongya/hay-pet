import '../models/event_record.dart';
import 'event_repository.dart';
import 'mock_data.dart';

class InMemoryEventRepository implements EventRepository {
  InMemoryEventRepository({bool seedMock = false}) : _seedMock = seedMock;

  final bool _seedMock;
  final List<EventRecord> _events = [];

  @override
  Future<List<EventRecord>> listEvents(String petId) async {
    if (_events.where((e) => e.petId == petId).isEmpty) {
      if (_seedMock) _events.addAll(mockEventRecords(petId));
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
      metadata: draft.metadata,
      tagIds: draft.tagIds,
      eventCategory: draft.eventCategory,
      recurrenceType: draft.recurrenceType,
      recurrenceInterval: draft.recurrenceInterval,
      reminderTime: draft.reminderTime,
      totalCheckins: draft.totalCheckins ?? 0,
      missedCount: draft.missedCount ?? 0,
      streak: draft.streak ?? 0,
      lastCheckinDate: draft.lastCheckinDate,
      parentTaskId: draft.parentTaskId,
      checkinDate: draft.checkinDate,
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
      metadata: draft.metadata,
      tagIds: draft.tagIds,
      eventCategory: draft.eventCategory,
      recurrenceType: draft.recurrenceType,
      recurrenceInterval: draft.recurrenceInterval,
      reminderTime: draft.reminderTime,
      totalCheckins: draft.totalCheckins,
      missedCount: draft.missedCount,
      streak: draft.streak,
      lastCheckinDate: draft.lastCheckinDate,
      parentTaskId: draft.parentTaskId,
      checkinDate: draft.checkinDate,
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
}
