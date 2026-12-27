import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/screens/settings/about_help_screens.dart';
import 'package:haypet_mobile/services/app_build_info.dart';
import 'package:package_info_plus/package_info_plus.dart';

PackageInfo package(String version, String build) => PackageInfo(
    appName: 'HeyPet',
    packageName: 'qa.test',
    version: version,
    buildNumber: build);

void main() {
  testWidgets(
      'pending package read can be disposed without timer or fabricated version',
      (tester) async {
    final packageResult = Completer<PackageInfo>();
    final reader = AppBuildInfoReader(() => packageResult.future);
    final container = ProviderContainer(overrides: [
      appBuildInfoProvider.overrideWith(
          (ref) => reader.load('staging', onDispose: ref.onDispose))
    ]);
    final pending = container.read(appBuildInfoProvider.future);
    expect(reader.cached('staging').version, isNull);
    await tester.pump();
    container.dispose();
    expect((await pending).version, isNull);
    packageResult.complete(package('2.3.0', '9'));
    await tester.pump();
    expect(reader.cached('staging').version, isNull);
  });
  testWidgets('known metadata does not require another platform read',
      (tester) async {
    final result = Completer<PackageInfo>();
    var calls = 0;
    final reader = AppBuildInfoReader(() {
      calls++;
      return result.future;
    });
    final pending = reader.load('staging');
    expect(reader.cached('staging').deviceVersion, isNull);
    result.complete(package('2.3.0', '9'));
    await tester.pump();
    expect((await pending).deviceVersion, '2.3.0+9');
    expect(reader.cached('staging').deviceVersion, '2.3.0+9');
    expect((await reader.load('staging')).deviceVersion, '2.3.0+9');
    expect(calls, 1);
  });

  test('reported build comes from installed metadata; no invented version', () {
    final valid =
        AppBuildInfo.fromPackage(package('2.1.3', '42'), channel: 'staging');
    expect(valid.deviceVersion, '2.1.3+42');
    expect(valid.reportableVersion, '2.1.3+42');
    expect(valid.channel, 'staging');
    expect(
        AppBuildInfo.fromPackage(package('', '1'), channel: 'development')
            .deviceVersion,
        isNull);
    expect(
        AppBuildInfo.fromPackage(package('invalid', '1'),
                channel: 'development')
            .deviceVersion,
        isNull);
    expect(
        AppBuildInfo.fromPackage(package('2.1.0', 'bad'),
                channel: 'development')
            .deviceVersion,
        '2.1.0');
    expect(
        const AppBuildInfo(
                version: '2.1.0', buildNumber: '12345678901234567890')
            .reportableVersion,
        isNull);
  });
  test('channel must be explicitly configured and platform compatible', () {
    String resolve(String value, TargetPlatform platform, {bool web = false}) =>
        resolveBuildChannel(value, web: web, platform: platform);
    expect(resolve('android-direct', TargetPlatform.android), 'android-direct');
    expect(resolve('play-store', TargetPlatform.iOS), 'development');
    expect(resolve('app-store', TargetPlatform.iOS), 'app-store');
    expect(resolve('testflight', TargetPlatform.android), 'development');
    expect(resolve('web', TargetPlatform.android, web: true), 'web');
    expect(resolve('android-direct', TargetPlatform.android, web: true),
        'development');
    expect(resolve('staging', TargetPlatform.windows), 'staging');
    expect(resolve('production', TargetPlatform.android), 'development');
  });
  for (final info in [
    const AppBuildInfo(version: '2.1.3', buildNumber: '42', channel: 'staging'),
    const AppBuildInfo()
  ]) {
    testWidgets('About shows actual metadata or unknown: ${info.deviceVersion}',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(ProviderScope(
          overrides: [appBuildInfoProvider.overrideWith((ref) async => info)],
          child: const MaterialApp(home: AboutHayPetScreen())));
      await tester.pumpAndSettle();
      expect(find.text(info.deviceVersion ?? '版本未知'), findsOneWidget);
      expect(find.text(info.channel), findsOneWidget);
      expect(find.text('当前构建不支持签名热补丁'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
