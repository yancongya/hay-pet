import '../models/sync_apply_result.dart';

class SyncPullApplier {
  const SyncPullApplier({Object? database});

  Future<SyncApplySummary> applyChanges(List<dynamic> changes) async {
    return SyncApplySummary(applied: 0, skipped: changes.length);
  }
}
