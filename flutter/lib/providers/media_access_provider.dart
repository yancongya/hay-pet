import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/media_access_service.dart';
import '../services/media_use.dart';
import 'account_storage_providers.dart';
import 'media_local_readers_factory.dart'
    if (dart.library.io) 'media_local_readers_factory_io.dart' as local_factory;
import 'session_providers.dart';

final mediaLocalReadersProvider = Provider<MediaLocalReaders?>(
    (ref) => local_factory.createMediaLocalReaders(ref));

final mediaUseFactoryProvider = Provider<MediaUseFactory?>(
    (ref) => local_factory.createMediaUseFactory(ref));

final mediaAccessProvider = Provider<MediaAccessService>((ref) {
  final session = ref.watch(sessionProvider);
  final scope = ref.watch(accountStorageScopeProvider);
  final client = ref.watch(accountApiClientProvider);
  // Demo data exists only in session-owned in-memory repositories. Native
  // media use claims need a verified, durable account namespace; there must
  // be no native media claims or store access for a temporary demo editor.
  final local = session.isDemo ? null : ref.watch(mediaLocalReadersProvider);
  var active = true;
  final service = MediaAccessService(
    client: client,
    authenticated: session.isReal && !session.loading,
    localUrlReader: local?.readUrl,
    localBytesReader: local?.readBytes,
    localUseFactory: session.isDemo ? null : ref.watch(mediaUseFactoryProvider),
    isCurrentSession: () =>
        active &&
        identical(ref.read(sessionProvider), session) &&
        identical(ref.read(accountApiClientProvider), client) &&
        ref.read(accountStorageScopeProvider).namespace == scope.namespace,
  );
  ref.onDispose(() {
    active = false;
    service.dispose();
  });
  return service;
});
