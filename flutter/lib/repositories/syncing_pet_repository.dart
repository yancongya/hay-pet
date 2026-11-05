import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show ValueSerializer;
import 'package:http/http.dart' as http;

import '../database/app_database.dart';
import '../models/pet.dart';
import '../models/sync_change.dart';
import '../services/sync_change_builder.dart';
import '../services/sync_change_store.dart';
import '../api/client.dart';
import '../services/drift_sync_change_store.dart';
import '../services/native_pet_deletion_store.dart';
import '../services/record_creation_sync.dart';
import '../services/sync_rejection.dart';
import 'drift_pet_repository.dart';
import 'api_pet_repository.dart';
import 'catalog_sync_mutations.dart';
import 'pet_repository.dart';
import 'record_sync_coordinator.dart';

class SyncingPetRepository implements PetRepository {
  SyncingPetRepository({
    required DriftPetRepository local,
    required ApiPetRepository remote,
    required Future<bool> Function() hasRemoteSession,
    AppDatabase? database,
    bool Function()? isCurrentSession,
    SyncChangeStore changeStore = const SyncChangeStore(),
  })  : _local = local,
        _remote = remote,
        _hasRemoteSession = hasRemoteSession,
        _database = database ?? local.database,
        _isCurrentSession = isCurrentSession,
        _changeStore = changeStore {
    if (!identical(_database, local.database)) {
      throw StateError('宠物缓存必须使用同一账号数据库');
    }
  }

  final DriftPetRepository _local;
  final ApiPetRepository _remote;
  final Future<bool> Function() _hasRemoteSession;
  final AppDatabase _database;
  final bool Function()? _isCurrentSession;
  final SyncChangeStore _changeStore;
  late final _deletions = NativePetDeletionStore(_database);

  Map<String, int> get _mutations =>
      _petMutations[_database] ??= <String, int>{};

  RemoteReadTracker get _remoteReads => remoteReadTracker(_database, 'pet');

  late final _writes = CatalogSyncMutations<Pet, PetDraft>(
    database: _database,
    entityType: 'pet',
    store: _changeStore,
    localGet: _local.getPet,
    localCreate: _local.createPet,
    localUpdate: _local.updatePet,
    localDelete: _local.evictPet,
    restore: _local.upsertPet,
    remove: _local.evictPet,
    change: (pet, action) => petSyncChange(pet: pet, action: action),
    run: <T>(operation) => _remote.runMutation<T>(_changeStore, operation,
        isCurrentSession: _isCurrentSession),
    hasRemoteSession: _canUseRemote,
    isCurrentSession: _isCurrentSession,
    onCommitted: _markMutation,
  );

  String? _fingerprint(Pet? pet) => pet == null
      ? null
      : jsonEncode(petSyncChange(pet: pet, action: 'update').data);

  Map<String, PendingSyncChange> _pendingPets(
          List<PendingSyncChange> changes) =>
      {
        for (final change in changes)
          if (change.entityType == 'pet') change.entityId: change
      };

  Set<String> _pendingParents(List<PendingSyncChange> changes) => {
        for (final change in changes)
          if (const {'weight', 'expense', 'event', 'photo'}
                  .contains(change.entityType) &&
              change.data?['pet_id'] is String)
            change.data!['pet_id'] as String,
      };

  Future<Map<String, String>> _childSnapshots() async {
    final database = _database;
    const serializer =
        ValueSerializer.defaults(serializeDateTimeValuesAsString: true);
    final children = <String, List<String>>{};
    void add(String petId, String type, Map<String, dynamic> row) {
      (children[petId] ??= []).add(jsonEncode([type, row]));
    }

    // A child's queue entry can also be acknowledged while the pet read waits.
    for (final row in await database.select(database.weightRows).get()) {
      add(row.petId, 'weight', row.toJson(serializer: serializer));
    }
    for (final row in await database.select(database.expenseRows).get()) {
      add(row.petId, 'expense', row.toJson(serializer: serializer));
    }
    for (final row in await database.select(database.eventRows).get()) {
      add(row.petId, 'event', row.toJson(serializer: serializer));
    }
    for (final row in await database.select(database.photoRows).get()) {
      add(row.petId, 'photo', row.toJson(serializer: serializer));
    }
    return {
      for (final entry in children.entries)
        entry.key: jsonEncode(entry.value..sort()),
    };
  }

