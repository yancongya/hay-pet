import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/providers/cloud_account_provider.dart';
import 'package:haypet_mobile/providers/pet_config_provider.dart';
import 'package:haypet_mobile/providers/session_providers.dart';
import 'package:haypet_mobile/repositories/default_pet_config.dart';
import 'package:haypet_mobile/repositories/pet_config_repository.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({'access_token': 'token-a'});
  });

  test('uses session-scoped API and waits for the existing account verifier',
      () async {
    final verified = Completer<http.Response>();
    final requests = <String>[];
    final container = await _container((request) async {
      requests.add(request.url.path);
      expect(request.headers['Authorization'], 'Bearer token-a');
      if (request.url.path.endsWith('/auth/me')) return verified.future;
      return _config('a', 11);
    });
    expect(container.read(petConfigProvider).loading, isTrue);
    expect(container.read(petConfigProvider).config, same(defaultPetConfig));
    await Future<void>.delayed(Duration.zero);
    expect(requests, ['/api/v1/auth/me']);
    verified.complete(_json({'id': 'account-a'}));
    final state = await _settled(container);
    _expectOwner(state, 'a', 11);
    expect(state.fromFallback, isFalse);
    expect(state.error, isNull);
    expect(requests, ['/api/v1/auth/me', '/api/v1/pet-config/effective']);
  });

  test('foreground refresh reads a newer server catalog without reinstall',
      () async {
    var version = 11;
    var calls = 0;
    final container = await _container((request) async {
      if (request.url.path.endsWith('/auth/me')) {
        return _json({'id': 'account-a'});
      }
      calls++;
      return _config('a', version);
    });
    _expectOwner(await _settled(container), 'a', 11);
    expect(calls, 1);
    version = 12;
    final notifier = container.read(petConfigProvider.notifier);
    await notifier.refreshIfStale();
    expect(calls, 1);
    await notifier.refreshIfStale(
        now: DateTime.now().add(const Duration(seconds: 31)));
    _expectOwner(await _settled(container), 'a', 12);
    expect(calls, 2);
    await notifier.refreshIfStale();
    expect(calls, 2);
  });

  test('A-B-A clears immediately and reloads each authenticated account',
      () async {
    final seen = <String>[];
    final container = await _container((request) async {
      final owner =
          request.headers['Authorization'] == 'Bearer token-b' ? 'b' : 'a';
      if (request.url.path.endsWith('/auth/me')) {
        return _json({'id': 'account-$owner'});
      }
      seen.add(owner);
      return _config(owner, owner == 'a' ? 11 : 22);
    });
    _expectOwner(await _settled(container), 'a', 11);
    for (final owner in ['b', 'a']) {
      await container.read(sessionProvider.notifier).setToken('token-$owner');
      expect(container.read(petConfigProvider).config, same(defaultPetConfig));
      _expectOwner(await _settled(container), owner, owner == 'a' ? 11 : 22);
    }
    expect(seen, ['a', 'b', 'a']);
    expect(await _cacheCount(), 2);
  });

  for (final token in ['replacement-a', 'token-a']) {
    test('same-account login $token reloads even when mode does not change',
        () async {
      var version = 11;
      final authorizations = <String>[];
      final container = await _container((request) async {
        if (request.url.path.endsWith('/auth/me')) {
          return _json({'id': 'account-a'});
        }
        authorizations.add(request.headers['Authorization']!);
        return _config('a', version);
      });
      _expectOwner(await _settled(container), 'a', 11);
      version = 12;
      await container.read(sessionProvider.notifier).setToken(token);
      expect(container.read(petConfigProvider).config, same(defaultPetConfig));
      _expectOwner(await _settled(container), 'a', 12);
      expect(authorizations, ['Bearer token-a', 'Bearer $token']);
      expect(await _cacheCount(), 1);
    });
  }

  test('logout clears private data without reading legacy or scoped caches',
      () async {
    var calls = 0;
    final container = await _container((request) async {
      calls++;
      return request.url.path.endsWith('/auth/me')
          ? _json({'id': 'account-a'})
          : _config('a', 11);
    });
    await _settled(container);
    final before = calls;
    await container.read(sessionProvider.notifier).logout();
    final state = await _settled(container);
    expect(state.config, same(defaultPetConfig));
    expect(state.fromFallback, isTrue);
    expect(state.fromCache, isFalse);
    expect(state.error, isNull);
    expect(calls, before);
    expect(await _cacheCount(), 1);
  });

  for (final token in [null, 'demo-token', 'dev-mock-preview']) {
    test('visitor or demo $token never requests effective config', () async {
      SharedPreferences.setMockInitialValues({
        if (token != null) 'access_token': token,
      });
      final container = await _container((_) async {
        fail('Visitor/demo must not request an account or private config');
      });
      final state = await _settled(container);
      expect(state.config, same(defaultPetConfig));
      expect(state.source, PetConfigSource.bundled);
      expect(state.error, isNull);
    });
  }

  for (final code in [401, 403]) {
    test('rejected credentials $code do not unlock a previous account cache',
        () async {
      var denied = false;
      var configCalls = 0;
      final container = await _container((request) async {
        if (request.url.path.endsWith('/auth/me')) {
          return denied
              ? _json({'detail': 'denied'}, code)
              : _json({'id': 'account-a'});
        }
        configCalls++;
        return _config('a', 11);
      });
      await _settled(container);
      denied = true;
      await container.read(sessionProvider.notifier).setToken('expired-a');
      final state = await _settled(container);
      expect(state.config, same(defaultPetConfig));
      expect(state.fromFallback, isTrue);
      expect(state.error, isNotNull);
      expect(configCalls, 1);
      expect(container.read(sessionProvider).token, 'expired-a');
      expect(
          container.read(cloudAccountProvider).status,
          code == 401
              ? CloudAccountStatus.expired
              : CloudAccountStatus.forbidden);
    });

    test('effective-config $code revokes the verified state and hides cache',
        () async {
      var denied = false;
      final container = await _container((request) async {
        if (request.url.path.endsWith('/auth/me')) {
          return _json({'id': 'account-a'});
        }
        return denied ? _json({'detail': 'denied'}, code) : _config('a', 11);
      });
      await _settled(container);
      denied = true;
      await container.read(petConfigProvider.notifier).load(forceRefresh: true);
      final state = await _settled(container);
      expect(state.config, same(defaultPetConfig));
      expect(state.source, PetConfigSource.bundled);
      expect(state.error, code == 401 ? '登录状态已失效，请重新登录' : '当前账号没有执行此操作的权限');
      expect(await _cacheCount(), 0);
      expect(
          container.read(cloudAccountProvider).status,
          code == 401
              ? CloudAccountStatus.expired
              : CloudAccountStatus.forbidden);
    });
  }

  test(
      'unverified offline relogin does not reuse cache even for the same token',
      () async {
    var offline = false;
    var configCalls = 0;
    final container = await _container((request) async {
      if (offline) throw http.ClientException('offline');
      if (request.url.path.endsWith('/auth/me')) {
        return _json({'id': 'account-a'});
      }
      configCalls++;
      return _config('a', 11);
    });
    await _settled(container);
    offline = true;
    await container.read(sessionProvider.notifier).setToken('token-a');
    final state = await _settled(container);
    expect(state.config, same(defaultPetConfig));
    expect(state.source, PetConfigSource.bundled);
    expect(state.error, isNotNull);
    expect(configCalls, 1);
    offline = false;
    expect(
        await container.read(cloudAccountProvider.notifier).verify(), isTrue);
    _expectOwner(await _settled(container), 'a', 11);
    expect(configCalls, 2);
  });

  test('verified-session network fallback stays explicitly marked as cache',
      () async {
    var offline = false;
    final container = await _container((request) async {
      if (request.url.path.endsWith('/auth/me')) {
        return _json({'id': 'account-a'});
      }
      if (offline) throw http.ClientException('offline');
      return _config('a', 11);
    });
    await _settled(container);
    offline = true;
    await container.read(petConfigProvider.notifier).load(forceRefresh: true);
    final cached = await _settled(container);
    _expectOwner(cached, 'a', 11);
    expect(cached.fromFallback, isTrue);
    expect(cached.fromCache, isTrue);
    expect(cached.error, isNotNull);
    offline = false;
    await container.read(petConfigProvider.notifier).load();
    final fresh = await _settled(container);
    expect(fresh.source, PetConfigSource.backend);
    expect(fresh.error, isNull);
  });

  test('A-B-A can reuse only A cache after new credentials verify A again',
      () async {
    var offlineConfig = false;
    final container = await _container((request) async {
      final owner =
          request.headers['Authorization'] == 'Bearer token-b' ? 'b' : 'a';
      if (request.url.path.endsWith('/auth/me')) {
        return _json({'id': 'account-$owner'});
      }
      if (offlineConfig) throw http.ClientException('offline');
      return _config(owner, owner == 'a' ? 11 : 22);
    });
    _expectOwner(await _settled(container), 'a', 11);
    await container.read(sessionProvider.notifier).setToken('token-b');
    _expectOwner(await _settled(container), 'b', 22);
    offlineConfig = true;
    await container.read(sessionProvider.notifier).setToken('replacement-a');
    final cached = await _settled(container);
    _expectOwner(cached, 'a', 11);
    expect(cached.source, PetConfigSource.cache);
    expect(cached.error, isNotNull);
  });

  test('malformed identity cannot unlock config or a persisted account cache',
      () async {
    var malformed = false;
    var configCalls = 0;
    final container = await _container((request) async {
      if (request.url.path.endsWith('/auth/me')) {
        return _json(malformed ? {} : {'id': 'account-a'});
      }
      configCalls++;
      return _config('a', 11);
    });
    await _settled(container);
    malformed = true;
    await container.read(sessionProvider.notifier).setToken('unverified-a');
    final state = await _settled(container);
    expect(state.config, same(defaultPetConfig));
    expect(state.source, PetConfigSource.bundled);
    expect(state.error, isNotNull);
    expect(configCalls, 1);
  });

  test('late identity verification cannot start config for the old account',
      () async {
    final oldIdentity = Completer<http.Response>();
    final started = Completer<void>();
    final configOwners = <String>[];
    final container = await _container((request) async {
      final old = request.headers['Authorization'] == 'Bearer token-a';
      if (request.url.path.endsWith('/auth/me')) {
        if (old) {
          started.complete();
          return oldIdentity.future;
        }
        return _json({'id': 'account-b'});
      }
      configOwners.add(old ? 'a' : 'b');
      return _config(old ? 'a' : 'b', 22);
    });
    await started.future;
    await container.read(sessionProvider.notifier).setToken('token-b');
    _expectOwner(await _settled(container), 'b', 22);
    oldIdentity.complete(_json({'id': 'account-a'}));
    await container.pump();
    expect(configOwners, ['b']);
    _expectOwner(container.read(petConfigProvider), 'b', 22);
  });

  for (final status in [200, 401, 403, 0]) {
    test('late old-account response $status cannot change the new account',
        () async {
      final old = Completer<http.Response>();
      final started = Completer<void>();
      final container = await _container((request) async {
        final isOld = request.headers['Authorization'] == 'Bearer token-a';
        if (request.url.path.endsWith('/auth/me')) {
          return _json({'id': isOld ? 'account-a' : 'account-b'});
        }
        if (isOld) {
          started.complete();
          return old.future;
        }
        return _config('b', 22);
      });
      await started.future;
      await container.read(sessionProvider.notifier).setToken('token-b');
      _expectOwner(await _settled(container), 'b', 22);
      if (status == 0) {
        old.completeError(http.ClientException('offline'));
      } else {
        old.complete(status == 200 ? _config('a', 11) : _json({}, status));
      }
      await container.pump();
      _expectOwner(container.read(petConfigProvider), 'b', 22);
      expect(container.read(petConfigProvider).error, isNull);
      expect(container.read(cloudAccountProvider).userId, 'account-b');
      expect(container.read(cloudAccountProvider).isConnected, isTrue);
      expect(await _cacheCount(), 1);
    });
  }

  test('late same-account token response cannot replace newly fetched cache',
      () async {
    final old = Completer<http.Response>();
    final started = Completer<void>();
    var offline = false;
    final container = await _container((request) async {
      if (request.url.path.endsWith('/auth/me')) {
        return _json({'id': 'account-a'});
      }
      if (offline) throw http.ClientException('offline');
      if (request.headers['Authorization'] == 'Bearer token-a') {
        started.complete();
        return old.future;
      }
      return _config('a', 22);
    });
    await started.future;
    await container.read(sessionProvider.notifier).setToken('replacement-a');
    _expectOwner(await _settled(container), 'a', 22);
    old.complete(_config('a', 11));
    await container.pump();
    offline = true;
    await container.read(petConfigProvider.notifier).load(forceRefresh: true);
    final cached = await _settled(container);
    _expectOwner(cached, 'a', 22);
    expect(cached.source, PetConfigSource.cache);
  });

  test('A-B-A returning to the identical token still rejects first A response',
      () async {
    final firstA = Completer<http.Response>();
    final started = Completer<void>();
    var aCalls = 0;
    var offline = false;
    final container = await _container((request) async {
      final owner =
          request.headers['Authorization'] == 'Bearer token-b' ? 'b' : 'a';
      if (request.url.path.endsWith('/auth/me')) {
        return _json({'id': 'account-$owner'});
      }
      if (offline) throw http.ClientException('offline');
      if (owner == 'a' && ++aCalls == 1) {
        started.complete();
        return firstA.future;
      }
      return _config(owner, 22);
    });
    await started.future;
    await container.read(sessionProvider.notifier).setToken('token-b');
    _expectOwner(await _settled(container), 'b', 22);
    await container.read(sessionProvider.notifier).setToken('token-a');
    _expectOwner(await _settled(container), 'a', 22);
    firstA.complete(_config('a', 11));
    await container.pump();
    offline = true;
    await container.read(petConfigProvider.notifier).load(forceRefresh: true);
    _expectOwner(await _settled(container), 'a', 22);
  });

  for (final action in ['logout', 'reject']) {
    test('$action during an in-flight request cannot restore private config',
        () async {
      final response = Completer<http.Response>();
      final started = Completer<void>();
      final container = await _container((request) async {
        if (request.url.path.endsWith('/auth/me')) {
          return _json({'id': 'account-a'});
        }
        started.complete();
        return response.future;
      });
      await started.future;
      if (action == 'logout') {
        await container.read(sessionProvider.notifier).logout();
      } else {
        container.read(cloudAccountProvider.notifier).reportFailure(
              ApiException(statusCode: 401, message: 'denied'),
            );
      }
      expect((await _settled(container)).config, same(defaultPetConfig));
      response.complete(_config('a', 11));
      await container.pump();
      expect(container.read(petConfigProvider).config, same(defaultPetConfig));
      expect(await _cacheCount(), 0);
    });
  }

  test('concurrent normal loads deduplicate and latest forced load wins',
      () async {
    final old = Completer<http.Response>();
    final started = Completer<void>();
    var configCalls = 0;
    final container = await _container((request) async {
      if (request.url.path.endsWith('/auth/me')) {
        return _json({'id': 'account-a'});
      }
      if (++configCalls == 1) {
        started.complete();
        return old.future;
      }
      return _config('a', 22);
    });
    await started.future;
    final notifier = container.read(petConfigProvider.notifier);
    final normal = notifier.load();
    await notifier.load(forceRefresh: true);
    _expectOwner(await _settled(container), 'a', 22);
    old.complete(_config('a', 11));
    await normal;
    await container.pump();
    _expectOwner(container.read(petConfigProvider), 'a', 22);
    expect(configCalls, 2);
  });

  test('backend replacement cannot expose another backend cache for same user',
      () async {
    var backend = 'http://first.local/api/v1';
    final container = await _container(
      (request) async {
        if (request.url.path.endsWith('/auth/me')) {
          return _json({'id': 'account-a'});
        }
        return request.url.host == 'first.local'
            ? _config('a', 11)
            : _json({}, 503);
      },
      baseUrl: () => backend,
    );
    await _settled(container);
    backend = 'http://second.local/api/v1';
    container.invalidate(accountApiClientProvider);
    final state = await _settled(container);
    expect(state.config, same(defaultPetConfig));
    expect(state.source, PetConfigSource.bundled);
    expect(state.error, isNotNull);
  });

  test('disposing the provider discards a late result without writing cache',
      () async {
    final response = Completer<http.Response>();
    final started = Completer<void>();
    final container = await _container((request) async {
      if (request.url.path.endsWith('/auth/me')) {
        return _json({'id': 'account-a'});
      }
      started.complete();
      return response.future;
    });
    await started.future;
    final pending = container.read(petConfigProvider.notifier).load();
    container.dispose();
    response.complete(_config('a', 11));
    await pending;
    expect(await _cacheCount(), 0);
  });
}

