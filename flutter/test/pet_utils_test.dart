import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/utils/pet_utils.dart';

void main() {
  group('pet calendar durations', () {
    final now = DateTime(2026, 11, 3);

    test('counts completed calendar months consistently for age and care', () {
      expect(ageText('2024-04-10', now: now), '2岁6个月');
      expect(contractDurationText('2024-04-10', now: now), '2年6个月');
    });

    test('does not complete a month before the matching day at month end', () {
      expect(ageText('2026-01-31', now: DateTime(2026, 2, 28)), '不足1个月');
      expect(ageText('2026-01-31', now: DateTime(2026, 3, 31)), '2个月');
    });

    test('future dates are clamped to less than one month', () {
      expect(ageText('2026-11-04', now: now), '不足1个月');
      expect(contractDurationText('2027-01-01', now: now), '不足1个月');
    });

    test('keeps missing and invalid date behavior', () {
      expect(ageText(null, now: now), isNull);
      expect(contractDurationText('', now: now), isNull);
      expect(ageText('not-a-date', now: now), 'not-a-date');
    });
  });
}
