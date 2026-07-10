import '../models/pet_config.dart';

abstract class PetConfigRepository {
  Future<PetConfig> loadConfig({bool forceRefresh = false});
}
