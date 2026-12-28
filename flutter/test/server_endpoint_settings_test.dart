import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/providers/account_storage_providers.dart';
import 'package:haypet_mobile/providers/server_endpoints_provider.dart';
import 'package:haypet_mobile/providers/session_providers.dart';
import 'package:haypet_mobile/screens/settings/server_endpoint_screen.dart';
import 'package:haypet_mobile/services/server_endpoint_store.dart';
import 'package:haypet_mobile/services/session_credential_store.dart';

const a = 'https://pet-a.example.test/api/v1';
const b = 'https://pet-b.example.test/api/v1';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
      'server root canonicalization and credential-bearing/malformed URLs rejected',
      () {
    expect(normalizeServerEndpoint(' HTTPS://PET-A.EXAMPLE.TEST/ '), a);
    expect(normalizeServerEndpoint('$a/'), a);
    for (final url in [
      'ftp://pet-a.example.test',
      'https://user:pass@pet-a.example.test',
      '$a?token=secret',
      '$a#fragment',
      'https://pet-a.example.test/api/other',
      'https://pet-a.example.test/../api/v1',
      'https://pet-a.example.test:99999',
      'http://pet-a.example.test',
      'http://192.168.1.5:8080',
    ]) {
      expect(() => normalizeServerEndpoint(url), throwsFormatException,
          reason: url);
    }
    expect(
        normalizeServerEndpoint('http://192.168.1.5:8080',
            allowLocalHttp: true),
        'http://192.168.1.5:8080/api/v1');
    expect(
        () => normalizeServerEndpoint('http://public.example.test',
            allowLocalHttp: true),
        throwsFormatException);
  });

  test('multiple saved server addresses persist and removing one is local only',
      () async {
    SharedPreferences.setMockInitialValues({});
    const store = ServerEndpointStore();
    final selection =
        const ServerEndpointSettings().select(a).select(b).select(a);
    expect(selection.saved, [a, b]);
    expect(selection.active, a);
    await store.save(selection);
    final restored = await store.load();
    expect(restored.saved, [a, b]);
    expect(restored.active, a);
    await store.save(restored.remove(b));
    expect((await store.load()).active, a);
    expect((await store.load()).saved, [a]);
    await store.save(restored.select(null));
    final offline = await store.load();
    expect(offline.active, isNull);
    expect(offline.saved, [a, b]);
  });

  test('corrupt saved server and unbound legacy token fail closed', () async {
    SharedPreferences.setMockInitialValues({
      serverEndpointPreferenceKey: jsonEncode({
        'saved': ['https://u:p@other.example.test'],
        'active': 'https://u:p@other.example.test',
      }),
      'access_token': 'legacy-token',
    });
    expect((await const ServerEndpointStore().load()).active, isNull);
    expect((await SessionCredentialStore().read(a)).token, isNull);
  });

  test(
      'switch A to B preserves visitor storage and rejects old login; same user id has distinct scopes',
      () async {
    SharedPreferences.setMockInitialValues({});
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await container.read(sessionProvider.notifier).load();
    final visitor = container.read(accountStorageScopeProvider).namespace;
    expect(
        await container.read(serverEndpointActionsProvider).select(a), isTrue);
    await container.read(sessionProvider.notifier).load();
    expect(container.read(accountStorageScopeProvider).namespace, visitor);
    final first = container.read(sessionProvider.notifier);
    expect(
        await first.setToken('same-token', verifiedUserId: 'same-id'), isTrue);
    final original = first.state;
    final scopeA = container.read(accountStorageScopeProvider);
    expect(scopeA.isAccount, isTrue);
    expect(scopeA.backendUrl, a);

    expect(
        await container.read(serverEndpointActionsProvider).select(b), isTrue);
    await container.read(sessionProvider.notifier).load();
    expect(container.read(sessionProvider).token, isNull);
    expect(container.read(accountApiClientProvider).baseUrl, b);
    expect(await container.read(accountApiClientProvider).hasToken(), isFalse);
    expect(container.read(accountStorageScopeProvider).namespace, visitor);
    expect(
        await container
            .read(sessionProvider.notifier)
            .setToken('late-a-token', expectedSession: original),
        isFalse);

    expect(
        await container
            .read(sessionProvider.notifier)
            .setToken('same-token', verifiedUserId: 'same-id'),
        isTrue);
    final scopeB = container.read(accountStorageScopeProvider);
    expect(scopeB.backendUrl, b);
    expect(scopeB.namespace, isNot(scopeA.namespace));
    expect((await SessionCredentialStore().read(a)).token, isNull);
    expect((await SessionCredentialStore().read(b)).token, 'same-token');
    final restored = await const ServerEndpointStore().load();
    expect(restored.active, b);
    expect(restored.saved, [b, a]);
    final restarted = ProviderContainer(overrides: [
      initialServerEndpointsProvider.overrideWithValue(restored),
    ]);
    addTearDown(restarted.dispose);
    await restarted.read(sessionProvider.notifier).load();
    expect(restarted.read(sessionProvider).token, 'same-token');
    expect(restarted.read(accountStorageScopeProvider).namespace,
        scopeB.namespace);

    expect(
        await container.read(serverEndpointActionsProvider).select(a), isTrue);
    await container.read(sessionProvider.notifier).load();
    expect(container.read(sessionProvider).token, isNull);
    expect(
        await container
            .read(sessionProvider.notifier)
            .setToken('new-token', verifiedUserId: 'same-id'),
        isTrue);
    expect(container.read(accountStorageScopeProvider).namespace,
        scopeA.namespace);
  });

  test(
      'API default token cannot cross backend; no credential redirect followed',
      () async {
    SharedPreferences.setMockInitialValues({});
    await SessionCredentialStore().write(
        a, const SessionCredential(token: 'token-a'),
        isCurrent: () => true);
    final client = MockClient((request) async {
      expect(request.url.toString(), '$b/auth/me');
      expect(
          request.headers.keys.any((k) => k.toLowerCase() == 'authorization'),
          isFalse);
      expect(request.followRedirects, isFalse);
      return http.Response('', 302,
          headers: {'location': 'https://evil.example.test'});
    });
    addTearDown(client.close);
    final api = ApiClient(baseUrl: b, httpClient: client);
    await expectLater(api.get('/auth/me'), throwsA(isA<ApiException>()));
  });

  test('server probe sends no credential, never follows redirect and checks v1',
      () async {
    final client = MockClient((request) async {
      expect(request.url.toString(), '$a/capabilities');
      expect(
          request.headers.keys.any((k) => k.toLowerCase() == 'authorization'),
          isFalse);
      expect(request.followRedirects, isFalse);
      return http.Response(
          jsonEncode({
            'schema_version': 1,
            'api_majors': [1],
            'settings_protocol_versions': [1, 2],
            'builtin_catalog_revision': 2,
          }),
          200);
    });
    addTearDown(client.close);
    expect(await checkServerEndpoint(a, client: client), contains('连接成功'));
    final legacy = MockClient((_) async => http.Response('', 404));
    addTearDown(legacy.close);
    expect(await checkServerEndpoint(a, client: legacy), contains('兼容性未知'));
    final redirect = MockClient(
        (_) async => http.Response('', 302, headers: {'location': b}));
    addTearDown(redirect.close);
    expect(
        await checkServerEndpoint(a, client: redirect), contains('HTTP 302'));
  });

  testWidgets('server settings saves two profiles and switches from the list',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.binding.setSurfaceSize(const Size(375, 812));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(home: ServerEndpointScreen()),
    ));
    await tester.pumpAndSettle();
    final field = find.byKey(const ValueKey('server-address-input'));
    final save = find.byKey(const ValueKey('server-address-save'));
    await tester.enterText(field, 'https://pet-a.example.test');
    await tester.ensureVisible(save);
    await tester.tap(save);
    for (var i = 0;
        i < 30 && container.read(serverEndpointsProvider).active != a;
        i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
    expect(container.read(serverEndpointsProvider).active, a);
    await tester.enterText(field, b);
    await tester.ensureVisible(save);
    await tester.tap(save);
    for (var i = 0;
        i < 30 && container.read(serverEndpointsProvider).active != b;
        i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
    expect(container.read(serverEndpointsProvider).saved, [b, a]);
    await tester.ensureVisible(find.text(a));
    await tester.tap(find.text(a));
    for (var i = 0;
        i < 30 && container.read(serverEndpointsProvider).active != a;
        i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
    expect(container.read(serverEndpointsProvider).active, a);
    expect(tester.takeException(), isNull);
  });
}
