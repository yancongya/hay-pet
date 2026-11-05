import 'dart:convert';

import 'package:drift/drift.dart';

import '../database/app_database.dart';
import '../models/sync_change.dart';
import 'sync_change_builder.dart';
import 'sync_change_store.dart';

/// Uses the caller's cache gate and transaction, never a second lock or queue.
class NativePetDeletionStore {
  NativePetDeletionStore(this.database);

  final AppDatabase database;
  static const _serializer =
      ValueSerializer.defaults(serializeDateTimeValuesAsString: true);
  static const _childTypes = {'weight', 'expense', 'event', 'photo'};

  Future<PetDeletionRow?> _marker(String petId) async {
    final row = await (database.select(database.petDeletionRows)
          ..where((row) => row.petId.equals(petId)))
        .getSingleOrNull();
    if (row != null) await _checkNamespace(row.namespace);
    return row;
  }

  Future<void> _checkNamespace(String namespace) async {
    final state =
        await database.select(database.syncOutboxStates).getSingleOrNull();
    if (state != null && state.namespace != namespace) {
      throw StateError('删除恢复数据与当前账号不匹配，已停止操作');
    }
  }

  Future<bool> isSuppressed(String petId) async => await _marker(petId) != null;

  Future<void> assertWritable(String petId) async {
    if (await isSuppressed(petId)) {
      throw StateError('宠物已删除或正在等待删除确认，请刷新后重试');
    }
  }

  Future<bool> hasPending() async =>
      (await (database.select(database.petDeletionRows)
                ..where((row) => row.confirmed.equals(false)))
              .get())
          .isNotEmpty;

  Future<bool?> pullDisposition(Map<String, dynamic> change) async {
    final type = change['entity_type'];
    final id = change['entity_id'];
    if (type == 'pet' && id is String) return (await _marker(id))?.confirmed;
    if (!_childTypes.contains(type) || id is! String) return null;
    final data = change['data'];
    final petId = data is Map ? data['pet_id'] : null;
    final markers = await database.select(database.petDeletionRows).get();
    bool? result;
    for (final marker in markers) {
      await _checkNamespace(marker.namespace);
      final ids = _object(marker.childIdsJson);
      final matchesId = (ids[type] as List? ?? const []).contains(id);
      if (matchesId && petId is String && petId != marker.petId) {
        throw const FormatException('同步记录与删除快照的宠物归属不一致');
      }
      if (marker.petId == petId || matchesId) {
        result = (result ?? true) && marker.confirmed;
      }
    }
    return result;
  }

