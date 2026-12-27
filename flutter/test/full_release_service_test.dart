import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:haypet_mobile/screens/settings/about_help_screens.dart';
import 'package:haypet_mobile/services/app_build_info.dart';
import 'package:haypet_mobile/services/full_release_service.dart';
import 'package:haypet_mobile/widgets/common/patch_ready_notice.dart';

const installed = AppBuildInfo(
    version: '2.0.0',
    buildNumber: '12',
    packageName: 'org.example.haypet',
    channel: 'android-direct');
const manifestUrl = 'https://updates.example.org/haypet.json';
const pageUrl = 'https://github.com/owner/repo/releases';
const signer =
    'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';

FullReleaseConfig? config({
  String channel = 'android-direct',
  TargetPlatform platform = TargetPlatform.android,
  bool web = false,
  String manifest = manifestUrl,
  String page = pageUrl,
  String certificate = signer,
}) =>
    FullReleaseConfig.resolve(
        channel: channel,
        web: web,
        platform: platform,
        manifestUrl: manifest,
        downloadPageUrl: page,
        signerSha256: certificate);

String feed(
        {String version = '2.1.0',
        Object build = 13,
        String package = 'org.example.haypet',
        String channel = 'android-direct',
        String certificate = signer}) =>
    jsonEncode({
      'schema': 1,
      'signer_sha256': certificate,
      'artifact_sha256': signer,
      'artifact_bytes': 1000,
      'channel': channel,
      'package_id': package,
      'version': version,
      'build_number': build,
      'download_url': 'https://untrusted.example/malware.apk',
    });

