import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/database_providers.dart';
import '../providers/account_storage_providers.dart';
import '../providers/native_media_providers.dart';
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

  final database = ref.watch(databaseProvider);
  final media = ref.watch(nativeMediaStoreProvider);
  final local = DriftPhotoRepository(database, media: media);
  if (source == RepositorySource.local) {
    return local;
  }

  final apiClient = ref.watch(accountApiClientProvider);
  var active = true;
  ref.onDispose(() => active = false);
  return SyncingPhotoRepository(
    changeStore: ref.watch(syncChangeStoreProvider),
    local: local,
    database: database,
    media: media,
    remote: ApiPhotoRepository(apiClient),
    hasRemoteSession: () async => session.isReal,
    isCurrentSession: () =>
        active && identical(ref.read(sessionProvider), session),
  );
}
