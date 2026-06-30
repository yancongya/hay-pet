import '../models/weight_record.dart';

abstract class WeightRepository {
  Future<List<WeightRecord>> listWeights(String petId);

  Future<WeightRecord?> getWeight(String petId, String id);

  Future<WeightRecord> createWeight(String petId, WeightDraft draft);

  Future<WeightRecord> updateWeight(
    String petId,
    String id,
    WeightDraft draft,
  );

  Future<void> deleteWeight(String petId, String id);
}