void main() {
  const github =
      'https://github.com/yancongya/hay-pet/releases/latest/download/android-direct-manifest.json';
  const tagged =
      'https://github.com/yancongya/hay-pet/releases/download/v2.1.0/android-direct-manifest.json';
  const cdn =
      'https://release-assets.githubusercontent.com/github-production-release-asset-2e65be/test?sig=fixture';

  test('public GitHub latest asset follows the exact two-hop CDN chain',
      () async {
    final calls = <String>[];
    final client = MockClient((request) async {
      calls.add(request.url.toString());
      expect(request.followRedirects, isFalse);
      expect(
          request.headers.keys.any((k) =>
              k.toLowerCase() == 'authorization' ||
              k.toLowerCase() == 'cookie'),
          isFalse);
      return switch (request.url.toString()) {
        github => http.Response('', 302, headers: {'location': tagged}),
        tagged => http.Response('', 302, headers: {'location': cdn}),
        cdn => http.Response(feed(), 200),
        _ => throw StateError('unexpected URL'),
      };
    });
    addTearDown(client.close);
    expect(await readFullReleaseManifest(Uri.parse(github), client: client),
        feed());
    expect(calls, [github, tagged, cdn]);
  });

  test('rejects untrusted, cross-repo and token-bearing GitHub redirects',
      () async {
    for (final location in [
      'https://evil.example/a',
      'https://release-assets.githubusercontent.com.evil.example/a',
      'http://release-assets.githubusercontent.com/a',
      'https://user:pass@release-assets.githubusercontent.com/a',
      'https://release-assets.githubusercontent.com:8443/a',
      'https://release-assets.githubusercontent.com/a#bad',
      'https://github.com/other/repo/releases/download/v2/android-direct-manifest.json',
      'https://github.com/yancongya/hay-pet/releases/download/v2/evil.json',
      '$tagged?token=secret',
      github,
    ]) {
      var requests = 0;
      final client = MockClient((_) async {
        requests++;
        return http.Response('', 302, headers: {'location': location});
      });
      await expectLater(
          readFullReleaseManifest(Uri.parse(github), client: client),
          throwsFormatException);
      expect(requests, 1, reason: location);
      client.close();
    }
  });

  test(
      'keeps custom endpoints non-redirecting and rejects CDN onward redirects',
      () async {
    var requests = 0;
    final external = MockClient((_) async {
      requests++;
      return http.Response('', 302, headers: {'location': cdn});
    });
    await expectLater(
        readFullReleaseManifest(Uri.parse(manifestUrl), client: external),
        throwsFormatException);
    expect(requests, 1);
    external.close();
    final onward = MockClient((request) async {
      requests++;
      return http.Response('', 302, headers: {
        'location': request.url.toString() == github
            ? cdn
            : 'https://release-assets.githubusercontent.com/elsewhere'
      });
    });
    await expectLater(
        readFullReleaseManifest(Uri.parse(github), client: onward),
        throwsFormatException);
    expect(requests, 3);
    onward.close();
  });

  test('private or unpublished GitHub asset and oversized metadata fail closed',
      () async {
    for (final response in [
      http.Response('', 404),
      http.Response('x' * 16385, 200)
    ]) {
      final client = MockClient((_) async => response);
      await expectLater(
          readFullReleaseManifest(Uri.parse(github), client: client),
          throwsFormatException);
      client.close();
    }
  });
  test('only Android direct and both fixed trusted HTTPS origins enable check',
      () {
    expect(config(), isNotNull);
    expect(config(certificate: ""), isNull);
    for (final c in [
      'development',
      'staging',
      'play-store',
      'app-store',
      'testflight'
    ]) {
      expect(config(channel: c), isNull);
    }
    expect(config(web: true), isNull);
    expect(config(platform: TargetPlatform.iOS), isNull);
    expect(config(platform: TargetPlatform.windows), isNull);
    for (final url in [
      '',
      'http://example.org/a',
      'file:///data/a',
      'https://user:password@example.org/a',
      'https://example.org/a?token=secret',
      'https://example.org/a#fragment',
      'https://example.org:8080/a',
    ]) {
      expect(config(manifest: url), isNull);
      expect(config(page: url), isNull);
    }
  });

  test(
      'manifest requires matching package, channel, stable version and int code',
      () {
    expect(
        AndroidRelease.parse(feed(), installed, signer).isNewerThan(installed),
        isTrue);
    expect(
        AndroidRelease.parse(feed(version: '2.0.0'), installed, signer)
            .isNewerThan(installed),
        isTrue);
    expect(
        AndroidRelease.parse(feed(build: 12), installed, signer)
            .isNewerThan(installed),
        isFalse);
    expect(
        AndroidRelease.parse(
                feed(version: '1.9.9', build: 100), installed, signer)
            .isNewerThan(installed),
        isFalse);
    for (final body in [
      '{}',
      feed(package: 'wrong'),
      feed(channel: 'play-store'),
      feed(build: '13'),
      feed(build: -1),
      feed(version: '2.1.0-beta'),
      feed(build: 2100000001),
      feed(certificate: 'wrong'),
    ]) {
      expect(() => AndroidRelease.parse(body, installed, signer),
          throwsFormatException);
    }
  });

  test('disabled and unknown installed metadata never contact endpoint',
      () async {
    var requests = 0;
    for (final c in [null, config()]) {
      final notifier = FullReleaseNotifier(c, () async => const AppBuildInfo(),
          fetch: (_) async {
        requests++;
        return feed();
      });
      await notifier.check();
      expect(requests, 0);
      expect(await notifier.openDownloadPage(), isFalse);
      notifier.dispose();
    }
  });

  test('single flight, throttle, retry, only user action opens fixed page',
      () async {
    var calls = 0;
    var now = DateTime(2026, 12, 27);
    final pending = Completer<String>();
    final started = Completer<void>();
    final opened = <Uri>[];
    final notifier = FullReleaseNotifier(config(), () async => installed,
        now: () => now,
        fetch: (uri) async {
          expect(uri.toString(), manifestUrl);
          calls++;
          if (calls == 1) {
            started.complete();
            return pending.future;
          }
          if (calls == 2) throw StateError('offline');
          return feed();
        },
        openPage: (uri) async {
          opened.add(uri);
          return true;
        });
    addTearDown(notifier.dispose);
    final first = notifier.check(automatic: true);
    await started.future;
    await notifier.check();
    expect(calls, 1);
    expect(await notifier.openDownloadPage(), isFalse);
    pending.complete(feed());
    await first;
    expect(notifier.state.phase, FullReleasePhase.available);
    expect(opened, isEmpty);
    await notifier.check(automatic: true);
    expect(calls, 1);
    await notifier.check();
    expect(notifier.state.phase, FullReleasePhase.retry);
    expect(await notifier.openDownloadPage(), isFalse);
    now = now.add(const Duration(minutes: 5));
    await notifier.check(automatic: true);
    expect(await notifier.openDownloadPage(), isTrue);
    expect(opened, [Uri.parse(pageUrl)]);
  });

  testWidgets('full APK banner opens only a fixed page after explicit tap',
      (tester) async {
    final opened = <Uri>[];
    final notifier = FullReleaseNotifier(config(), () async => installed,
        fetch: (_) async => feed(),
        openPage: (uri) async {
          opened.add(uri);
          return true;
        });
    final container = ProviderContainer(overrides: [
      fullReleaseProvider.overrideWith((ref) => notifier),
    ]);
    addTearDown(container.dispose);
    await tester.binding.setSurfaceSize(const Size(320, 720));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(
        home: PatchReadyNotice(child: Scaffold(body: Text('editor'))),
      ),
    ));
    await notifier.check();
    await tester.pumpAndSettle();
    expect(find.textContaining('新版 APK'), findsOneWidget);
    expect(opened, isEmpty);
    await tester.tap(find.text('查看下载'));
    await tester.pumpAndSettle();
    expect(opened, [Uri.parse(pageUrl)]);
    expect(find.text('editor'), findsOneWidget);
    await notifier.check();
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'About direct channel displays separate release and patch entries',
      (tester) async {
    final notifier = FullReleaseNotifier(config(), () async => installed,
        fetch: (_) async => feed());
    await tester.pumpWidget(ProviderScope(
      overrides: [
        appBuildInfoProvider.overrideWith((ref) async => installed),
        fullReleaseProvider.overrideWith((ref) => notifier),
      ],
      child: const MaterialApp(home: AboutHayPetScreen()),
    ));
    await tester.pumpAndSettle();
    expect(find.text('热更新'), findsOneWidget);
    expect(find.text('整包更新'), findsOneWidget);
    await tester.tap(find.text('整包更新'));
    await tester.pumpAndSettle();
    expect(find.textContaining('2.1.0+13'), findsOneWidget);
  });
}
