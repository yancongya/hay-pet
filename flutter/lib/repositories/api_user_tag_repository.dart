import '../api/client.dart';
import '../models/user_tag.dart';
import '../services/record_creation_sync.dart';
import '../services/sync_change_store.dart';
import 'user_tag_repository.dart';

class ApiUserTagRepository implements UserTagRepository {
  ApiUserTagRepository(this._client);
  final ApiClient _client;

  Future<T> runMutation<T>(
          SyncChangeStore store, Future<T> Function(PushCreation) operation,
          {bool Function()? isCurrentSession}) =>
      runRecordCreation(_client, store, operation,
          isCurrentSession: isCurrentSession);

  @override
  Future<List<UserTag>> listTags(
      {UserTagScope? scope, bool includeDeleted = false}) async {
    final query = <String, String>{
      if (scope != null) 'scope': scope.apiValue,
      if (includeDeleted) 'include_deleted': 'true',
    };
    final path =
        Uri(path: '/tags', queryParameters: query.isEmpty ? null : query);
    final response = await _client.get(path.toString()) as List<dynamic>;
    return response
        .whereType<Map<String, dynamic>>()
        .map(UserTag.fromJson)
        .where((tag) => includeDeleted || !tag.isDeleted)
        .toList();
  }

  @override
  Future<UserTag> createTag(UserTagDraft draft) async =>
      UserTag.fromJson(await _client.post('/tags', body: draft.toApiJson())
          as Map<String, dynamic>);

  @override
  Future<UserTag> updateTag(String id, UserTagDraft draft) async =>
      UserTag.fromJson(await _client.put('/tags/$id', body: draft.toApiJson())
          as Map<String, dynamic>);

  @override
  Future<void> deleteTag(String id) => _client.delete('/tags/$id');
}
