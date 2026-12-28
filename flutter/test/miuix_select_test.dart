import 'dart:io';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/providers/ai_settings_provider.dart';
import 'package:haypet_mobile/providers/data_mode_provider.dart';
import 'package:haypet_mobile/providers/session_providers.dart';
import 'package:haypet_mobile/repositories/repository_source.dart';
import 'package:haypet_mobile/screens/settings/ai_settings_screen.dart';
import 'package:haypet_mobile/screens/settings/developer_settings_screen.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/providers/database_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:haypet_mobile/models/pet.dart';
import 'package:haypet_mobile/providers/pet_providers.dart';
import 'package:haypet_mobile/repositories/in_memory_pet_repository.dart';
import 'package:haypet_mobile/screens/pet_profile/pet_profile_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/l10n/app_localizations.dart';
import 'package:haypet_mobile/theme/theme.dart';
import 'package:haypet_mobile/widgets/common/miuix_select.dart';

Future<void> _capture(WidgetTester tester, String name) async {
  if (kIsWeb) return;
  final output = Platform.environment['HAYPET_SELECT_QA_DIR'];
  if (output == null) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey('profile-selector-capture')));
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
    if (kIsWeb || Platform.environment['HAYPET_SELECT_QA_DIR'] == null) return;
    for (final entry in const [
      ('HAYPET_SELECT_QA_FONT', 'Noto Sans SC'),
      ('HAYPET_SELECT_QA_ICON_FONT', 'MaterialIcons'),
    ]) {
      final path = Platform.environment[entry.$1];
      if (path == null) continue;
      final loader = FontLoader(entry.$2);
      loader.addFont(File(path).readAsBytes().then(ByteData.sublistView));
      await loader.load();
    }
  });

  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final brightness in Brightness.values) {
    testWidgets(
        'real profile selector saves pet type and keeps custom fields $brightness',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final database = AppDatabase.memory();
      addTearDown(database.close);
      final repository = InMemoryPetRepository();
      await repository.createPet(const PetDraft(
          name: 'QA宠物',
          type: 'parrot',
          contractDate: '2025-01-01',
          acquisitionPrice: 123.45));
      var theme =
          brightness == Brightness.light ? HayPetTheme.light : HayPetTheme.dark;
      if (!kIsWeb && Platform.environment['HAYPET_SELECT_QA_FONT'] != null) {
        theme = theme.copyWith(
            textTheme: theme.textTheme.apply(fontFamily: 'Noto Sans SC'),
            primaryTextTheme:
                theme.primaryTextTheme.apply(fontFamily: 'Noto Sans SC'));
      }
      await tester.pumpWidget(RepaintBoundary(
        key: const ValueKey('profile-selector-capture'),
        child: ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(database),
            petRepositoryProvider.overrideWithValue(repository),
          ],
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            locale: const Locale('zh'),
            theme: theme,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            home: const PetProfileScreen(),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      final edit = find.byKey(const ValueKey('profile-edit-type'));
      await tester.scrollUntilVisible(edit, 220,
          scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
      await Scrollable.ensureVisible(tester.element(edit), alignment: .3);
      await tester.pumpAndSettle();
      await _capture(tester, 'profile-basic-${brightness.name}');
      await tester.tap(edit);
      await tester.pumpAndSettle();
      final select = find.byType(HayPetSelect<String>);
      expect(select, findsOneWidget);
      await tester.tap(select);
      await tester.pumpAndSettle();
      await _capture(tester, 'profile-select-${brightness.name}');
      final catIndex = tester
          .widget<HayPetSelect<String>>(select)
          .options
          .indexWhere((option) => option.value == 'cat');
      final wheel = find.byKey(const ValueKey('haypet-select-wheel'));
      final catChoice =
          find.byKey(ValueKey('haypet-select-wheel-option-$catIndex'));
      expect(wheel, findsOneWidget);
      expect(catChoice.hitTestable(), findsOneWidget);
      await tester.tap(catChoice);
      await tester.pumpAndSettle();
      expect((await repository.listPets()).single.type, 'parrot');
      _expectCentered(tester, catIndex);
      await _capture(tester, 'profile-select-preview-${brightness.name}');
      await tester.tap(find.byKey(const ValueKey('haypet-select-confirm')));
      await tester.pumpAndSettle();
      expect(wheel, findsNothing);
      // The form's own Save still owns persistence, not the picker.
      expect((await repository.listPets()).single.type, 'parrot');
      await tester.tap(find.byTooltip('保存'));
      await tester.pumpAndSettle();
      expect((await repository.listPets()).single.type, 'cat');
      expect((await repository.listPets()).single.acquisitionPrice, 123.45);
      expect(tester.takeException(), isNull);
    });
  }

  for (final brightness in Brightness.values) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('centered wheel fits 320dp $brightness at ${scale}x',
          (tester) async {
        tester.view.physicalSize = const Size(320, 820);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        int? value = 30;
        var changes = 0;
        var theme = brightness == Brightness.light
            ? HayPetTheme.light
            : HayPetTheme.dark;
        if (!kIsWeb && Platform.environment['HAYPET_SELECT_QA_FONT'] != null) {
          theme = theme.copyWith(
              textTheme: theme.textTheme.apply(fontFamily: 'Noto Sans SC'),
              primaryTextTheme:
                  theme.primaryTextTheme.apply(fontFamily: 'Noto Sans SC'));
        }
        await tester.pumpWidget(RepaintBoundary(
            key: const ValueKey('profile-selector-capture'),
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              locale: const Locale('zh'),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              theme: theme,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: Scaffold(
                body: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: StatefulBuilder(
                        builder: (context, setState) => HayPetSelect<int?>(
                              label: '有效期',
                              tooltip: '选择有效期',
                              value: value,
                              options: const [
                                HayPetSelectOption(30, '30 天'),
                                HayPetSelectOption(90, '90 天', enabled: false),
                                HayPetSelectOption(null, '永不过期'),
                              ],
                              onChanged: (next) => setState(() {
                                value = next;
                                changes++;
                              }),
                            )),
                  ),
                ),
              ),
            )));
        final control = find.byTooltip('选择有效期');
        expect(tester.getSize(control).height, greaterThanOrEqualTo(48));
        await tester.tap(control);
        await tester.pumpAndSettle();
        _expectCentered(tester, 0);
        final wheel = find.byKey(const ValueKey('haypet-select-wheel'));
        final confirm = find.byKey(const ValueKey('haypet-select-confirm'));
        final cancel = find.byKey(const ValueKey('haypet-select-cancel'));
        final disabled =
            find.byKey(const ValueKey('haypet-select-wheel-option-1'));
        await _capture(
            tester, 'wheel-${brightness.name}-320-${scale.toInt()}x');
        expect(tester.getSize(confirm).height, greaterThanOrEqualTo(48));
        expect(tester.getSize(cancel).height, greaterThanOrEqualTo(48));
        expect(tester.getSize(disabled).height, greaterThanOrEqualTo(48));
        await tester.tap(disabled);
        await tester.pumpAndSettle();
        _expectCentered(tester, 0);
        expect(changes, 0);
        final extent = tester
            .widget<ListWheelScrollView>(find.byType(ListWheelScrollView))
            .itemExtent;
        await tester.drag(wheel, Offset(0, -extent * 2.4));
        await tester.pumpAndSettle();
        _expectCentered(tester, 2);
        expect(changes, 0);
        expect(value, 30);
        await _capture(
            tester, 'wheel-null-${brightness.name}-320-${scale.toInt()}x');
        await tester.tap(confirm);
        await tester.pumpAndSettle();
        expect(value, isNull);
        expect(changes, 1);
        expect(wheel, findsNothing);
        expect(find.text('永不过期'), findsOneWidget);
        await tester.tap(control);
        await tester.pumpAndSettle();
        _expectCentered(tester, 2); // Null is a real selected option.
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
        await tester.pumpAndSettle();
        _expectCentered(tester, 0); // Keyboard skips disabled option.
        await tester.tap(cancel);
        await tester.pumpAndSettle();
        expect(changes, 1);
        expect(value, isNull);
        await tester.tap(control);
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(wheel, findsNothing);
        expect(changes, 1, reason: 'dismiss is not a null-value selection');
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('long lists search and retain stable choice IDs', (tester) async {
    tester.view.physicalSize = const Size(320, 820);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    String? value;
    await tester.pumpWidget(MaterialApp(
      theme: HayPetTheme.light,
      locale: const Locale('zh'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: const TextScaler.linear(2)),
        child: child!,
      ),
      home: Scaffold(
          body: StatefulBuilder(
              builder: (context, setState) => HayPetSelect<String>(
                    tooltip: '选择品种',
                    label: '品种',
                    value: value,
                    options: [
                      for (var i = 0; i < 12; i++)
                        HayPetSelectOption('breed-$i', '品种 $i'),
                      const HayPetSelectOption('unavailable', '停用品种',
                          enabled: false),
                    ],
                    onChanged: (next) => setState(() => value = next),
                  ))),
    ));
    await tester.tap(find.byTooltip('选择品种'));
    await tester.pumpAndSettle();
    final search = find.byKey(const ValueKey('haypet-select-search'));
    expect(search, findsOneWidget);
    await tester.enterText(search, '无搜索结果');
    await tester.pumpAndSettle();
    expect(find.text('暂无数据'), findsOneWidget);
    await tester.enterText(search, '停用');
    await tester.pumpAndSettle();
    await tester.tap(find.text('停用品种'));
    await tester.pumpAndSettle();
    expect(value, isNull);
    expect(search, findsOneWidget);
    await tester.enterText(search, '品种 11');
    await tester.pumpAndSettle();
    await tester.tap(find.byWidgetPredicate(
        (widget) => widget is Text && widget.data == '品种 11'));
    await tester.pumpAndSettle();
    expect(value, 'breed-11');
    expect(find.text('品种 11'), findsOneWidget);
    expect(search, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('disabled and empty selectors do not open', (tester) async {
    var changes = 0;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Column(
      children: [
        const HayPetSelect<String>(
          tooltip: 'Disabled',
          value: 'a',
          options: [HayPetSelectOption('a', 'Alpha')],
          onChanged: null,
        ),
        HayPetSelect<String>(
          tooltip: 'Empty',
          value: null,
          options: const [],
          onChanged: (_) => changes++,
        ),
      ],
    ))));
    await tester.tap(find.byTooltip('Disabled'));
    await tester.tap(find.byTooltip('Empty'));
    await tester.pumpAndSettle();
    expect(changes, 0);
    expect(
        find.byType(PopupMenuItem<HayPetSelectOption<String>>), findsNothing);
    expect(find.byType(BottomSheet), findsNothing);
  });

  testWidgets('disabled current choice, system Back and keyboard confirm',
      (tester) async {
    int? value = 2;
    var changes = 0;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: StatefulBuilder(
      builder: (context, setState) => HayPetSelect<int>(
        tooltip: 'Destination',
        value: value,
        options: const [
          HayPetSelectOption(1, 'Alpha'),
          HayPetSelectOption(2, 'Unavailable', enabled: false),
          HayPetSelectOption(3, 'Beta'),
        ],
        onChanged: (next) => setState(() {
          value = next;
          changes++;
        }),
      ),
    ))));
    final trigger = find.byTooltip('Destination');
    final confirm = find.byKey(const ValueKey('haypet-select-confirm'));
    final wheel = find.byKey(const ValueKey('haypet-select-wheel'));
    await tester.tap(trigger);
    await tester.pumpAndSettle();
    _expectCentered(tester, 1);
    expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    _expectCentered(tester, 2);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(wheel, findsNothing);
    expect(changes, 0);
    expect(value, 2);
    await tester.tap(trigger);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    _expectCentered(tester, 0);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(value, 1);
    expect(changes, 1);
    expect(wheel, findsNothing);
  });

  testWidgets('actual create pet form selects type, breed, color and gender',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final database = AppDatabase.memory();
    addTearDown(database.close);
    final repository = InMemoryPetRepository();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(database),
        petRepositoryProvider.overrideWithValue(repository),
      ],
      child: const MaterialApp(
        locale: Locale('zh'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: PetProfileScreen(),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('添加宠物'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'QA 创建宠物');
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    for (final field in [
      ('类型', 'cat'),
      ('品种', 'british_shorthair'),
      ('颜色', 'blue'),
      ('性别', 'male'),
    ]) {
      await _choose<String>(tester, find.byTooltip(field.$1), field.$2);
    }
    expect(await repository.listPets(), isEmpty);
    final save = find.byKey(const ValueKey('pet-form-save'));
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    expect(save.hitTestable(), findsOneWidget);
    await tester.tap(save);
    await tester.pumpAndSettle();
    final pet = (await repository.listPets()).single;
    expect(pet.type, 'cat');
    expect(pet.species, 'british_shorthair');
    expect(pet.color, 'blue');
    expect(pet.gender, 'male');
    expect(tester.takeException(), isNull);
  });

  testWidgets('actual AI provider editor only replaces preset on confirmation',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const provider = AIProviderConfig(
      id: 'qa-provider',
      name: 'QA OpenAI',
      type: AIProviderType.openai,
      baseUrl: 'https://qa.example.invalid/v1',
      apiKey: '',
      textModel: 'qa-text',
      visionModel: 'qa-vision',
    );
    SharedPreferences.setMockInitialValues({
      'aiProviders': jsonEncode([provider.toJson()]),
    });
    final mock =
        MockClient((_) async => throw StateError('no network allowed'));
    addTearDown(mock.close);
    final container = ProviderContainer(overrides: [
      aiSettingsProvider.overrideWith((ref) => AISettingsNotifier(mock)),
    ]);
    addTearDown(container.dispose);
    await container.read(aiSettingsProvider.notifier).load();
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        locale: const Locale('zh'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: Builder(
            builder: (context) => Scaffold(
                    body: TextButton(
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) =>
                          AIProviderEditScreen(providerId: provider.id))),
                  child: const Text('Open AI edit'),
                ))),
      ),
    ));
    await tester.pumpAndSettle();
    expect(container.read(aiSettingsProvider).providers.map((p) => p.id),
        contains(provider.id));
    await tester.tap(find.text('Open AI edit'));
    await tester.pumpAndSettle();
    expect(find.byType(AIProviderEditScreen), findsOneWidget);
    expect(find.text('未找到服务商'), findsNothing);
    final type = find.byType(HayPetSelect<AIProviderType>);
    expect(type, findsOneWidget);
    await _choose<AIProviderType>(
        tester, find.byTooltip('类型'), AIProviderType.claude);
    expect(container.read(aiSettingsProvider).providers.single.type,
        AIProviderType.openai);
    final save = find.widgetWithText(FilledButton, '保存');
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(container.read(aiSettingsProvider).providers.single.type,
        AIProviderType.claude);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'actual MCP expiry form confirms nullable option before API request',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    Map<String, dynamic>? requestBody;
    final client = MockClient((request) async {
      if (request.method == 'POST') {
        expect(request.url.path, endsWith('/pats'));
        requestBody = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response('{"token":"QA-MOCK-TOKEN"}', 200);
      }
      if (request.url.path.endsWith('/pats')) return http.Response('[]', 200);
      if (request.url.path.endsWith('/mcp-calls')) {
        return http.Response('{"items":[]}', 200);
      }
      if (request.url.path.endsWith('/mcp-calls/stats')) {
        return http.Response('{}', 200);
      }
      throw StateError('Unexpected mock request');
    });
    addTearDown(client.close);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        dataModeProvider.overrideWithValue(const DataModeInfo(
          sessionMode: SessionMode.real,
          repositorySource: RepositorySource.remote,
          storageLabel: 'api',
          displayLabel: 'QA mock',
          description: 'isolated test',
          isPersistent: true,
        )),
        accountApiClientProvider.overrideWithValue(ApiClient(
          baseUrl: 'https://qa.example.invalid/api/v1',
          httpClient: client,
        )),
      ],
      child: const MaterialApp(
        locale: Locale('zh'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: DeveloperSettingsScreen(),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('新建 PAT'));
    await tester.pumpAndSettle();
    await _choose<int?>(tester, find.byTooltip('有效期'), null);
    expect(requestBody, isNull);
    await tester.tap(find.widgetWithText(FilledButton, '创建'));
    await tester.pumpAndSettle();
    expect(requestBody, isNotNull);
    expect(requestBody!.containsKey('expires_in_days'), isTrue);
    expect(requestBody!['expires_in_days'], isNull);
    expect(requestBody!['scopes'], ['mcp:read']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('preference child explicitly opts into wheel instead of popup',
      (tester) async {
    String? value;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: HayPetSelect<String>(
      tooltip: 'Appearance',
      value: 'light',
      wheel: true,
      options: const [
        HayPetSelectOption('light', 'Light'),
        HayPetSelectOption('dark', 'Dark')
      ],
      onChanged: (next) => value = next,
      child: const ListTile(title: Text('Theme')),
    ))));
    await _choose<String>(tester, find.byTooltip('Appearance'), 'dark');
    expect(value, 'dark');
  });

  testWidgets('compact toolbar keeps direct selection and one-off action',
      (tester) async {
    String? picked;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: HayPetSelect<String>(
      tooltip: 'Period',
      value: 'month',
      options: const [
        HayPetSelectOption('month', 'Month'),
        HayPetSelectOption('year', 'Year'),
        HayPetSelectOption('latest', 'Latest', isAction: true),
      ],
      onChanged: (value) => picked = value,
      child: const SizedBox(height: 48, child: Text('Choose period')),
    ))));
    await tester.tap(find.byTooltip('Period'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('haypet-select-wheel')), findsNothing);
    await tester.tap(find.text('Latest'));
    await tester.pumpAndSettle();
    expect(picked, 'latest');
    expect(
        find.byType(PopupMenuItem<HayPetSelectOption<String>>), findsNothing);
  });
}

