import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/session_providers.dart';
import 'api_event_repository.dart';
import 'event_repository.dart';
import 'in_memory_event_repository.dart';
import 'repository_source.dart';

EventRepository createEventRepository(Ref ref) {
  final session = ref.watch(sessionProvider);
  final source = repositorySourceForSession(session.mode);
  if (source == RepositorySource.remote) {
    return ApiEventRepository(ref.watch(accountApiClientProvider));
  }
  return InMemoryEventRepository(seedMock: source == RepositorySource.mock);
}
