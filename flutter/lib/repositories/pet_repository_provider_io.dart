import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/client.dart';
import '../providers/database_providers.dart';
import 'api_pet_repository.dart';
import 'drift_pet_repository.dart';
import 'pet_repository.dart';
import 'syncing_pet_repository.dart';

PetRepository createPetRepository(Ref ref) {
  final apiClient = ApiClient();
  final local = DriftPetRepository(ref.watch(databaseProvider));
  return SyncingPetRepository(
    local: local,
    remote: ApiPetRepository(apiClient),
    hasRemoteSession: apiClient.hasToken,
  );
}
