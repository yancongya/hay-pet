import 'package:drift/drift.dart';

/// Drift's beforeOpen executor must also be intercepted to inject migration faults.
class MigrationExecutorUser implements QueryExecutorUser {
  MigrationExecutorUser(this.user, this.interceptor, {this.beforeMigration});
  final QueryExecutorUser user;
  final QueryInterceptor interceptor;
  final Future<void> Function()? beforeMigration;

  @override
  int get schemaVersion => user.schemaVersion;

  @override
  Future<void> beforeOpen(
      QueryExecutor executor, OpeningDetails details) async {
    await beforeMigration?.call();
    await user.beforeOpen(executor.interceptWith(interceptor), details);
  }
}
