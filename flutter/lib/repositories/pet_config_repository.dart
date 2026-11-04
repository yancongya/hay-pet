import '../models/pet_config.dart';

enum PetConfigSource { backend, cache, bundled }

class PetConfigLoadResult {
  const PetConfigLoadResult({
    required this.config,
    required this.source,
    this.error,
  });

  final PetConfig config;
  final PetConfigSource source;
  final Object? error;
}

abstract class PetConfigRepository {
  Future<PetConfig> loadConfig({bool forceRefresh = false});

  Future<PetConfigLoadResult> loadConfigResult({bool forceRefresh = false});
}
