import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/client.dart';
import '../providers/session_providers.dart';
import 'api_weight_repository.dart';
import 'in_memory_weight_repository.dart';
import 'repository_source.dart';
import 'weight_repository.dart';

WeightRepository createWeightRepository(Ref ref) {
  final session = ref.watch(sessionProvider);
  final source = repositorySourceForSession(session.mode);
  if (source == RepositorySource.remote) {
    return ApiWeightRepository(_sessionApiClient(ref));
  }
  return InMemoryWeightRepository(seedMock: source == RepositorySource.mock);
}

ApiClient _sessionApiClient(Ref ref) {
  return ApiClient(tokenProvider: () async => ref.read(sessionProvider).token);
}
