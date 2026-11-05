import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/drift_sync_change_store.dart';
import '../services/native_remote_pet_deletion_recovery.dart';
import '../services/remote_pet_deletion_recovery.dart';
import 'account_storage_providers.dart';
import 'session_providers.dart';

RemotePetDeletionRecovery createRemotePetDeletionRecovery(Ref ref) {
  final scope = ref.watch(accountStorageScopeProvider);
  final session = ref.watch(sessionProvider);
  final store = ref.watch(syncChangeStoreProvider);
  if (!scope.isAccount || !session.isReal || store is! DriftSyncChangeStore) {
    return const RemotePetDeletionRecovery();
  }
  var active = true;
  ref.onDispose(() => active = false);
  return NativeRemotePetDeletionRecovery(
    store: store,
    apiClient: ref.watch(accountApiClientProvider),
    isCurrentSession: () =>
        active &&
        identical(ref.read(sessionProvider), session) &&
        ref.read(accountStorageScopeProvider).namespace == scope.namespace,
  );
}
