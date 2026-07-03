import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/client.dart';
import '../providers/database_providers.dart';
import '../providers/session_providers.dart';
import 'api_weight_repository.dart';
import 'drift_weight_repository.dart';
import 'in_memory_weight_repository.dart';
import 'repository_source.dart';
import 'syncing_weight_repository.dart';
import 'weight_repository.dart';

WeightRepository createWeightRepository(Ref ref) {
  final source = repositorySourceForSession(ref.watch(sessionProvider).mode);
  if (source == RepositorySource.mock) {
    return InMemoryWeightRepository(seedMock: true);
  }

  final apiClient = ApiClient();
  final local = DriftWeightRepository(ref.watch(databaseProvider));
  if (source == RepositorySource.local) {
    return local;
  }

  return SyncingWeightRepository(
    local: local,
    remote: ApiWeightRepository(apiClient),
    hasRemoteSession: () async => ref.read(sessionProvider).isReal,
  );
}
