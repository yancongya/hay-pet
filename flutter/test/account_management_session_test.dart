import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/providers/account_management_provider.dart';
import 'package:haypet_mobile/providers/account_storage_providers.dart';
import 'package:haypet_mobile/providers/session_providers.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _backend = 'https://accounts.example/api/v1';
const _draft = MemberDraft(
    username: 'New',
    email: 'new@example.test',
    password: 'test-only-password',
    isAdmin: false);
const _member = ManagedMember(
    id: 'member-token-a',
    username: 'A',
    email: 'a@example.test',
    isAdmin: false,
    isEnabled: true,
    createdAt: null);

void main() {
  late _Harness h;
  setUp(() async {
    SharedPreferences.setMockInitialValues({'current_device_id': 'legacy'});
    h = _Harness();
    await h.login('token-a', 'user-a');
  });
  tearDown(() => h.close());

  test(
      'device provider captures client and reuses scoped ID after token refresh',
      () async {
    final first = await h.devices();
    final oldNotifier = h.container.read(deviceManagementProvider.notifier);
    final scope = h.container.read(accountStorageScopeProvider);
    expect(first.currentDeviceId, 'device-token-a');
    await h.login('token-a2', 'user-a');
    final refreshed = await h.devices();
    expect(refreshed.currentDeviceId, first.currentDeviceId);
    expect(refreshed.devices.single.name, 'token-a2');
    expect(h.container.read(deviceManagementProvider.notifier),
        isNot(same(oldNotifier)));
    expect(
        h.requests.where(
            (r) => r.method == 'POST' && r.url.path.endsWith('/devices')),
        hasLength(1));
    expect(h.requests.last.headers['Authorization'], 'Bearer token-a2');
    expect(await oldNotifier.revoke('old'), isFalse);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(scope.preferenceKey('device_id')), 'device-token-a');
    expect(prefs.getString('current_device_id'), 'legacy');
  });

  test(
      'verified identity update rebuilds device provider without auth revision change',
      () async {
    await h.container.read(sessionProvider.notifier).setToken('legacy-token');
    final empty = await h.devices();
    final oldNotifier = h.container.read(deviceManagementProvider.notifier);
    final before = h.container.read(sessionProvider);
    expect(empty.devices, isEmpty);
    expect(h.requests, isEmpty);
    expect(
        await h.container.read(sessionProvider.notifier).bindVerifiedAccount(
            'verified-user',
            expectedSession: before,
            backendUrl: _backend),
        isTrue);
    final verified = await h.devices();
    expect(h.container.read(sessionProvider).authRevision, before.authRevision);
    expect(h.container.read(deviceManagementProvider.notifier),
        isNot(same(oldNotifier)));
    expect(verified.currentDeviceId, 'device-legacy-token');
    expect(await oldNotifier.heartbeatCurrentDevice(), isFalse);
  });

  for (final kind in ['device', 'member']) {
    final operations = kind == 'device'
        ? ['refresh', 'heartbeat', 'revoke']
        : ['refresh', 'create', 'role', 'enabled', 'delete'];
    for (final operation in operations) {
      for (final outcome in ['success', '403', 'transport']) {
        test('$kind $operation ignores delayed $outcome after A/B switch',
            () async {
          await h.ready(kind);
          final old = kind == 'device'
              ? h.container.read(deviceManagementProvider.notifier)
              : h.container.read(memberManagementProvider.notifier);
          final started = Completer<void>();
          final response = Completer<http.Response>();
          h.reply = (request) {
            if (request.headers['Authorization'] == 'Bearer token-a' &&
                _matches(request, kind, operation)) {
              started.complete();
              return response.future;
            }
            return h.defaultReply(request);
          };
          final pending = _operate(old, operation);
          await started.future;
          await h.login('token-b', 'user-b');
          await h.ready(kind);
          final replacement = h.snapshot(kind);
          if (outcome == 'transport') {
            response.completeError(http.ClientException('old request closed'));
          } else if (outcome == '403') {
            response.complete(http.Response('{"detail":"old denied"}', 403));
          } else {
            final oldRequest = h.requests.firstWhere((r) =>
                r.headers['Authorization'] == 'Bearer token-a' &&
                _matches(r, kind, operation));
            response.complete(await h.defaultReply(oldRequest));
          }
          expect(await pending, operation == 'refresh' ? isNull : isFalse);
          expect(h.snapshot(kind), same(replacement));
          final requestCount = h.requests.length;
          expect(await _operate(old, operation),
              operation == 'refresh' ? isNull : isFalse);
          expect(h.requests, hasLength(requestCount));
          if (kind == 'device') {
            final state = h.container.read(deviceManagementProvider);
            expect(state.currentDeviceId, 'device-token-b');
            expect(state.devices.single.name, 'token-b');
            expect(state.error, isNull);
          } else {
            final state = h.container.read(memberManagementProvider);
            expect(state.members.single.username, 'token-b');
            expect(state.storageByUser.keys, ['user-token-b']);
            expect(state.permissionDenied, isFalse);
            expect(state.error, isNull);
          }
        });
      }

      test('$kind $operation 403 is not reported as success', () async {
        await h.ready(kind);
        final notifier = kind == 'device'
            ? h.container.read(deviceManagementProvider.notifier)
            : h.container.read(memberManagementProvider.notifier);
        h.reply = (request) => _matches(request, kind, operation)
            ? Future.value(http.Response('{"detail":"forbidden"}', 403))
            : h.defaultReply(request);
        expect(await _operate(notifier, operation),
            operation == 'refresh' ? isNull : isFalse);
        if (kind == 'device') {
          expect(h.container.read(deviceManagementProvider).error, isNotNull);
          expect(
              h.container.read(deviceManagementProvider).devices, hasLength(1));
        } else {
          final state = h.container.read(memberManagementProvider);
          expect(state.error, isNotNull);
          expect(state.members, hasLength(1));
          if (operation == 'refresh') expect(state.permissionDenied, isTrue);
        }
      });
    }

    for (final action in ['logout', 'dispose']) {
      test('$kind delayed refresh does not publish after $action', () async {
        await h.ready(kind);
        final old = kind == 'device'
            ? h.container.read(deviceManagementProvider.notifier)
            : h.container.read(memberManagementProvider.notifier);
        final started = Completer<void>();
        final response = Completer<http.Response>();
        h.reply = (request) {
          if (_matches(request, kind, 'refresh')) {
            started.complete();
            return response.future;
          }
          return h.defaultReply(request);
        };
        final pending = _operate(old, 'refresh');
        await started.future;
        if (action == 'logout') {
          await h.container.read(sessionProvider.notifier).logout();
          await h.ready(kind);
        } else {
          h.close();
        }
        response.complete(http.Response('{"detail":"late forbidden"}', 403));
        await pending;
        if (action == 'logout') {
          if (kind == 'device') {
            expect(h.container.read(deviceManagementProvider).devices, isEmpty);
            expect(h.container.read(deviceManagementProvider).error, isNull);
          } else {
            expect(h.container.read(memberManagementProvider).members, isEmpty);
            expect(h.container.read(memberManagementProvider).error, isNull);
          }
        }
      });
    }
  }

  test(
      'device refresh preserves heartbeat 403 and does not fetch a success list',
      () async {
    h.reply = (request) => request.url.path.endsWith('/heartbeat')
        ? Future.value(http.Response('{"detail":"forbidden"}', 403))
        : h.defaultReply(request);
    final state = await h.devices();
    expect(state.error, isNotNull);
    expect(state.lastHeartbeatAt, isNull);
    expect(
        h.requests
            .where((r) => r.method == 'GET' && r.url.path.endsWith('/devices')),
        isEmpty);
  });

  for (final operation in ['create', 'role', 'enabled']) {
    test('member $operation cannot hide a follow-up refresh 403', () async {
      await h.members();
      h.reply = (request) =>
          request.method == 'GET' && request.url.path.endsWith('/auth/members')
              ? Future.value(http.Response('{"detail":"forbidden"}', 403))
              : h.defaultReply(request);
      expect(
          await _operate(
              h.container.read(memberManagementProvider.notifier), operation),
          isFalse);
      expect(
          h.container.read(memberManagementProvider).permissionDenied, isTrue);
      expect(h.container.read(memberManagementProvider).error, isNotNull);
    });
  }
}

