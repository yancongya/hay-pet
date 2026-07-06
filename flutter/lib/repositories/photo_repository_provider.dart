import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/client.dart';
import '../providers/data_mode_provider.dart';
import '../providers/session_providers.dart';
import '../repositories/repository_source.dart';
import 'api_photo_repository.dart';
import 'in_memory_photo_repository.dart';
import 'photo_repository.dart';

final photoRepositoryProvider = Provider<PhotoRepository>((ref) {
  final mode = ref.watch(dataModeProvider);
  if (mode.repositorySource == RepositorySource.remote) {
    return ApiPhotoRepository(
      ApiClient(tokenProvider: () async => ref.read(sessionProvider).token),
    );
  }
  return InMemoryPhotoRepository(seedMock: mode.isDemo);
});
