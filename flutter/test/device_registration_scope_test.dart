import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/services/account_storage_scope.dart';
import 'package:haypet_mobile/services/app_build_info.dart';
import 'package:haypet_mobile/services/device_registration_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

const _backend = 'https://first.example/api/v1';
const _otherBackend = 'https://second.example/api/v1';
const _legacyKey = 'current_device_id';

AccountStorageScope _account(String userId, [String backend = _backend]) =>
    AccountStorageScope.account(backendUrl: backend, userId: userId);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({_legacyKey: 'legacy'}));

  test(
      'register and heartbeat report installed version, unknown leaves field absent',
      () async {
    final calls = <http.Request>[];
    final scope = _account('a');
    Future<http.Response> reply(http.Request request) async {
      calls.add(request);
      return http.Response('{"id":"same-device"}', 200);
    }

    final service = _service(scope, reply,
        buildInfo: () async =>
            const AppBuildInfo(version: '2.0.0', buildNumber: '1'));
    expect(await service.ensureRegistered(), 'same-device');
    expect(jsonDecode(calls.single.body)['app_version'], '2.0.0+1');
    final upgraded = _service(scope, reply,
        buildInfo: () async =>
            const AppBuildInfo(version: '2.0.1', buildNumber: '2'));
    expect(await upgraded.heartbeat(), isTrue);
    expect(calls.last.url.path, endsWith('/same-device/heartbeat'));
    expect(jsonDecode(calls.last.body)['app_version'], '2.0.1+2');
    final unknown =
        _service(scope, reply, buildInfo: () async => const AppBuildInfo());
    expect(await unknown.heartbeat(), isTrue);
    expect(calls.last.body, isEmpty);
    expect(await unknown.getCurrentDeviceId(), 'same-device');
  });
  test(
      'late version lookup cannot register the old account after session switch',
      () async {
    final info = Completer<AppBuildInfo>();
    final started = Completer<void>();
    var active = true;
    var requests = 0;
    final service = _service(
        _account('a'),
        (_) async {
          requests++;
          return http.Response('{"id":"old"}', 200);
        },
        current: () => active,
        buildInfo: () {
          started.complete();
          return info.future;
        });
    final pending = service.ensureRegistered();
    final rejected = expectLater(pending, throwsStateError);
    await started.future;
    active = false;
    info.complete(const AppBuildInfo(version: '2.1.0', buildNumber: '2'));
    await rejected;
    expect(requests, 0);
  });

  test('A/B and backend IDs are isolated; refreshed token reuses account ID',
      () async {
    final requests = <http.Request>[];
    Future<http.Response> reply(http.Request request) async {
      requests.add(request);
      return http.Response(
          jsonEncode({'device_id': 'device-${requests.length}'}), 200);
    }

    final a = _account('a');
    final b = _account('b');
    final other = _account('a', _otherBackend);
    expect(await _service(a, reply).ensureRegistered(), 'device-1');
    expect(await _service(b, reply, token: 'token-b').ensureRegistered(),
        'device-2');
    expect(
        await _service(_account('a'), reply, token: 'refreshed-a')
            .ensureRegistered(),
        'device-1');
    expect(
        await _service(other, reply, backend: _otherBackend).ensureRegistered(),
        'device-3');
    expect(requests, hasLength(3));
    expect(requests.last.url.host, 'second.example');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(a.preferenceKey('device_id')), 'device-1');
    expect(prefs.getString(b.preferenceKey('device_id')), 'device-2');
    expect(prefs.getString(other.preferenceKey('device_id')), 'device-3');
    expect(prefs.getString(_legacyKey), 'legacy');
  });

  for (final scope in [
    AccountStorageScope.visitor(backendUrl: _backend),
    AccountStorageScope.unverified(backendUrl: _backend),
  ]) {
    test('non-account ${scope.isUsable} cannot register or heartbeat',
        () async {
      var requests = 0;
      final service = _service(scope, (_) async {
        requests++;
        return http.Response('{}', 200);
      });
      await expectLater(service.ensureRegistered(), throwsStateError);
      await expectLater(service.registerCurrentDevice(), throwsStateError);
      await expectLater(
          service.heartbeat(deviceId: 'foreign'), throwsStateError);
      expect(requests, 0);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getKeys(), {_legacyKey});
    });
  }

  test('same-scope concurrent ensure/register shares one registration',
      () async {
    final started = Completer<void>();
    final response = Completer<http.Response>();
    var requests = 0;
    Future<http.Response> reply(http.Request request) {
      requests++;
      started.complete();
      return response.future;
    }

    final first = _service(_account('a'), reply).ensureRegistered();
    await started.future;
    final second = _service(_account('a'), reply).registerCurrentDevice();
    final third = _service(_account('a'), reply).ensureRegistered();
    response.complete(http.Response('{"device_id":"shared"}', 200));
    expect(await Future.wait([first, second, third]),
        ['shared', 'shared', 'shared']);
    expect(requests, 1);
  });

  test(
      'waiting stale registration sends no request; gate recovers after failure',
      () async {
    final started = Completer<void>();
    final response = Completer<http.Response>();
    var requests = 0;
    var current = true;
    Future<http.Response> reply(http.Request request) {
      requests++;
      if (requests == 1) {
        started.complete();
        return response.future;
      }
      return Future.value(http.Response('{"id":"next"}', 200));
    }

    final first = _service(_account('a'), reply).ensureRegistered();
    final firstRejected = expectLater(first, throwsA(isA<ApiException>()));
    await started.future;
    final waiting = _service(_account('a'), reply, current: () => current)
        .ensureRegistered();
    final waitingRejected = expectLater(waiting, throwsStateError);
    current = false;
    response.complete(http.Response('{}', 403));
    await firstRejected;
    await waitingRejected;
    expect(requests, 1);
    expect(await _service(_account('a'), reply).ensureRegistered(), 'next');
    expect(requests, 2);
  });

  for (final failure in ['success', '403', 'transport']) {
    test(
        'late $failure cannot write after switch; another scope is not blocked',
        () async {
      final started = Completer<void>();
      final response = Completer<http.Response>();
      var active = true;
      final a = _account('a');
      final b = _account('b');
      final pending = _service(a, (_) {
        started.complete();
        return response.future;
      }, current: () => active).ensureRegistered();
      final rejected = expectLater(pending, throwsStateError);
      await started.future;
      active = false;
      expect(
          await _service(
                  b, (_) async => http.Response('{"id":"device-b"}', 200))
              .ensureRegistered()
              .timeout(const Duration(seconds: 3)),
          'device-b');
      if (failure == 'transport') {
        response.completeError(http.ClientException('closed'));
      } else {
        response.complete(
            http.Response('{"id":"old-a"}', failure == '403' ? 403 : 200));
      }
      await rejected;
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(a.preferenceKey('device_id')), isNull);
      expect(prefs.getString(b.preferenceKey('device_id')), 'device-b');
      expect(prefs.getString(_legacyKey), 'legacy');
    });
  }

  for (final previous in <String?>[null, 'previous-a']) {
    test(
        'stale preference write restores previous=$previous only in captured scope',
        () async {
      final a = _account('a');
      final b = _account('b');
      final backend = _Preferences({
        'flutter.$_legacyKey': 'legacy',
        if (previous != null)
          'flutter.${a.preferenceKey('device_id')}': previous,
      });
      SharedPreferencesStorePlatform.instance = backend;
      final started = Completer<void>();
      final release = Completer<void>();
      var blocked = false;
      var current = true;
      backend.onWrite = (key) async {
        if (!blocked && key == 'flutter.${a.preferenceKey('device_id')}') {
          blocked = true;
          started.complete();
          await release.future;
        }
        return true;
      };
      final service = _service(
          a,
          (request) async => request.url.path.endsWith('/heartbeat')
              ? http.Response('{}', 404)
              : http.Response('{"id":"replacement-a"}', 200),
          current: () => current);
      final Future<Object?> pending = previous == null
          ? service.ensureRegistered()
          : service.heartbeat(deviceId: previous);
      final rejected = expectLater(pending, throwsStateError);
      await started.future;
      current = false;
      expect(
          await _service(
                  b, (_) async => http.Response('{"id":"device-b"}', 200))
              .ensureRegistered()
              .timeout(const Duration(seconds: 3)),
          'device-b');
      release.complete();
      await rejected;
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(a.preferenceKey('device_id')), previous);
      expect(prefs.getString(b.preferenceKey('device_id')), 'device-b');
      expect(prefs.getString(_legacyKey), 'legacy');
      expect(
          (await backend.getAll())['flutter.${a.preferenceKey('device_id')}'],
          previous);
    });
  }

  for (final failure in ['false', 'throw']) {
    test('preference $failure is propagated and device ID is rolled back',
        () async {
      final a = _account('a');
      final backend = _Preferences({'flutter.$_legacyKey': 'legacy'});
      SharedPreferencesStorePlatform.instance = backend;
      backend.onWrite = (_) async {
        if (failure == 'throw') throw StateError('platform write failed');
        return false;
      };
      final service =
          _service(a, (_) async => http.Response('{"id":"a"}', 200));
      await expectLater(service.ensureRegistered(), throwsStateError);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(a.preferenceKey('device_id')), isNull);
      expect(prefs.getString(_legacyKey), 'legacy');
    });
  }

  for (final operation in ['register', 'heartbeat']) {
    test('$operation 403 propagates without fallback registration', () async {
      var requests = 0;
      final service = _service(_account('a'), (_) async {
        requests++;
        return http.Response('{"detail":"forbidden"}', 403);
      });
      await expectLater(
          operation == 'register'
              ? service.ensureRegistered()
              : service.heartbeat(deviceId: 'existing'),
          throwsA(
              isA<ApiException>().having((e) => e.statusCode, 'status', 403)));
      expect(requests, 1);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getKeys(), {_legacyKey});
    });
  }

  test('concurrent heartbeat 404s replace the device only once', () async {
    final scope = _account('a');
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(scope.preferenceKey('device_id'), 'missing');
    final bothStarted = Completer<void>();
    final missing = Completer<http.Response>();
    var oldHeartbeats = 0;
    var registrations = 0;
    Future<http.Response> reply(http.Request request) {
      if (request.url.path.endsWith('/missing/heartbeat')) {
        if (++oldHeartbeats == 2) bothStarted.complete();
        return missing.future;
      }
      if (request.url.path.endsWith('/devices')) {
        registrations++;
        return Future.value(http.Response('{"id":"replacement"}', 200));
      }
      return Future.value(http.Response('{}', 200));
    }

    final one = _service(scope, reply).heartbeat(deviceId: 'missing');
    final two = _service(_account('a'), reply).heartbeat(deviceId: 'missing');
    await bothStarted.future;
    missing.complete(http.Response('{}', 404));
    expect(await Future.wait([one, two]), [true, true]);
    expect(registrations, 1);
    expect(prefs.getString(scope.preferenceKey('device_id')), 'replacement');
  });

  for (final payload in ['[]', '{}', '{"id":""}', 'not-json']) {
    test('invalid registration $payload does not persist an ID', () async {
      final service =
          _service(_account('a'), (_) async => http.Response(payload, 200));
      await expectLater(service.ensureRegistered(), throwsFormatException);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getKeys(), {_legacyKey});
    });
  }

  test('scope cannot register or heartbeat through a different backend',
      () async {
    final service = _service(
      _account('a'),
      (_) async => fail('Mismatched backend must not receive requests'),
      backend: 'https://other.test/api/v1',
    );
    await expectLater(service.ensureRegistered(), throwsStateError);
    await expectLater(
        service.heartbeat(deviceId: 'device-a'), throwsStateError);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys(), {_legacyKey});
  });
}

DeviceRegistrationService _service(AccountStorageScope scope,
        Future<http.Response> Function(http.Request) reply,
        {String token = 'token-a',
        String backend = _backend,
        bool Function()? current,
        Future<AppBuildInfo> Function()? buildInfo}) =>
    DeviceRegistrationService(
      scope: scope,
      apiClient: ApiClient(
          baseUrl: backend,
          httpClient: MockClient(reply),
          tokenProvider: () async => token),
      isCurrentSession: current,
      loadBuildInfo: buildInfo ?? (() async => const AppBuildInfo()),
    );

class _Preferences extends InMemorySharedPreferencesStore {
  _Preferences(super.data) : super.withData();
  Future<bool> Function(String)? onWrite;

  @override
  Future<bool> setValue(String valueType, String key, Object value) async {
    await super.setValue(valueType, key, value);
    return await onWrite?.call(key) ?? true;
  }
}
