import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/providers/media_access_provider.dart';
import 'package:haypet_mobile/providers/media_local_readers_factory.dart'
    as web_factory;
import 'package:haypet_mobile/providers/session_providers.dart';
import 'package:haypet_mobile/services/media_access_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _origin = 'https://configured.test:9443';
const _canonical = '/uploads/owner/pet/photo.png';
const _fileUrl = 'file:///owned/media/photo.png';
final _local = 'local-media://${'a' * 64}/${'b' * 32}.png';

Matcher _failure(MediaAccessFailure kind) => throwsA(
    isA<MediaAccessException>().having((error) => error.kind, 'kind', kind));

void main() {
  test('managed references are distinct from private HTTP uploads', () async {
    final urls = <String>[];
    final byteSources = <String>[];
    final grants = <http.Request>[];
    final downloads = <http.Request>[];
    final service = _service(
      authenticated: false,
      grants: grants,
      downloads: downloads,
      localUrlReader: (source) async {
        urls.add(source);
        return _fileUrl;
      },
      localBytesReader: (source) async {
        byteSources.add(source);
        return Uint8List.fromList([1, 2, 3]);
      },
    );
    expect(isManagedLocalMedia(_local), isTrue);
    expect(service.isPrivateMedia(_local), isFalse);
    expect(service.isPrivateMedia(_canonical), isTrue);
    expect(isManagedLocalMedia(_canonical), isFalse);
    expect(await service.readUrl(_local), _fileUrl);
    expect(await service.readBytes(_local), [1, 2, 3]);
    expect(urls, [_local]);
    expect(byteSources, [_local]);
    expect(grants, isEmpty);
    expect(downloads, isEmpty);
  });

  test('indexed canonical media uses local readers before grants or refresh',
      () async {
    final sources = <String>[];
    final grants = <http.Request>[];
    final downloads = <http.Request>[];
    final service = _service(
      grants: grants,
      downloads: downloads,
      localUrlReader: (source) async {
        sources.add(source);
        return _fileUrl;
      },
      localBytesReader: (source) async {
        sources.add(source);
        return Uint8List.fromList([4]);
      },
    );
    for (final source in [_canonical, '$_origin$_canonical?download=1']) {
      expect(await service.readUrl(source, refresh: true), _fileUrl);
      expect(await service.readBytes(source), [4]);
    }
    expect(sources, List.filled(4, _canonical));
    expect(grants, isEmpty);
    expect(downloads, isEmpty);
  });

  test('canonical index miss preserves the existing grant and download path',
      () async {
    final grants = <http.Request>[];
    final downloads = <http.Request>[];
    final service = _service(
      grants: grants,
      downloads: downloads,
      localUrlReader: (_) async => null,
      localBytesReader: (_) async => null,
    );
    expect(await service.readUrl(_canonical),
        '$_origin$_canonical?access=test-grant');
    expect(await service.readBytes(_canonical), [7, 8]);
    expect(grants, hasLength(1));
    expect(downloads.single.url.toString(),
        '$_origin$_canonical?access=test-grant');
    expect(downloads.single.headers.containsKey('Authorization'), isFalse);
  });

  test('byte fallback never sends a file URI through the HTTP client',
      () async {
    var urlReads = 0;
    final downloads = <http.Request>[];
    final service = _service(
      downloads: downloads,
      localUrlReader: (_) async {
        urlReads++;
        return _fileUrl;
      },
      localBytesReader: (_) async => null,
    );
    expect(await service.readUrl(_canonical), _fileUrl);
    expect(await service.readBytes(_canonical), [7, 8]);
    expect(urlReads, 1);
    expect(downloads.single.url.scheme, 'https');
  });

  test('foreign URLs and direct file paths never reach local byte readers',
      () async {
    var localCalls = 0;
    final grants = <http.Request>[];
    final service = _service(
      grants: grants,
      localUrlReader: (_) async {
        localCalls++;
        return _fileUrl;
      },
      localBytesReader: (_) async {
        localCalls++;
        return Uint8List.fromList([1]);
      },
    );
    for (final source in [
      'https://foreign.test$_canonical',
      'http://configured.test:9443$_canonical',
      _fileUrl,
      '/owned/media/photo.png',
    ]) {
      expect(await service.readUrl(source), source);
      await expectLater(service.readBytes(source),
          _failure(MediaAccessFailure.invalidSource));
    }
    expect(localCalls, 0);
    expect(grants, isEmpty);
  });

  test('Web factory provides no readers and managed references fail closed',
      () async {
    final readers = Provider<MediaLocalReaders?>(
        (ref) => web_factory.createMediaLocalReaders(ref));
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(container.read(readers), isNull);
    final grants = <http.Request>[];
    final downloads = <http.Request>[];
    final service = _service(grants: grants, downloads: downloads);
    for (final source in [_local, 'LOCAL-MEDIA:bad', ' local-media:bad']) {
      expect(isManagedLocalMedia(source), isTrue);
      await expectLater(
          service.readUrl(source), _failure(MediaAccessFailure.invalidSource));
      await expectLater(service.readBytes(source),
          _failure(MediaAccessFailure.invalidSource));
    }
    expect(grants, isEmpty);
    expect(downloads, isEmpty);
  });

  test('a missing managed reference never falls back to network', () async {
    final grants = <http.Request>[];
    final downloads = <http.Request>[];
    final service = _service(
        grants: grants,
        downloads: downloads,
        localUrlReader: (_) async => null,
        localBytesReader: (_) async => null);
    await expectLater(
        service.readUrl(_local), _failure(MediaAccessFailure.notFound));
    await expectLater(
        service.readBytes(_local), _failure(MediaAccessFailure.notFound));
    expect(grants, isEmpty);
    expect(downloads, isEmpty);
  });

  for (final source in [_local, _canonical]) {
    for (final error in [
      MediaAccessException(MediaAccessFailure.forbidden),
      MediaAccessException(MediaAccessFailure.notFound),
      const FormatException('Corrupt private-file-secret'),
      StateError('Cannot read file:///private-file-secret'),
    ]) {
      test('local errors are sanitized without fallback: $source / $error',
          () async {
        final grants = <http.Request>[];
        final downloads = <http.Request>[];
        final service = _service(
            grants: grants,
            downloads: downloads,
            localUrlReader: (_) async => throw error,
            localBytesReader: (_) async => throw error);
        final kind = error is MediaAccessException
            ? error.kind
            : error is FormatException
                ? MediaAccessFailure.invalidSource
                : MediaAccessFailure.transport;
        final expected = throwsA(isA<MediaAccessException>()
            .having((value) => value.kind, 'kind', kind)
            .having((value) => value.message, 'safe error',
                isNot(contains('private-file-secret'))));
        await expectLater(service.readUrl(source), expected);
        await expectLater(service.readBytes(source), expected);
        expect(grants, isEmpty);
        expect(downloads, isEmpty);
      });
    }
  }

  for (final result in [
    'https://external.test/photo.png',
    'file://server/share/photo.png',
    'file:relative.png',
    'file:///owned/photo.png?access=secret',
    'file:///owned/photo.png#fragment',
    _local,
  ]) {
    test('local URL reader must return an absolute local file URI: $result',
        () async {
      final service = _service(localUrlReader: (_) async => result);
      await expectLater(
          service.readUrl(_local), _failure(MediaAccessFailure.invalidSource));
    });
  }

  for (final length in [0, 9]) {
    test('local bytes retain size and empty-media limits: $length', () async {
      final service =
          _service(localBytesReader: (_) async => Uint8List(length));
      await expectLater(
          service.readBytes(_local),
          _failure(length == 0
              ? MediaAccessFailure.emptyMedia
              : MediaAccessFailure.tooLarge));
    });
  }

  for (final bytes in [false, true]) {
    for (final dispose in [false, true]) {
      for (final outcome in ['success', 'miss', 'error']) {
        test(
            'late local read is rejected: bytes=$bytes dispose=$dispose $outcome',
            () async {
          var current = true;
          final started = Completer<void>();
          final urlResult = Completer<String?>();
          final bytesResult = Completer<Uint8List?>();
          final grants = <http.Request>[];
          final downloads = <http.Request>[];
          final service = _service(
            current: () => current,
            grants: grants,
            downloads: downloads,
            localUrlReader: (_) {
              started.complete();
              return urlResult.future;
            },
            localBytesReader: (_) {
              started.complete();
              return bytesResult.future;
            },
          );
          final pending = expectLater(
              bytes
                  ? service.readBytes(_canonical)
                  : service.readUrl(_canonical),
              _failure(MediaAccessFailure.staleSession));
          await started.future;
          if (dispose) {
            service.dispose();
          } else {
            current = false;
          }
          if (outcome == 'error') {
            final error = MediaAccessException(MediaAccessFailure.forbidden);
            if (bytes) {
              bytesResult.completeError(error);
            } else {
              urlResult.completeError(error);
            }
          } else if (bytes) {
            bytesResult
                .complete(outcome == 'miss' ? null : Uint8List.fromList([1]));
          } else {
            urlResult.complete(outcome == 'miss' ? null : _fileUrl);
          }
          await pending;
          expect(grants, isEmpty);
          expect(downloads, isEmpty);
        });
      }
    }
  }

  test('local reader timeout is bounded and never triggers a network fallback',
      () async {
    final grants = <http.Request>[];
    final service = _service(
        grants: grants,
        timeout: const Duration(milliseconds: 1),
        localBytesReader: (_) => Completer<Uint8List?>().future);
    await expectLater(
        service.readBytes(_canonical), _failure(MediaAccessFailure.timeout));
    expect(grants, isEmpty);
  });

  test('provider captures local readers and rejects old account completions',
      () async {
    SharedPreferences.setMockInitialValues({});
    final started = Completer<void>();
    final pendingA = Completer<Uint8List?>();
    final owners = <String>[];
    final container = ProviderContainer(overrides: [
      apiBaseUrlProvider.overrideWithValue('$_origin/api/v1'),
      mediaLocalReadersProvider.overrideWith((ref) {
        final session = ref.watch(sessionProvider);
        if (!session.isReal) return null;
        final owner = session.accountUserId!;
        return (
          readUrl: (_) async => _fileUrl,
          readBytes: (_) {
            owners.add(owner);
            if (owner == 'a') {
              started.complete();
              return pendingA.future;
            }
            return Future.value(Uint8List.fromList([2]));
          },
        );
      }),
    ]);
    addTearDown(container.dispose);
    final session = container.read(sessionProvider.notifier);
    await Future<void>.delayed(Duration.zero);
    await session.setToken('account-a', verifiedUserId: 'a');
    final a = container.read(mediaAccessProvider);
    final stale = expectLater(
        a.readBytes(_canonical), _failure(MediaAccessFailure.staleSession));
    await started.future;
    await session.setToken('account-b', verifiedUserId: 'b');
    final b = container.read(mediaAccessProvider);
    expect(b, isNot(same(a)));
    expect(await b.readBytes(_canonical), [2]);
    pendingA.complete(Uint8List.fromList([1]));
    await stale;
    expect(owners, ['a', 'b']);
    await session.logout();
    await expectLater(
        b.readBytes(_local), _failure(MediaAccessFailure.staleSession));
    await expectLater(container.read(mediaAccessProvider).readBytes(_local),
        _failure(MediaAccessFailure.invalidSource));
  });
}

