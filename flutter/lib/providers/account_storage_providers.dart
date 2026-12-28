import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/account_storage_scope.dart';
import '../services/account_settings_store.dart';
import '../services/sync_change_store.dart';
import 'session_providers.dart';
import 'server_endpoints_provider.dart';
import '../api/endpoints.dart';
import 'sync_change_store_factory.dart'
    if (dart.library.io) 'sync_change_store_factory_io.dart' as store_factory;
import 'account_settings_store_factory.dart'
    if (dart.library.io) 'account_settings_store_factory_io.dart'
    as settings_factory;

final accountStorageScopeProvider = Provider<AccountStorageScope>((ref) {
  final session = ref.watch(sessionProvider);
  final backend = ref.watch(accountApiClientProvider).baseUrl;
  if (session.loading || session.isDemo) {
    return AccountStorageScope.unverified(backendUrl: backend);
  }
  if (session.isVisitor) {
    // Selecting a server must not move unsynced visitor records into another namespace.
    final hasCustom = ref
        .watch(serverEndpointsProvider.select((value) => value.active != null));
    return AccountStorageScope.visitor(
        backendUrl: hasCustom ? hayPetApiBaseUrl : backend);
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
  return store_factory.createSyncChangeStore(
      ref, ref.read(accountStorageScopeProvider));
});

final accountSettingsStoreProvider = Provider<AccountSettingsStore>((ref) {
  ref.watch(accountStorageScopeProvider.select((scope) => scope.namespace));
  return settings_factory.createAccountSettingsStore(
      ref, ref.read(accountStorageScopeProvider));
});
