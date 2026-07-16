import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/models/event_record.dart';
import 'package:haypet_mobile/repositories/in_memory_event_repository.dart';

void main() {
  test('in-memory events preserve synchronized check-in fields', () async {
    final repository = InMemoryEventRepository();
    final record = await repository.createEvent(
      'pet-1',
      const EventDraft(
        recordType: 'checkin',
        description: '晨间练习',
        date: '2026-07-15',
        eventCategory: 'checkin_task',
        recurrenceType: 'daily',
        reminderTime: '08:30',
        nextDueDate: '2026-07-15',
        tagIds: ['tag-course'],
        totalCheckins: 2,
        streak: 2,
      ),
    );

    expect(record.isCheckinTask, isTrue);
    expect(record.nextDueDate, '2026-07-15');
    expect(record.reminderTime, '08:30');
    expect(record.tagIds, ['tag-course']);
    expect(record.totalCheckins, 2);
    expect(record.streak, 2);
  });
}