void _expectCentered(WidgetTester tester, int index) {
  final wheel =
      tester.widget<ListWheelScrollView>(find.byType(ListWheelScrollView));
  final controller = wheel.controller! as FixedExtentScrollController;
  expect(controller.selectedItem, index);
  final band = find.byKey(const ValueKey('haypet-select-wheel-band'));
  final row = find.byKey(ValueKey('haypet-select-wheel-option-$index'));
  expect(row.hitTestable(), findsOneWidget);
  expect((tester.getCenter(row).dy - tester.getCenter(band).dy).abs(),
      lessThan(1));
  expect(tester.widget<Semantics>(row).properties.selected, isTrue);
}

/// Use real touch/scroll and confirmation (or searchable selection) for
/// product form controls. No controller jump, callback invocation or fake value.
Future<void> _choose<T>(WidgetTester tester, Finder trigger, T selected) async {
  await tester.ensureVisible(trigger);
  await tester.pumpAndSettle();
  expect(trigger.hitTestable(), findsOneWidget);
  final controlFinder =
      find.ancestor(of: trigger, matching: find.byType(HayPetSelect<T>));
  final control = tester.widget<HayPetSelect<T>>(controlFinder);
  final initial = control.value;
  final index =
      control.options.indexWhere((choice) => choice.value == selected);
  expect(index, greaterThanOrEqualTo(0));
  final option = control.options[index];
  await tester.tap(trigger);
  await tester.pumpAndSettle();
  final search = find.byKey(const ValueKey('haypet-select-search'));
  if (search.evaluate().isNotEmpty) {
    await tester.enterText(search, option.label);
    await tester.pumpAndSettle();
    final row = find.descendant(
        of: find.byType(BottomSheet).last, matching: find.text(option.label));
    expect(row.hitTestable(), findsOneWidget);
    await tester.tap(row);
    await tester.pumpAndSettle();
    return;
  }
  final wheel = find.byKey(const ValueKey('haypet-select-wheel'));
  expect(wheel, findsOneWidget);
  final target = find.byKey(ValueKey('haypet-select-wheel-option-$index'));
  final list =
      tester.widget<ListWheelScrollView>(find.byType(ListWheelScrollView));
  final controller = list.controller! as FixedExtentScrollController;
  for (var i = 0; i < 8 && target.hitTestable().evaluate().isEmpty; i++) {
    final direction = (index - controller.selectedItem).sign;
    if (direction == 0) break;
    await tester.timedDrag(wheel, Offset(0, -direction * list.itemExtent),
        const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
  }
  expect(target.hitTestable(), findsOneWidget);
  await tester.tap(target);
  await tester.pumpAndSettle();
  _expectCentered(tester, index);
  // Read the live caller widget while the route is still open.
  expect(tester.widget<HayPetSelect<T>>(controlFinder).value, initial);
  final confirm = find.byKey(const ValueKey('haypet-select-confirm'));
  expect(confirm.hitTestable(), findsOneWidget);
  await tester.tap(confirm);
  await tester.pumpAndSettle();
  expect(wheel, findsNothing);
}