Future<ProviderContainer> _container(
  Future<http.Response> Function(http.Request) handler, {
  String Function()? baseUrl,
}) async {
  final container = ProviderContainer(overrides: [
    apiBaseUrlProvider
        .overrideWithValue(baseUrl?.call() ?? 'http://test.local/api/v1'),
    accountApiClientProvider.overrideWith((ref) {
      final token =
          ref.watch(sessionProvider.select((session) => session.token));
      final client = MockClient(handler);
      ref.onDispose(client.close);
      return ApiClient(
        baseUrl: baseUrl?.call() ?? 'http://test.local/api/v1',
        tokenProvider: () async => token,
        httpClient: client,
      );
    }),
  ]);
  addTearDown(container.dispose);
  await container.read(sessionProvider.notifier).load();
  final subscription = container.listen(petConfigProvider, (_, __) {});
  addTearDown(subscription.close);
  return container;
}

Future<PetConfigState> _settled(ProviderContainer container) {
  final completed = Completer<PetConfigState>();
  final subscription = container.listen(petConfigProvider, (_, state) {
    if (!state.loading && !completed.isCompleted) completed.complete(state);
  }, fireImmediately: true);
  return completed.future
      .timeout(const Duration(seconds: 5))
      .whenComplete(subscription.close);
}

