import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/providers/media_access_provider.dart';
import 'package:haypet_mobile/providers/session_providers.dart';
import 'package:haypet_mobile/services/media_access_service.dart';
import 'package:haypet_mobile/utils/user_facing_error.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _base = 'https://configured.test:9443/api/v1';
const _path = '/uploads/owner/pet/photo.png';

Matcher _failure(MediaAccessFailure kind) => throwsA(
    isA<MediaAccessException>().having((error) => error.kind, 'kind', kind));

void main() {
  late DateTime now;
  late bool current;
  late List<http.Request> grants;
  late List<http.BaseRequest> downloads;
  late MediaAccessService service;
  late Future<http.Response> Function(http.Request) reply;
  late Future<http.StreamedResponse> Function(http.BaseRequest) download;

  http.Response grant(http.Request request) => http.Response(
      jsonEncode({
        'items': [
          {
            'path': (jsonDecode(request.body)['paths'] as List).single,
            'url':
                '${(jsonDecode(request.body)['paths'] as List).single}?access=grant-${grants.length}',
            'expires_at':
                now.add(const Duration(minutes: 10)).toIso8601String(),
          }
        ]
      }),
      200);

  setUp(() {
    now = DateTime.utc(2026, 11, 5);
    current = true;
    grants = [];
    downloads = [];
    reply = (request) async => grant(request);
    download = (_) async => http.StreamedResponse(Stream.value([1, 2, 3]), 200);
    service = MediaAccessService(
      client: ApiClient(
          baseUrl: _base,
          tokenProvider: () async => 'captured-a',
          httpClient: MockClient((request) {
            grants.add(request);
            return reply(request);
          })),
      isCurrentSession: () => current,
      now: () => now,
      maxDownloadBytes: 4,
      downloadClient: _DownloadClient((request) {
        downloads.add(request);
        return download(request);
      }),
    );
  });
  tearDown(() => service.dispose());

  test('uses configured origin and only sends captured bearer to grant API',
      () async {
    const original = '$_path?download=1';
    expect(await service.readUrl(original),
        'https://configured.test:9443$_path?access=grant-1');
    expect(await service.readBytes(original), [1, 2, 3]);
    expect(original, '$_path?download=1');
    expect(grants.single.url.toString(), '$_base/media/read-urls');
    expect(grants.single.headers['Authorization'], 'Bearer captured-a');
    expect(jsonDecode(grants.single.body), {
      'paths': [_path]
    });
    expect(downloads.single.headers.containsKey('Authorization'), isFalse);
    expect(downloads.single.followRedirects, isFalse);
    expect(downloads.single.maxRedirects, 0);
  });

  test('single-flight cache renews near expiry and on explicit refresh',
      () async {
    final gate = Completer<http.Response>();
    reply = (_) => gate.future;
    final first = service.readUrl(_path);
    final second = service.readUrl(_path);
    await Future<void>.delayed(Duration.zero);
    expect(grants, hasLength(1));
    gate.complete(grant(grants.single));
    expect(await first, await second);
    reply = (request) async => grant(request);
    await service.readUrl(_path);
    expect(grants, hasLength(1));
    now = now.add(const Duration(minutes: 9, seconds: 40));
    expect(await service.readUrl(_path), endsWith('grant-2'));
    expect(await service.readUrl(_path, refresh: true), endsWith('grant-3'));
  });

  test('public assets and unrelated URLs do not acquire grants', () async {
    for (final url in [
      '/defaults/cat.jpg',
      'assets/images/cat.jpg',
      'data:image/png;base64,AA==',
      'https://external.test/photo.png',
      'https://external.test/uploads/image.png',
      'https://configured.test:9443/public.png?source=/uploads/image.png',
      'https://configured.test:9443/public.png#related=/uploads/image.png',
    ]) {
      expect(service.isPrivateMedia(url), isFalse);
      expect(await service.readUrl(url), url);
    }
    expect(grants, isEmpty);
  });

  test('readBytes refuses foreign and ambiguous paths before any IO', () async {
    for (final url in [
      'https://foreign.test$_path',
      '//configured.test:9443$_path',
      'http://configured.test:9443$_path',
      'https://user@configured.test:9443$_path',
      '/uploads/../secret',
      '/uploads/a/../../secret',
      '/uploads/%2e%2e/file',
      '/uploads/a//b',
      '/uploads/a\\b',
      ' /uploads/a.png',
      '/defaults/a.png',
      'file:///uploads/a.png',
      'uploads/a.png',
      '/uploads/'
    ]) {
      await expectLater(
          service.readBytes(url), _failure(MediaAccessFailure.invalidSource),
          reason: url);
    }
    expect(grants, isEmpty);
    expect(downloads, isEmpty);
  });

  test('rejects external grants instead of forwarding them', () async {
    await expectLater(service.readUrl('https://foreign.test$_path?access=old'),
        _failure(MediaAccessFailure.invalidSource));
    expect(grants, isEmpty);
  });

  test('denied and missing grants never fall back to a public upload read',
      () async {
    for (final status in [401, 403, 404]) {
      reply = (_) async => http.Response('{}', status);
      await expectLater(
          service.readBytes(_path),
          _failure(switch (status) {
            401 => MediaAccessFailure.unauthenticated,
            403 => MediaAccessFailure.forbidden,
            _ => MediaAccessFailure.notFound,
          }));
    }
    reply = (_) async => http.Response('{"items":[]}', 200);
    await expectLater(
        service.readBytes(_path), _failure(MediaAccessFailure.invalidGrant));
    expect(downloads, isEmpty);
  });

  test('validates returned grant origin, path, expiry and unique access',
      () async {
    for (final url in [
      'https://evil.test$_path?access=x',
      '//evil.test$_path?access=x',
      '/uploads/other.png?access=x',
      '$_path?access=x&access=y',
      '$_path?token=x',
      '$_path?access=x#fragment'
    ]) {
      reply = (_) async => http.Response(
          jsonEncode({
            'items': [
              {
                'path': _path,
                'url': url,
                'expires_at':
                    now.add(const Duration(minutes: 10)).toIso8601String(),
              }
            ]
          }),
          200);
      await expectLater(
          service.readUrl(_path), _failure(MediaAccessFailure.invalidGrant));
    }
    reply = (_) async => http.Response(
        jsonEncode({
          'items': [
            {
              'path': _path,
              'url': '$_path?access=x',
              'expires_at': now.toIso8601String(),
            }
          ]
        }),
        200);
    await expectLater(
        service.readUrl(_path), _failure(MediaAccessFailure.invalidGrant));
    expect(downloads, isEmpty);
  });

  test('download retries one expired grant, but never retries missing media',
      () async {
    download = (_) async => http.StreamedResponse(
        Stream.value([1]), downloads.length == 1 ? 403 : 200);
    expect(await service.readBytes(_path), [1]);
    expect(grants, hasLength(2));
    expect(downloads, hasLength(2));
    download = (_) async => http.StreamedResponse(const Stream.empty(), 404);
    await expectLater(
        service.readBytes(_path), _failure(MediaAccessFailure.notFound));
    expect(downloads, hasLength(3));
  });

  test('redirects and declared/streamed oversize downloads are rejected',
      () async {
    download = (_) async => http.StreamedResponse(const Stream.empty(), 302,
        headers: {'location': 'https://evil.test/steal'});
    await expectLater(service.readBytes(_path), throwsA(isA<ApiException>()));
    download = (_) async =>
        http.StreamedResponse(Stream.value([1]), 200, contentLength: 5);
    await expectLater(service.readBytes(_path), throwsA(isA<ApiException>()));
    download = (_) async => http.StreamedResponse(
        Stream.fromIterable([
          [1, 2],
          [3, 4, 5]
        ]),
        200);
    await expectLater(
        service.readBytes(_path), _failure(MediaAccessFailure.tooLarge));
    expect(downloads, hasLength(3));
  });

  test('rejects session changes while awaiting grant and at cache reads',
      () async {
    final gate = Completer<http.Response>();
    reply = (_) => gate.future;
    final pending = service.readUrl(_path);
    final assertion =
        expectLater(pending, _failure(MediaAccessFailure.staleSession));
    await Future<void>.delayed(Duration.zero);
    current = false;
    gate.complete(grant(grants.single));
    await assertion;
    await expectLater(
        service.readUrl(_path), _failure(MediaAccessFailure.staleSession));
    expect(grants, hasLength(1));
  });

  test('stale session takes precedence over a late typed API failure',
      () async {
    reply = (_) async {
      current = false;
      throw MediaAccessException(MediaAccessFailure.forbidden, statusCode: 403);
    };
    await expectLater(
        service.readBytes(_path), _failure(MediaAccessFailure.staleSession));
    expect(downloads, isEmpty);
  });

  test('credential-bearing redirects are never followed or exposed', () async {
    const secret = 'do-not-forward';
    for (final target in [
      'https://external.test/file?access=$secret',
      'https://user:$secret@configured.test:9443$_path',
      '$_path?access=$secret',
    ]) {
      for (final status in [301, 302, 303, 307, 308]) {
        final before = downloads.length;
        download = (_) async => http.StreamedResponse(
            const Stream.empty(), status,
            headers: {'location': target});
        await expectLater(
            service.readBytes(_path),
            throwsA(isA<MediaAccessException>()
                .having((error) => error.kind, 'kind',
                    MediaAccessFailure.redirected)
                .having((error) => error.message, 'safe message',
                    isNot(contains(secret)))));
        expect(downloads, hasLength(before + 1));
        expect(downloads.last.followRedirects, isFalse);
        expect(downloads.last.headers.containsKey('Authorization'), isFalse);
        expect(downloads.last.url.origin, 'https://configured.test:9443');
      }
    }
  });

  test('checks session after token lookup and before POST dispatch', () async {
    final token = Completer<String?>();
    final blocked = MediaAccessService(
      client: ApiClient(
          baseUrl: _base,
          tokenProvider: () => token.future,
          httpClient:
              MockClient((_) async => throw StateError('Must not dispatch'))),
      isCurrentSession: () => current,
    );
    addTearDown(blocked.dispose);
    final pending = expectLater(
        blocked.readUrl(_path), _failure(MediaAccessFailure.staleSession));
    current = false;
    token.complete('old-a');
    await pending;
  });

  test('cache hit cannot return an old grant across an async session change',
      () async {
    await service.readUrl(_path);
    final cached = service.readUrl(_path);
    final assertion =
        expectLater(cached, _failure(MediaAccessFailure.staleSession));
    current = false;
    await assertion;
  });

  test('rejects a session switch during byte streaming', () async {
    final body = StreamController<List<int>>();
    final ready = Completer<void>();
    download = (_) async {
      ready.complete();
      return http.StreamedResponse(body.stream, 200);
    };
    final assertion = expectLater(
        service.readBytes(_path), _failure(MediaAccessFailure.staleSession));
    await ready.future;
    current = false;
    body.add([1]);
    await body.close();
    await assertion;
  });

  test(
      'download errors retain status but never expose grants in persisted text',
      () async {
    const secret = 'sensitive-file-grant';
    final uri = Uri.parse('https://configured.test:9443$_path?access=$secret');
    for (final produceResponse
        in <Future<http.StreamedResponse> Function(http.BaseRequest)>[
      (_) async => throw http.ClientException('读取 $uri 失败', uri),
      (_) async => http.StreamedResponse(
          Stream.error(http.ClientException('stream $uri', uri)), 200),
      (_) async => throw TimeoutException('timeout $uri'),
      (_) async => http.StreamedResponse(const Stream.empty(), 302,
          headers: {'location': 'https://external.test/?access=$secret'}),
    ]) {
      download = produceResponse;
      try {
        await service.readBytes(_path);
        fail('Expected a safe media error');
      } on MediaAccessException catch (error) {
        expect(error.toString(), isNot(contains(secret)));
        expect(error.toString(), isNot(contains('access=')));
        expect(error.message, isNot(contains('http')));
        expect(userFacingError(error), error.message);
        expect(error.message, matches(RegExp(r'[\u4e00-\u9fff]')));
      }
    }
    for (final status in [401, 403, 404]) {
      // Build outside the callback so fixture encoding errors cannot be
      // mistaken for transport failures by the service's error sanitizer.
      final response = http.Response(
        jsonEncode({'detail': '读取 $uri 失败'}),
        status,
        headers: const {'content-type': 'application/json; charset=utf-8'},
      );
      expect(jsonDecode(response.body)['detail'], '读取 $uri 失败');
      reply = (_) async => response;
      await service.readUrl(_path, refresh: true).then<void>(
          (_) => fail('Expected an API error'), onError: (Object value) {
        final error = value as MediaAccessException;
        expect(error.statusCode, status);
        expect(
            error.kind,
            switch (status) {
              401 => MediaAccessFailure.unauthenticated,
              403 => MediaAccessFailure.forbidden,
              _ => MediaAccessFailure.notFound,
            });
        expect(
            error.message,
            switch (status) {
              401 => '登录状态已失效，请重新登录后读取媒体',
              403 => '当前账号无权读取此媒体',
              _ => '媒体不存在或已被删除',
            });
        expect(error.message, isNot(contains(secret)));
        expect(error.message, isNot(contains('access=')));
        expect(error.toString(), error.message);
        expect(userFacingError(error), error.message);
      });
    }
    download = (_) async => http.StreamedResponse(const Stream.empty(), 200);
    reply = (request) async => grant(request);
    await expectLater(
        service.readBytes(_path), _failure(MediaAccessFailure.emptyMedia));
  });

  test('dispose invalidates an in-flight read and every later call', () async {
    final gate = Completer<http.StreamedResponse>();
    final sent = Completer<void>();
    download = (_) {
      sent.complete();
      return gate.future;
    };
    final pending = expectLater(
        service.readBytes(_path), _failure(MediaAccessFailure.staleSession));
    await sent.future;
    service.dispose();
    gate.complete(http.StreamedResponse(Stream.value([1]), 200));
    await pending;
    await expectLater(
        service.readBytes(_path), _failure(MediaAccessFailure.staleSession));
  });

  test('provider invalidates old grants on account switch and logout',
      () async {
    now = DateTime.now().toUtc();
    SharedPreferences.setMockInitialValues({});
    final container = ProviderContainer(overrides: [
      mediaLocalReadersProvider.overrideWithValue(null),
      apiBaseUrlProvider.overrideWithValue(_base),
      accountApiClientProvider.overrideWith((ref) {
        final token = ref.watch(sessionProvider).token;
        return ApiClient(
            baseUrl: _base,
            tokenProvider: () async => token,
            httpClient: MockClient((request) {
              grants.add(request);
              return reply(request);
            }));
      }),
    ]);
    addTearDown(container.dispose);
    final notifier = container.read(sessionProvider.notifier);
    await Future<void>.delayed(Duration.zero);
    await notifier.setToken('account-a', verifiedUserId: 'a');
    final a = container.read(mediaAccessProvider);
    await a.readUrl(_path);
    await notifier.setToken('account-b', verifiedUserId: 'b');
    final b = container.read(mediaAccessProvider);
    expect(b, isNot(same(a)));
    await expectLater(
        a.readUrl(_path), _failure(MediaAccessFailure.staleSession));
    await b.readUrl(_path);
    expect(grants.map((r) => r.headers['Authorization']),
        ['Bearer account-a', 'Bearer account-b']);
    await notifier.logout();
    await expectLater(
        b.readUrl(_path), _failure(MediaAccessFailure.staleSession));
    await expectLater(container.read(mediaAccessProvider).readUrl(_path),
        _failure(MediaAccessFailure.unauthenticated));
  });
}

class _DownloadClient extends http.BaseClient {
  _DownloadClient(this.reply);
  final Future<http.StreamedResponse> Function(http.BaseRequest) reply;
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) =>
      reply(request);
}
