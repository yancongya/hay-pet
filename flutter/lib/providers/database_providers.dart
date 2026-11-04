import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../database/app_database.dart';
import 'account_storage_providers.dart';

final databaseProvider = Provider<AppDatabase>((ref) {
  ref.watch(accountStorageScopeProvider.select((scope) => scope.namespace));
  final database =
      AppDatabase.open(scope: ref.read(accountStorageScopeProvider));
  ref.onDispose(database.close);
  return database;
});
