import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/client.dart';
import '../providers/database_providers.dart';
import '../providers/session_providers.dart';
import 'api_photo_repository.dart';
import 'drift_photo_repository.dart';
import 'in_memory_photo_repository.dart';
import 'photo_repository.dart';
import 'repository_source.dart';
import 'syncing_photo_repository.dart';

PhotoRepository createPhotoRepository(Ref ref) {
  final session = ref.watch(sessionProvider);
  final source = repositorySourceForSession(session.mode);
  if (source == RepositorySource.mock) {
    return InMemoryPhotoRepository(seedMock: true);
  }

  final local = DriftPhotoRepository(ref.watch(databaseProvider));
  if (source == RepositorySource.local) {
    return local;
  }

  return SyncingPhotoRepository(
    local: local,
    remote: ApiPhotoRepository(
      ApiClient(tokenProvider: () async => ref.read(sessionProvider).token),
    ),
    hasRemoteSession: () async => ref.read(sessionProvider).isReal,
  );
}
