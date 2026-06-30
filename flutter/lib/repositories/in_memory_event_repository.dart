import '../models/event_record.dart';
import 'event_repository.dart';

class InMemoryEventRepository implements EventRepository {
  final List<EventRecord> _events = [];

  @override
  Future<List<EventRecord>> listEvents(String petId) async {
    return _events.where((e) => e.petId == petId).toList();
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
}
