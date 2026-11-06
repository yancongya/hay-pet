import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/models/local_storage_stats.dart';
import 'package:haypet_mobile/providers/account_management_provider.dart';
import 'package:haypet_mobile/providers/account_storage_providers.dart';
import 'package:haypet_mobile/providers/local_storage_stats_factory.dart'
    as web_factory;
import 'package:haypet_mobile/providers/session_providers.dart';
import 'package:haypet_mobile/providers/storage_stats_provider.dart';
import 'package:haypet_mobile/services/sync_change_store.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _backend = 'https://storage.example/api/v1';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({'access_token': 'global-poison'});
  });

  test('invalidation refetches cloud and native measurements independently',
      () async {
    final h = _Harness();
    h.listen();
    await h.container.read(accountStorageStatsProvider.future);
    await h.container.read(localStorageStatsProvider.future);
    expect(h.requests, hasLength(1));
    expect(h.measurements, 1);
    h.container.read(accountStorageStatsProvider);
    h.container.read(localStorageStatsProvider);
    expect(h.requests, hasLength(1));
    expect(h.measurements, 1);

    h.container.invalidate(accountStorageStatsProvider);
    await h.container.read(accountStorageStatsProvider.future);
    expect(h.requests, hasLength(2));
    expect(h.measurements, 1);
    h.container.invalidate(localStorageStatsProvider);
    await h.container.read(localStorageStatsProvider.future);
    expect(h.measurements, 2);
    expect(h.requests, hasLength(2));
    expect(h.requests.map((r) => r.headers['Authorization']),
        everyElement('Bearer token-a'));
    expect(
        h.requests.map((r) => r.url.path), everyElement('/api/v1/storage/me'));
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('access_token'), 'global-poison');
  });

  for (final owner in ['user-b', null]) {
    test('cloud rejects returned owner $owner', () async {
      final h = _Harness();
      h.reply = (_) async => _json(_stats(owner));
      h.listen();
      await expectLater(h.container.read(accountStorageStatsProvider.future),
          throwsFormatException);
      expect(h.container.read(accountStorageStatsProvider).hasError, isTrue);
    });
  }

  test('unverified identity is not read; full identity change triggers fetch',
      () async {
    final h = _Harness();
    h.session.replace(const SessionState(
        mode: SessionMode.real, token: 'token-a', loading: false));
    h.listen();
    expect(await h.container.read(accountStorageStatsProvider.future), isNull);
    expect(await h.container.read(localStorageStatsProvider.future), isNull);
    expect(h.requests, isEmpty);
    expect(h.measurements, 0);
    h.session.replace(_session('user-a', 'token-a', 0));
    expect((await h.container.read(accountStorageStatsProvider.future))!.userId,
        'user-a');
    expect(await h.container.read(localStorageStatsProvider.future), isNotNull);
    expect(h.requests, hasLength(1));
  });

  test('backend verification mismatch cannot fetch either account snapshot',
      () async {
    final h = _Harness();
    h.session.replace(_session('user-a', 'token-a', 1)
        .copyWith(accountBackend: 'https://other.example/api/v1'));
    h.listen();
    expect(await h.container.read(accountStorageStatsProvider.future), isNull);
    expect(await h.container.read(localStorageStatsProvider.future), isNull);
    expect(h.requests, isEmpty);
    expect(h.measurements, 0);
  });

  for (final transition in [
    'account switch',
    'token renewal',
    'identity bind'
  ]) {
    for (final failure in [false, true]) {
      test('late cloud/native ${failure ? 'errors' : 'data'} after $transition',
          () async {
        final h = _Harness();
        final cloudStarted = Completer<void>();
        final cloud = Completer<http.Response>();
        final localStarted = Completer<void>();
        final local = Completer<LocalStorageStats?>();
        var cloudCalls = 0;
        var localCalls = 0;
        h.reply = (request) {
          if (++cloudCalls == 1) {
            cloudStarted.complete();
            return cloud.future;
          }
          return Future.value(_json(
              _stats(transition == 'token renewal' ? 'user-a' : 'user-b')));
        };
        h.measure = (namespace, token) {
          if (++localCalls == 1) {
            localStarted.complete();
            return local.future;
          }
          return Future.value(_local(namespace, bytes: 222));
        };
        h.listen();
        await cloudStarted.future;
        await localStarted.future;
        final oldNamespace =
            h.container.read(accountStorageScopeProvider).namespace;
        h.session.replace(transition == 'token renewal'
            ? _session('user-a', 'token-a2', 2)
            : _session(
                'user-b',
                transition == 'identity bind' ? 'token-a' : 'token-b',
                transition == 'identity bind' ? 1 : 2));
        final newCloud =
            await h.container.read(accountStorageStatsProvider.future);
        final newLocal =
            await h.container.read(localStorageStatsProvider.future);
        if (failure) {
          cloud.completeError(http.ClientException('old account failure'));
          local.completeError(StateError('old account measurement failure'));
        } else {
          cloud.complete(_json(_stats('user-a', bytes: 999)));
          local.complete(_local(oldNamespace, bytes: 999));
        }
        await _drain();
        expect(h.container.read(accountStorageStatsProvider).requireValue,
            same(newCloud));
        expect(h.container.read(localStorageStatsProvider).requireValue,
            same(newLocal));
        expect(newLocal!.structuredBytes, 222);
        expect(h.requests, hasLength(2));
        expect(h.requests.first.headers['Authorization'], 'Bearer token-a');
        expect(
            h.requests.last.headers['Authorization'],
            transition == 'identity bind'
                ? 'Bearer token-a'
                : transition == 'token renewal'
                    ? 'Bearer token-a2'
                    : 'Bearer token-b');
      });
    }
  }

  test('local owner mismatch cannot become the current native snapshot',
      () async {
    final h = _Harness();
    h.measure = (_, __) async => _local('another-account');
    h.listen();
    await expectLater(h.container.read(localStorageStatsProvider.future),
        throwsFormatException);
    expect(
        await h.container.read(accountStorageStatsProvider.future), isNotNull);
  });

  test('web factory explicitly returns unavailable without native storage',
      () async {
    final provider = FutureProvider<LocalStorageStats?>((ref) {
      return web_factory.createLocalStorageMeasurement(ref)();
    });
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(await container.read(provider.future), isNull);
  });

  test('shared orphan scan stays protected and invalidation creates a new read',
      () async {
    final h = _Harness();
    final one = h.container.listen(orphanMediaScanProvider, (_, __) {});
    final two = h.container.listen(orphanMediaScanProvider, (_, __) {});
    addTearDown(one.close);
    addTearDown(two.close);
    final first = h.container.read(orphanMediaScanProvider.future);
    expect(h.container.read(orphanMediaScanProvider.future), same(first));
    final result = await first;
    expect(result.available, isFalse);
    expect(result.files, isEmpty);
    expect(result.reason, isNotEmpty);
    h.container.invalidate(orphanMediaScanProvider);
    final next = h.container.read(orphanMediaScanProvider.future);
    expect(next, isNot(same(first)));
    expect((await next).available, isFalse);
    expect(h.requests, isEmpty);
  });

  test('autoDispose makes reopening refetch instead of retaining old snapshots',
      () async {
    final h = _Harness();
    final cloud = h.container.listen(accountStorageStatsProvider, (_, __) {});
    final local = h.container.listen(localStorageStatsProvider, (_, __) {});
    await h.container.read(accountStorageStatsProvider.future);
    await h.container.read(localStorageStatsProvider.future);
    cloud.close();
    local.close();
    await h.container.pump();
    h.listen();
    await h.container.read(accountStorageStatsProvider.future);
    await h.container.read(localStorageStatsProvider.future);
    expect(h.requests, hasLength(2));
    expect(h.measurements, 2);
  });

  test('admin storage reads beyond 100 accounts and keeps ID pairing',
      () async {
    final h = _Harness();
    h.reply = (request) async {
      if (request.url.path.endsWith('/auth/members')) {
        return _json(List.generate(205, (i) => {'id': 'member-$i'}));
      }
      final page = int.parse(request.url.queryParameters['page']!);
      return _json(_page(page, total: 205));
    };
    final result = await h.members();
    expect(result.error, isNull);
    expect(result.members, hasLength(205));
    expect(result.storageByUser, hasLength(205));
    expect(result.storageByUser['member-204']!.totalBytes, 204);
    expect(
        h.requests
            .where((r) => r.url.path.endsWith('/accounts'))
            .map((r) => r.url.queryParameters['page']),
        ['1', '2', '3']);
  });

  for (final fault in [
    'duplicate',
    'empty',
    'total change',
    'wrong page',
    'limit'
  ]) {
    test('admin rejects $fault pagination without publishing a partial map',
        () async {
      final h = _Harness();
      h.reply = (request) async {
        if (request.url.path.endsWith('/auth/members')) return _json([]);
        final page = int.parse(request.url.queryParameters['page']!);
        if (fault == 'limit') return _json(_page(page, total: 10001));
        if (page == 1) return _json(_page(1, total: 205));
        final body = _page(page, total: fault == 'total change' ? 206 : 205);
        if (fault == 'duplicate') body['items'] = _page(1, total: 205)['items'];
        if (fault == 'empty') body['items'] = [];
        if (fault == 'wrong page') body['page'] = 1;
        return _json(body);
      };
      final result = await h.members();
      expect(result.error, isNotNull);
      expect(result.storageByUser, isEmpty);
      expect(h.requests.length, lessThanOrEqualTo(3));
    });
  }

  for (final failure in [false, true]) {
    test(
        'admin ignores delayed page ${failure ? 'error' : 'data'} after switch',
        () async {
      final h = _Harness();
      final started = Completer<void>();
      final delayed = Completer<http.Response>();
      h.reply = (request) async {
        if (request.url.path.endsWith('/auth/members')) return _json([]);
        if (request.headers['Authorization'] == 'Bearer token-b') {
          return _json(_page(1, total: 1));
        }
        if (request.url.queryParameters['page'] == '2') {
          started.complete();
          return delayed.future;
        }
        return _json(_page(1, total: 205));
      };
      final old = h.members();
      await started.future;
      h.session.replace(_session('user-b', 'token-b', 2));
      final current = await h.members();
      if (failure) {
        delayed.completeError(http.ClientException('late admin page'));
      } else {
        delayed.complete(_json(_page(2, total: 205)));
      }
      await old;
      await _drain();
      expect(h.container.read(memberManagementProvider), same(current));
      expect(current.error, isNull);
      expect(current.storageByUser, hasLength(1));
      expect(h.requests.where((r) => r.url.queryParameters['page'] == '3'),
          isEmpty);
    });
  }

  test('older same-session admin refresh cannot overwrite a newer refresh',
      () async {
    final h = _Harness();
    final started = Completer<void>();
    final delayed = Completer<http.Response>();
    var calls = 0;
    h.reply = (request) async {
      if (request.url.path.endsWith('/auth/members')) return _json([]);
      if (++calls == 1) {
        started.complete();
        return delayed.future;
      }
      return _json(_page(1, total: 2));
    };
    final initial = h.members();
    await started.future;
    await h.container.read(memberManagementProvider.notifier).refresh();
    final current = h.container.read(memberManagementProvider);
    delayed.complete(_json(_page(1, total: 1)));
    await initial;
    await _drain();
    expect(h.container.read(memberManagementProvider), same(current));
    expect(current.storageByUser, hasLength(2));
  });
}