  /// Outbox migration must run before this method, in the same transaction.
  Future<PendingSyncChange?> prepare(String petId,
      {required String namespace, bool localOnly = false}) async {
    await _checkNamespace(namespace);
    final existing = await _marker(petId);
    if (existing != null) {
      if (existing.confirmed) return null;
      final request = _request(existing);
      final pending = await (database.select(database.syncOutboxRows)
            ..where((row) => row.localId.equals(request.localId)))
          .getSingleOrNull();
      if (pending == null || !_same(_pending(pending), request)) {
        throw StateError('删除请求与恢复快照不一致，已保留数据，请勿清空同步队列');
      }
      return _pending(pending);
    }
    final pet = await (database.select(database.petRows)
          ..where((row) => row.id.equals(petId)))
        .getSingleOrNull();
    if (pet == null) throw StateError('宠物尚未缓存或已删除，请刷新后重试');
    final weights = await database.select(database.weightRows).get();
    final expenses = await database.select(database.expenseRows).get();
    final events = await database.select(database.eventRows).get();
    final photos = await database.select(database.photoRows).get();
    final owners = <String, Map<String, String>>{
      'weight': {for (final row in weights) row.id: row.petId},
      'expense': {for (final row in expenses) row.id: row.petId},
      'event': {for (final row in events) row.id: row.petId},
      'photo': {for (final row in photos) row.id: row.petId},
    };
    final childIds = <String, Set<String>>{
      for (final type in _childTypes)
        type: {
          for (final entry in owners[type]!.entries)
            if (entry.value == petId) entry.key
        },
    };
    final removed = <SyncOutboxRow>[];
    var version = pet.updatedAt;
    for (final row in await database.select(database.syncOutboxRows).get()) {
      final change = _pending(row);
      var belongs = change.entityType == 'pet' && change.entityId == petId;
      if (_childTypes.contains(change.entityType)) {
        final claimed = change.data?['pet_id'];
        final owner = owners[change.entityType]![change.entityId];
        belongs = claimed == petId || owner == petId;
        if (belongs &&
            ((claimed != null && claimed != petId) ||
                (owner != null && owner != petId))) {
          throw StateError('待同步记录的宠物归属冲突，已停止删除');
        }
        if (belongs) childIds[change.entityType]!.add(change.entityId);
      }
      if (belongs) {
        removed.add(row);
        if (change.updatedAt.isAfter(version)) version = change.updatedAt;
      }
    }
    if (localOnly && removed.isNotEmpty) {
      throw StateError('存在待同步数据，请通过云同步账号删除宠物');
    }
    var request = tombstoneSyncChange(entityType: 'pet', entityId: petId);
    if (!request.updatedAt.isAfter(version)) {
      final next = version.add(const Duration(microseconds: 1));
      request = request.copyWith(
          updatedAt: next,
          localId: 'pet:$petId:delete:${next.microsecondsSinceEpoch}');
    }
    final snapshot = {
      'pet': pet.toJson(serializer: _serializer),
      'weight': [
        for (final row in weights)
          if (row.petId == petId) row.toJson(serializer: _serializer)
      ],
      'expense': [
        for (final row in expenses)
          if (row.petId == petId) row.toJson(serializer: _serializer)
      ],
      'event': [
        for (final row in events)
          if (row.petId == petId) row.toJson(serializer: _serializer)
      ],
      'photo': [
        for (final row in photos)
          if (row.petId == petId) row.toJson(serializer: _serializer)
      ],
      'outbox': [for (final row in removed) row.toJson()],
    };
    await database
        .into(database.petDeletionRows)
        .insert(PetDeletionRowsCompanion.insert(
          petId: petId,
          namespace: namespace,
          requestJson: jsonEncode(request.toJson()),
          snapshotJson: Value(localOnly ? null : jsonEncode(snapshot)),
          childIdsJson: jsonEncode({
            for (final entry in childIds.entries)
              entry.key: entry.value.toList()..sort()
          }),
          confirmed: Value(localOnly),
        ));
    await _removeTree(petId);
    for (final row in removed) {
      await (database.delete(database.syncOutboxRows)
            ..where((item) => item.sequence.equals(row.sequence)))
          .go();
    }
    return localOnly ? null : request;
  }

  Future<void> _removeTree(String id) async {
    await (database.delete(database.weightRows)
          ..where((row) => row.petId.equals(id)))
        .go();
    await (database.delete(database.expenseRows)
          ..where((row) => row.petId.equals(id)))
        .go();
    await (database.delete(database.eventRows)
          ..where((row) => row.petId.equals(id)))
        .go();
    await (database.delete(database.photoRows)
          ..where((row) => row.petId.equals(id)))
        .go();
    await (database.delete(database.petRows)..where((row) => row.id.equals(id)))
        .go();
  }

  Future<void> confirm(PendingSyncChange request, String namespace) async {
    final marker = await _matching(request, namespace);
    if (marker == null) return;
    await (database.update(database.petDeletionRows)
          ..where((row) => row.petId.equals(marker.petId)))
        .write(const PetDeletionRowsCompanion(
            confirmed: Value(true), snapshotJson: Value(null)));
  }

