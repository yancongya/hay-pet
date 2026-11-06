import 'dart:async';
import 'dart:convert';

import '../api/client.dart';
import '../models/sync_change.dart';
import '../utils/api_timestamp.dart';
import '../utils/user_facing_error.dart';
import 'sync_change_store.dart';
import 'settings_field_protocol.dart';
import 'sync_media_references.dart';

typedef PushPending = Future<SyncPushSummary> Function({
  Set<String>? localIds,
  void Function(List<PendingSyncChange>)? onSubmitted,
});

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

  Future<SyncPushSummary> _pushPending({
    Set<String>? localIds,
    void Function(List<PendingSyncChange>)? onSubmitted,
  }) async {
    _checkSession();
    final queued = await _store.listPending();
    _checkSession();
    final selected = queued
        .where(
            (change) => localIds == null || localIds.contains(change.localId))
        .toList();
    final byEntity = {
      for (final change in queued) (change.entityType, change.entityId): change,
    };
    final dependencies = <String, List<PendingSyncChange>>{};
    final included = selected.map((change) => change.localId).toSet();
    var expanded = true;
    while (expanded) {
      expanded = false;
      for (final change in queued) {
        if (!included.contains(change.localId)) continue;
        final required = [
          for (final key in _dependencyKeys(change))
            if (byEntity[key] != null) byEntity[key]!,
        ];
        dependencies[change.localId] = required;
        for (final dependency in required) {
          if (dependency.action != 'delete' &&
              included.add(dependency.localId)) {
            expanded = true;
          }
        }
      }
    }

    // Pet -> uploaded photo/audio -> lesson event. Each wave must receive
    // acknowledgements before dependents can enter their upload/HTTP phase.
    final remaining =
        queued.where((change) => included.contains(change.localId)).toList();
    final confirmed = <String>{};
    var summary = const SyncPushSummary(accepted: 0, rejected: 0, skipped: 0);
    while (remaining.isNotEmpty) {
      final current = await _store.listPending();
      _checkSession();
      final snapshots = {
        for (final change in current)
          change.localId: jsonEncode(change.toJson()),
      };
      final pendingEntities = {
        for (final change in current) (change.entityType, change.entityId),
      };
      final ready = remaining
          .where((change) =>
              snapshots[change.localId] == jsonEncode(change.toJson()) &&
              (dependencies[change.localId] ?? const []).every((dependency) =>
                  dependency.action != 'delete' &&
                  confirmed.contains(dependency.localId)) &&
              !_dependencyKeys(change).any(pendingEntities.contains))
          .toList();
      if (ready.isEmpty) break;
      remaining.removeWhere((change) => ready.contains(change));
      final batch = await _pushBatch(ready, onSubmitted: onSubmitted);
      _checkSession();
      summary = SyncPushSummary(
        accepted: summary.accepted + batch.accepted,
        rejected: summary.rejected + batch.rejected,
        skipped: summary.skipped + batch.skipped,
        results: [...summary.results, ...batch.results],
      );
      for (final change in ready) {
        if (batch.results.any((result) =>
            result.entityType == change.entityType &&
            result.entityId == change.entityId &&
            (result.isAccepted || result.isSkipped))) {
          confirmed.add(change.localId);
        }
      }
    }
    return summary;
  }

  Future<SyncPushSummary> _pushBatch(List<PendingSyncChange> candidates,
      {void Function(List<PendingSyncChange>)? onSubmitted}) async {
    _checkSession();
    final pending = <PendingSyncChange>[];
    final deferred = <SyncPushResultDetail>[];
    for (final change in candidates) {
      try {
        final prepared = await _store.prepareForPush(change, _apiClient,
            isCurrentSession: isCurrentSession);
        _checkSession();
        if (prepared == null) continue;
        if (hasDeviceOnlyMediaReferences(prepared)) {
          throw const FormatException('媒体文件尚未上传，已保留本地记录');
        }
        pending.add(prepared);
      } catch (error) {
        _checkSession();
        final reason = userFacingError(error, fallback: '媒体上传未完成，文件和记录已保留在本机');
        await _store.reconcilePush(
            submitted: [change],
            retryErrors: {change.localId: reason},
            isCurrentSession: isCurrentSession);
        deferred.add(SyncPushResultDetail(
            entityType: change.entityType,
            entityId: change.entityId,
            status: 'deferred',
            reason: reason));
      }
    }
    if (pending.isEmpty) {
      return SyncPushSummary(
          accepted: 0, rejected: 0, skipped: 0, results: deferred);
    }

    final dynamic data;
    try {
      data = await _apiClient.post(
        '/sync/push',
        body: {
          'changes': pending.map((change) => change.toPushJson()).toList(),
        },
        beforeSend: () async {
          _checkSession();
          {
            // Header/token lookup is asynchronous too. Check at dispatch, not
            // just after the prerequisite response, without holding DB over HTTP.
            final current = await _store.listPending();
            _checkSession();
            final snapshots = {
              for (final change in current)
                change.localId: jsonEncode(change.toJson()),
            };
            final pendingEntities = {
              for (final change in current)
                (change.entityType, change.entityId),
            };
            if (pending.any((child) =>
                snapshots[child.localId] != jsonEncode(child.toJson()) ||
                _dependencyKeys(child).any(pendingEntities.contains))) {
              throw const _SyncBatchSuperseded();
            }
          }
          onSubmitted?.call(pending);
        },
      );
    } on _SyncBatchSuperseded {
      return SyncPushSummary(
          accepted: 0, rejected: 0, skipped: 0, results: deferred);
    }
    _checkSession();
    final resultDetails = _parsePushResults(data, pending);

    final acceptedKeys = <(String, String)>{};
    final skippedKeys = <(String, String)>{};
    final resultReasons = <(String, String), String>{};
    final resultVersions = <(String, String), DateTime>{};
    final settingsReceipts = <String, SettingsFieldReceipt>{};
    var accepted = 0;
    var rejected = 0;
    var skipped = 0;

    for (final result in resultDetails) {
      final key = _entityKey(result.entityType, result.entityId);
      if (result.entityType == 'settings' && !result.isRejected) {
        final change = pending.singleWhere((item) =>
            item.entityType == result.entityType &&
            item.entityId == result.entityId);
        if (change.data?['protocol_version'] == 2 ||
            result.settingsRevision != null) {
          settingsReceipts[change.localId] = SettingsFieldReceipt.fromJson({
            'settings_fields': result.settingsFields,
            'settings_revision': result.settingsRevision,
            'effective_updated_at':
                result.effectiveUpdatedAt?.toUtc().toIso8601String(),
          }, change);
        } else if (result.effectiveUpdatedAt == null) {
          throw const FormatException('设置同步回执缺少有效版本，请升级服务器后重试');
        }
      }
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

    if (settingsReceipts.isNotEmpty) {
      await _store.reconcileSettingsPush(
        submitted: pending,
        receipts: settingsReceipts,
        acknowledgedLocalIds: acknowledgedLocalIds,
        acknowledgedVersions: acknowledgedVersions,
        retryErrors: retryErrors,
        isCurrentSession: isCurrentSession,
      );
    } else {
      await _store.reconcilePush(
        submitted: pending,
        acknowledgedLocalIds: acknowledgedLocalIds,
        acknowledgedVersions: acknowledgedVersions,
        retryErrors: retryErrors,
        isCurrentSession: isCurrentSession,
      );
    }
    return SyncPushSummary(
      accepted: accepted,
      rejected: rejected,
      skipped: skipped,
      results: [...deferred, ...resultDetails],
    );
  }
}

