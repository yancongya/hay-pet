import '../models/user_tag.dart';
import '../services/sync_change_builder.dart';
import '../services/sync_change_store.dart';
import 'drift_user_tag_repository.dart';
import 'user_tag_repository.dart';

class SyncingUserTagRepository implements UserTagRepository {
  SyncingUserTagRepository(
      {required this.local,
      required this.remote,
      required this.hasRemoteSession,
      this.changeStore = const SyncChangeStore()});
  final DriftUserTagRepository local;
  final UserTagRepository remote;
  final Future<bool> Function() hasRemoteSession;
  final SyncChangeStore changeStore;

  Future<bool> get _remoteAvailable async {
    try {
      return await hasRemoteSession();
    } catch (_) {
      return false;
    }
  }

  @override
  Future<List<UserTag>> listTags(
      {UserTagScope? scope, bool includeDeleted = false}) async {
    final cached =
        await local.listTags(scope: scope, includeDeleted: includeDeleted);
    if (!await _remoteAvailable) return cached;
    try {
      final tags = await remote.listTags(scope: scope, includeDeleted: true);
      for (final tag in tags) {
        await local.upsertTag(tag);
      }
      return tags.where((tag) => includeDeleted || !tag.isDeleted).toList();
    } catch (_) {
      return cached;
    }
  }

  @override
  Future<UserTag> createTag(UserTagDraft draft) async {
    if (await _remoteAvailable) {
      try {
        final tag = await remote.createTag(draft);
        await local.upsertTag(tag);
        return tag;
      } catch (_) {}
    }
    final tag = await local.createTag(draft);
    await changeStore.enqueue(userTagSyncChange(tag: tag, action: 'create'));
    return tag;
  }

  @override
  Future<UserTag> updateTag(String id, UserTagDraft draft) async {
    if (await _remoteAvailable) {
      try {
        final tag = await remote.updateTag(id, draft);
        await local.upsertTag(tag);
        return tag;
      } catch (_) {}
    }
    final tag = await local.updateTag(id, draft);
    await changeStore.enqueue(userTagSyncChange(tag: tag, action: 'update'));
    return tag;
  }

  @override
  Future<void> deleteTag(String id) async {
    if (await _remoteAvailable) {
      try {
        await remote.deleteTag(id);
        await local.deleteTag(id);
        return;
      } catch (_) {}
    }
    await local.deleteTag(id);
    await changeStore
        .enqueue(tombstoneSyncChange(entityType: 'user_tag', entityId: id));
  }
}
