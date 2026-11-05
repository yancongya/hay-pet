import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/saved_record_creation.dart';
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
  int _loadRevision = 0;
  String? _mutationWarning;

  String? get mutationWarning => _mutationWarning;

  Future<void> load() async {
    if (!mounted) return;
    final revision = ++_loadRevision;
    try {
      final tags = await repository.listTags();
      if (!mounted || revision != _loadRevision) return;
      state = AsyncData(tags);
    } catch (error, stack) {
      if (!mounted || revision != _loadRevision) return;
      state = AsyncError(error, stack);
    }
  }

  Future<UserTag> create(UserTagDraft draft) async {
    _checkMounted();
    _mutationWarning = null;
    final saved =
        await recoverSavedRecord<UserTag>(() => repository.createTag(draft));
    _checkMounted();
    final tag = saved.record;
    _mutationWarning = saved.warning;
    _loadRevision++;
    state = AsyncData([
      ...(state.valueOrNull ?? const []).where((item) => item.id != tag.id),
      tag
    ]);
    return tag;
  }

  Future<void> update(String id, UserTagDraft draft) async {
    _checkMounted();
    _mutationWarning = null;
    final tag = await repository.updateTag(id, draft);
    _checkMounted();
    _loadRevision++;
    final current = state.valueOrNull ?? const <UserTag>[];
    state = AsyncData([
      for (final item in current)
        if (item.id == id) tag else item,
      if (!current.any((item) => item.id == id)) tag,
    ]);
  }

  Future<void> delete(String id) async {
    _checkMounted();
    _mutationWarning = null;
    await repository.deleteTag(id);
    _checkMounted();
    _loadRevision++;
    state = AsyncData(
        (state.valueOrNull ?? const []).where((tag) => tag.id != id).toList());
  }

  void _checkMounted() {
    if (!mounted) throw StateError('登录账号已变更，请重试');
  }
}
