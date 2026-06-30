import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/models/weight_record.dart';
import 'package:haypet_mobile/repositories/drift_weight_repository.dart';

void main() {
  test('creates updates and deletes weight records with Drift', () async {
    final database = AppDatabase.memory();
    addTearDown(database.close);
    final repository = DriftWeightRepository(database);

    final created = await repository.createWeight(
      'pet-test',
      const WeightDraft(
        weight: 42.5,
        unit: 'g',
        date: '2026-06-29',
        notes: 'Morning',
      ),
    );
    expect(created.weight, 42.5);

    final updated = await repository.updateWeight(
      'pet-test',
      created.id,
      const WeightDraft(weight: 43, unit: 'g', date: '2026-06-30'),
    );
    expect(updated.weight, 43);

    await repository.deleteWeight('pet-test', created.id);
    expect(await repository.getWeight('pet-test', created.id), isNull);
  });
}
