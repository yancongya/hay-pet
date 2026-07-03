import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/client.dart';
import '../providers/session_providers.dart';
import 'api_event_repository.dart';
import 'event_repository.dart';
import 'in_memory_event_repository.dart';
import 'repository_source.dart';

EventRepository createEventRepository(Ref ref) {
  final session = ref.watch(sessionProvider);
  final source = repositorySourceForSession(session.mode);
  if (source == RepositorySource.remote) {
    return ApiEventRepository(_sessionApiClient(ref));
  }
  return InMemoryEventRepository(seedMock: source == RepositorySource.mock);
}

ApiClient _sessionApiClient(Ref ref) {
  return ApiClient(tokenProvider: () async => ref.read(sessionProvider).token);
}
