enum WeightUnit {
  gram('g'),
  kilogram('kg'),
  pound('lb');

  const WeightUnit(this.label);

  final String label;
}

double weightToGrams(double value, String unit) {
  return switch (unit) {
    'kg' => value * 1000,
    'lb' => value * 453.59237,
    _ => value,
  };
}

double gramsToWeight(double grams, WeightUnit unit) {
  return switch (unit) {
    WeightUnit.kilogram => grams / 1000,
    WeightUnit.pound => grams / 453.59237,
    WeightUnit.gram => grams,
  };
}

String formatWeight(double grams, WeightUnit unit) {
  final value = gramsToWeight(grams, unit);
  final decimals = unit == WeightUnit.gram ? 1 : 2;
  return '${value.toStringAsFixed(decimals)} ${unit.label}';
}

class WeightValueForSave {
  const WeightValueForSave({required this.weight, required this.unit});

  final double weight;
  final String unit;
}

WeightValueForSave weightValueForSave({
  required double enteredValue,
  double? initialDisplayedValue,
  required WeightUnit displayUnit,
  double? originalWeight,
  String? originalUnit,
}) {
  if (originalWeight != null &&
      originalUnit != null &&
      enteredValue == initialDisplayedValue) {
    return WeightValueForSave(weight: originalWeight, unit: originalUnit);
  }
  return WeightValueForSave(
    weight: weightToGrams(enteredValue, displayUnit.label),
    unit: 'g',
  );
}
