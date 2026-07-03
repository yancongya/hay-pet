import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/client.dart';
import '../providers/database_providers.dart';
import '../providers/session_providers.dart';
import 'api_expense_repository.dart';
import 'drift_expense_repository.dart';
import 'expense_repository.dart';
import 'in_memory_expense_repository.dart';
import 'repository_source.dart';
import 'syncing_expense_repository.dart';

ExpenseRepository createExpenseRepository(Ref ref) {
  final source = repositorySourceForSession(ref.watch(sessionProvider).mode);
  if (source == RepositorySource.mock) {
    return InMemoryExpenseRepository(seedMock: true);
  }

  final apiClient = ApiClient();
  final local = DriftExpenseRepository(ref.watch(databaseProvider));
  if (source == RepositorySource.local) {
    return local;
  }

  return SyncingExpenseRepository(
    local: local,
    remote: ApiExpenseRepository(apiClient),
    hasRemoteSession: () async => ref.read(sessionProvider).isReal,
  );
}
