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
import 'drift_pet_repository.dart';
import 'pet_repository.dart';
import 'record_sync_coordinator.dart';

class SyncingPetRepository implements PetRepository {
  SyncingPetRepository({
    required DriftPetRepository local,
    required PetRepository remote,
    required Future<bool> Function() hasRemoteSession,
    AppDatabase? database,
    bool Function()? isCurrentSession,
    SyncChangeStore changeStore = const SyncChangeStore(),
  })  : _local = local,
        _remote = remote,
        _hasRemoteSession = hasRemoteSession,
        _database = database,
        _isCurrentSession = isCurrentSession,
        _changeStore = changeStore;

  final DriftPetRepository _local;
  final PetRepository _remote;
  final Future<bool> Function() _hasRemoteSession;
  final AppDatabase? _database;
  final bool Function()? _isCurrentSession;
  final SyncChangeStore _changeStore;

  Map<String, int> get _mutations =>
      _petMutations[_database ?? _local] ??= <String, int>{};

  RemoteReadTracker get _remoteReads =>
      remoteReadTracker(_database ?? _local, 'pet');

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
    if (database == null) return const {};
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
    if (!useRemote) return before.rows.values.toList();

    final tracker = _remoteReads;
    final order = tracker.start();
    final List<Pet> remotePets;
    try {
      remotePets = await _remote.listPets();
    } catch (error) {
      _checkSession();
      if (!_isTransportFailure(error)) rethrow;
      return _cache(_local.listPets);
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
        if (pending.containsKey(id) ||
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
          await _local.deletePet(id);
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
      return stored
          .where((pet) => pending[pet.id]?.action != 'delete')
          .toList();
    }, onCommitted: (_) => tracker.committed(order, snapshots));
  }

  @override
  Future<Pet?> getPet(String id) async {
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
    if (pending != null || !useRemote) return before.row;
    final tracker = _remoteReads;
    final order = tracker.start();
    final Pet? remotePet;
    try {
      remotePet = await _remote.getPet(id);
    } catch (error) {
      _checkSession();
      if (!_isTransportFailure(error)) rethrow;
      return _cache(() => _local.getPet(id));
    }
    final snapshots = <String, ({String? fingerprint, DateTime? version})>{};
    return _cache(() async {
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
        await _local.deletePet(id);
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
  Future<Pet> createPet(PetDraft draft) async {
    final useRemote = await _canUseRemote();
    _checkSession();
    if (useRemote) {
      Pet? remotePet;
      try {
        remotePet = await _remote.createPet(draft);
      } catch (error) {
        _checkSession();
        if (!_isTransportFailure(error)) rethrow;
      }
      if (remotePet != null) {
        final pet = remotePet;
        return _cache(() async {
          await _local.upsertPet(pet);
          return pet;
        }, onCommitted: (pet) => _markMutation(pet.id));
      }
    }
    return _cache(() async {
      final localPet = await _local.createPet(draft);
      _checkSession();
      if (useRemote) {
        await _changeStore.enqueue(
          petSyncChange(pet: localPet, action: 'create'),
          isCurrentSession: _isCurrentSession,
        );
      }
      return localPet;
    }, onCommitted: (pet) => _markMutation(pet.id));
  }

  @override
  Future<Pet> updatePet(String id, PetDraft draft) async {
    final useRemote = await _canUseRemote();
    _checkSession();
    final queued = await _cache(() async =>
        _pendingPets(await _changeStore.listPending()).containsKey(id));
    if (useRemote && !queued) {
      Pet? remotePet;
      try {
        remotePet = await _remote.updatePet(id, draft);
      } catch (error) {
        _checkSession();
        if (!_isTransportFailure(error)) rethrow;
      }
      if (remotePet != null) {
        final pet = remotePet;
        return _cache(() async {
          await _local.upsertPet(pet);
          return pet;
        }, onCommitted: (pet) => _markMutation(pet.id));
      }
    }
    return _cache(() async {
      final localPet = await _local.updatePet(id, draft);
      _checkSession();
      if (useRemote) {
        final pending = _pendingPets(await _changeStore.listPending())[id];
        await _changeStore.enqueue(
          petSyncChange(
              pet: localPet,
              action: pending?.action == 'create' ? 'create' : 'update'),
          isCurrentSession: _isCurrentSession,
        );
      }
      return localPet;
    }, onCommitted: (pet) => _markMutation(pet.id));
  }

  @override
  Future<void> deletePet(String id) async {
    var pending = false;
    final useRemote = await _canUseRemote();
    _checkSession();
    final queued = await _cache(() async =>
        _pendingPets(await _changeStore.listPending()).containsKey(id));
    pending = useRemote && queued;
    if (useRemote && !queued) {
      try {
        await _remote.deletePet(id);
      } catch (error) {
        _checkSession();
        if (!_isTransportFailure(error)) rethrow;
        pending = true;
      }
    }
    return _cache(() async {
      await _local.deletePet(id);
      _checkSession();
      if (pending) {
        await _changeStore.enqueue(
          tombstoneSyncChange(entityType: 'pet', entityId: id),
          isCurrentSession: _isCurrentSession,
        );
      }
    }, onCommitted: (_) => _markMutation(id));
  }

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
      guardRecordCache(_database ?? _local, () async {
        _checkSession();
        Future<T> run() async {
          _checkSession();
          final result = await operation();
          _checkSession();
          return result;
        }

        // Native providers supply the same database as the local repository.
        final result = await (_database?.transaction(run) ?? run());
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
