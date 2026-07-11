import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/user_tag.dart';
import '../repositories/user_tag_repository.dart';
import '../repositories/user_tag_repository_provider.dart'
    if (dart.library.io) '../repositories/user_tag_repository_provider_io.dart';

final userTagRepositoryProvider =
    Provider<UserTagRepository>(createUserTagRepository);

final userTagsProvider =
    StateNotifierProvider<UserTagNotifier, AsyncValue<List<UserTag>>>(
        (ref) => UserTagNotifier(ref.watch(userTagRepositoryProvider))..load());

final userTagsByScopeProvider = Provider.family<List<UserTag>, UserTagScope>(
    (ref, scope) =>
        ref
            .watch(userTagsProvider)
            .valueOrNull
            ?.where(
                (tag) => tag.scope == scope && tag.enabled && !tag.isDeleted)
            .toList() ??
        const []);

class UserTagNotifier extends StateNotifier<AsyncValue<List<UserTag>>> {
  UserTagNotifier(this.repository) : super(const AsyncLoading());
  final UserTagRepository repository;

  Future<void> load() async {
    try {
      state = AsyncData(await repository.listTags());
    } catch (error, stack) {
      state = AsyncError(error, stack);
    }
  }

  Future<UserTag> create(UserTagDraft draft) async {
    final tag = await repository.createTag(draft);
    state = AsyncData([...state.valueOrNull ?? const [], tag]);
    return tag;
  }

  Future<void> update(String id, UserTagDraft draft) async {
    final tag = await repository.updateTag(id, draft);
    state = AsyncData([
      for (final item in state.valueOrNull ?? const [])
        if (item.id == id) tag else item
    ]);
  }

  Future<void> delete(String id) async {
    await repository.deleteTag(id);
    state = AsyncData(
        (state.valueOrNull ?? const []).where((tag) => tag.id != id).toList());
  }
}
