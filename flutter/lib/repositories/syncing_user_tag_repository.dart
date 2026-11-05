import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../models/sync_change.dart';
import '../models/user_tag.dart';
import '../services/sync_change_builder.dart';
import '../services/sync_change_store.dart';
import 'drift_user_tag_repository.dart';
import 'api_user_tag_repository.dart';
import 'catalog_sync_mutations.dart';
import 'record_sync_coordinator.dart';
import 'user_tag_repository.dart';

class SyncingUserTagRepository implements UserTagRepository {
  SyncingUserTagRepository(
      {required this.local,
      required this.remote,
      required this.hasRemoteSession,
      this.isCurrentSession,
      this.changeStore = const SyncChangeStore()});
  final DriftUserTagRepository local;
  final ApiUserTagRepository remote;
  final Future<bool> Function() hasRemoteSession;
  final bool Function()? isCurrentSession;
  final SyncChangeStore changeStore;

  late final _writes = CatalogSyncMutations<UserTag, UserTagDraft>(
    database: local.database,
    entityType: 'user_tag',
    store: changeStore,
    localGet: local.getTag,
    localCreate: local.createTag,
    localUpdate: local.updateTag,
    localDelete: local.deleteTag,
    restore: local.upsertTag,
    remove: local.removeTag,
    change: (tag, action) => userTagSyncChange(tag: tag, action: action),
    run: <T>(operation) => remote.runMutation<T>(changeStore, operation,
        isCurrentSession: isCurrentSession),
    hasRemoteSession: () => _remoteAvailable,
    isCurrentSession: isCurrentSession,
    isDeleted: (tag) => tag.isDeleted,
    onCommitted: _markMutation,
  );

  Map<String, int> get _mutations =>
      _tagMutations[local.database] ??= <String, int>{};

  RemoteReadTracker get _remoteReads =>
      remoteReadTracker(local.database, 'user_tag');

  Future<Map<String, PendingSyncChange>> _pending() async => {
        for (final change in await changeStore.listPending())
          if (change.entityType == 'user_tag') change.entityId: change,
      };

  String? _fingerprint(UserTag? tag) =>
      tag == null ? null : jsonEncode(tag.toJson());

  Future<bool> get _remoteAvailable async {
    _checkSession();
    try {
      return await hasRemoteSession();
    } finally {
      _checkSession();
    }
  }

  @override
  Future<List<UserTag>> listTags(
      {UserTagScope? scope, bool includeDeleted = false}) async {
    final before = await _cache(() async => (
          rows: {
            for (final tag in await local.listTags(includeDeleted: true))
              tag.id: tag
          },
          pending: await _pending(),
          mutations: Map<String, int>.of(_mutations),
        ));
    final useRemote = await _remoteAvailable;
    _checkSession();
    if (!useRemote) {
      return _cache(
          () => local.listTags(scope: scope, includeDeleted: includeDeleted));
    }
    final tracker = _remoteReads;
    final order = tracker.start();
    final List<UserTag> tags;
    try {
      tags = await remote.listTags(scope: scope, includeDeleted: true);
    } catch (error) {
      _checkSession();
      if (!_isTransportFailure(error)) rethrow;
      return _cache(
          () => local.listTags(scope: scope, includeDeleted: includeDeleted));
    }
    final snapshots = <String, ({String? fingerprint, DateTime? version})>{};
    return _cache(() async {
      final current = {
        for (final tag in await local.listTags(includeDeleted: true))
          tag.id: tag,
      };
      final pending = {...before.pending, ...await _pending()};
      final accepted = <String, DateTime>{};
      for (final tag in tags) {
        _checkSession();
        if ((scope != null && tag.scope != scope) ||
            pending.containsKey(tag.id) ||
            before.mutations[tag.id] != _mutations[tag.id] ||
            !tracker.canApply(tag.id,
                before: _fingerprint(before.rows[tag.id]),
                current: _fingerprint(current[tag.id]),
                order: order,
                version: tag.updatedAt) ||
            (current[tag.id]?.isDeleted == true && !tag.isDeleted)) {
          continue;
        }
        await local.upsertTag(tag);
        accepted[tag.id] = tag.updatedAt;
      }
      final stored = {
        for (final tag in await local.listTags(includeDeleted: true))
          tag.id: tag,
      };
      for (final entry in accepted.entries) {
        snapshots[entry.key] = (
          fingerprint: _fingerprint(stored[entry.key]),
          version: entry.value,
        );
      }
      // A scoped response is not an authoritative replacement of the catalog.
      // Read back the merged cache so pending fields and local sort survive.
      return (await local.listTags(
              scope: scope, includeDeleted: includeDeleted))
          .where((tag) =>
              pending[tag.id]?.action != 'delete' ||
              (includeDeleted && tag.isDeleted))
          .toList();
    }, onCommitted: (_) => tracker.committed(order, snapshots));
  }

  @override
  Future<UserTag> createTag(UserTagDraft draft) => _writes.create(draft);

  @override
  Future<UserTag> updateTag(String id, UserTagDraft draft) =>
      _writes.update(id, draft);

  @override
  Future<void> deleteTag(String id) => _writes.delete(id);

  void _markMutation(String id) => _mutations[id] = (_mutations[id] ?? 0) + 1;

  void _checkSession() {
    if (isCurrentSession?.call() == false) {
      throw StateError('Session changed; retry with the current account');
    }
  }

  Future<T> _cache<T>(Future<T> Function() operation,
          {void Function(T)? onCommitted}) =>
      guardRecordCache(local.database, () async {
        _checkSession();
        final result = await local.database.transaction(() async {
          _checkSession();
          final result = await operation();
          _checkSession();
          return result;
        });
        _checkSession();
        onCommitted?.call(result);
        return result;
      });
}

final _tagMutations = Expando<Map<String, int>>();

bool _isTransportFailure(Object error) =>
    error is http.ClientException ||
    error is SocketException ||
    error is TimeoutException;
