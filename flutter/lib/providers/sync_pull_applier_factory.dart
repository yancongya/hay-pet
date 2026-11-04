import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/sync_pull_applier_stub.dart';
import '../services/account_settings_store.dart';
import 'account_storage_providers.dart';
import 'session_providers.dart';

SyncPullApplier createSyncPullApplier(Ref ref) {
  final session = ref.watch(sessionProvider);
  final scope = ref.watch(accountStorageScopeProvider);
  var active = true;
  ref.onDispose(() => active = false);
  return SyncPullApplier(
    settingsStore: AccountSettingsStore(scope),
    changeStore: ref.watch(syncChangeStoreProvider),
    isCurrentSession: () =>
        active &&
        identical(ref.read(sessionProvider), session) &&
        ref.read(accountStorageScopeProvider).namespace == scope.namespace,
  );
}
