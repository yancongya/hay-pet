import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/models/event_record.dart';
import 'package:haypet_mobile/models/expense_record.dart';
import 'package:haypet_mobile/models/weight_record.dart';
import 'package:haypet_mobile/services/sync_change_builder.dart';

void main() {
  final expected = DateTime.utc(2026, 11, 3, 4, 5, 6, 123, 456);
  for (final timestamp in [
    '2026-11-03T04:05:06.123456',
    '2026-11-03T04:05:06.123456Z',
    '2026-11-03T12:05:06.123456+08:00',
  ]) {
    for (final type in ['weight', 'expense', 'event']) {
      test('$type interprets $timestamp as the same UTC instant', () {
        const recordDate = '2026-11-03T12:30:00+08:00';
        final data = {
          'id': 'record-1',
          'pet_id': 'pet-1',
          'weight': 42.5,
          'amount': 123.45,
          'record_type': 'lesson',
          'date': recordDate,
          'created_at': timestamp,
          'updated_at': timestamp,
        };
        final change = switch (type) {
          'weight' => weightSyncChange(
              record: WeightRecord.fromJson(data), action: 'update'),
          'expense' => expenseSyncChange(
              record: ExpenseRecord.fromJson(data), action: 'update'),
          _ => eventSyncChange(
              record: EventRecord.fromJson(data), action: 'update'),
        };
        expect(change.updatedAt, expected);
        expect(change.data!['created_at'], expected.toIso8601String());
        expect(change.data!['updated_at'], expected.toIso8601String());
        expect(change.data!['date'], recordDate);
        final withoutUpdate = {...data}..remove('updated_at');
        final createdAt = switch (type) {
          'weight' => WeightRecord.fromJson(withoutUpdate).updatedAt,
          'expense' => ExpenseRecord.fromJson(withoutUpdate).updatedAt,
          _ => EventRecord.fromJson(withoutUpdate).updatedAt,
        };
        expect(createdAt.isUtc, isTrue);
        expect(createdAt, expected);
      });
    }
  }
}
