import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/account_storage_scope.dart';
import '../services/sync_change_store.dart';
import 'session_providers.dart';

final accountStorageScopeProvider = Provider<AccountStorageScope>((ref) {
  final session = ref.watch(sessionProvider);
  final backend = ref.watch(accountApiClientProvider).baseUrl;
  if (session.loading || session.isDemo) {
    return AccountStorageScope.unverified(backendUrl: backend);
  }
  if (session.isVisitor) {
    return AccountStorageScope.visitor(backendUrl: backend);
  }
  if (session.accountUserId != null &&
      session.accountBackend == normalizeAccountBackend(backend)) {
    return AccountStorageScope.account(
        backendUrl: backend, userId: session.accountUserId!);
  }
  return AccountStorageScope.unverified(backendUrl: backend);
});

final syncChangeStoreProvider = Provider<SyncChangeStore>((ref) {
  ref.watch(accountStorageScopeProvider.select((scope) => scope.namespace));
  return SyncChangeStore.scoped(ref.read(accountStorageScopeProvider));
});
