import '../models/event_record.dart';

abstract class EventRepository {
  Future<List<EventRecord>> listEvents(String petId);

  Future<EventRecord?> getEvent(String petId, String id);

  Future<EventRecord> createEvent(String petId, EventDraft draft);

  Future<EventRecord> updateEvent(
    String petId,
    String id,
    EventDraft draft,
  );

  Future<void> deleteEvent(String petId, String id);
}
