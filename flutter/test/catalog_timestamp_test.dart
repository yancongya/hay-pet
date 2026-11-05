import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/models/pet.dart';
import 'package:haypet_mobile/models/user_tag.dart';

void main() {
  for (final stamp in [
    '2026-11-05T08:00:00.123456',
    '2026-11-05T08:00:00.123456Z',
    '2026-11-05T16:00:00.123456+08:00',
  ]) {
    test('catalog versions retain UTC microseconds: $stamp', () {
      final fields = {
        'id': 'catalog-id',
        'name': 'Test',
        'type': 'parrot',
        'scope': 'event',
        'created_at': stamp,
        'updated_at': stamp,
        'deleted_at': stamp,
      };
      final pet = Pet.fromJson(fields);
      final tag = UserTag.fromJson(fields);
      final expected = DateTime.utc(2026, 11, 5, 8, 0, 0, 123, 456);
      for (final value in [
        pet.createdAt,
        pet.updatedAt,
        tag.createdAt,
        tag.updatedAt,
        tag.deletedAt
      ]) {
        expect(value, expected);
        expect(value!.isUtc, isTrue);
      }
    });
  }
}
