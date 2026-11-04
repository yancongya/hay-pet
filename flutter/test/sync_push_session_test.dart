import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/models/sync_change.dart';
import 'package:haypet_mobile/providers/account_storage_providers.dart';
import 'package:haypet_mobile/providers/database_providers.dart';
import 'package:haypet_mobile/providers/session_providers.dart';
import 'package:haypet_mobile/providers/sync_backup_provider.dart';
import 'package:haypet_mobile/services/sync_change_store.dart';
import 'package:haypet_mobile/services/sync_engine.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const store = SyncChangeStore();
  setUp(() => SharedPreferences.setMockInitialValues({
        'access_token': 'account-a',
      }));

  for (final status in ['accepted', 'skipped', 'rejected']) {
    test('stale $status push cannot reconcile the pending queue', () async {
      final change = _change();
      await store.enqueue(change);
      var active = true;
      final engine = SyncEngine(
        store: store,
        isCurrentSession: () => active,
        apiClient: ApiClient(
          tokenProvider: () async => 'account-a',
          httpClient: MockClient((request) async {
            expect(request.headers['Authorization'], 'Bearer account-a');
            active = false;
            return _result(status);
          }),
        ),
      );
      await expectLater(engine.pushPending(), throwsStateError);
      expect((await store.listPending()).single.toJson(), change.toJson());
    });
  }

  test('queued engine rechecks its session before issuing HTTP', () async {
    await store.enqueue(_change());
    var active = true;
    final started = Completer<void>();
    final release = Completer<void>();
    var calls = 0;
    final client = ApiClient(
      tokenProvider: () async => 'account-a',
      httpClient: MockClient((_) async {
        calls++;
        started.complete();
        await release.future;
        return _result('rejected');
      }),
    );
    final first = SyncEngine(apiClient: client, store: store).pushPending();
    await started.future;
    final second = SyncEngine(
      apiClient: client,
      store: store,
      isCurrentSession: () => active,
    ).pushPending();
    final rejected = expectLater(second, throwsStateError);
    active = false;
    release.complete();
    await first;
    await rejected;
    expect(calls, 1);
    expect((await store.listPending()).single.retryCount, 1);
  });

  for (final status in [200, 401, 503]) {
    test('late HTTP $status cannot publish old-account push state or pull',
        () async {
      final started = Completer<void>();
      final response = Completer<http.Response>();
      final databases = <String, AppDatabase>{};
      addTearDown(() async {
        for (final database in databases.values) {
          await database.close();
        }
      });
      final container = ProviderContainer(overrides: [
        databaseProvider.overrideWith((ref) {
          final namespace = ref.watch(accountStorageScopeProvider).namespace;
          return databases.putIfAbsent(namespace, AppDatabase.memory);
        }),
        accountApiClientProvider.overrideWith((ref) {
          final token =
              ref.watch(sessionProvider.select((state) => state.token));
          return ApiClient(
            tokenProvider: () async => token,
            httpClient: MockClient((request) async {
              if (request.url.path.endsWith('/auth/me')) {
                return http.Response(jsonEncode({'id': token}), 200);
              }
              expect(request.url.path, '/api/v1/sync/push');
              expect(request.headers['Authorization'], 'Bearer account-a');
              started.complete();
              return response.future;
            }),
          );
        }),
      ]);
      addTearDown(container.dispose);
      await container.read(sessionProvider.notifier).load();
      await container
          .read(sessionProvider.notifier)
          .setToken('account-a', verifiedUserId: 'account-a');
      final accountStore = container.read(syncChangeStoreProvider);
      await accountStore.enqueue(_change());
      final sync = container.read(syncBackupProvider.notifier);
      await sync.load();
      final pending = sync.syncNow();
      await started.future;
      expect(container.read(syncBackupProvider).pushing, isTrue);
      await container
          .read(sessionProvider.notifier)
          .setToken('account-b', verifiedUserId: 'account-b');
      await container.pump();
      expect(container.read(syncBackupProvider).pushing, isFalse);
      response.complete(status == 200
          ? _result('accepted')
          : http.Response('{"detail":"old failure"}', status));
      expect(await pending, isFalse);
      final state = container.read(syncBackupProvider);
      expect(state.lastPushAt, isNull);
      expect(state.lastPushAccepted, isNull);
      expect(state.lastPushResults, isEmpty);
      expect(state.error, isNull);
      expect((await accountStore.listPending()).single.toJson(),
          _change().toJson());
      expect(
          await container.read(syncChangeStoreProvider).listPending(), isEmpty);
    });
  }
}

PendingSyncChange _change() => PendingSyncChange(
      localId: 'pending-a',
      entityType: 'event',
      entityId: 'event-a',
      action: 'update',
      updatedAt: DateTime.utc(2026, 11, 5),
      data: {'description': 'unsynced'},
    );

http.Response _result(String status) => http.Response(
      jsonEncode({
        'results': [
          {'entity_type': 'event', 'entity_id': 'event-a', 'status': status},
        ],
      }),
      200,
    );