  Future<List<Pet>> _visibleLocal() async {
    final pending = _pendingPets(await _changeStore.listPending());
    return [
      for (final pet in await _local.listPets())
        if (pending[pet.id]?.action != 'delete' &&
            !await _deletions.isSuppressed(pet.id))
          pet,
    ];
  }

  @override
  Future<List<Pet>> listPets() async {
    final before = await _cache(() async => (
          rows: {for (final pet in await _local.listPets()) pet.id: pet},
          pending: await _changeStore.listPending(),
          mutations: Map<String, int>.of(_mutations),
          children: await _childSnapshots(),
        ));
    final useRemote = await _canUseRemote();
    _checkSession();
    if (!useRemote) return _cache(_visibleLocal);

    final tracker = _remoteReads;
    final order = tracker.start();
    final List<Pet> remotePets;
    try {
      remotePets = await _remote.listPets();
    } catch (error) {
      _checkSession();
      if (!_isTransportFailure(error)) rethrow;
      return _cache(_visibleLocal);
    }
    final snapshots = <String, ({String? fingerprint, DateTime? version})>{};
    return _cache(() async {
      final current = {for (final pet in await _local.listPets()) pet.id: pet};
      final queued = await _changeStore.listPending();
      final pending = {
        ..._pendingPets(before.pending),
        ..._pendingPets(queued)
      };
      final parents = _pendingParents([...before.pending, ...queued]);
      final children = await _childSnapshots();
      final incoming = {for (final pet in remotePets) pet.id: pet};
      final accepted = <String>{};
      for (final id in {
        ...before.rows.keys,
        ...current.keys,
        ...incoming.keys,
      }) {
        if (await _deletions.isSuppressed(id) ||
            pending.containsKey(id) ||
            before.mutations[id] != _mutations[id] ||
            !tracker.canApply(id,
                before: _fingerprint(before.rows[id]),
                current: _fingerprint(current[id]),
                order: order,
                version: incoming[id]?.updatedAt)) {
          continue;
        }
        final pet = incoming[id];
        if (pet != null) {
          await _local.upsertPet(pet);
          accepted.add(id);
        } else if (!parents.contains(id) &&
            before.children[id] == children[id]) {
          await _local.evictPet(id);
          accepted.add(id);
        }
      }
      final stored = await _local.listPets();
      final byId = {for (final pet in stored) pet.id: pet};
      for (final id in accepted) {
        snapshots[id] = (
          fingerprint: _fingerprint(byId[id]),
          version: incoming[id]?.updatedAt,
        );
      }
      // Keep retained parent rows in place while their children have pending work.
      return _visibleLocal();
    }, onCommitted: (_) => tracker.committed(order, snapshots));
  }

  @override
  Future<Pet?> getPet(String id) async {
    if (await _cache(() => _deletions.isSuppressed(id))) return null;
    final before = await _cache(() async => (
          row: await _local.getPet(id),
          pending: await _changeStore.listPending(),
          mutation: _mutations[id],
          children: (await _childSnapshots())[id],
        ));
    final useRemote = await _canUseRemote();
    _checkSession();
    final pending = _pendingPets(before.pending)[id];
    if (pending?.action == 'delete') return null;
    if (pending != null || !useRemote) {
      return _cache(() async =>
          await _deletions.isSuppressed(id) ? null : _local.getPet(id));
    }
    final tracker = _remoteReads;
    final order = tracker.start();
    final Pet? remotePet;
    try {
      remotePet = await _remote.getPet(id);
    } catch (error) {
      _checkSession();
      if (!_isTransportFailure(error)) rethrow;
      return _cache(() async =>
          await _deletions.isSuppressed(id) ? null : _local.getPet(id));
    }
    final snapshots = <String, ({String? fingerprint, DateTime? version})>{};
    return _cache(() async {
      if (await _deletions.isSuppressed(id)) return null;
      final current = await _local.getPet(id);
      final queued = await _changeStore.listPending();
      final pending = _pendingPets(queued)[id];
      if (pending?.action == 'delete') return null;
      if (pending != null ||
          before.mutation != _mutations[id] ||
          !tracker.canApply(id,
              before: _fingerprint(before.row),
              current: _fingerprint(current),
              order: order,
              version: remotePet?.updatedAt)) {
        return current;
      }
      if (remotePet != null) {
        if (remotePet.id != id) {
          throw const FormatException('Pet response has a different ID');
        }
        await _local.upsertPet(remotePet);
      } else if (!_pendingParents([...before.pending, ...queued])
              .contains(id) &&
          before.children == (await _childSnapshots())[id]) {
        await _local.evictPet(id);
      } else {
        return current;
      }
      final stored = await _local.getPet(id);
      snapshots[id] = (
        fingerprint: _fingerprint(stored),
        version: remotePet?.updatedAt,
      );
      return stored;
    }, onCommitted: (_) => tracker.committed(order, snapshots));
  }

