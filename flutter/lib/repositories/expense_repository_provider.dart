import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/client.dart';
import '../providers/session_providers.dart';
import 'api_expense_repository.dart';
import 'expense_repository.dart';
import 'in_memory_expense_repository.dart';
import 'repository_source.dart';

ExpenseRepository createExpenseRepository(Ref ref) {
  final source = repositorySourceForSession(ref.watch(sessionProvider).mode);
  if (source == RepositorySource.remote) {
    return ApiExpenseRepository(ApiClient());
  }
  return InMemoryExpenseRepository(seedMock: source == RepositorySource.mock);
}
