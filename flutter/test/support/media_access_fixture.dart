import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/services/media_access_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const mediaTestOrigin = 'https://media.example.test:8443';
const mediaTestPixel =
    'iVBORw0KGgoAAAANSUhEUgAAADIAAAAyCAYAAAAeP4ixAAAASElEQVR42u3PMQ0AMAgAsGFjL/4tYQU08JLWQSN/9TsgREREREREREREREREREREREREREREREREREREREREREREREREREQ2BgNuaUcSjuqqAAAAAElFTkSuQmCC';

Future<void> pumpUntilMedia(
  WidgetTester tester,
  bool Function() complete, {
  required String reason,
}) async {
  final deadline = Stopwatch()..start();
  // Stream cancellation can await Dart's root-zone null Future; decoding may
  // also finish outside FakeAsync. Frame settling alone cannot wait for either.
  while (!complete() && deadline.elapsed < const Duration(seconds: 10)) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 1)));
    await tester.pump(const Duration(milliseconds: 16));
  }
  expect(complete(), isTrue, reason: reason);
  await tester.pumpAndSettle();
}

MediaAccessService testMediaAccess(
        {List<int>? bytes,
        int status = 200,
        bool Function()? isCurrentSession,
        void Function()? onGrant,
        Future<String?> Function(String source)? localUrlReader,
        Future<Uint8List?> Function(String source)? localBytesReader,
        Future<http.Response> Function(http.Request)? download}) =>
    MediaAccessService(
      client: ApiClient(
          baseUrl: '$mediaTestOrigin/api/v1',
          tokenProvider: () async => 'test-session',
          httpClient: MockClient((request) async {
            onGrant?.call();
            final path =
                (jsonDecode(request.body)['paths'] as List).single as String;
            return http.Response(
                jsonEncode({
                  'items': [
                    {
                      'path': path,
                      'url': '$path?access=test-file-grant',
                      'expires_at': DateTime.now()
                          .toUtc()
                          .add(const Duration(minutes: 10))
                          .toIso8601String(),
                    }
                  ]
                }),
                200);
          })),
      isCurrentSession: isCurrentSession ?? () => true,
      localUrlReader: localUrlReader,
      localBytesReader: localBytesReader,
      downloadClient: MockClient(download ??
          (_) async => http.Response.bytes(
              bytes ?? base64Decode(mediaTestPixel), status)),
    );