  @override
  Future<Pet> createPet(PetDraft draft) => _writes.create(draft);

  @override
  Future<Pet> updatePet(String id, PetDraft draft) => _writes.update(id, draft);

  @override
  Future<void> deletePet(String id) =>
      guardRecordMutation(_database, 'pet', () async {
        final remote = await _canUseRemote();
        if (!remote) {
          await _cache(() => _local.deletePet(id),
              onCommitted: (_) => _markMutation(id));
          return;
        }
        final queue = _changeStore;
        if (queue is! DriftSyncChangeStore ||
            !identical(queue.database, _database)) {
          throw StateError('宠物删除与同步队列必须使用同一账号数据库');
        }
        await _remote.runMutation<void>(queue, (push) async {
          final pending = await _cache(() async {
            await queue.listPending();
            final request =
                await _deletions.prepare(id, namespace: queue.scope.namespace);
            if (request != null) {
              await queue.enqueue(request, isCurrentSession: _isCurrentSession);
            }
            return request;
          }, onCommitted: (_) => _markMutation(id));
          if (pending == null) return;
          try {
            await push(pending);
            _checkSession();
          } catch (error) {
            _checkSession();
            // Validated rejection receipts restore in DriftSyncChangeStore,
            // including background retries after this repository was disposed.
            if (error is RecordCreationRejected &&
                isDefinitivePetDeletionRejection(error.reason)) {
              _markMutation(id);
              rethrow;
            }
            if (error is RecordCreationRejected ||
                error is RecordCreationUnconfirmed) {
              return;
            }
            if (!_isTransportFailure(error) &&
                error is! ApiException &&
                error is! FormatException &&
                error is! TypeError) {
              rethrow;
            }
            await _cache(() => queue.reconcilePush(
                  submitted: [pending],
                  retryErrors: {pending.localId: '删除结果尚未确认，将使用同一请求重试'},
                  isCurrentSession: _isCurrentSession,
                ));
            if (error is ApiException &&
                error.statusCode < 500 &&
                error.statusCode != 408 &&
                error.statusCode != 429) {
              rethrow;
            }
          }
        }, isCurrentSession: _isCurrentSession);
      });

  void _markMutation(String id) => _mutations[id] = (_mutations[id] ?? 0) + 1;

  Future<bool> _canUseRemote() async {
    _checkSession();
    try {
      return await _hasRemoteSession();
    } finally {
      _checkSession();
    }
  }

  void _checkSession() {
    if (_isCurrentSession?.call() == false) {
      throw StateError('Session changed; retry with the current account');
    }
  }

  Future<T> _cache<T>(Future<T> Function() operation,
          {void Function(T)? onCommitted}) =>
      guardRecordCache(_database, () async {
        _checkSession();
        Future<T> run() async {
          _checkSession();
          final result = await operation();
          _checkSession();
          return result;
        }

        // Native providers supply the same database as the local repository.
        final result = await _database.transaction(run);
        _checkSession();
        onCommitted?.call(result);
        return result;
      });
}

// Keep in-flight read protection when providers recreate the repository.
final _petMutations = Expando<Map<String, int>>();

bool _isTransportFailure(Object error) =>
    error is http.ClientException ||
    error is SocketException ||
    error is TimeoutException;
