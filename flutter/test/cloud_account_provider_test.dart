import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/models/pet.dart';
import 'package:haypet_mobile/models/sync_change.dart';
import 'package:haypet_mobile/providers/cloud_account_provider.dart';
import 'package:haypet_mobile/providers/account_storage_providers.dart';
import 'package:haypet_mobile/providers/data_mode_provider.dart';
import 'package:haypet_mobile/providers/database_providers.dart';
import 'package:haypet_mobile/providers/session_providers.dart';
import 'package:haypet_mobile/providers/sync_backup_provider.dart';
import 'package:haypet_mobile/repositories/drift_pet_repository.dart';
import 'package:haypet_mobile/services/account_identity_store.dart';
import 'package:haypet_mobile/services/account_storage_scope.dart';
import 'package:haypet_mobile/services/sync_change_store.dart';
import 'package:haypet_mobile/services/sync_realtime_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_websocket_channel.dart';

const _backend = 'http://test.local/api/v1';
final _scope =
    AccountStorageScope.account(backendUrl: _backend, userId: 'same-user');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({'access_token': 'old-token'});
  });

  test('saved token is checking until auth/me verifies its user', () async {
    final response = Completer<http.Response>();
    final container = await _container((request) async {
      expect(request.method, 'GET');
      expect(request.url.path, '/api/v1/auth/me');
      expect(request.headers['Authorization'], 'Bearer old-token');
      return response.future;
    });
    final session = container.read(sessionProvider);
    expect(container.read(cloudAccountProvider).status,
        CloudAccountStatus.checking);
    response.complete(_response({'id': 'same-user', 'is_enabled': true}));
    final state = await _settled(container);
    expect(state.isConnected, isTrue);
    expect(state.userId, 'same-user');
    expect(container.read(sessionProvider).authRevision, session.authRevision);
    expect(container.read(sessionProvider).token, session.token);
    expect(container.read(sessionProvider).accountUserId, 'same-user');
  });

  for (final failure in ['401', '403', 'network', 'timeout', '500']) {
    test('$failure preserves real mode, persisted token, Drift and queue',
        () async {
      final database = AppDatabase.memory();
      addTearDown(database.close);
      final local = DriftPetRepository(database);
      final pet = await local.createPet(
        const PetDraft(name: 'Local pet', type: 'cat'),
      );
      await const AccountIdentityStore().remember(
          backendUrl: _backend, token: 'old-token', userId: 'same-user');
      final store = SyncChangeStore.scoped(_scope);
      await store.enqueue(PendingSyncChange(
        localId: 'pending-1',
        entityType: 'pet',
        entityId: pet.id,
        action: 'update',
        updatedAt: DateTime.utc(2026, 11, 3),
        data: {'name': 'Unsynced name'},
      ));
      final prefs = await SharedPreferences.getInstance();
      final pendingBefore =
          prefs.getString(_scope.preferenceKey('pending_changes'));
      expect(pendingBefore, isNotNull);
      final container = await _container((_) async {
        if (failure == 'network') throw http.ClientException('offline');
        if (failure == 'timeout') throw TimeoutException('request timeout');
        return _response(
          {'detail': failure == '403' ? '账号已被禁用' : '登录状态已失效，请重新登录'},
          int.parse(failure),
        );
      }, database: database);
      final state = await _settled(container);
      expect(
        state.status,
        switch (failure) {
          '401' => CloudAccountStatus.expired,
          '403' => CloudAccountStatus.forbidden,
          _ => CloudAccountStatus.unavailable,
        },
      );
      if (failure == '401') expect(state.message, '登录状态已失效，请重新登录');
      if (failure == '403') expect(state.message, '账号已被禁用');
      expect(container.read(sessionProvider).token, 'old-token');
      expect(container.read(dataModeProvider).isReal, isTrue);
      expect(prefs.getString('access_token'), 'old-token');
      expect(prefs.getString(_scope.preferenceKey('pending_changes')),
          pendingBefore);
      expect(await store.countPending(), 1);
      expect(container.read(databaseProvider), same(database));
      expect((await local.getPet(pet.id))?.name, 'Local pet');
    });
  }

  test('retry recovers a network failure without replacing the session',
      () async {
    var offline = true;
    final container = await _container((_) async {
      if (offline) throw http.ClientException('offline');
      return _response({'id': 'same-user'});
    });
    await _settled(container);
    final session = container.read(sessionProvider);
    offline = false;
    expect(
        await container.read(cloudAccountProvider.notifier).verify(), isTrue);
    expect(container.read(cloudAccountProvider).userId, 'same-user');
    expect(container.read(sessionProvider).authRevision, session.authRevision);
    expect(container.read(sessionProvider).token, session.token);
    expect(container.read(sessionProvider).accountUserId, 'same-user');
  });

  test('relogin verifies replacement token for the same account', () async {
    final container = await _container((request) async {
      if (request.headers['Authorization'] == 'Bearer old-token') {
        return _response({'detail': '登录状态已失效，请重新登录'}, 401);
      }
      return _response({'id': 'same-user'});
    });
    expect((await _settled(container)).status, CloudAccountStatus.expired);
    final session = container.read(sessionProvider);
    expect(
      await container.read(sessionProvider.notifier).setToken(
            'replacement-token',
            expectedSession: session,
          ),
      isTrue,
    );
    expect((await _settled(container)).userId, 'same-user');
    expect(container.read(dataModeProvider).isReal, isTrue);
  });

  for (final status in [200, 401, 403, 0]) {
    test('late $status response cannot overwrite a switched session', () async {
      final oldResponse = Completer<http.Response>();
      final started = Completer<void>();
      final container = await _container((request) async {
        if (request.headers['Authorization'] == 'Bearer old-token') {
          started.complete();
          return oldResponse.future;
        }
        return _response({'id': 'new-user'});
      });
      await started.future;
      await container.read(sessionProvider.notifier).setToken('new-token');
      expect((await _settled(container)).userId, 'new-user');
      if (status == 0) {
        oldResponse.completeError(http.ClientException('offline'));
      } else {
        oldResponse.complete(_response(
          status == 200 ? {'id': 'old-user'} : {'detail': '旧会话失效'},
          status,
        ));
      }
      await container.pump();
      expect(container.read(cloudAccountProvider).userId, 'new-user');
      expect(container.read(cloudAccountProvider).isConnected, isTrue);
      expect(container.read(sessionProvider).token, 'new-token');
    });
  }

  test('latest retry wins over an earlier verification of the same token',
      () async {
    final first = Completer<http.Response>();
    final started = Completer<void>();
    var calls = 0;
    final container = await _container((_) async {
      if (++calls == 1) {
        started.complete();
        return first.future;
      }
      return _response({'id': 'same-user'});
    });
    await started.future;
    await container.read(cloudAccountProvider.notifier).verify();
    first.complete(_response({'detail': 'old failure'}, 401));
    await container.pump();
    expect(container.read(cloudAccountProvider).isConnected, isTrue);
  });

  test('malformed success is not a verified account', () async {
    final container = await _container((_) async => _response({}));
    expect((await _settled(container)).status, CloudAccountStatus.unavailable);
  });

  for (final code in [4001, 4003]) {
    test(
        'WS $code reaches cloud state and new login reconnects without data loss',
        () async {
      final channels = <FakeWebSocketChannel>[];
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('current_device_id', 'device-test');
      await prefs.setBool('auto_sync', true);
      final store = SyncChangeStore.scoped(_scope);
      await store.enqueue(PendingSyncChange(
        localId: 'pending-ws',
        entityType: 'pet',
        entityId: 'pet-1',
        action: 'update',
        updatedAt: DateTime.utc(2026, 11, 3),
      ));
      final pendingBefore =
          prefs.getString(_scope.preferenceKey('pending_changes'));
      expect(pendingBefore, isNotNull);
      final container = ProviderContainer(overrides: [
        databaseProvider.overrideWith((ref) {
          final database = AppDatabase.memory();
          ref.onDispose(database.close);
          return database;
        }),
        apiBaseUrlProvider.overrideWithValue(_backend),
        accountApiClientProvider.overrideWith((ref) {
          final token =
              ref.watch(sessionProvider.select((state) => state.token));
          return ApiClient(
            baseUrl: _backend,
            tokenProvider: () async => token,
            httpClient: MockClient((request) async {
              if (request.url.path.endsWith('/devices')) {
                return _response({'device_id': 'scoped-device'});
              }
              return _response({'id': 'same-user'});
            }),
          );
        }),
        syncRealtimeChannelFactoryProvider.overrideWithValue((uri) {
          expect(uri.host, 'test.local');
          final channel = FakeWebSocketChannel();
          channels.add(channel);
          return channel;
        }),
      ]);
      addTearDown(container.dispose);
      await container.read(sessionProvider.notifier).load();
      final subscription = container.listen(cloudAccountProvider, (_, __) {});
      addTearDown(subscription.close);
      await _settled(container);
      final sync = container.read(syncBackupProvider.notifier);
      await _realtimeConnected(container);
      await channels.single.closeFromServer(code);
      await container.pump();
      expect(container.read(syncBackupProvider).realtime.authCloseCode, code);
      expect(
          container.read(cloudAccountProvider).status,
          code == 4001
              ? CloudAccountStatus.expired
              : CloudAccountStatus.forbidden);
      expect(container.read(sessionProvider).token, 'old-token');
      expect(container.read(dataModeProvider).isReal, isTrue);
      await sync.configureRealtime();
      expect(channels, hasLength(1));

      await container.read(sessionProvider.notifier).setToken('new-token');
      await _settled(container);
      await _realtimeConnected(container);
      expect(channels, hasLength(2));
      expect(container.read(cloudAccountProvider).isConnected, isTrue);
      expect(container.read(syncBackupProvider).realtime.authCloseCode, isNull);
      expect(prefs.getString(_scope.preferenceKey('pending_changes')),
          pendingBefore);
      expect(await store.countPending(), 1);
      expect(await container.read(syncChangeStoreProvider).countPending(), 1);
      expect(prefs.getString('current_device_id'), 'device-test');
      expect(
          prefs.getString(_scope.preferenceKey('device_id')), 'scoped-device');
    });
  }

  for (final token in [null, 'demo-token']) {
    test('$token mode does not send auth/me', () async {
      SharedPreferences.setMockInitialValues({
        if (token != null) 'access_token': token,
      });
      final container = await _container((_) async {
        fail('Visitor/demo must not validate an account');
      });
      expect(container.read(cloudAccountProvider).status,
          CloudAccountStatus.signedOut);
    });
  }
}

