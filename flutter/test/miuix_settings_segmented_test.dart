import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/providers/account_storage_providers.dart';
import 'package:haypet_mobile/providers/session_providers.dart';
import 'package:haypet_mobile/providers/sync_backup_provider.dart';
import 'package:haypet_mobile/screens/auth/account_auth_screen.dart';
import 'package:haypet_mobile/screens/settings/server_endpoint_screen.dart';
import 'package:haypet_mobile/screens/settings/sync_backup_screen.dart';
import 'package:haypet_mobile/services/account_storage_scope.dart';
import 'package:haypet_mobile/services/sync_change_store.dart';
import 'package:haypet_mobile/theme/theme.dart';
import 'package:haypet_mobile/widgets/common/miuix_segmented_control.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _captureKey = ValueKey('settings-audit-capture');

Future<void> _capture(WidgetTester tester, String name) async {
  if (kIsWeb) return;
  final out = Platform.environment['HAYPET_SETTINGS_QA_DIR'];
  if (out == null) return;
  final boundary =
      tester.renderObject<RenderRepaintBoundary>(find.byKey(_captureKey));
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1);
    try {
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await Directory(out).create(recursive: true);
      await File('$out/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
    } finally {
      image.dispose();
    }
  });
}

Widget _app(ThemeData theme, double scale, Widget home) => RepaintBoundary(
    key: _captureKey,
    child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: theme,
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(scale)),
            child: child!),
        home: home));
ThemeData _theme(bool dark) {
  final theme = dark ? HayPetTheme.dark : HayPetTheme.light;
  if (!kIsWeb && Platform.environment['HAYPET_SETTINGS_QA_FONT'] != null) {
    return theme.copyWith(
        textTheme: theme.textTheme.apply(fontFamily: 'Noto Sans SC'),
        primaryTextTheme:
            theme.primaryTextTheme.apply(fontFamily: 'Noto Sans SC'));
  }
  return theme;
}

