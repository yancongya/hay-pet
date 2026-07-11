import '../models/user_tag.dart';

abstract class UserTagRepository {
  Future<List<UserTag>> listTags(
      {UserTagScope? scope, bool includeDeleted = false});
  Future<UserTag> createTag(UserTagDraft draft);
  Future<UserTag> updateTag(String id, UserTagDraft draft);
  Future<void> deleteTag(String id);
}
