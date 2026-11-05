import 'dart:convert';

import 'package:drift/drift.dart';

import '../database/app_database.dart';
import 'native_pet_tree_snapshot.dart';
import 'pet_deletion_evidence.dart';
import 'remote_pet_deletion_recovery.dart';

/// Call mutations under the existing cache gate and database transaction.
class NativeRemotePetDeletionStore {
  NativeRemotePetDeletionStore(this.database);

  final AppDatabase database;
  static const childTypes = {'weight', 'expense', 'event', 'photo'};

  Future<void> _checkNamespace(String namespace) async {
    final binding =
        await database.select(database.syncOutboxStates).getSingleOrNull();
    if (binding == null || binding.namespace != namespace) {
      throw StateError('保留数据与当前账号不匹配，已停止操作');
    }
  }

  Future<RemotePetDeletionRow?> marker(String petId) async {
    final row = await (database.select(database.remotePetDeletionRows)
          ..where((row) => row.petId.equals(petId)))
        .getSingleOrNull();
    if (row != null) await _validate(row);
    return row;
  }

  Future<void> _validate(RemotePetDeletionRow row) async {
    await _checkNamespace(row.namespace);
    final proof = PetDeletionEvidence.fromJson(_object(row.proofJson));
    if (proof.petId != row.petId) {
      throw const FormatException('删除凭证与本机保留数据不一致');
    }
    _childIds(row);
    if (row.snapshotJson != null) _object(row.snapshotJson!);
  }

  Future<bool> hasPending() async =>
      (await (database.select(database.remotePetDeletionRows)
                ..where((row) => row.snapshotJson.isNotNull()))
              .get())
          .isNotEmpty;

  Future<List<RemotePetRecoveryItem>> list() async {
    final rows = await (database.select(database.remotePetDeletionRows)
          ..where((row) => row.snapshotJson.isNotNull())
          ..orderBy([(row) => OrderingTerm.asc(row.discoveredAt)]))
        .get();
    final result = <RemotePetRecoveryItem>[];
    for (final row in rows) {
      await _validate(row);
      final snapshot = _object(row.snapshotJson!);
      final outbox = snapshot['outbox'];
      if (outbox is! List) throw const FormatException('本机保留队列格式无效');
      final counts = <String, int>{};
      for (final value in outbox) {
        final pending = NativePetTreeSnapshot.pending(
            SyncOutboxRow.fromJson((value as Map).cast<String, dynamic>()));
        counts.update(pending.entityType, (value) => value + 1,
            ifAbsent: () => 1);
      }
      final pet = snapshot['pet'];
      final name = pet is Map ? pet['name'] : null;
      result.add(RemotePetRecoveryItem(
        petId: row.petId,
        petName: name is String && name.trim().isNotEmpty ? name : '已删除的宠物',
        changeId: PetDeletionEvidence.fromJson(_object(row.proofJson)).changeId,
        discoveredAt: row.discoveredAt,
        pendingByType: Map.unmodifiable(counts),
      ));
    }
    return result;
  }

  Future<bool?> pullDisposition(Map<String, dynamic> change) async {
    final type = change['entity_type'];
    final id = change['entity_id'];
    if (type == 'pet' && id is String) {
      return await marker(id) == null ? null : true;
    }
    if (!childTypes.contains(type) || id is! String) return null;
    final data = change['data'];
    final petId = data is Map ? data['pet_id'] : null;
    var matched = false;
    for (final row
        in await database.select(database.remotePetDeletionRows).get()) {
      await _validate(row);
      final matchesId = _childIds(row)[type]!.contains(id);
      if (matchesId && petId != null && petId != row.petId) {
        throw const FormatException('同步记录与保留快照的宠物归属不一致');
      }
      matched = matched || matchesId || petId == row.petId;
    }
    return matched ? true : null;
  }

  Future<bool> preserve(PetDeletionEvidence proof, String namespace) async {
    await _checkNamespace(namespace);
    PetDeletionEvidence.fromJson(proof.toJson());
    if (await marker(proof.petId) != null) return false;
    final localDeletion = await (database.select(database.petDeletionRows)
          ..where((row) => row.petId.equals(proof.petId)))
        .getSingleOrNull();
    // Local intentional deletion retains its exact receipt/compensation path.
    if (localDeletion != null) return false;
    final snapshot = await NativePetTreeSnapshot.capture(database, proof.petId);
    await database.into(database.remotePetDeletionRows).insert(
          RemotePetDeletionRowsCompanion.insert(
            petId: proof.petId,
            namespace: namespace,
            proofJson: jsonEncode(proof.toJson()),
            snapshotJson: Value(snapshot.outboxRows.isEmpty
                ? null
                : jsonEncode(snapshot.toJson())),
            childIdsJson: jsonEncode({
              for (final entry in snapshot.childIds.entries)
                entry.key: entry.value.toList()..sort(),
            }),
            discoveredAt: DateTime.now(),
          ),
        );
    await snapshot.removeLiveTree(database);
    return true;
  }

  Future<void> discard(String petId, {required int expectedChangeId}) async {
    final row = await marker(petId);
    if (row == null) throw StateError('本机保留数据不存在，请刷新后重试');
    if (PetDeletionEvidence.fromJson(_object(row.proofJson)).changeId !=
        expectedChangeId) {
      throw StateError('本机保留数据已发生变化，请重新确认');
    }
    if (row.snapshotJson == null) return;
    await (database.update(database.remotePetDeletionRows)
          ..where((row) => row.petId.equals(petId)))
        .write(RemotePetDeletionRowsCompanion(
            snapshotJson: const Value(null),
            restorationJson: const Value(null),
            resolvedAt: Value(DateTime.now())));
  }

  Future<void> assertQueueReplacement() async {
    if (await hasPending()) {
      throw StateError('仍有其他设备删宠后保留的本机数据，请先处理，不能清空同步队列');
    }
  }

  static Map<String, dynamic> _object(String value) {
    final result = jsonDecode(value);
    if (result is! Map<String, dynamic>) {
      throw const FormatException('本机保留数据格式无效');
    }
    return result;
  }

  static Map<String, Set<String>> _childIds(RemotePetDeletionRow row) {
    final value = _object(row.childIdsJson);
    final result = <String, Set<String>>{};
    for (final type in childTypes) {
      final ids = value[type];
      if (ids is! List || ids.any((id) => id is! String || id.isEmpty)) {
        throw const FormatException('本机保留数据的记录索引无效');
      }
      result[type] = ids.cast<String>().toSet();
    }
    return result;
  }
}
