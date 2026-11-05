import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/media_access_service.dart';
import 'account_storage_providers.dart';
import 'session_providers.dart';

final mediaAccessProvider = Provider<MediaAccessService>((ref) {
  final session = ref.watch(sessionProvider);
  final scope = ref.watch(accountStorageScopeProvider);
  final client = ref.watch(accountApiClientProvider);
  var active = true;
  final service = MediaAccessService(
    client: client,
    authenticated: session.isReal && !session.loading,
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
