import 'package:drift/drift.dart';

import '../database/app_database.dart';
import '../models/sync_change.dart';
import 'sync_change_store.dart';

/// Captures and removes a tree inside the caller's cache gate and transaction.
/// Outbox migration must run first; this class creates neither a lock nor a
/// transaction, and failures must propagate to roll back the caller's work.
class NativePetTreeSnapshot {
  NativePetTreeSnapshot._({
    required String petId,
    required this.pet,
    required List<WeightRow> weights,
    required List<ExpenseRow> expenses,
    required List<EventRow> events,
    required List<PhotoRow> photos,
    required Map<String, Set<String>> childIds,
    required List<SyncOutboxRow> outboxRows,
    required DateTime? latestVersion,
  })  : _petId = petId,
        _weights = List<WeightRow>.unmodifiable(weights),
        _expenses = List<ExpenseRow>.unmodifiable(expenses),
        _events = List<EventRow>.unmodifiable(events),
        _photos = List<PhotoRow>.unmodifiable(photos),
        childIds = Map<String, Set<String>>.unmodifiable({
          for (final entry in childIds.entries)
            entry.key: Set<String>.unmodifiable(entry.value),
        }),
        outboxRows = List<SyncOutboxRow>.unmodifiable(outboxRows),
        _latestVersion = latestVersion;

  static const _serializer =
      ValueSerializer.defaults(serializeDateTimeValuesAsString: true);
  static const _childTypes = {'weight', 'expense', 'event', 'photo'};

  final String _petId;
  final PetRow? pet;
  final Map<String, Set<String>> childIds;
  final List<SyncOutboxRow> outboxRows;
  final List<WeightRow> _weights;
  final List<ExpenseRow> _expenses;
  final List<EventRow> _events;
  final List<PhotoRow> _photos;
  final DateTime? _latestVersion;

  DateTime? get latestVersion => _latestVersion;

  static Future<String?> parentId(AppDatabase database, String type, String id,
      Map<String, dynamic>? data) async {
    if (type == 'pet') return id;
    if (!_childTypes.contains(type)) return null;
    final String? cached;
    switch (type) {
      case 'weight':
        cached = (await (database.select(database.weightRows)
                  ..where((row) => row.id.equals(id)))
                .getSingleOrNull())
            ?.petId;
      case 'expense':
        cached = (await (database.select(database.expenseRows)
                  ..where((row) => row.id.equals(id)))
                .getSingleOrNull())
            ?.petId;
      case 'event':
        cached = (await (database.select(database.eventRows)
                  ..where((row) => row.id.equals(id)))
                .getSingleOrNull())
            ?.petId;
      case 'photo':
        cached = (await (database.select(database.photoRows)
                  ..where((row) => row.id.equals(id)))
                .getSingleOrNull())
            ?.petId;
      default:
        return null;
    }
    final claimed = data?['pet_id'];
    if (claimed != null &&
        (claimed is! String ||
            claimed.isEmpty ||
            (cached != null && cached != claimed))) {
      throw StateError('记录的宠物归属冲突，已保留数据');
    }
    return cached ?? (claimed as String?);
  }

  static Future<Set<String>> pendingParentIds(
      AppDatabase database, Iterable<PendingSyncChange> pending) async {
    final result = <String>{};
    for (final change in pending) {
      final id = await parentId(
          database, change.entityType, change.entityId, change.data);
      if (id != null) result.add(id);
    }
    return result;
  }

  static Future<NativePetTreeSnapshot> capture(
      AppDatabase database, String petId) async {
    final pet = await (database.select(database.petRows)
          ..where((row) => row.id.equals(petId)))
        .getSingleOrNull();
    final weights = await database.select(database.weightRows).get();
    final expenses = await database.select(database.expenseRows).get();
    final events = await database.select(database.eventRows).get();
    final photos = await database.select(database.photoRows).get();
    // Read all owners so a request cannot claim another pet's cached child.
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
    final outboxRows = <SyncOutboxRow>[];
    var version = pet?.updatedAt;
    for (final row in await database.select(database.syncOutboxRows).get()) {
      final change = pending(row);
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
        outboxRows.add(row);
        if (version == null || change.updatedAt.isAfter(version)) {
          version = change.updatedAt;
        }
      }
    }
    return NativePetTreeSnapshot._(
      petId: petId,
      pet: pet,
      weights: weights.where((row) => row.petId == petId).toList(),
      expenses: expenses.where((row) => row.petId == petId).toList(),
      events: events.where((row) => row.petId == petId).toList(),
      photos: photos.where((row) => row.petId == petId).toList(),
      childIds: childIds,
      outboxRows: outboxRows,
      latestVersion: version,
    );
  }

  Map<String, dynamic> toJson() => {
        'pet': pet?.toJson(serializer: _serializer),
        'weight': [
          for (final row in _weights) row.toJson(serializer: _serializer)
        ],
        'expense': [
          for (final row in _expenses) row.toJson(serializer: _serializer)
        ],
        'event': [
          for (final row in _events) row.toJson(serializer: _serializer)
        ],
        'photo': [
          for (final row in _photos) row.toJson(serializer: _serializer)
        ],
        'outbox': [for (final row in outboxRows) row.toJson()],
      };

  /// The caller must retain the capture's cache gate and transaction and let
  /// any failure escape so earlier deletes are rolled back together.
  Future<void> removeLiveTree(AppDatabase database) async {
    await (database.delete(database.weightRows)
          ..where((row) => row.petId.equals(_petId)))
        .go();
    await (database.delete(database.expenseRows)
          ..where((row) => row.petId.equals(_petId)))
        .go();
    await (database.delete(database.eventRows)
          ..where((row) => row.petId.equals(_petId)))
        .go();
    await (database.delete(database.photoRows)
          ..where((row) => row.petId.equals(_petId)))
        .go();
    await (database.delete(database.petRows)
          ..where((row) => row.id.equals(_petId)))
        .go();
    for (final row in outboxRows) {
      final deleted = await (database.delete(database.syncOutboxRows)
            ..where((item) =>
                item.sequence.equals(row.sequence) &
                item.localId.equals(row.localId) &
                item.snapshotJson.equals(row.snapshotJson) &
                item.entityType.equals(row.entityType) &
                item.entityId.equals(row.entityId)))
          .go();
      if (deleted != 1) {
        throw StateError('待同步请求与宠物快照不一致，已停止删除');
      }
    }
  }

  static PendingSyncChange pending(SyncOutboxRow row) {
    final pending =
        SyncChangeStore.decodePending('[${row.snapshotJson}]').single;
    if (pending.localId != row.localId ||
        pending.entityId != row.entityId ||
        pending.entityType != row.entityType) {
      throw const FormatException('本地同步队列索引与原始请求不一致');
    }
    return pending;
  }
}
