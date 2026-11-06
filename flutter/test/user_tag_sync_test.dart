import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/models/event_record.dart';
import 'package:haypet_mobile/models/user_tag.dart';
import 'package:haypet_mobile/providers/user_tag_providers.dart';
import 'package:haypet_mobile/repositories/drift_event_repository.dart';
import 'package:haypet_mobile/repositories/drift_user_tag_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_user_tag_repository.dart';
import 'package:haypet_mobile/services/sync_change_builder.dart';
import 'package:haypet_mobile/services/sync_pull_applier.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/repositories/api_user_tag_repository.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final scope in [null, UserTagScope.event]) {
    test('tag REST requests deleted rows for sync with scope $scope', () async {
      final repository = ApiUserTagRepository(ApiClient(
        tokenProvider: () async => 'account-token',
        httpClient: MockClient((request) async {
          expect(request.url.queryParameters['include_deleted'], 'true');
          expect(request.url.queryParameters['scope'], scope?.apiValue);
          return http.Response('[]', 200);
        }),
      ));
      expect(await repository.listTags(scope: scope, includeDeleted: true),
          isEmpty);
    });
  }
  late AppDatabase database;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    database = AppDatabase.memory();
  });
  tearDown(() => database.close());

  test('current schema stores user tags and event tag ids', () async {
    expect(database.schemaVersion, 18);
    final tags = DriftUserTagRepository(database);
    final tag = await tags.createTag(
      const UserTagDraft(scope: UserTagScope.event, name: '复诊'),
    );
    expect(
      tag.id,
      matches(RegExp(
        r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
      )),
    );
    final now = DateTime.utc(2026, 7, 12);
    final events = DriftEventRepository(database);
    await events.upsertEvent(EventRecord(
      id: 'event-1',
      petId: 'pet-1',
      recordType: 'checkup',
      description: '复诊',
      date: now.toIso8601String(),
      tagIds: [tag.id],
      createdAt: now,
      updatedAt: now,
    ));

    expect((await tags.listTags()).single.name, '复诊');
    expect((await events.getEvent('pet-1', 'event-1'))!.tagIds, [tag.id]);
  });

  test('user_tag sync payload and repeated pull are idempotent', () async {
    final now = DateTime.utc(2026, 7, 12);
    final tag = UserTag(
      id: 'tag-1',
      userId: 'user-1',
      scope: UserTagScope.photo,
      name: '周末',
      normalizedName: '周末',
      createdAt: now,
      updatedAt: now,
    );
    final pending = userTagSyncChange(tag: tag, action: 'create');
    expect(pending.entityType, 'user_tag');
    expect(pending.data!['scope'], 'photo');

    final change = {
      'entity_type': 'user_tag',
      'entity_id': tag.id,
      'action': 'update',
      'data': tag.toJson(),
    };
    final applier = SyncPullApplier(database: database);
    await applier.applyChanges([change, change]);
    expect((await DriftUserTagRepository(database).listTags()).length, 1);

    await applier.applyChanges([
      {
        'entity_type': 'user_tag',
        'entity_id': tag.id,
        'action': 'delete',
        'data': {
          ...tag.toJson(),
          'enabled': false,
          'deleted_at': now.add(const Duration(minutes: 1)).toIso8601String(),
        },
      },
    ]);
    expect(await DriftUserTagRepository(database).listTags(), isEmpty);
    expect(
      (await DriftUserTagRepository(database).listTags(includeDeleted: true))
          .single
          .isDeleted,
      isTrue,
    );
  });

  test('scope provider exposes CRUD results by scope', () async {
    final repository = InMemoryUserTagRepository();
    final container = ProviderContainer(overrides: [
      userTagRepositoryProvider.overrideWithValue(repository),
    ]);
    addTearDown(container.dispose);
    await container.read(userTagsProvider.notifier).create(
          const UserTagDraft(scope: UserTagScope.onlineLesson, name: '跟读'),
        );

    expect(
      container
          .read(userTagsByScopeProvider(UserTagScope.onlineLesson))
          .single
          .name,
      '跟读',
    );
    expect(
        container.read(userTagsByScopeProvider(UserTagScope.photo)), isEmpty);
  });
}