SessionState _session(String user, String token, int revision) => SessionState(
      mode: SessionMode.real,
      token: token,
      loading: false,
      accountUserId: user,
      accountBackend: _backend,
      authRevision: revision,
    );

class _TestSession extends SessionNotifier {
  _TestSession() : super(backendUrl: _backend) {
    state = _session('user-a', 'token-a', 1);
  }

  @override
  Future<void> load() async {}

  void replace(SessionState next) => state = next;
}

class _Harness {
  _Harness() {
    transport = MockClient((request) {
      requests.add(request);
      return reply(request);
    });
    container = ProviderContainer(overrides: [
      sessionProvider.overrideWith((ref) => session),
      apiBaseUrlProvider.overrideWithValue(_backend),
      accountApiClientProvider.overrideWith((ref) {
        final token = ref.watch(sessionProvider.select((s) => s.token));
        return ApiClient(
            baseUrl: _backend,
            httpClient: transport,
            tokenProvider: () async => token);
      }),
      localStorageMeasurementProvider.overrideWith((ref) {
        final namespace = ref.watch(accountStorageScopeProvider).namespace;
        final token = ref.watch(sessionProvider).token!;
        return () {
          measurements++;
          return measure(namespace, token);
        };
      }),
      syncChangeStoreProvider.overrideWith((ref) =>
          SyncChangeStore.scoped(ref.watch(accountStorageScopeProvider))),
    ]);
    addTearDown(() {
      for (final close in subscriptions) {
        close();
      }
      container.dispose();
      transport.close();
    });
  }