  /// Returns true only after restoring every saved row and original outbox item.
  Future<bool> restoreRejected(
      PendingSyncChange request, String namespace) async {
    final marker = await _matching(request, namespace);
    if (marker == null || marker.confirmed) return false;
    final snapshot = _object(marker.snapshotJson!);
    final ids = _object(marker.childIdsJson);
    final pets = await database.select(database.petRows).get();
    final weights = await database.select(database.weightRows).get();
    final expenses = await database.select(database.expenseRows).get();
    final events = await database.select(database.eventRows).get();
    final photos = await database.select(database.photoRows).get();
    bool occupied(String type, String id, String owner) =>
        owner == marker.petId || (ids[type] as List? ?? const []).contains(id);
    if (pets.any((row) => row.id == marker.petId) ||
        weights.any((row) => occupied('weight', row.id, row.petId)) ||
        expenses.any((row) => occupied('expense', row.id, row.petId)) ||
        events.any((row) => occupied('event', row.id, row.petId)) ||
        photos.any((row) => occupied('photo', row.id, row.petId))) {
      throw StateError('删除恢复发现较新的本地记录，已保留恢复快照，未覆盖数据');
    }
    final savedOutbox =
        _rows(snapshot, 'outbox').map(SyncOutboxRow.fromJson).toList();
    final currentOutbox = await database.select(database.syncOutboxRows).get();
    for (final row in currentOutbox) {
      final current = _pending(row);
      if (_same(current, request)) continue;
      if ((current.entityType == 'pet' && current.entityId == marker.petId) ||
          current.data?['pet_id'] == marker.petId ||
          (_childTypes.contains(current.entityType) &&
              (ids[current.entityType] as List? ?? const [])
                  .contains(current.entityId)) ||
          savedOutbox.any((saved) =>
              saved.sequence == row.sequence ||
              saved.localId == row.localId ||
              (saved.entityType == row.entityType &&
                  saved.entityId == row.entityId))) {
        throw StateError('删除恢复发现较新的同步请求，已保留恢复快照，未覆盖队列');
      }
    }
    await database.into(database.petRows).insert(PetRow.fromJson(
        snapshot['pet'] as Map<String, dynamic>,
        serializer: _serializer));
    for (final row in _rows(snapshot, 'weight')) {
      await database
          .into(database.weightRows)
          .insert(WeightRow.fromJson(row, serializer: _serializer));
    }
    for (final row in _rows(snapshot, 'expense')) {
      await database
          .into(database.expenseRows)
          .insert(ExpenseRow.fromJson(row, serializer: _serializer));
    }
    for (final row in _rows(snapshot, 'event')) {
      await database
          .into(database.eventRows)
          .insert(EventRow.fromJson(row, serializer: _serializer));
    }
    for (final row in _rows(snapshot, 'photo')) {
      await database
          .into(database.photoRows)
          .insert(PhotoRow.fromJson(row, serializer: _serializer));
    }
    await (database.delete(database.syncOutboxRows)
          ..where((row) => row.localId.equals(request.localId)))
        .go();
    for (final row in savedOutbox) {
      await database.into(database.syncOutboxRows).insert(row);
    }
    await (database.delete(database.petDeletionRows)
          ..where((row) => row.petId.equals(marker.petId)))
        .go();
    return true;
  }

  Future<PetDeletionRow?> _matching(
      PendingSyncChange request, String namespace) async {
    if (request.entityType != 'pet' || request.action != 'delete') return null;
    final marker = await _marker(request.entityId);
    if (marker == null) return null;
    if (marker.namespace != namespace) throw StateError('删除恢复数据与当前账号不匹配');
    if (!_same(_request(marker), request)) throw StateError('删除回执与恢复快照不一致');
    return marker;
  }

  Future<void> assertQueueReplacement(List<PendingSyncChange> changes) async {
    for (final marker
        in await database.select(database.petDeletionRows).get()) {
      await _checkNamespace(marker.namespace);
      if (!marker.confirmed &&
          !changes.any((change) => _same(change, _request(marker)))) {
        throw StateError('宠物删除尚未确认，不能清空或替换其同步请求');
      }
    }
  }

  Future<void> assertEnqueue(PendingSyncChange change) async {
    if (change.entityType == 'pet' && change.action == 'delete') {
      final marker = await _marker(change.entityId);
      if (marker == null ||
          (!marker.confirmed && _same(change, _request(marker)))) {
        return;
      }
    } else if (await pullDisposition(change.toPushJson()) == null) {
      return;
    }
    throw StateError('宠物已删除或正在等待删除确认，不能新增同步请求');
  }

  static Map<String, dynamic> _object(String value) =>
      (jsonDecode(value) as Map).cast<String, dynamic>();
  static Iterable<Map<String, dynamic>> _rows(
          Map<String, dynamic> snapshot, String key) =>
      (snapshot[key] as List)
          .map((row) => (row as Map).cast<String, dynamic>());
  static PendingSyncChange _request(PetDeletionRow marker) =>
      SyncChangeStore.decodePending('[${marker.requestJson}]').single;
  static PendingSyncChange _pending(SyncOutboxRow row) {
    final pending =
        SyncChangeStore.decodePending('[${row.snapshotJson}]').single;
    if (pending.localId != row.localId ||
        pending.entityId != row.entityId ||
        pending.entityType != row.entityType) {
      throw const FormatException('本地同步队列索引与原始请求不一致');
    }
    return pending;
  }

  static bool _same(PendingSyncChange a, PendingSyncChange b) =>
      a.localId == b.localId &&
      jsonEncode(a.toPushJson()) == jsonEncode(b.toPushJson());
}