Iterable<(String, String)> _dependencyKeys(PendingSyncChange change) sync* {
  if (const {'weight', 'expense', 'event', 'photo'}
      .contains(change.entityType)) {
    final petId = change.data?['pet_id'];
    if (petId is String && petId.isNotEmpty) yield ('pet', petId);
  }
  if (change.entityType == 'event' &&
      change.action != 'delete' &&
      change.data?['record_type'] == 'online_lesson') {
    final metadata = change.data?['metadata'];
    final audioId = metadata is Map ? metadata['audio_id'] : null;
    if (audioId is String && audioId.isNotEmpty) yield ('photo', audioId);
  }
}

class _SyncBatchSuperseded implements Exception {
  const _SyncBatchSuperseded();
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
    final settingsRevision = raw['settings_revision'];
    final settingsFields = raw['settings_fields'];
    if (entityType == 'settings' &&
        ((settingsRevision != null &&
                (settingsRevision is! int || settingsRevision <= 0)) ||
            (settingsFields != null &&
                (settingsFields is! List ||
                    settingsFields.any((field) => field is! String))))) {
      throw const FormatException('设置同步回执字段格式无效，已保留待同步更改');
    }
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
        settingsRevision: settingsRevision as int?,
        settingsFields: settingsFields == null
            ? null
            : (settingsFields as List).cast<String>(),
      ),
    );
  }
  return results;
}

(String, String) _entityKey(String entityType, String entityId) {
  return (entityType, entityId);
}
