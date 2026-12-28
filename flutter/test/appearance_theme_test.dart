import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/l10n/app_localizations.dart';
import 'package:haypet_mobile/providers/account_storage_providers.dart';
import 'package:haypet_mobile/providers/appearance_provider.dart';
import 'package:haypet_mobile/providers/pet_providers.dart';
import 'package:haypet_mobile/providers/event_providers.dart';
import 'package:haypet_mobile/providers/weight_providers.dart';
import 'package:haypet_mobile/repositories/in_memory_event_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_weight_repository.dart';
import 'package:haypet_mobile/services/sync_change_store.dart';
import 'package:haypet_mobile/providers/settings_providers.dart';
import 'package:haypet_mobile/repositories/in_memory_pet_repository.dart';
import 'package:haypet_mobile/screens/settings/settings_screen.dart';
import 'package:haypet_mobile/screens/settings/theme_settings_screen.dart';
import 'package:haypet_mobile/services/account_storage_scope.dart';
import 'package:haypet_mobile/services/account_settings_store.dart';
import 'package:haypet_mobile/theme/appearance.dart';
import 'package:haypet_mobile/theme/theme.dart';
import 'package:haypet_mobile/widgets/hay_pet_bottom_bar.dart';
import 'package:shared_preferences/shared_preferences.dart';

const backend = 'https://appearance-qa.test/api/v1';
AccountStorageScope account(String id) =>
    AccountStorageScope.account(backendUrl: backend, userId: id);

ThemeData _qaTheme(Brightness brightness, HayPetAppearance appearance) {
  final theme = HayPetTheme.forBrightness(brightness, appearance: appearance);
  if (kIsWeb || Platform.environment['HAYPET_THEME_QA_FONT'] == null) {
    return theme;
  }
  return theme.copyWith(
    textTheme: theme.textTheme.apply(fontFamily: 'Noto Sans SC'),
    primaryTextTheme: theme.primaryTextTheme.apply(fontFamily: 'Noto Sans SC'),
  );
}

