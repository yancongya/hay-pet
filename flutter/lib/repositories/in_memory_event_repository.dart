import '../models/event_record.dart';
import 'event_repository.dart';
import 'mock_data.dart';

class InMemoryEventRepository implements EventRepository {
  InMemoryEventRepository({bool seedMock = false}) : _seedMock = seedMock;

  final bool _seedMock;
  final List<EventRecord> _events = [];
  final Set<String> _seededPets = {};

  void _seedOnce(String petId) {
    if (_seedMock &&
        demoSamplePetIds.contains(petId) &&
        _seededPets.add(petId)) {
      _events.addAll(mockEventRecords(petId));
    }
  }

  @override
  Future<List<EventRecord>> listEvents(String petId) async {
    _seedOnce(petId);
    return _events.where((e) => e.petId == petId).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
  }

  @override
  Future<EventRecord?> getEvent(String petId, String id) async {
    _seedOnce(petId);
    return _events.where((e) => e.petId == petId && e.id == id).firstOrNull;
  }

  @override
  Future<EventRecord> createEvent(String petId, EventDraft draft) async {
    _seedOnce(petId);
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
    _seedOnce(petId);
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
    _seedOnce(petId);
    _events.removeWhere((e) => e.petId == petId && e.id == id);
  }
}
