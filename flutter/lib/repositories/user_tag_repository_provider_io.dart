import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/database_providers.dart';
import '../providers/account_storage_providers.dart';
import '../providers/session_providers.dart';
import 'api_user_tag_repository.dart';
import 'drift_user_tag_repository.dart';
import 'in_memory_user_tag_repository.dart';
import 'repository_source.dart';
import 'syncing_user_tag_repository.dart';
import 'user_tag_repository.dart';

UserTagRepository createUserTagRepository(Ref ref) {
  final session = ref.watch(sessionProvider);
  final source = repositorySourceForSession(session.mode);
  if (source == RepositorySource.mock) return InMemoryUserTagRepository();
  final local = DriftUserTagRepository(ref.watch(databaseProvider));
  if (source == RepositorySource.local) return local;
  final apiClient = ref.watch(accountApiClientProvider);
  var active = true;
  ref.onDispose(() => active = false);
  return SyncingUserTagRepository(
      changeStore: ref.watch(syncChangeStoreProvider),
      local: local,
      remote: ApiUserTagRepository(apiClient),
      hasRemoteSession: () async => session.isReal,
      isCurrentSession: () =>
          active && identical(ref.read(sessionProvider), session));
}
