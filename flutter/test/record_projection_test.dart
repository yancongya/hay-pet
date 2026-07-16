import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/models/weight_record.dart';
import 'package:haypet_mobile/providers/event_providers.dart';
import 'package:haypet_mobile/providers/expense_providers.dart';
import 'package:haypet_mobile/providers/weight_providers.dart';
import 'package:haypet_mobile/repositories/default_pet_config.dart';
import 'package:haypet_mobile/utils/record_projection.dart';
import 'package:haypet_mobile/utils/taxonomy_resolver.dart';

void main() {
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
