import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'expense_repository.dart';
import 'in_memory_expense_repository.dart';

ExpenseRepository createExpenseRepository(Ref ref) {
  return InMemoryExpenseRepository();
}
