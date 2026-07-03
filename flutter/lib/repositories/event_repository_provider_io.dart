import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/client.dart';
import '../providers/database_providers.dart';
import '../providers/session_providers.dart';
import 'api_event_repository.dart';
import 'drift_event_repository.dart';
import 'event_repository.dart';
import 'in_memory_event_repository.dart';
import 'repository_source.dart';
import 'syncing_event_repository.dart';

EventRepository createEventRepository(Ref ref) {
  final session = ref.watch(sessionProvider);
  final source = repositorySourceForSession(session.mode);
  if (source == RepositorySource.mock) {
    return InMemoryEventRepository(seedMock: true);
  }

  final apiClient = _sessionApiClient(ref);
  final local = DriftEventRepository(ref.watch(databaseProvider));
  if (source == RepositorySource.local) {
    return local;
  }

  return SyncingEventRepository(
    local: local,
    remote: ApiEventRepository(apiClient),
    hasRemoteSession: () async => ref.read(sessionProvider).isReal,
  );
}

ApiClient _sessionApiClient(Ref ref) {
  return ApiClient(tokenProvider: () async => ref.read(sessionProvider).token);
}
