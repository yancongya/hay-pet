import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../api/client.dart';
import '../providers/database_providers.dart';
import '../providers/session_providers.dart';
import 'api_user_tag_repository.dart';
import 'drift_user_tag_repository.dart';
import 'in_memory_user_tag_repository.dart';
import 'repository_source.dart';
import 'syncing_user_tag_repository.dart';
import 'user_tag_repository.dart';

UserTagRepository createUserTagRepository(Ref ref) {
  final source = repositorySourceForSession(ref.watch(sessionProvider).mode);
  if (source == RepositorySource.mock) return InMemoryUserTagRepository();
  final local = DriftUserTagRepository(ref.watch(databaseProvider));
  if (source == RepositorySource.local) return local;
  return SyncingUserTagRepository(
      local: local,
      remote: ApiUserTagRepository(ApiClient(
          tokenProvider: () async => ref.read(sessionProvider).token)),
      hasRemoteSession: () async => ref.read(sessionProvider).isReal);
}
