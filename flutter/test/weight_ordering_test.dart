import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/models/pet.dart';
import 'package:haypet_mobile/models/weight_record.dart';
import 'package:haypet_mobile/providers/pet_providers.dart';
import 'package:haypet_mobile/providers/weight_providers.dart';
import 'package:haypet_mobile/repositories/drift_weight_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_pet_repository.dart';
import 'package:haypet_mobile/repositories/weight_repository.dart';

const _tiedDate = '2026-11-03T09:30';

void main() {
  late InMemoryPetRepository pets;
  late String petId;

  setUp(() async {
    pets = InMemoryPetRepository();
    final pet = await pets.createPet(
      const PetDraft(name: 'Ordering', type: 'cat'),
    );
    petId = pet.id;
  });

  WeightRecord record(
    String id, {
    String date = _tiedDate,
    String createdAt = '2026-11-03T01:30:00.123456',
    double weight = 42,
  }) {
    return WeightRecord(
      id: id,
      petId: petId,
      date: date,
      weight: weight,
      createdAt: DateTime.parse(createdAt),
      updatedAt: DateTime.parse(createdAt),
    );
  }

  Future<ProviderContainer> load(WeightRepository repository) async {
    final container = ProviderContainer(overrides: [
      petRepositoryProvider.overrideWithValue(pets),
      weightRepositoryProvider.overrideWithValue(repository),
    ]);
    addTearDown(container.dispose);
    await container.read(petStateProvider.notifier).loadPets();
    final notifier = container.read(weightStateProvider.notifier);
    notifier.setRange(WeightRange.all);
    await notifier.loadWeights();
    expect(container.read(weightStateProvider).error, isNull);
    return container;
  }

  test('load and reload sort immutable repository results by creation then ID',
      () async {
    final older = record('z-older');
    final lower = record(
      'A-newer',
      createdAt: '2026-11-03T01:30:00.123457',
      weight: 43,
    );
    final higher = record(
      'a-newer',
      createdAt: '2026-11-03T01:30:00.123457',
      weight: 44,
    );
    final repository = _UnorderedWeightRepository([older, lower, higher]);
    final container = await load(repository);
    final notifier = container.read(weightStateProvider.notifier);

    void expectLatest(double weight) {
      final state = container.read(weightStateProvider);
      expect(state.records.map((item) => item.id),
          [higher.id, lower.id, older.id]);
      expect(state.latest?.id, higher.id);
      expect(state.latestWeight, weight);
    }

    expectLatest(44);
    expect(container.read(weightStateProvider).change, 1);
    expect(repository.records.map((item) => item.id),
        [older.id, lower.id, higher.id]);
    repository.records = repository.records.reversed.toList();
    await notifier.loadWeights();
    expectLatest(44);

    await notifier.updateWeight(
      older.id,
      const WeightDraft(weight: 99, date: _tiedDate),
    );
    expectLatest(44);
    await notifier.updateWeight(
      higher.id,
      const WeightDraft(weight: 45, date: _tiedDate),
    );
    expectLatest(45);
    repository.records = repository.records.reversed.toList();
    await notifier.loadWeights();
    expectLatest(45);
    expect(container.read(weightStateProvider).latest?.createdAt,
        higher.createdAt);
  });

  test(
      'add and date edits preserve date priority and reorder ties after reload',
      () async {
    final current = record('z-current');
    final newer = record(
      'a-newer',
      createdAt: '2026-11-03T01:31:00',
      weight: 44,
    );
    final repository = _UnorderedWeightRepository([current])
      ..nextCreatedRecord = newer;
    final container = await load(repository);
    final notifier = container.read(weightStateProvider.notifier);

    await notifier.addWeight(
      const WeightDraft(weight: 44, date: _tiedDate),
    );
    expect(container.read(weightStateProvider).latest?.id, newer.id);
    await notifier.loadWeights();
    expect(container.read(weightStateProvider).latestWeight, 44);

    await notifier.updateWeight(
      newer.id,
      const WeightDraft(weight: 44, date: '2026-11-03T09:29'),
    );
    expect(container.read(weightStateProvider).latest?.id, current.id);
    await notifier.loadWeights();
    expect(container.read(weightStateProvider).latest?.id, current.id);

    await notifier.updateWeight(
      newer.id,
      const WeightDraft(weight: 45, date: _tiedDate),
    );
    expect(container.read(weightStateProvider).latest?.id, newer.id);
    await notifier.loadWeights();
    expect(container.read(weightStateProvider).latestWeight, 45);
  });

  test('Drift-backed latest survives updates and a new provider loading cache',
      () async {
    final database = AppDatabase.memory();
    addTearDown(database.close);
    final repository = DriftWeightRepository(database);
    final older = record('z-older', createdAt: '2026-11-03T01:30:00');
    final lower = record('A-newer', createdAt: '2026-11-03T01:30:10');
    final higher = record(
      'a-newer',
      createdAt: '2026-11-03T01:30:10',
      weight: 44,
    );
    for (final item in [older, lower, higher]) {
      await repository.upsertWeight(item);
    }
    final container = await load(repository);
    expect(container.read(weightStateProvider).latest?.id, higher.id);
    await container.read(weightStateProvider.notifier).updateWeight(
          older.id,
          const WeightDraft(weight: 99, date: _tiedDate),
        );
    await container.read(weightStateProvider.notifier).updateWeight(
          higher.id,
          const WeightDraft(weight: 45, date: _tiedDate),
        );
    expect(container.read(weightStateProvider).latestWeight, 45);

    final reloaded = await load(DriftWeightRepository(database));
    final state = reloaded.read(weightStateProvider);
    expect(
        state.records.map((item) => item.id), [higher.id, lower.id, older.id]);
    expect(state.latest?.id, higher.id);
    expect(state.latestWeight, 45);
    expect(state.latest?.createdAt, higher.createdAt);
  });
}

class _UnorderedWeightRepository implements WeightRepository {
  _UnorderedWeightRepository(this.records);

  List<WeightRecord> records;
  WeightRecord? nextCreatedRecord;

  @override
  Future<List<WeightRecord>> listWeights(String petId) async =>
      List.unmodifiable(records.where((record) => record.petId == petId));

  @override
  Future<WeightRecord?> getWeight(String petId, String id) async => records
      .where((record) => record.petId == petId && record.id == id)
      .firstOrNull;

  @override
  Future<WeightRecord> createWeight(String petId, WeightDraft draft) async {
    final record = nextCreatedRecord!.copyWith(
      petId: petId,
      weight: draft.weight,
      date: draft.date,
    );
    records.add(record);
    return record;
  }

  @override
  Future<WeightRecord> updateWeight(
    String petId,
    String id,
    WeightDraft draft,
  ) async {
    final existing = (await getWeight(petId, id))!;
    final updated = existing.copyWith(
      weight: draft.weight,
      date: draft.date,
      updatedAt: DateTime.now(),
    );
    records = [
      for (final record in records) record.id == id ? updated : record
    ];
    return updated;
  }

  @override
  Future<void> deleteWeight(String petId, String id) async {
    records.removeWhere((record) => record.petId == petId && record.id == id);
  }
}
