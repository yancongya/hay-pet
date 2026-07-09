import '../api/client.dart';
import '../models/sync_change.dart';
import 'sync_change_store.dart';

class SyncEngine {
  const SyncEngine({
    required ApiClient apiClient,
    required SyncChangeStore store,
  })  : _apiClient = apiClient,
        _store = store;

  final ApiClient _apiClient;
  final SyncChangeStore _store;

  Future<SyncPushSummary> pushPending() async {
    final pending = await _store.listPending();
    if (pending.isEmpty) {
      return const SyncPushSummary(accepted: 0, rejected: 0, skipped: 0);
    }

    final data = await _apiClient.post(
      '/sync/push',
      body: {
        'changes': pending.map((change) => change.toPushJson()).toList(),
      },
    );
    final results = data is Map<String, dynamic> && data['results'] is List
        ? data['results'] as List
        : const [];

    final acceptedKeys = <String>{};
    final skippedKeys = <String>{};
    final resultDetails = <SyncPushResultDetail>[];
    final resultReasons = <String, String>{};
    var accepted = 0;
    var rejected = 0;
    var skipped = 0;

    for (final raw in results.whereType<Map<String, dynamic>>()) {
      final entityType = raw['entity_type']?.toString() ?? '';
      final entityId = raw['entity_id']?.toString() ?? '';
      final status = raw['status']?.toString() ?? 'unknown';
      final reason = raw['reason']?.toString();
      final key = _entityKey(
        entityType,
        entityId,
      );
      resultDetails.add(
        SyncPushResultDetail(
          entityType: entityType,
          entityId: entityId,
          status: status,
          reason: reason,
        ),
      );
      if (reason != null && reason.trim().isNotEmpty) {
        resultReasons[key] = reason;
      }
      switch (status) {
        case 'accepted':
          accepted += 1;
          acceptedKeys.add(key);
          break;
        case 'skipped':
          skipped += 1;
          skippedKeys.add(key);
          break;
        case 'rejected':
          rejected += 1;
          break;
      }
    }

    final remaining = pending
        .map((change) {
          final key = _entityKey(change.entityType, change.entityId);
          if (acceptedKeys.contains(key) || skippedKeys.contains(key)) {
            return null;
          }
          return change.copyWith(
            retryCount: change.retryCount + 1,
            lastError: resultReasons[key] ?? '服务器未接受该变更',
          );
        })
        .whereType<PendingSyncChange>()
        .toList();

    await _store.replaceAll(remaining);
    return SyncPushSummary(
      accepted: accepted,
      rejected: rejected,
      skipped: skipped,
      results: resultDetails,
    );
  }
}

String _entityKey(String entityType, String entityId) {
  return '$entityType::$entityId';
}