Future<void> _capture(WidgetTester tester, String name) async {
  if (kIsWeb || Platform.environment['HAYPET_THEME_QA_DIR'] == null) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey('appearance-capture')));
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1);
    try {
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final dir = Directory(Platform.environment['HAYPET_THEME_QA_DIR']!);
      await dir.create(recursive: true);
      await File('${dir.path}/$name.png')
          .writeAsBytes(bytes!.buffer.asUint8List());
    } finally {
      image.dispose();
    }
  });
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  setUpAll(() async {
    if (kIsWeb || Platform.environment['HAYPET_THEME_QA_DIR'] == null) return;
    final font = Platform.environment['HAYPET_THEME_QA_FONT'];
    final icons = Platform.environment['HAYPET_THEME_QA_ICON_FONT'];
    if (font != null) {
      final loader = FontLoader('Noto Sans SC');
      loader.addFont(File(font).readAsBytes().then(ByteData.sublistView));
      await loader.load();
    }
    if (icons != null) {
      final loader = FontLoader('MaterialIcons');
      loader.addFont(File(icons).readAsBytes().then(ByteData.sublistView));
      await loader.load();
    }
  });

  test(
      'legacy selected-only labels migrate to text-on; predictive back defaults on',
      () {
    expect(HayPetAppearance.fromJson(const {'labels': 'selected'}).labels,
        HayPetNavLabels.all);
    expect(HayPetAppearance.fromJson(const {}).predictiveBack, isTrue);
    expect(
        HayPetAppearance.fromJson(const {'predictive_back': false})
            .predictiveBack,
        isFalse);
    expect(
        HayPetTheme.light.pageTransitionsTheme.builders[TargetPlatform.android],
        isA<PredictiveBackPageTransitionsBuilder>());
    final normal = HayPetTheme.forBrightness(Brightness.dark,
        appearance: const HayPetAppearance(predictiveBack: false));
    expect(normal.pageTransitionsTheme.builders[TargetPlatform.android],
        isA<ZoomPageTransitionsBuilder>());
    expect(
        normal.pageTransitionsTheme.builders[TargetPlatform.iOS]?.runtimeType,
        HayPetTheme.light.pageTransitionsTheme.builders[TargetPlatform.iOS]
            ?.runtimeType);
  });

  test('page motion slides by default, with explicit accessibility choices',
      () {
    const defaults = HayPetAppearance();
    expect(defaults.allowsTabMotion(systemDisabled: true), isTrue);
    const system = HayPetAppearance(tabMotion: HayPetTabMotion.system);
    expect(system.allowsTabMotion(systemDisabled: true), isFalse);
    expect(HayPetAppearance.fromJson(system.toJson()), system);
    expect(HayPetAppearance.fromJson(const {'tab_motion': 'system'}).tabMotion,
        HayPetTabMotion.slide);
    expect(HayPetAppearance.fromJson(const {'tab_motion': 'reduced'}).tabMotion,
        HayPetTabMotion.reduced);
    expect(defaults.allowsTabMotion(systemDisabled: false), isTrue);
    const slide = HayPetAppearance(tabMotion: HayPetTabMotion.slide);
    expect(slide.allowsTabMotion(systemDisabled: true), isTrue);
    const reduced = HayPetAppearance(tabMotion: HayPetTabMotion.reduced);
    expect(reduced.allowsTabMotion(systemDisabled: false), isFalse);
    expect(HayPetAppearance.fromJson(slide.toJson()), slide);
    expect(
        HayPetAppearance.fromJson(const {}).tabMotion, HayPetTabMotion.slide);
    expect(HayPetAppearance.fromJson(const {'tab_motion': 'invalid'}).tabMotion,
        HayPetTabMotion.slide);
  });

  test('local appearance persists by account without changing account settings',
      () async {
    final scope = account('a');
    final notifier = AppearanceNotifier(scope, demo: false);
    await notifier.ready;
    expect(notifier.state, const HayPetAppearance());
    await Future.wait([
      notifier.setStyle(HayPetNavStyle.floating),
      notifier.setLabels(HayPetNavLabels.icons),
      notifier.setCapsule(true),
      notifier.setAccent(HayPetAccent.blue),
      notifier.setTabMotion(HayPetTabMotion.slide),
      notifier.setPredictiveBack(false),
    ]);
    const expected = HayPetAppearance(
      style: HayPetNavStyle.floating,
      labels: HayPetNavLabels.icons,
      selectedCapsule: true,
      accent: HayPetAccent.blue,
      tabMotion: HayPetTabMotion.slide,
      predictiveBack: false,
    );
    expect(notifier.state, expected);
    notifier.dispose();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys(), {scope.preferenceKey('appearance.local.v1')});
    expect(prefs.getString(AccountSettingsStore(scope).preferenceKey), isNull);
    final restored = AppearanceNotifier(scope, demo: false);
    final other = AppearanceNotifier(account('b'), demo: false);
    await Future.wait([restored.ready, other.ready]);
    expect(restored.state, expected);
    expect(other.state, const HayPetAppearance());
    await restored.reset();
    expect(restored.state, const HayPetAppearance());
    restored.dispose();
    other.dispose();
  });

  test(
      'all seven stable palette keys persist and restore without cloud settings',
      () async {
    final scope = account('palette');
    final prefs = await SharedPreferences.getInstance();
    expect(HayPetAccent.values.map((item) => item.name), [
      'brand',
      'blue',
      'green',
      'purple',
      'rose',
      'teal',
      'slate',
    ]);
    var local = AppearanceNotifier(scope, demo: false);
    await local.ready;
    for (final accent in HayPetAccent.values) {
      await local.setAccent(accent);
      expect(local.state.accent, accent);
      final decoded = HayPetAppearance.fromJson(local.state.toJson());
      expect(decoded.accent, accent);
      local.dispose();
      local = AppearanceNotifier(scope, demo: false);
      await local.ready;
      expect(local.state.accent, accent);
    }
    expect(prefs.getKeys(), {scope.preferenceKey('appearance.local.v1')});
    await local.reset();
    expect(local.state.accent, HayPetAccent.brand);
    local.dispose();
    expect(HayPetAppearance.fromJson(const {'accent': 'unknown-future'}).accent,
        HayPetAccent.brand);
  });

  test(
      'demo appearance is temporary and malformed local values fall back safely',
      () async {
    final scope = AccountStorageScope.unverified(backendUrl: backend);
    final demo = AppearanceNotifier(scope, demo: true);
    await demo.ready;
    await demo.setAccent(HayPetAccent.rose);
    await demo.setLabels(HayPetNavLabels.icons);
    expect(demo.state.accent, HayPetAccent.rose);
    expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
    demo.dispose();
    final next = AppearanceNotifier(scope, demo: true);
    await next.ready;
    expect(next.state, const HayPetAppearance());
    next.dispose();

    final verified = account('a');
    final prefs = await SharedPreferences.getInstance();
    final key = verified.preferenceKey('appearance.local.v1');
    await prefs.setString(
        key, jsonEncode({'style': 'corrupt', 'accent': 'green'}));
    final restored = AppearanceNotifier(verified, demo: false);
    await restored.ready;
    expect(restored.state.style, HayPetNavStyle.docked);
    expect(restored.state.accent, HayPetAccent.green);
    expect(jsonDecode(prefs.getString(key)!)['style'], 'corrupt');
    restored.dispose();
  });

  for (final brightness in Brightness.values) {
    test(
        'selected accents maintain color-role contrast and semantic colors $brightness',
        () {
      final baseline = HayPetTheme.forBrightness(brightness).colorScheme;
      final distinct = <Color>{};
      for (final accent in HayPetAccent.values) {
        final appearance = HayPetAppearance(accent: accent);
        final theme =
            HayPetTheme.forBrightness(brightness, appearance: appearance);
        final scheme = theme.colorScheme;
        expect(theme.extension<HayPetAppearance>(), appearance);
        expect(distinct.add(scheme.primary), isTrue);
        expect(scheme.error, baseline.error);
        expect(scheme.onError, baseline.onError);
        expect(scheme.tertiary, baseline.tertiary);
        expect(scheme.surface, baseline.surface);
        expect(scheme.onSurface, baseline.onSurface);
        if (accent == HayPetAccent.brand) {
          expect(scheme, baseline);
        } else {
          expect(scheme.primary, isNot(baseline.primary));
          expect(contrastText(scheme.primary, scheme.surface),
              greaterThanOrEqualTo(4.5));
          expect(contrastText(scheme.primary, scheme.onPrimary),
              greaterThanOrEqualTo(4.5));
          expect(
              contrastText(scheme.primaryContainer, scheme.onPrimaryContainer),
              greaterThanOrEqualTo(4.5));
          expect(contrastText(scheme.primaryFixed, scheme.onPrimaryFixed),
              greaterThanOrEqualTo(4.5));
          expect(contrastText(scheme.primaryFixedDim, scheme.onPrimaryFixed),
              greaterThanOrEqualTo(4.5));
          expect(contrastText(scheme.inversePrimary, scheme.inverseSurface),
              greaterThanOrEqualTo(4.5));
        }
      }
    });
  }

  for (final brightness in Brightness.values) {
    for (final style in HayPetNavStyle.values) {
      for (final labels in HayPetNavLabels.values) {
        for (final scale in [1.0, 2.0]) {
          testWidgets(
              'navigation config ${brightness.name} ${style.name} ${labels.name} $scale',
              (tester) async {
            const width = 320.0;
            tester.view.physicalSize = const Size(width, 820);
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);
            final appearance = HayPetAppearance(
                style: style,
                labels: labels,
                selectedCapsule: true,
                accent: HayPetAccent.blue);
            int index = 0;
            int added = 0;
            final semantic = tester.ensureSemantics();
            try {
              await tester.pumpWidget(MaterialApp(
                theme: _qaTheme(brightness, appearance),
                locale: const Locale('en'),
                supportedLocales: AppLocalizations.supportedLocales,
                localizationsDelegates: const [
                  AppLocalizations.delegate,
                  GlobalMaterialLocalizations.delegate,
                  GlobalWidgetsLocalizations.delegate,
                  GlobalCupertinoLocalizations.delegate,
                ],
                builder: (context, child) => RepaintBoundary(
                  key: const ValueKey('appearance-capture'),
                  child: MediaQuery(
                    data: MediaQuery.of(context).copyWith(
                        textScaler: TextScaler.linear(scale),
                        disableAnimations: true),
                    child: child!,
                  ),
                ),
                home: StatefulBuilder(
                    builder: (context, setState) => Scaffold(
                          body:
                              const SizedBox.expand(key: ValueKey('nav-body')),
                          bottomNavigationBar: HayPetBottomBar(
                            currentIndex: index,
                            onTabTap: (value) => setState(() => index = value),
                            onCenterTap: () => added++,
                          ),
                        )),
              ));
              final bar = find.byType(HayPetBottomBar);
              final height = tester.getSize(bar).height;
              final add = find.byKey(const ValueKey('bottom-add-record'));
              expect(tester.getCenter(add).dx, closeTo(width / 2, .5));
              final l10n = AppLocalizations.of(tester.element(bar));
              final tabLabels = [
                l10n.tabHome,
                l10n.tabDetails,
                l10n.recordAdd,
                l10n.tabInsights,
                l10n.tabPhotos
              ];
              for (final label in tabLabels) {
                expect(find.bySemanticsLabel(label), findsWidgets);
              }
              for (final i in [0, 1, 2, 4]) {
                final tab = find.byKey(ValueKey('bottom-tab-$i'));
                expect(tab.hitTestable(), findsOneWidget);
                expect(tester.getSize(tab).width, greaterThanOrEqualTo(48));
                expect(tester.getSize(tab).height, greaterThanOrEqualTo(48));
                await tester.tap(tab);
                await tester.pumpAndSettle();
                expect(index, i);
                expect(tester.getSize(bar).height, closeTo(height, .01));
                final indicator = tester.widget<AnimatedContainer>(
                    find.byKey(ValueKey('bottom-indicator-$i')));
                expect((indicator.decoration as BoxDecoration).color,
                    isNot(Colors.transparent));
              }
              final textLabels =
                  find.descendant(of: bar, matching: find.byType(Text));
              expect(
                  textLabels.evaluate().length,
                  labels == HayPetNavLabels.all
                      ? 5
                      : labels == HayPetNavLabels.selected
                          ? 1
                          : 0);
              if (scale == 2) {
                if (labels == HayPetNavLabels.all) {
                  for (final compact in [
                    'Home',
                    'Log',
                    'Add',
                    'Stats',
                    'Pics'
                  ]) {
                    expect(
                        find.descendant(of: bar, matching: find.text(compact)),
                        findsOneWidget);
                  }
                } else if (labels == HayPetNavLabels.selected) {
                  expect(find.descendant(of: bar, matching: find.text('Pics')),
                      findsOneWidget);
                }
              }
              await tester.tap(add);
              expect(added, 1);
              expect(
                  tester.getRect(find.byKey(const ValueKey('nav-body'))).bottom,
                  lessThanOrEqualTo(tester.getRect(bar).top));
              expect(tester.takeException(), isNull);
              if (scale == 2 || labels == HayPetNavLabels.all) {
                await _capture(tester,
                    'nav-${brightness.name}-${style.name}-${labels.name}-${scale.toInt()}x');
              }
            } finally {
              semantic.dispose();
            }
          });
        }
      }
    }
  }

  for (final brightness in Brightness.values) {
    for (final (width, scale) in [
      (320.0, 1.0),
      (320.0, 2.0),
      (390.0, 1.0),
      (768.0, 1.0)
    ]) {
      testWidgets('direct accent palette fits $width / $scale / $brightness',
          (tester) async {
        tester.view.physicalSize = Size(width, 820);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final scope = AccountStorageScope.visitor(backendUrl: backend);
        final container = ProviderContainer(overrides: [
          petRepositoryProvider.overrideWithValue(InMemoryPetRepository()),
          accountStorageScopeProvider.overrideWithValue(scope),
          accountSettingsStoreProvider
              .overrideWithValue(AccountSettingsStore(scope)),
          syncChangeStoreProvider
              .overrideWithValue(SyncChangeStore.scoped(scope)),
          eventRepositoryProvider.overrideWithValue(InMemoryEventRepository()),
          weightRepositoryProvider
              .overrideWithValue(InMemoryWeightRepository()),
        ]);
        addTearDown(container.dispose);
        final semantic = tester.ensureSemantics();
        try {
          await tester.pumpWidget(UncontrolledProviderScope(
            container: container,
            child: Consumer(builder: (context, ref, _) {
              final appearance = ref.watch(appearanceProvider);
              return MaterialApp(
                theme: _qaTheme(brightness, appearance),
                locale: const Locale('zh'),
                supportedLocales: AppLocalizations.supportedLocales,
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                builder: (context, child) => RepaintBoundary(
                  key: const ValueKey('appearance-capture'),
                  child: MediaQuery(
                    data: MediaQuery.of(context).copyWith(
                      textScaler: TextScaler.linear(scale),
                    ),
                    child: child!,
                  ),
                ),
                home: const ThemeSettingsScreen(),
              );
            }),
          ));
          await tester.pumpAndSettle();
          final palette = find.byKey(const ValueKey('theme-color-palette'));
          await tester.scrollUntilVisible(palette, 180,
              scrollable: find.byType(Scrollable).first);
          await tester.ensureVisible(palette);
          await tester.pumpAndSettle();
          final dots = [
            for (final accent in HayPetAccent.values)
              find.byKey(ValueKey('theme-accent-${accent.name}')),
          ];
          final rects = <Rect>[];
          for (final dot in dots) {
            final rect = tester.getRect(dot);
            expect(rect.width, greaterThanOrEqualTo(48));
            expect(rect.height, greaterThanOrEqualTo(48));
            expect(rects.any(rect.overlaps), isFalse);
            rects.add(rect);
          }
          final rows = rects.map((rect) => rect.center.dy).toSet();
          expect(rows, hasLength(1));
          final scroll = find.byKey(const ValueKey('theme-accent-scroll'));
          expect(tester.widget<SingleChildScrollView>(scroll).scrollDirection,
              Axis.horizontal);
          for (final dot in dots) {
            await tester.ensureVisible(dot);
            await tester.pumpAndSettle();
            expect(dot.hitTestable(), findsOneWidget);
          }
          expect(tester.getRect(find.text('主题色')).left,
              closeTo(tester.getRect(palette).left + 16, .5));

          final target = brightness == Brightness.dark
              ? HayPetAccent.teal
              : HayPetAccent.rose;
          final dot = find.byKey(ValueKey('theme-accent-${target.name}'));
          await tester.ensureVisible(dot);
          await tester.pumpAndSettle();
          await tester.tap(dot);
          await tester.pumpAndSettle();
          expect(container.read(appearanceProvider).accent, target);
          expect(
              find.byKey(const ValueKey('haypet-select-wheel')), findsNothing);
          expect(find.byType(PopupMenuItem), findsNothing);
          final semantics = tester.widget<Semantics>(find
              .descendant(
                of: dot,
                matching: find.byType(Semantics),
              )
              .first);
          expect(semantics.properties.selected, isTrue);
          expect(
              find.descendant(
                  of: dot, matching: find.byIcon(Icons.check_rounded)),
              findsOneWidget);
          final current = tester
              .widget<Text>(find.byKey(const ValueKey('theme-current-accent')));
          expect(current.data, brightness == Brightness.dark ? '潮汐青' : '莓粉');
          final expected = HayPetTheme.forBrightness(brightness,
                  appearance: HayPetAppearance(accent: target))
              .colorScheme
              .primary;
          expect(Theme.of(tester.element(dot)).colorScheme.primary, expected);
          expect(tester.takeException(), isNull);
          await _capture(tester,
              'palette-${brightness.name}-${width.toInt()}-${scale.toInt()}x');
        } finally {
          semantic.dispose();
        }
      });
    }
  }

  testWidgets(
      'theme preferences are accessible from Settings and affect real preview',
      (tester) async {
    tester.view.physicalSize = const Size(320, 820);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final scope = AccountStorageScope.visitor(backendUrl: backend);
    final container = ProviderContainer(overrides: [
      petRepositoryProvider.overrideWithValue(InMemoryPetRepository()),
      syncChangeStoreProvider.overrideWithValue(SyncChangeStore.scoped(scope)),
      eventRepositoryProvider.overrideWithValue(InMemoryEventRepository()),
      weightRepositoryProvider.overrideWithValue(InMemoryWeightRepository()),
      accountStorageScopeProvider.overrideWithValue(scope),
      accountSettingsStoreProvider
          .overrideWithValue(AccountSettingsStore(scope)),
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: Consumer(builder: (context, ref, _) {
        final appearance = ref.watch(appearanceProvider);
        return MaterialApp(
          theme: _qaTheme(Brightness.light, appearance),
          darkTheme: _qaTheme(Brightness.dark, appearance),
          themeMode: ref.watch(settingsProvider).materialThemeMode,
          locale: const Locale('zh'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          builder: (context, child) => RepaintBoundary(
            key: const ValueKey('appearance-capture'),
            child: child!,
          ),
          home: const SettingsScreen(),
        );
      }),
    ));
    await tester.pumpAndSettle();
    final settingsEntry = find.byKey(const ValueKey('settings-theme'));
    await tester.scrollUntilVisible(settingsEntry, 200);
    await tester.tap(settingsEntry);
    await tester.pumpAndSettle();
    final preview = find.byKey(const ValueKey('theme-navigation-preview'));
    expect(preview, findsOneWidget);
    await _capture(tester, 'theme-settings-default-light');
    Future<void> reveal(Finder target, {double direction = 160}) async {
      if (target.evaluate().isEmpty) {
        await tester.scrollUntilVisible(target, direction,
            scrollable: find.byType(Scrollable).first);
      } else {
        await tester.ensureVisible(target);
      }
      await tester.pumpAndSettle();
    }

    Future<void> choose(String key, int optionIndex, String label) async {
      final trigger = find.byKey(ValueKey(key));
      await reveal(trigger);
      await tester.pumpAndSettle();
      await tester.tap(trigger);
      await tester.pumpAndSettle();
      final wheel = find.byKey(const ValueKey('haypet-select-wheel'));
      final target =
          find.byKey(ValueKey('haypet-select-wheel-option-$optionIndex'));
      expect(wheel, findsOneWidget);
      final before = container.read(appearanceProvider);
      final beforeMode = container.read(settingsProvider).themeMode;
      final list =
          tester.widget<ListWheelScrollView>(find.byType(ListWheelScrollView));
      final controller = list.controller as FixedExtentScrollController;
      if (target.hitTestable().evaluate().isEmpty) {
        final direction = optionIndex > controller.selectedItem ? -1.0 : 1.0;
        await tester.drag(wheel, Offset(0, direction * list.itemExtent));
        await tester.pumpAndSettle();
      }
      expect(target.hitTestable(), findsOneWidget, reason: label);
      await tester.tap(target);
      await tester.pumpAndSettle();
      expect(container.read(appearanceProvider), before,
          reason: 'Unconfirmed wheel choice is not persisted');
      expect(container.read(settingsProvider).themeMode, beforeMode);
      await tester.tap(find.byKey(const ValueKey('haypet-select-confirm')));
      await tester.pumpAndSettle();
      expect(wheel, findsNothing);
    }

    Future<void> toggle(String key) async {
      final root = find.byKey(ValueKey(key));
      await reveal(root);
      await tester.pumpAndSettle();
      final tile =
          find.descendant(of: root, matching: find.byType(SwitchListTile));
      expect(tile, findsOneWidget);
      await tester.tap(tile);
      await tester.pumpAndSettle();
    }

    await reveal(find.byKey(const ValueKey('theme-mode-dark')));
    final darkSwitch = find.descendant(
        of: find.byKey(const ValueKey('theme-mode-dark')),
        matching: find.byType(SwitchListTile));
    expect(tester.widget<SwitchListTile>(darkSwitch).onChanged, isNull);
    await toggle('theme-mode-system');
    expect(container.read(settingsProvider).themeMode, HayPetThemeMode.light);
    await toggle('theme-mode-dark');
    expect(container.read(settingsProvider).themeMode, HayPetThemeMode.dark);
    await reveal(preview, direction: -160);
    await tester.pumpAndSettle();
    await _capture(tester, 'theme-settings-default-dark');
    await toggle('theme-mode-dark');
    expect(container.read(settingsProvider).themeMode, HayPetThemeMode.light);
    for (final accent in [...HayPetAccent.values, HayPetAccent.blue]) {
      final colorDot = find.byKey(ValueKey('theme-accent-${accent.name}'));
      await reveal(colorDot);
      await tester.pumpAndSettle();
      expect(colorDot.hitTestable(), findsOneWidget);
      await tester.tap(colorDot);
      await tester.pumpAndSettle();
      expect(container.read(appearanceProvider).accent, accent);
      expect(find.byKey(const ValueKey('haypet-select-wheel')), findsNothing);
      final expected = HayPetTheme.forBrightness(Brightness.light,
              appearance: HayPetAppearance(accent: accent))
          .colorScheme
          .primary;
      expect(Theme.of(tester.element(colorDot)).colorScheme.primary, expected);
    }
    expect(container.read(appearanceProvider).accent, HayPetAccent.blue);
    await reveal(preview, direction: -160);
    expect(Theme.of(tester.element(preview)).colorScheme.primary,
        const Color(0xFF2857C8));
    await toggle('theme-navigation-style');
    await toggle('theme-navigation-labels');
    await toggle('theme-navigation-capsule');
    await choose('theme-navigation-motion', 0, '跟随系统');
    expect(
        container.read(appearanceProvider).tabMotion, HayPetTabMotion.system);
    await choose('theme-navigation-motion', 1, '平移过渡');
    final appearance = container.read(appearanceProvider);
    expect(appearance.style, HayPetNavStyle.floating);
    expect(appearance.labels, HayPetNavLabels.icons);
    expect(appearance.tabMotion, HayPetTabMotion.slide);
    expect(appearance.selectedCapsule, isTrue);
    await toggle('theme-predictive-back');
    expect(container.read(appearanceProvider).predictiveBack, isFalse);
    expect(
        HayPetTheme.forBrightness(Brightness.light,
                appearance: container.read(appearanceProvider))
            .pageTransitionsTheme
            .builders[TargetPlatform.android],
        isA<ZoomPageTransitionsBuilder>());
    await reveal(preview, direction: -160);
    await tester.pumpAndSettle();
    await _capture(tester, 'theme-settings-blue-floating-light');

    final reset = find.byKey(const ValueKey('theme-reset-local'));
    await reveal(reset);
    await tester.pumpAndSettle();
    await tester.tap(reset);
    await tester.pumpAndSettle();
    expect(container.read(appearanceProvider), const HayPetAppearance());
    expect(container.read(settingsProvider).themeMode, HayPetThemeMode.light);
    expect(tester.takeException(), isNull);
  });
}