Future<ProviderContainer> _container(
  Future<http.Response> Function(http.Request) handler, {
  AppDatabase? database,
}) async {
  final container = ProviderContainer(overrides: [
    apiBaseUrlProvider.overrideWithValue(_backend),
    if (database != null) databaseProvider.overrideWithValue(database),
    accountApiClientProvider.overrideWith((ref) {
      final token = ref.watch(sessionProvider.select((state) => state.token));
      return ApiClient(
        baseUrl: 'http://test.local/api/v1',
        httpClient: MockClient(handler),
        tokenProvider: () async => token,
      );
    }),
  ]);
  addTearDown(container.dispose);
  await container.read(sessionProvider.notifier).load();
  final subscription = container.listen(cloudAccountProvider, (_, __) {});
  addTearDown(subscription.close);
  return container;
}

Future<CloudAccountState> _settled(ProviderContainer container) {
  final completed = Completer<CloudAccountState>();
  final subscription = container.listen(cloudAccountProvider, (_, state) {
    if (state.status != CloudAccountStatus.checking && !completed.isCompleted) {
      completed.complete(state);
    }
  }, fireImmediately: true);
  return completed.future.whenComplete(subscription.close);
}

Future<void> _realtimeConnected(ProviderContainer container) {
  final completed = Completer<void>();
  final subscription = container.listen(syncBackupProvider, (_, state) {
    if (state.realtime.status == SyncRealtimeStatus.connected &&
        !completed.isCompleted) {
      completed.complete();
    }
  }, fireImmediately: true);
  return completed.future
      .timeout(const Duration(seconds: 5))
      .whenComplete(subscription.close);
}

http.Response _response(Map<String, dynamic> body, [int status = 200]) {
  return http.Response(jsonEncode(body), status,
      headers: {'content-type': 'application/json; charset=utf-8'});
}
