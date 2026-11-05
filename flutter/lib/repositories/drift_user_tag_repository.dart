import 'package:drift/drift.dart';

import '../database/app_database.dart';
import '../models/user_tag.dart';
import '../utils/uuid.dart';
import 'user_tag_repository.dart';

class DriftUserTagRepository implements UserTagRepository {
  DriftUserTagRepository(this.database);
  final AppDatabase database;

  Future<UserTag?> getTag(String id) async {
    final row = await (database.select(database.userTagRows)
          ..where((row) => row.id.equals(id)))
        .getSingleOrNull();
    return row == null ? null : _fromRow(row);
  }

  Future<void> removeTag(String id) async {
    await (database.delete(database.userTagRows)
          ..where((row) => row.id.equals(id)))
        .go();
  }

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
        id: uuidV4(),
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
    if (existing == null || existing.deletedAt != null) {
      throw StateError('标签已被删除或不存在');
    }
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
        updatedAt: _nextVersion(existing.updatedAt));
    await upsertTag(tag);
    return tag;
  }

  @override
  Future<void> deleteTag(String id) async {
    final existing = await getTag(id);
    if (existing == null || existing.isDeleted) return;
    final now = _nextVersion(existing.updatedAt);
    await (database.update(database.userTagRows)
          ..where((row) => row.id.equals(id)))
        .write(UserTagRowsCompanion(
            deletedAt: Value(now),
            updatedAt: Value(now),
            version: Value(existing.version + 1),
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

  DateTime _nextVersion(DateTime previous) {
    final now = DateTime.now().toUtc();
    return now.isAfter(previous)
        ? now
        : previous.add(const Duration(microseconds: 1));
  }
}
