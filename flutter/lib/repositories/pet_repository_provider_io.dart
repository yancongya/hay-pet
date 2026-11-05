import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/database_providers.dart';
import '../providers/account_storage_providers.dart';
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

  final apiClient = ref.watch(accountApiClientProvider);
  final database = ref.watch(databaseProvider);
  final local = DriftPetRepository(database,
      localDeletionNamespace: ref.read(accountStorageScopeProvider).namespace);
  if (source == RepositorySource.local) {
    return local;
  }

  var active = true;
  ref.onDispose(() => active = false);
  return SyncingPetRepository(
    changeStore: ref.watch(syncChangeStoreProvider),
    local: local,
    database: database,
    remote: ApiPetRepository(apiClient),
    hasRemoteSession: () async => session.isReal,
    isCurrentSession: () =>
        active && identical(ref.read(sessionProvider), session),
  );
}
