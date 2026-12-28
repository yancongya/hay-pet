import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:haypet_mobile/models/pet.dart';
import 'package:haypet_mobile/providers/pet_providers.dart';
import 'package:haypet_mobile/repositories/in_memory_pet_repository.dart';
import 'package:haypet_mobile/screens/pet_profile/pet_profile_screen.dart';
import 'package:haypet_mobile/providers/database_providers.dart';
import 'package:haypet_mobile/providers/media_access_provider.dart';
import 'package:haypet_mobile/services/media_access_service.dart';
import 'package:haypet_mobile/services/media_use.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:haypet_mobile/theme/theme.dart';
import 'package:haypet_mobile/l10n/app_localizations.dart';
import 'package:haypet_mobile/widgets/record/category_icon_widget.dart';
import 'package:haypet_mobile/widgets/common/miuix_segmented_control.dart';
import 'package:haypet_mobile/widgets/record/custom_category_dialog.dart';
import 'package:haypet_mobile/widgets/record/record_form_dialog.dart';
import 'record_form_dialog_contract_test.dart' show pumpComposer;

Future<void> capture(WidgetTester tester, String name) async {
  if (kIsWeb) return;
  final output = Platform.environment['HAYPET_FORM_QA_DIR'];
  if (output == null) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const ValueKey('form-audit-capture')),
  );
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1);
    try {
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await Directory(output).create(recursive: true);
      await File('$output/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
    } finally {
      image.dispose();
    }
  });
}

