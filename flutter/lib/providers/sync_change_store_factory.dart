import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/account_storage_scope.dart';
import '../services/sync_change_store.dart';

SyncChangeStore createSyncChangeStore(Ref ref, AccountStorageScope scope) =>
    SyncChangeStore.scoped(scope);
