import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/session_providers.dart';
import 'api_expense_repository.dart';
import 'expense_repository.dart';
import 'in_memory_expense_repository.dart';
import 'repository_source.dart';

ExpenseRepository createExpenseRepository(Ref ref) {
  final session = ref.watch(sessionProvider);
  final source = repositorySourceForSession(session.mode);
  if (source == RepositorySource.remote) {
    return ApiExpenseRepository(ref.watch(accountApiClientProvider));
  }
  return InMemoryExpenseRepository(seedMock: source == RepositorySource.mock);
}