void main() {
  setUpAll(() async {
    if (kIsWeb || Platform.environment['HAYPET_FORM_QA_DIR'] == null) return;
    for (final item in const [
      ('HAYPET_FORM_QA_FONT', 'Noto Sans SC'),
      ('HAYPET_FORM_QA_ICON_FONT', 'MaterialIcons'),
      ('HAYPET_FORM_QA_LUCIDE_FONT', 'packages/lucide_icons_flutter/Lucide'),
    ]) {
      final path = Platform.environment[item.$1];
      if (path == null) continue;
      final loader = FontLoader(item.$2);
      loader.addFont(File(path).readAsBytes().then(ByteData.sublistView));
      await loader.load();
    }
  });

  for (final brightness in Brightness.values) {
    for (final scale in [1.0, 2.0]) {
      testWidgets(
        'real custom category and nested icons $brightness / $scale',
        (tester) async {
          tester.view.physicalSize = Size(scale == 2 ? 320 : 390, 844);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          var theme = brightness == Brightness.dark
              ? HayPetTheme.dark
              : HayPetTheme.light;
          if (!kIsWeb && Platform.environment['HAYPET_FORM_QA_FONT'] != null) {
            theme = theme.copyWith(
              textTheme: theme.textTheme.apply(fontFamily: 'Noto Sans SC'),
            );
          }
          ({String name, String iconName, Color color})? result;
          await tester.pumpWidget(
            RepaintBoundary(
              key: const ValueKey('form-audit-capture'),
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: theme,
                locale: const Locale('zh'),
                supportedLocales: AppLocalizations.supportedLocales,
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(textScaler: TextScaler.linear(scale)),
                  child: child!,
                ),
                home: Builder(
                  builder: (context) => Scaffold(
                    body: TextButton(
                      onPressed: () async =>
                          result = await CustomCategoryDialog.show(context),
                      child: const Text('Open'),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.tap(find.text('Open'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await capture(
            tester,
            'custom-category-${brightness.name}-${scale.toInt()}x',
          );
          expect(tester.getSize(find.text('添加')).height, greaterThan(0));
          final input = find.byType(TextField);
          await tester.enterText(input, '喂养');
          await tester.pumpAndSettle();
          tester.view.viewInsets = const FakeViewPadding(bottom: 300);
          addTearDown(tester.view.resetViewInsets);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          tester.view.resetViewInsets();
          await tester.pumpAndSettle();
          await tester.tap(find.byType(CategoryIconWidget));
          await tester.pumpAndSettle();
          expect(find.text('选择图标'), findsOneWidget);
          final icon = find.byKey(const ValueKey('category-icon-Box'));
          expect(icon, findsOneWidget);
          expect(tester.getSize(icon).width, greaterThanOrEqualTo(48));
          expect(tester.getSize(icon).height, greaterThanOrEqualTo(48));
          final material = tester.widget<Material>(
            find.ancestor(of: icon, matching: find.byType(Material)).first,
          );
          expect(material.color, theme.colorScheme.primaryContainer);
          await capture(
            tester,
            'category-icons-${brightness.name}-${scale.toInt()}x',
          );
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
          expect(find.byType(CustomCategoryDialog), findsOneWidget);
          expect(tester.widget<TextField>(input).controller!.text, '喂养');
          await tester.tap(find.byType(CategoryIconWidget));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('category-icon-Scale')));
          await tester.pumpAndSettle();
          expect(
            tester
                .widget<CategoryIconWidget>(find.byType(CategoryIconWidget))
                .iconName,
            'Scale',
          );
          final add = find.widgetWithText(FilledButton, '添加');
          expect(tester.getSize(add).height, greaterThanOrEqualTo(48));
          await tester.ensureVisible(add);
          await tester.tap(add);
          await tester.pumpAndSettle();
          expect(result?.name, '喂养');
          expect(result?.iconName, 'Scale');
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
  for (final brightness in Brightness.values) {
    testWidgets('real profile date editor $brightness', (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(320, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final database = AppDatabase.memory();
      addTearDown(database.close);
      final repository = InMemoryPetRepository();
      await repository.createPet(
        const PetDraft(name: 'QA小鸟', type: 'parrot', birthDate: '2024-03-03'),
      );
      var theme =
          brightness == Brightness.dark ? HayPetTheme.dark : HayPetTheme.light;
      if (!kIsWeb && Platform.environment['HAYPET_FORM_QA_FONT'] != null) {
        theme = theme.copyWith(
          textTheme: theme.textTheme.apply(fontFamily: 'Noto Sans SC'),
        );
      }
      await tester.pumpWidget(
        RepaintBoundary(
          key: const ValueKey('form-audit-capture'),
          child: ProviderScope(
            overrides: [
              databaseProvider.overrideWithValue(database),
              petRepositoryProvider.overrideWithValue(repository),
            ],
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: theme,
              locale: const Locale('zh'),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: const TextScaler.linear(2)),
                child: child!,
              ),
              home: const PetProfileScreen(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final edit = find.byKey(const ValueKey('profile-edit-birthDate'));
      await tester.scrollUntilVisible(
        edit,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await Scrollable.ensureVisible(tester.element(edit), alignment: .3);
      await tester.pumpAndSettle();
      await tester.tap(edit);
      await tester.pumpAndSettle();
      final date = find.byKey(const ValueKey('profile-date-birthDate'));
      final clear = find.byKey(const ValueKey('profile-clear-date-birthDate'));
      await Scrollable.ensureVisible(tester.element(date), alignment: .3);
      await tester.pumpAndSettle();
      expect(tester.getSize(date).height, greaterThanOrEqualTo(48));
      expect(tester.getSize(clear).height, greaterThanOrEqualTo(48));
      expect(tester.takeException(), isNull);
      await capture(tester, 'profile-date-${brightness.name}-2x');
      await tester.tap(date);
      await tester.pumpAndSettle();
      expect(find.byType(DatePickerDialog), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect((await repository.listPets()).single.birthDate, '2024-03-03');
      await tester.ensureVisible(clear);
      await tester.tap(clear);
      await tester.pumpAndSettle();
      final save = find.byTooltip('保存');
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect((await repository.listPets()).single.birthDate, isNull);
      expect(tester.takeException(), isNull);
    });
  }
  for (final brightness in Brightness.values) {
    testWidgets('real record composer renders task controls $brightness',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final scale = brightness == Brightness.dark ? 2.0 : 1.0;
      tester.view.physicalSize = Size(scale == 2 ? 320 : 390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final database = AppDatabase.memory();
      addTearDown(database.close);
      final media = MediaAccessService(
        client: ApiClient(baseUrl: 'https://example.test/api/v1'),
        isCurrentSession: () => true,
        localUseFactory: (kind, {sources = const []}) async => MediaUse(),
      );
      addTearDown(media.dispose);
      var theme =
          brightness == Brightness.dark ? HayPetTheme.dark : HayPetTheme.light;
      if (!kIsWeb && Platform.environment['HAYPET_FORM_QA_FONT'] != null) {
        theme = theme.copyWith(
            textTheme: theme.textTheme.apply(fontFamily: 'Noto Sans SC'));
      }
      await tester.pumpWidget(RepaintBoundary(
        key: const ValueKey('form-audit-capture'),
        child: ProviderScope(
            overrides: [
              databaseProvider.overrideWithValue(database),
              mediaAccessProvider.overrideWithValue(media),
            ],
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: theme,
              locale: const Locale('zh'),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: const RecordFormDialog(),
            )),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('record-tab-event')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('打卡任务'));
      await tester.pumpAndSettle();
      await capture(tester, 'record-task-${brightness.name}-${scale.toInt()}x');
      expect(tester.takeException(), isNull);
      final weekly = find.widgetWithText(ChoiceChip, '每周');
      await tester.ensureVisible(weekly);
      await tester.tap(weekly);
      await tester.pumpAndSettle();
      expect(tester.widget<ChoiceChip>(weekly).selected, isTrue);
      expect(tester.getSize(weekly).height, greaterThanOrEqualTo(48));
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('record task recurrence keeps shared selected controls', (
    tester,
  ) async {
    await pumpComposer(tester);
    await tester.tap(find.byKey(const ValueKey('record-tab-event')));
    await tester.pumpAndSettle();
    expect(
        tester
            .widget<HayPetSegmentedControl<bool>>(
                find.byType(HayPetSegmentedControl<bool>))
            .value,
        isFalse);
    await tester.tap(find.text('打卡任务'));
    await tester.pumpAndSettle();
    expect(
        tester
            .widget<HayPetSegmentedControl<bool>>(
                find.byType(HayPetSegmentedControl<bool>))
            .value,
        isTrue);
    final daily = find.widgetWithText(ChoiceChip, '每天');
    final weekly = find.widgetWithText(ChoiceChip, '每周');
    expect(daily, findsOneWidget);
    await tester.tap(weekly);
    await tester.pumpAndSettle();
    expect(tester.widget<ChoiceChip>(weekly).selected, isTrue);
    expect(tester.widget<ChoiceChip>(daily).selected, isFalse);
    expect(tester.getSize(weekly).height, greaterThanOrEqualTo(48));
    expect(tester.takeException(), isNull);
  });
  testWidgets(
      'record task recurrence keeps shared selected controls at 320dp 2x', (
    tester,
  ) async {
    await pumpComposer(tester);
    tester.view.physicalSize = const Size(320, 720);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('record-tab-event')));
    await tester.pumpAndSettle();
    expect(
        tester
            .widget<HayPetSegmentedControl<bool>>(
                find.byType(HayPetSegmentedControl<bool>))
            .value,
        isFalse);
    await tester.tap(find.text('打卡任务'));
    await tester.pumpAndSettle();
    expect(
        tester
            .widget<HayPetSegmentedControl<bool>>(
                find.byType(HayPetSegmentedControl<bool>))
            .value,
        isTrue);
    final daily = find.widgetWithText(ChoiceChip, '每天');
    final weekly = find.widgetWithText(ChoiceChip, '每周');
    expect(daily, findsOneWidget);
    await tester.ensureVisible(weekly);
    await tester.tap(weekly);
    await tester.pumpAndSettle();
    expect(tester.widget<ChoiceChip>(weekly).selected, isTrue);
    expect(tester.widget<ChoiceChip>(daily).selected, isFalse);
    expect(tester.getSize(weekly).height, greaterThanOrEqualTo(48));
    expect(tester.takeException(), isNull);
  });
}