bool _matches(http.Request request, String kind, String operation) {
  if (kind == 'device') {
    return switch (operation) {
      'refresh' =>
        request.method == 'GET' && request.url.path.endsWith('/devices'),
      'heartbeat' => request.url.path.endsWith('/heartbeat'),
      _ => request.url.path.endsWith('/revoke'),
    };
  }
  return switch (operation) {
    'refresh' =>
      request.method == 'GET' && request.url.path.endsWith('/auth/members'),
    'create' =>
      request.method == 'POST' && request.url.path.endsWith('/auth/members'),
    'delete' => request.method == 'DELETE',
    _ => request.method == 'PATCH',
  };
}

Future<bool?> _operate(Object notifier, String operation) async {
  if (notifier is DeviceManagementNotifier) {
    switch (operation) {
      case 'refresh':
        await notifier.refresh();
        return null;
      case 'heartbeat':
        return notifier.heartbeatCurrentDevice();
      default:
        return notifier.revoke('device-token-a');
    }
  }
  final member = notifier as MemberManagementNotifier;
  switch (operation) {
    case 'refresh':
      await member.refresh();
      return null;
    case 'create':
      return member.create(_draft);
    case 'role':
      return member.updateRole(_member, true);
    case 'enabled':
      return member.updateEnabled(_member, false);
    default:
      return member.deleteMember(_member);
  }
}

