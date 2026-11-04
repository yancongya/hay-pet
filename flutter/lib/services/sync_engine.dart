import 'dart:async';

import '../api/client.dart';
import '../models/sync_change.dart';
import '../utils/api_timestamp.dart';
import 'sync_change_store.dart';

typedef PushPending = Future<SyncPushSummary> Function({Set<String>? localIds});

class SyncEngine {
  const SyncEngine({
    required ApiClient apiClient,
    required SyncChangeStore store,
    this.isCurrentSession,
  })  : _apiClient = apiClient,
        _store = store;

  final ApiClient _apiClient;
  final SyncChangeStore _store;
  final bool Function()? isCurrentSession;

  void _checkSession() {
    if (isCurrentSession?.call() == false) {
      throw StateError('登录账号已变更，请重试');
    }
  }

  // The queue is shared across engines. Do not hold the store's operation queue
  // during HTTP: new edits must remain enqueueable while a push is in flight.
  static Future<void>? _pushes;

  Future<SyncPushSummary> pushPending({Set<String>? localIds}) async {
    final selection = localIds == null ? null : Set<String>.of(localIds);
    return withPushLock((push) => push(localIds: selection));
  }

  /// Creation reserves the same gate before making a new outbox row visible.
  /// A background request cannot submit it before its first result is resolved.
  Future<T> withPushLock<T>(
      Future<T> Function(PushPending push) operation) async {
    final previous = _pushes;
    final completion = Completer<void>();
    _pushes = completion.future;
    try {
      if (previous != null) await previous;
      _checkSession();
      return await operation(_pushPending);
    } finally {
      if (identical(_pushes, completion.future)) _pushes = null;
      completion.complete();
    }
  }

  Future<SyncPushSummary> _pushPending({Set<String>? localIds}) async {
    _checkSession();
    final pending = (await _store.listPending())
        .where(
            (change) => localIds == null || localIds.contains(change.localId))
        .toList();
    _checkSession();
    if (pending.isEmpty) {
      return const SyncPushSummary(accepted: 0, rejected: 0, skipped: 0);
    }

    final data = await _apiClient.post(
      '/sync/push',
      body: {
        'changes': pending.map((change) => change.toPushJson()).toList(),
      },
    );
    _checkSession();
    final resultDetails = _parsePushResults(data, pending);

    final acceptedKeys = <(String, String)>{};
    final skippedKeys = <(String, String)>{};
    final resultReasons = <(String, String), String>{};
    final resultVersions = <(String, String), DateTime>{};
    var accepted = 0;
    var rejected = 0;
    var skipped = 0;

    for (final result in resultDetails) {
      final key = _entityKey(result.entityType, result.entityId);
      final reason = result.reason;
      final version = result.effectiveUpdatedAt;
      if (version != null) resultVersions[key] = version;
      if (reason != null && reason.trim().isNotEmpty) {
        resultReasons[key] = reason;
      }
      switch (result.status) {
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

    final acknowledgedLocalIds = <String>{};
    final acknowledgedVersions = <String, DateTime>{};
    final retryErrors = <String, String>{};
    for (final change in pending) {
      final key = _entityKey(change.entityType, change.entityId);
      if (acceptedKeys.contains(key) || skippedKeys.contains(key)) {
        acknowledgedLocalIds.add(change.localId);
        final version = resultVersions[key];
        if (version != null) acknowledgedVersions[change.localId] = version;
      } else {
        retryErrors[change.localId] = resultReasons[key] ?? '服务器未接受该变更';
      }
    }

    await _store.reconcilePush(
      submitted: pending,
      acknowledgedLocalIds: acknowledgedLocalIds,
      acknowledgedVersions: acknowledgedVersions,
      retryErrors: retryErrors,
      isCurrentSession: isCurrentSession,
    );
    return SyncPushSummary(
      accepted: accepted,
      rejected: rejected,
      skipped: skipped,
      results: resultDetails,
    );
  }
}

List<SyncPushResultDetail> _parsePushResults(
  Object? data,
  List<PendingSyncChange> submitted,
) {
  if (data is! Map<String, dynamic> || data['results'] is! List) {
    throw const FormatException(
        'Invalid sync push response: expected results list');
  }

  final submittedKeys = {
    for (final change in submitted)
      _entityKey(change.entityType, change.entityId),
  };
  final seenKeys = <(String, String)>{};
  final results = <SyncPushResultDetail>[];
  // Validate the entire receipt before counting or acknowledging any entry.
  for (final raw in data['results'] as List) {
    if (raw is! Map<String, dynamic>) {
      throw const FormatException('Invalid sync push result: expected object');
    }
    final entityType = raw['entity_type'];
    final entityId = raw['entity_id'];
    final status = raw['status'];
    final reason = raw['reason'];
    final effectiveVersion = raw['effective_updated_at'];
    if (entityType is! String ||
        entityType.trim().isEmpty ||
        entityId is! String ||
        entityId.trim().isEmpty ||
        status is! String ||
        (raw.containsKey('reason') && reason is! String) ||
        (raw.containsKey('effective_updated_at') &&
            effectiveVersion is! String)) {
      throw const FormatException(
          'Invalid sync push result: invalid field type');
    }
    if (status != 'accepted' && status != 'skipped' && status != 'rejected') {
      throw const FormatException('Invalid sync push result: unknown status');
    }
    final key = _entityKey(entityType, entityId);
    if (!submittedKeys.contains(key)) {
      throw const FormatException(
          'Invalid sync push result: unsubmitted entity');
    }
    if (!seenKeys.add(key)) {
      throw const FormatException('Invalid sync push result: duplicate entity');
    }
    results.add(
      SyncPushResultDetail(
        entityType: entityType,
        entityId: entityId,
        status: status,
        reason: reason as String?,
        effectiveUpdatedAt: effectiveVersion is String
            ? parseApiTimestamp(effectiveVersion)
            : null,
      ),
    );
  }
  return results;
}

(String, String) _entityKey(String entityType, String entityId) {
  return (entityType, entityId);
}
