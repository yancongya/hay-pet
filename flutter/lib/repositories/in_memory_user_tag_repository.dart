import '../models/user_tag.dart';
import 'user_tag_repository.dart';

class InMemoryUserTagRepository implements UserTagRepository {
  final List<UserTag> _tags = [];

  @override
  Future<List<UserTag>> listTags(
          {UserTagScope? scope, bool includeDeleted = false}) async =>
      _tags
          .where((tag) =>
              (scope == null || tag.scope == scope) &&
              (includeDeleted || !tag.isDeleted))
          .toList()
        ..sort((a, b) => a.sort.compareTo(b.sort));

  @override
  Future<UserTag> createTag(UserTagDraft draft) async {
    final now = DateTime.now().toUtc();
    final tag = UserTag(
        id: 'tag-${now.microsecondsSinceEpoch}',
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
    _tags.add(tag);
    return tag;
  }

  @override
  Future<UserTag> updateTag(String id, UserTagDraft draft) async {
    final index = _tags.indexWhere((tag) => tag.id == id);
    if (index < 0) throw StateError('User tag not found: $id');
    final old = _tags[index];
    final tag = UserTag(
        id: id,
        userId: old.userId,
        scope: draft.scope,
        name: draft.name.trim(),
        normalizedName: draft.name.trim().toLowerCase(),
        icon: draft.icon,
        color: draft.color,
        sort: draft.sort,
        enabled: draft.enabled,
        version: old.version + 1,
        createdAt: old.createdAt,
        updatedAt: DateTime.now().toUtc());
    _tags[index] = tag;
    return tag;
  }

  @override
  Future<void> deleteTag(String id) async =>
      _tags.removeWhere((tag) => tag.id == id);
}
