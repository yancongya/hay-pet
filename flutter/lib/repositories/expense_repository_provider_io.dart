import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/client.dart';
import '../providers/database_providers.dart';
import 'api_expense_repository.dart';
import 'drift_expense_repository.dart';
import 'expense_repository.dart';
import 'syncing_expense_repository.dart';

ExpenseRepository createExpenseRepository(Ref ref) {
  final apiClient = ApiClient();
  final local = DriftExpenseRepository(ref.watch(databaseProvider));
  return SyncingExpenseRepository(
    local: local,
    remote: ApiExpenseRepository(apiClient),
    hasRemoteSession: apiClient.hasToken,
  );
}
