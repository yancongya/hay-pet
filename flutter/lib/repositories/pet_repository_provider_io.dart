import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/client.dart';
import '../providers/database_providers.dart';
import '../providers/session_providers.dart';
import 'api_pet_repository.dart';
import 'drift_pet_repository.dart';
import 'in_memory_pet_repository.dart';
import 'pet_repository.dart';
import 'repository_source.dart';
import 'syncing_pet_repository.dart';

PetRepository createPetRepository(Ref ref) {
  final session = ref.watch(sessionProvider);
  final source = repositorySourceForSession(session.mode);
  if (source == RepositorySource.mock) {
    return InMemoryPetRepository(seedMock: true);
  }

  final apiClient = _sessionApiClient(ref);
  final local = DriftPetRepository(ref.watch(databaseProvider));
  if (source == RepositorySource.local) {
    return local;
  }

  return SyncingPetRepository(
    local: local,
    remote: ApiPetRepository(apiClient),
    hasRemoteSession: () async => ref.read(sessionProvider).isReal,
  );
}

ApiClient _sessionApiClient(Ref ref) {
  return ApiClient(tokenProvider: () async => ref.read(sessionProvider).token);
}
