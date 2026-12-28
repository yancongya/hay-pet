import '../models/weight_record.dart';
import 'mock_data.dart';
import 'weight_repository.dart';

class InMemoryWeightRepository implements WeightRepository {
  InMemoryWeightRepository({bool seedMock = false}) : _seedMock = seedMock;

  final bool _seedMock;
  final Map<String, List<WeightRecord>> _recordsByPet = {};

  @override
  Future<List<WeightRecord>> listWeights(String petId) async {
    _recordsByPet.putIfAbsent(petId, () => _seed(petId));
    final records = [..._recordsByPet[petId]!];
    records.sort((a, b) => b.date.compareTo(a.date));
    return records;
  }

  @override
  Future<WeightRecord?> getWeight(String petId, String id) async {
    final records = await listWeights(petId);
    return records.where((record) => record.id == id).firstOrNull;
  }

  @override
  Future<WeightRecord> createWeight(String petId, WeightDraft draft) async {
    final now = DateTime.now();
    final record = WeightRecord(
      id: 'weight-${now.microsecondsSinceEpoch}',
      petId: petId,
      weight: draft.weight,
      unit: draft.unit,
      date: draft.date,
      notes: draft.notes,
      images: draft.images,
      createdAt: now,
      updatedAt: now,
    );
    _recordsByPet.putIfAbsent(petId, () => _seed(petId));
    _recordsByPet[petId] = [record, ..._recordsByPet[petId]!];
    return record;
  }

  @override
  Future<WeightRecord> updateWeight(
    String petId,
    String id,
    WeightDraft draft,
  ) async {
    final existing = await getWeight(petId, id);
    if (existing == null) throw StateError('Weight record not found: $id');
    final updated = existing.copyWith(
      weight: draft.weight,
      unit: draft.unit,
      date: draft.date,
      notes: draft.notes,
      images: draft.images,
      updatedAt: DateTime.now(),
    );
    _recordsByPet[petId] = [
      for (final record in _recordsByPet[petId]!)
        record.id == id ? updated : record,
    ];
    return updated;
  }

  @override
  Future<void> deleteWeight(String petId, String id) async {
    _recordsByPet[petId] =
        (await listWeights(petId)).where((record) => record.id != id).toList();
  }

  List<WeightRecord> _seed(String petId) {
    return _seedMock && demoSamplePetIds.contains(petId)
        ? mockWeightRecords(petId)
        : [];
  }
}