  final session = _TestSession();
  final requests = <http.Request>[];
  final subscriptions = <void Function()>[];
  late final MockClient transport;
  late final ProviderContainer container;
  int measurements = 0;
  Future<http.Response> Function(http.Request) reply =
      (_) async => _json(_stats('user-a'));
  Future<LocalStorageStats?> Function(String, String) measure =
      (namespace, _) async => _local(namespace);

  void listen() {
    subscriptions
        .add(container.listen(accountStorageStatsProvider, (_, __) {}).close);
    subscriptions
        .add(container.listen(localStorageStatsProvider, (_, __) {}).close);
  }

  Future<MemberManagementState> members() {
    final done = Completer<MemberManagementState>();
    final subscription = container.listen(memberManagementProvider, (_, next) {
      if (!next.loading && !done.isCompleted) done.complete(next);
    }, fireImmediately: true);
    return done.future.whenComplete(subscription.close);
  }
}

Map<String, dynamic> _stats(String? user, {int bytes = 100}) => {
      'schema_version': 2,
      'user_id': user,
      'structured_bytes': bytes,
      'media_bytes': 0,
      'total_bytes': bytes,
      'media_file_count': 0,
      'pending_upload_bytes': 0,
      'unassigned_media_bytes': 0,
      'measurement_complete': true,
    };

LocalStorageStats _local(String namespace, {int bytes = 10}) =>
    LocalStorageStats(
      namespace: namespace,
      structuredBytes: bytes,
      indexedMediaBytes: 0,
      unindexedMediaBytes: 0,
      pendingMediaBytes: 0,
      fileCount: 0,
      unindexedFileCount: 0,
      missingFileCount: 0,
      unsafeEntryCount: 0,
      changedFileCount: 0,
      petMediaBytes: const {},
      measuredAt: DateTime.utc(2026, 11, 6),
    );

Map<String, dynamic> _page(int page, {required int total}) {
  final start = (page - 1) * 100;
  final count = total - start > 100 ? 100 : total - start;
  return {
    'page': page,
    'page_size': 100,
    'total': total,
    'items': List.generate(
        count,
        (i) => {
              'user_id': 'member-${start + i}',
              'total_bytes': start + i,
            }),
  };
}

http.Response _json(Object body) => http.Response(jsonEncode(body), 200);

Future<void> _drain() async {
  await Future<void>.delayed(Duration.zero);
  await Future<void>.delayed(Duration.zero);
}
