import 'dart:math';

import 'package:drift/drift.dart';

import '../database/app_database.dart';
import '../models/user_tag.dart';
import 'user_tag_repository.dart';

class DriftUserTagRepository implements UserTagRepository {
  DriftUserTagRepository(this.database);
  final AppDatabase database;

  @override
  Future<List<UserTag>> listTags(
      {UserTagScope? scope, bool includeDeleted = false}) async {
    final query = database.select(database.userTagRows);
    if (scope != null) query.where((row) => row.scope.equals(scope.apiValue));
    if (!includeDeleted) query.where((row) => row.deletedAt.isNull());
    query.orderBy([
      (row) => OrderingTerm.asc(row.sort),
      (row) => OrderingTerm.asc(row.name)
    ]);
    return (await query.get()).map(_fromRow).toList();
  }

  @override
  Future<UserTag> createTag(UserTagDraft draft) async {
    final now = DateTime.now().toUtc();
    final tag = UserTag(
        id: _uuidV4(),
        userId: '',
        scope: draft.scope,
        name: draft.name.trim(),
        normalizedName: draft.name.trim().toLowerCase(),
        icon: draft.icon,
        color: draft.color,
        sort: draft.sort,
        enabled: draft.enabled,
        createdAt: now,
        updatedAt: now);
    await upsertTag(tag);
    return tag;
  }

  @override
  Future<UserTag> updateTag(String id, UserTagDraft draft) async {
    final existing = await (database.select(database.userTagRows)
          ..where((row) => row.id.equals(id)))
        .getSingleOrNull();
    if (existing == null) throw StateError('User tag not found: $id');
    final tag = UserTag(
        id: id,
        userId: existing.userId,
        scope: draft.scope,
        name: draft.name.trim(),
        normalizedName: draft.name.trim().toLowerCase(),
        icon: draft.icon,
        color: draft.color,
        sort: draft.sort,
        enabled: draft.enabled,
        version: existing.version + 1,
        createdAt: existing.createdAt,
        updatedAt: DateTime.now().toUtc());
    await upsertTag(tag);
    return tag;
  }

  @override
  Future<void> deleteTag(String id) async {
    await (database.update(database.userTagRows)
          ..where((row) => row.id.equals(id)))
        .write(UserTagRowsCompanion(
            deletedAt: Value(DateTime.now().toUtc()),
            enabled: const Value(false)));
  }

  Future<void> upsertTag(UserTag tag) => database
      .into(database.userTagRows)
      .insertOnConflictUpdate(_toCompanion(tag));

  UserTag _fromRow(UserTagRow row) => UserTag(
      id: row.id,
      userId: row.userId,
      scope: UserTagScope.parse(row.scope),
      name: row.name,
      normalizedName: row.normalizedName,
      icon: row.icon,
      color: row.color,
      sort: row.sort,
      enabled: row.enabled,
      version: row.version,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      deletedAt: row.deletedAt);

  UserTagRowsCompanion _toCompanion(UserTag tag) => UserTagRowsCompanion(
      id: Value(tag.id),
      userId: Value(tag.userId),
      scope: Value(tag.scope.apiValue),
      name: Value(tag.name),
      normalizedName: Value(tag.normalizedName),
      icon: Value(tag.icon),
      color: Value(tag.color),
      sort: Value(tag.sort),
      enabled: Value(tag.enabled),
      version: Value(tag.version),
      createdAt: Value(tag.createdAt),
      updatedAt: Value(tag.updatedAt),
      deletedAt: Value(tag.deletedAt));
}

String _uuidV4() {
  final bytes = List<int>.generate(16, (_) => Random.secure().nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  final hex =
      bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-'
      '${hex.substring(20)}';
}
