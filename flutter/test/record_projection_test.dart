import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/models/weight_record.dart';
import 'package:haypet_mobile/providers/event_providers.dart';
import 'package:haypet_mobile/providers/expense_providers.dart';
import 'package:haypet_mobile/providers/weight_providers.dart';
import 'package:haypet_mobile/repositories/default_pet_config.dart';
import 'package:haypet_mobile/utils/record_projection.dart';
import 'package:haypet_mobile/utils/weight_units.dart';
import 'package:haypet_mobile/utils/taxonomy_resolver.dart';

void main() {
  test(
      'mixed historical weights use grams for math and the chosen unit for display',
      () {
    final now = DateTime(2026, 12, 26);
    final old = WeightRecord(
        id: 'old',
        petId: 'pet',
        weight: 2,
        unit: 'kg',
        date: '2026-12-25',
        createdAt: now,
        updatedAt: now);
    final state = WeightState(
        range: WeightRange.all,
        unit: WeightUnit.pound,
        records: [
          old.copyWith(id: 'new', date: '2026-12-26', weight: 2200, unit: 'g'),
          old
        ]);
    expect(state.latestWeight, 2200);
    expect(state.change, 200);
    expect(state.average, 2100);
    final rows = buildUnifiedRecords(
        weightState: state,
        expenseState: const ExpenseState(),
        eventState: const EventState(),
        taxonomy: TaxonomyResolver(defaultPetConfig));
    expect(rows.last.trailing, '4.41');
    expect(rows.last.trailingSuffix, 'lb');
    expect(rows.last.raw, same(old));
    expect(old.weight, 2);
    expect(old.unit, 'kg');
  });

  test('weight projection separates numeric value and unit exactly once', () {
    final now = DateTime(2026, 7, 14);
    final records = buildUnifiedRecords(
      weightState: WeightState(
        records: [
          WeightRecord(
            id: 'weight-1',
            petId: 'pet-1',
            weight: 44.2,
            date: '2026-07-14T08:00:00',
            createdAt: now,
            updatedAt: now,
          ),
        ],
      ),
      expenseState: const ExpenseState(),
      eventState: const EventState(),
      taxonomy: TaxonomyResolver(defaultPetConfig),
    );

    expect(records.single.trailing, '44.2');
    expect(records.single.trailingSuffix, 'g');
    expect(
      '${records.single.trailing}${records.single.trailingSuffix}',
      '44.2g',
    );
  });
}
