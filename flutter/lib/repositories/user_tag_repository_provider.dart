import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../api/client.dart';
import '../providers/session_providers.dart';
import 'api_user_tag_repository.dart';
import 'in_memory_user_tag_repository.dart';
import 'repository_source.dart';
import 'user_tag_repository.dart';

UserTagRepository createUserTagRepository(Ref ref) {
  final source = repositorySourceForSession(ref.watch(sessionProvider).mode);
  if (source == RepositorySource.remote) {
    return ApiUserTagRepository(
        ApiClient(tokenProvider: () async => ref.read(sessionProvider).token));
  }
  return InMemoryUserTagRepository();
}
