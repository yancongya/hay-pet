import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/utils/weight_units.dart';

void main() {
  test('converts supported units to grams', () {
    expect(weightToGrams(1, 'g'), 1);
    expect(weightToGrams(1.2, 'kg'), 1200);
    expect(weightToGrams(1, 'lb'), closeTo(453.59237, 0.00001));
  });

  test('formats grams in selected display unit', () {
    expect(formatWeight(42, WeightUnit.gram), '42.0 g');
    expect(formatWeight(1200, WeightUnit.kilogram), '1.20 kg');
    expect(formatWeight(453.59237, WeightUnit.pound), '1.00 lb');
  });
}