void main() {
  setUpAll(() async {
    if (kIsWeb || Platform.environment['HAYPET_SETTINGS_QA_DIR'] == null) {
      return;
    }
    for (final entry in const [
      ('HAYPET_SETTINGS_QA_FONT', 'Noto Sans SC'),
      ('HAYPET_SETTINGS_QA_ICON_FONT', 'MaterialIcons')
    ]) {
      final path = Platform.environment[entry.$1];
      if (path == null) continue;
      final loader = FontLoader(entry.$2);
      loader.addFont(File(path).readAsBytes().then(ByteData.sublistView));
      await loader.load();
    }
  });
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });
  for (final dark in [false, true]) {
    for (final (width, scale) in [(390.0, 1.0), (320.0, 2.0)]) {
      final name =
          '${dark ? 'dark' : 'light'}-${width.toInt()}-${scale.toInt()}x';
      testWidgets(
          'single choice stable semantics, disabled and equal hit geometry $name',
          (tester) async {
        await tester.binding.setSurfaceSize(Size(width, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        var value = 'a';
        var calls = 0;
        final keys = {
          'a': const ValueKey('a'),
          'b': const ValueKey('b'),
          'c': const ValueKey('c')
        };
        await tester.pumpWidget(_app(
            _theme(dark),
            scale,
            Scaffold(
                body: Padding(
                    padding: const EdgeInsets.all(16),
                    child: StatefulBuilder(
                        builder: (context, setState) =>
                            HayPetSegmentedControl<String>(
                                segments: const [
                                  ButtonSegment(
                                      value: 'a',
                                      label: Text('Offline mode'),
                                      icon: Icon(Icons.cloud_off)),
                                  ButtonSegment(
                                      value: 'b', label: Text('Backup sync')),
                                  ButtonSegment(
                                      value: 'c',
                                      label: Text('Cloud'),
                                      enabled: false)
                                ],
                                value: value,
                                onChanged: (next) => setState(() {
                                      value = next;
                                      calls++;
                                    }),
                                segmentKeys: keys,
                                compact: true))))));
        final handle = tester.ensureSemantics();

        await tester.pumpAndSettle();
        final a = find.byKey(keys['a']!),
            b = find.byKey(keys['b']!),
            c = find.byKey(keys['c']!);
        final rectA = tester.getRect(a),
            rectB = tester.getRect(b),
            rectC = tester.getRect(c);
        expect(rectA.width, closeTo(rectB.width, .01));
        expect(rectB.height, closeTo(rectC.height, .01));
        expect(rectA.height, greaterThanOrEqualTo(48));
        expect(rectC.width, greaterThanOrEqualTo(48));
        expect(
            tester
                .getSemantics(a)
                .getSemanticsData()
                .flagsCollection
                .isSelected,
            ui.Tristate.isTrue);
        expect(
            tester.getSemantics(c).getSemanticsData().flagsCollection.isEnabled,
            ui.Tristate.isFalse);
        await tester.tap(c);
        await tester.pump();
        expect(calls, 0);
        await tester.tap(a);
        await tester.pump();
        expect(calls, 0);
        await tester.tap(b);
        await tester.pumpAndSettle();
        expect(calls, 1);
        expect(value, 'b');
        expect(
            tester
                .getSemantics(b)
                .getSemanticsData()
                .flagsCollection
                .isSelected,
            ui.Tristate.isTrue);
        expect(tester.takeException(), isNull);
        handle.dispose();
      });
      testWidgets(
          'actual cloud mode browsing, auth switching, server action layout $name',
          (tester) async {
        await tester.binding.setSurfaceSize(Size(width, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final theme = _theme(dark);
        final container = ProviderContainer(overrides: [
          syncChangeStoreProvider.overrideWithValue(SyncChangeStore.scoped(
              AccountStorageScope.visitor(
                  backendUrl: 'https://offline.example.test/api/v1')))
        ]);
        addTearDown(container.dispose);
        await container.read(sessionProvider.notifier).load();
        await container.read(syncBackupProvider.notifier).load();
        await tester.pumpWidget(UncontrolledProviderScope(
            container: container,
            child: _app(theme, scale, const SyncBackupScreen())));
        await tester.pumpAndSettle();
        final tabs = find.byKey(const ValueKey('cloud-mode-tabs'));
        expect(tabs, findsOneWidget);
        await _capture(tester, 'cloud-offline-$name');
        await tester
            .tap(find.descendant(of: tabs, matching: find.text('备份同步')));
        await tester.pumpAndSettle();
        expect(container.read(syncBackupProvider).serviceMode,
            SyncServiceMode.local);
        expect(find.text('启用备份同步'), findsOneWidget);
        if (width == 390.0) {
          final configure = find.byTooltip('配置 WebDAV');
          expect(configure, findsOneWidget);
          final size = tester.getSize(configure);
          expect(size.width, greaterThanOrEqualTo(48));
          expect(size.height, greaterThanOrEqualTo(48));
        }
        await _capture(tester, 'cloud-backup-$name');
        await tester
            .tap(find.descendant(of: tabs, matching: find.text('云端协同')));
        await tester.pumpAndSettle();
        expect(container.read(syncBackupProvider).serviceMode,
            SyncServiceMode.local);
        expect(find.text('启用云端协同'), findsOneWidget);
        await _capture(tester, 'cloud-collaboration-$name');
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        await tester.pumpWidget(ProviderScope(
            overrides: [serverConfiguredProvider.overrideWithValue(true)],
            child: _app(theme, scale, const AccountAuthScreen())));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('auth-account')), findsOneWidget);
        await _capture(tester, 'auth-login-$name');
        await tester.ensureVisible(find.text('注册'));
        await tester.tap(find.text('注册'));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('auth-account')), findsNothing);
        expect(find.byKey(const ValueKey('auth-display-name')), findsOneWidget);
        await _capture(tester, 'auth-register-$name');
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        await tester.pumpWidget(ProviderScope(
            overrides: [serverConfiguredProvider.overrideWithValue(false)],
            child: _app(theme, scale, const AccountAuthScreen())));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('auth-password')), findsNothing);
        await _capture(tester, 'auth-offline-$name');
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        await tester.pumpWidget(ProviderScope(
            child: _app(theme, scale, const ServerEndpointScreen())));
        await tester.pumpAndSettle();
        final test = find.byKey(const ValueKey('server-address-test')),
            save = find.byKey(const ValueKey('server-address-save'));
        final r1 = tester.getRect(test), r2 = tester.getRect(save);
        expect(r1.width, closeTo(r2.width, .01));
        expect(r1.height, greaterThanOrEqualTo(48));
        if (scale > 1.5) {
          expect(r2.top, greaterThan(r1.bottom));
        } else {
          expect(r1.top, closeTo(r2.top, .01));
        }
        await _capture(tester, 'server-actions-$name');
        expect(tester.takeException(), isNull);
      });
    }
  }
}
