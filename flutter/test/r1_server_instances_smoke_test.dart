import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/providers/account_storage_providers.dart';
import 'package:haypet_mobile/providers/session_providers.dart';
import 'package:haypet_mobile/screens/settings/server_endpoint_screen.dart';

void main() {
  final a = Platform.environment['HAYPET_R1_SERVER_A'];
  final b = Platform.environment['HAYPET_R1_SERVER_B'];

  test(
      'two real independent Docker servers isolate accounts, records and active client',
      () async {
    SharedPreferences.setMockInitialValues({});
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final httpClient = http.Client();
    addTearDown(httpClient.close);

    final suffix = DateTime.now().microsecondsSinceEpoch.toString();
    final username = 'r1qa$suffix';
    final email = '$username@example.com';
    const password = 'LocalIsolatedQa-Only-123!';

    Future<void> switchTo(String endpoint) async {
      await container.read(sessionProvider.notifier).load();
      expect(
          await container.read(serverEndpointActionsProvider).select(endpoint),
          isTrue);
      await container.read(sessionProvider.notifier).load();
      expect(container.read(sessionProvider).token, isNull);
      expect(container.read(accountApiClientProvider).baseUrl, endpoint);
      expect(
          await container.read(accountApiClientProvider).hasToken(), isFalse);
    }

    Future<void> authenticate(String endpoint, {required bool register}) async {
      final anonymous = ApiClient(
        baseUrl: endpoint,
        httpClient: httpClient,
        tokenProvider: () async => null,
      );
      final result = await anonymous.post(
        register ? '/auth/register' : '/auth/login',
        body: {
          'username': username,
          if (register) 'email': email,
          'password': password,
        },
      ) as Map<String, dynamic>;
      expect(result['access_token'], isA<String>());
      final token = result['access_token'] as String;
      final userId = (result['user'] as Map)['id'] as String;
      expect(
          await container
              .read(sessionProvider.notifier)
              .setToken(token, verifiedUserId: userId),
          isTrue);
      expect(container.read(accountStorageScopeProvider).isAccount, isTrue);
    }

    Future<List<String>> names() async {
      final pets =
          await container.read(accountApiClientProvider).get('/pets') as List;
      return pets.map((value) => (value as Map)['name'] as String).toList();
    }

    expect(await checkServerEndpoint(a!), contains('连接成功'));
    expect(await checkServerEndpoint(b!), contains('连接成功'));
    await switchTo(a);
    await authenticate(a, register: true);
    final scopeA = container.read(accountStorageScopeProvider);
    await container
        .read(accountApiClientProvider)
        .post('/pets', body: {'name': 'QA-A-$suffix'});
    expect(await names(), ['QA-A-$suffix']);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(scopeA.preferenceKey('r1-qa-only'), 'A');

    await switchTo(b);
    await expectLater(container.read(accountApiClientProvider).get('/pets'),
        throwsA(isA<ApiException>()));
    await authenticate(b, register: true);
    final scopeB = container.read(accountStorageScopeProvider);
    expect(scopeB.namespace, isNot(scopeA.namespace));
    expect(prefs.getString(scopeB.preferenceKey('r1-qa-only')), isNull);
    expect(await names(), isEmpty);
    await container
        .read(accountApiClientProvider)
        .post('/pets', body: {'name': 'QA-B-$suffix'});
    expect(await names(), ['QA-B-$suffix']);

    await switchTo(a);
    await authenticate(a, register: false);
    expect(container.read(accountStorageScopeProvider).namespace,
        scopeA.namespace);
    expect(prefs.getString(scopeA.preferenceKey('r1-qa-only')), 'A');
    expect(await names(), ['QA-A-$suffix']);
  },
      skip: a == null || b == null
          ? 'Requires two isolated Docker QA endpoints'
          : false);
}
