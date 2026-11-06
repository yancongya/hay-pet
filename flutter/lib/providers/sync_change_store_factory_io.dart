import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/account_storage_scope.dart';
import '../services/drift_sync_change_store.dart';
import '../services/sync_change_store.dart';
import 'database_providers.dart';
import 'native_media_providers.dart';

SyncChangeStore createSyncChangeStore(Ref ref, AccountStorageScope scope) =>
    DriftSyncChangeStore(ref.watch(databaseProvider),
        scope: scope, media: ref.watch(nativeMediaStoreProvider));
