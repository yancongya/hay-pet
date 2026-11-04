import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/account_settings_store.dart';
import '../services/account_storage_scope.dart';
import '../services/drift_account_settings_store.dart';
import '../services/drift_sync_change_store.dart';
import 'account_storage_providers.dart';
import 'database_providers.dart';

AccountSettingsStore createAccountSettingsStore(
    Ref ref, AccountStorageScope scope) {
  final queue = ref.watch(syncChangeStoreProvider);
  if (queue is! DriftSyncChangeStore) {
    throw StateError('原生设置必须使用账号数据库同步队列');
  }
  return DriftAccountSettingsStore(ref.watch(databaseProvider),
      scope: scope, changeStore: queue);
}
