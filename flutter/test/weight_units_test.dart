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

  test(
      'preserves raw legacy values and units when the displayed value is unchanged',
      () {
    final saved = weightValueForSave(
      enteredValue: 1.2,
      initialDisplayedValue: 1.2,
      displayUnit: WeightUnit.kilogram,
      originalWeight: 1.2,
      originalUnit: 'kg',
    );

    expect(saved.weight, 1.2);
    expect(saved.unit, 'kg');
  });

  test('converts changed edits and new values to grams', () {
    final edited = weightValueForSave(
      enteredValue: 1.3,
      initialDisplayedValue: 1.2,
      displayUnit: WeightUnit.kilogram,
      originalWeight: 1.2,
      originalUnit: 'kg',
    );
    final added = weightValueForSave(
      enteredValue: 0.5,
      displayUnit: WeightUnit.kilogram,
    );

    expect(edited.weight, 1300);
    expect(edited.unit, 'g');
    expect(added.weight, 500);
    expect(added.unit, 'g');
  });
}
