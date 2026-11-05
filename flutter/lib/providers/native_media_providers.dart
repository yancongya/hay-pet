import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/native_media_store.dart';
import 'account_storage_providers.dart';
import 'database_providers.dart';
import 'session_providers.dart';

final nativeMediaStoreProvider = Provider<NativeMediaStore>((ref) {
  final session = ref.watch(sessionProvider);
  final scope = ref.watch(accountStorageScopeProvider);
  var active = true;
  ref.onDispose(() => active = false);
  return NativeMediaStore(ref.watch(databaseProvider),
      scope: scope,
      isCurrentSession: () =>
          active && identical(ref.read(sessionProvider), session));
});