class _Harness {
  _Harness() {
    reply = defaultReply;
    transport = MockClient((request) {
      requests.add(request);
      return reply(request);
    });
    container = ProviderContainer(overrides: [
      apiBaseUrlProvider.overrideWithValue(_backend),
      accountApiClientProvider.overrideWith((ref) {
        final token =
            ref.watch(sessionProvider.select((session) => session.token));
        return ApiClient(
            baseUrl: ref.watch(apiBaseUrlProvider),
            httpClient: transport,
            tokenProvider: () async => token);
      }),
    ]);
  }

  late final ProviderContainer container;
  late final MockClient transport;
  final requests = <http.Request>[];
  late Future<http.Response> Function(http.Request) reply;
  bool disposed = false;

  Future<void> login(String token, String user) async {
    expect(
        await container
            .read(sessionProvider.notifier)
            .setToken(token, verifiedUserId: user),
        isTrue);
  }

  Future<http.Response> defaultReply(http.Request request) async {
    final token = request.headers['Authorization']!.substring('Bearer '.length);
    final path = request.url.path;
    final Object body;
    if (path.endsWith('/devices') && request.method == 'POST') {
      body = {'device_id': 'device-$token'};
    } else if (path.endsWith('/devices') && request.method == 'GET') {
      body = {
        'items': [
          {
            'id': 'device-$token',
            'name': token,
            'platform': 'web',
            'is_online': true
          }
        ],
        'total': 1,
        'online_count': 1
      };
    } else if (path.endsWith('/auth/members') && request.method == 'GET') {
      body = [
        {
          'id': 'member-$token',
          'username': token,
          'email': '$token@example.test',
          'is_admin': true,
          'is_enabled': true
        }
      ];
    } else if (path.endsWith('/admin/storage/accounts')) {
      body = {
        'items': [
          {'user_id': 'user-$token', 'pet_count': 1, 'total_bytes': 42}
        ]
      };
    } else {
      body = <String, dynamic>{};
    }
    return http.Response(jsonEncode(body), 200);
  }

  Future<DeviceManagementState> devices() {
    final settled = Completer<DeviceManagementState>();
    final subscription = container.listen(deviceManagementProvider, (_, next) {
      if (!next.loading && !settled.isCompleted) settled.complete(next);
    }, fireImmediately: true);
    return settled.future.whenComplete(subscription.close);
  }

  Future<MemberManagementState> members() {
    final settled = Completer<MemberManagementState>();
    final subscription = container.listen(memberManagementProvider, (_, next) {
      if (!next.loading && !settled.isCompleted) settled.complete(next);
    }, fireImmediately: true);
    return settled.future.whenComplete(subscription.close);
  }

  Future<void> ready(String kind) async {
    if (kind == 'device') {
      await devices();
    } else {
      await members();
    }
  }

  Object snapshot(String kind) => kind == 'device'
      ? container.read(deviceManagementProvider)
      : container.read(memberManagementProvider);

  void close() {
    if (disposed) return;
    disposed = true;
    container.dispose();
    transport.close();
  }
}
