import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/database_providers.dart';
import '../providers/account_storage_providers.dart';
import '../providers/session_providers.dart';
import 'api_expense_repository.dart';
import 'drift_expense_repository.dart';
import 'expense_repository.dart';
import 'in_memory_expense_repository.dart';
import 'repository_source.dart';
import 'syncing_expense_repository.dart';

ExpenseRepository createExpenseRepository(Ref ref) {
  final session = ref.watch(sessionProvider);
  final source = repositorySourceForSession(session.mode);
  if (source == RepositorySource.mock) {
    return InMemoryExpenseRepository(seedMock: true);
  }

  final apiClient = ref.watch(accountApiClientProvider);
  final local = DriftExpenseRepository(ref.watch(databaseProvider));
  if (source == RepositorySource.local) {
    return local;
  }

  var active = true;
  ref.onDispose(() => active = false);
  return SyncingExpenseRepository(
    changeStore: ref.watch(syncChangeStoreProvider),
    local: local,
    remote: ApiExpenseRepository(apiClient),
    hasRemoteSession: () async => session.isReal,
    isCurrentSession: () =>
        active && identical(ref.read(sessionProvider), session),
  );
}
