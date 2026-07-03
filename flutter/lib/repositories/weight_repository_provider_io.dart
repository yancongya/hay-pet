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
  final session = ref.watch(sessionProvider);
  final source = repositorySourceForSession(session.mode);
  if (source == RepositorySource.mock) {
    return InMemoryWeightRepository(seedMock: true);
  }

  final apiClient = _sessionApiClient(ref);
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

ApiClient _sessionApiClient(Ref ref) {
  return ApiClient(tokenProvider: () async => ref.read(sessionProvider).token);
}
