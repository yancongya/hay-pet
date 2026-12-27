import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/providers/cloud_account_provider.dart';
import 'package:haypet_mobile/providers/session_providers.dart';
import 'package:haypet_mobile/services/server_capabilities.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const payload = <String, Object?>{
  'schema_version': 1,
  'server_build_version': '2.1.0-rc.1+24',
  'api_majors': [1],
  'settings_protocol_versions': [1, 2],
  'builtin_catalog_revision': 2,
  'minimum_client_version': null,
  'recommended_client_version': null,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
      'reads explicit server capabilities and leaves unpublished minimum unknown',
      () {
    final server = ServerCapabilities.fromJson(payload);
    expect(server.serverBuildVersion, '2.1.0-rc.1+24');
    expect(server.speaksApiV1, isTrue);
    expect(server.builtinCatalogRevision, 2);
    expect(server.minimumClientVersion, isNull);
    expect(
        ServerCapabilities.fromJson({
          ...payload,
          'api_majors': [2]
        }).speaksApiV1,
        isFalse);
  });

  test('rejects malformed or untrusted protocol data', () {
    for (final response in [
      {...payload, 'schema_version': 2},
      {
        ...payload,
        'api_majors': ['1']
      },
      {...payload, 'server_build_version': 'https://foreign.invalid'},
      {...payload, 'builtin_catalog_revision': -1},
    ]) {
      expect(
          () => ServerCapabilities.fromJson(response), throwsFormatException);
    }
  });

  for (final authenticated in [false, true]) {
    test(
        'legacy capability route remains optional; authenticated=$authenticated',
        () async {
      SharedPreferences.setMockInitialValues(
          authenticated ? {'access_token': 'token-a'} : {});
      var calls = 0;
      final container = ProviderContainer(overrides: [
        apiBaseUrlProvider.overrideWithValue('http://test.local/api/v1'),
        accountApiClientProvider.overrideWith((ref) {
          final token =
              ref.watch(sessionProvider.select((session) => session.token));
          final client = MockClient((request) async {
            if (request.url.path.endsWith('/auth/me')) {
              return http.Response(jsonEncode({'id': 'account-a'}), 200);
            }
            calls++;
            expect(request.url.path, '/api/v1/capabilities');
            return http.Response('{"detail":"Not Found"}', 404);
          });
          ref.onDispose(client.close);
          return ApiClient(
              baseUrl: 'http://test.local/api/v1',
              tokenProvider: () async => token,
              httpClient: client);
        }),
      ]);
      addTearDown(container.dispose);
      await container.read(sessionProvider.notifier).load();
      final account = container.listen(cloudAccountProvider, (_, __) {});
      addTearDown(account.close);
      if (authenticated) {
        await container.read(cloudAccountProvider.notifier).verify();
        expect(container.read(cloudAccountProvider).isConnected, isTrue);
      }
      final watch = container.listen(serverCapabilitiesProvider, (_, __) {});
      addTearDown(watch.close);
      expect(await container.read(serverCapabilitiesProvider.future), isNull);
      expect(calls, authenticated ? 1 : 0);
      if (authenticated) {
        expect(container.read(cloudAccountProvider).isConnected, isTrue);
      }
    });
  }
}