MediaAccessService _service({
  Future<String?> Function(String)? localUrlReader,
  Future<Uint8List?> Function(String)? localBytesReader,
  bool Function()? current,
  bool authenticated = true,
  List<http.Request>? grants,
  List<http.Request>? downloads,
  Duration timeout = const Duration(seconds: 5),
}) {
  final api = MockClient((request) async {
    grants?.add(request);
    final path = (jsonDecode(request.body)['paths'] as List).single;
    return http.Response(
        jsonEncode({
          'items': [
            {
              'path': path,
              'url': '$path?access=test-grant',
              'expires_at': DateTime.now()
                  .toUtc()
                  .add(const Duration(minutes: 10))
                  .toIso8601String(),
            }
          ]
        }),
        200);
  });
  addTearDown(api.close);
  final service = MediaAccessService(
    client: ApiClient(
        baseUrl: '$_origin/api/v1',
        httpClient: api,
        tokenProvider: () async => 'captured-session'),
    isCurrentSession: current ?? () => true,
    authenticated: authenticated,
    localUrlReader: localUrlReader,
    localBytesReader: localBytesReader,
    downloadTimeout: timeout,
    maxDownloadBytes: 8,
    downloadClient: MockClient((request) async {
      downloads?.add(request);
      return http.Response.bytes([7, 8], 200);
    }),
  );
  addTearDown(service.dispose);
  return service;
}