Future<int> _cacheCount() async => (await SharedPreferences.getInstance())
    .getKeys()
    .where((key) => key.startsWith('pet_config.cache.v2.'))
    .length;

void _expectOwner(PetConfigState state, String owner, int version) {
  expect(state.config.version, version);
  expect(state.config.types.single.id, '$owner-type');
  expect(state.config.avatarPresets.single.id, '$owner-avatar');
  expect(state.config.avatarPresets.single.asset,
      '/uploads/defaults/accounts/$owner/avatar.png');
  expect(state.config.taxonomyLabel('expense', '$owner-food'), '$owner food');
}

http.Response _config(String owner, int version) => _json({
      'schema_version': '1.0.0',
      'version': version,
      'types': [
        {'id': '$owner-type', 'label': '$owner type'},
      ],
      'breeds': [],
      'colors': [],
      'avatar_presets': [
        {
          'id': '$owner-avatar',
          'name': '$owner avatar',
          'asset': '/uploads/defaults/accounts/$owner/avatar.png',
        },
      ],
      'record_categories': {
        'expense': [
          {'id': '$owner-food', 'label': '$owner food'},
        ],
      },
    });

http.Response _json(Map<String, Object?> body, [int status = 200]) =>
    http.Response(jsonEncode(body), status,
        headers: {'content-type': 'application/json; charset=utf-8'});
