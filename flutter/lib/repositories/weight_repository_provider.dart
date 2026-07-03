import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/client.dart';
import '../providers/session_providers.dart';
import 'api_weight_repository.dart';
import 'in_memory_weight_repository.dart';
import 'repository_source.dart';
import 'weight_repository.dart';

WeightRepository createWeightRepository(Ref ref) {
  final source = repositorySourceForSession(ref.watch(sessionProvider).mode);
  if (source == RepositorySource.remote) {
    return ApiWeightRepository(ApiClient());
  }
  return InMemoryWeightRepository(seedMock: source == RepositorySource.mock);
}
