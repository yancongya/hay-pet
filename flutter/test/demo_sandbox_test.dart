import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/l10n/app_localizations.dart';
import 'package:haypet_mobile/models/event_record.dart';
import 'package:haypet_mobile/models/expense_record.dart';
import 'package:haypet_mobile/models/pet.dart';
import 'package:haypet_mobile/models/record_type.dart';
import 'package:haypet_mobile/models/weight_record.dart';
import 'package:haypet_mobile/providers/account_storage_providers.dart';
import 'package:haypet_mobile/providers/database_providers.dart';
import 'package:haypet_mobile/providers/data_mode_provider.dart';
import 'package:haypet_mobile/providers/event_providers.dart';
import 'package:haypet_mobile/providers/expense_providers.dart';
import 'package:haypet_mobile/providers/media_access_provider.dart';
import 'package:haypet_mobile/providers/pet_providers.dart';
import 'package:haypet_mobile/providers/record_form_provider.dart';
import 'package:haypet_mobile/providers/portable_backup_provider.dart';
import 'package:haypet_mobile/providers/sync_backup_provider.dart';
import 'package:haypet_mobile/providers/session_providers.dart';
import 'package:haypet_mobile/providers/unified_records_provider.dart';
import 'package:haypet_mobile/providers/weight_providers.dart';
import 'package:haypet_mobile/repositories/in_memory_event_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_expense_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_weight_repository.dart';
import 'package:haypet_mobile/screens/home/home_screen.dart';
import 'package:haypet_mobile/screens/settings/data_management_detail_screens.dart';
import 'package:haypet_mobile/screens/settings/sync_backup_screen.dart';
import 'package:haypet_mobile/services/media_access_service.dart';
import 'package:haypet_mobile/services/media_use.dart';
import 'package:haypet_mobile/widgets/record/record_form_dialog.dart';
import 'package:haypet_mobile/widgets/stat_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _loadRecords(ProviderContainer container) async {
  await container.read(petStateProvider.notifier).loadPets();
  await Future.wait([
    container.read(weightStateProvider.notifier).loadWeights(),
    container.read(expenseStateProvider.notifier).loadExpenses(),
    container.read(eventStateProvider.notifier).loadEvents(),
  ]);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('old weights stay in latest history without changing chart range', () {
    final now = DateTime.now();
    final state = WeightState(records: [
      WeightRecord(
        id: 'newer',
        petId: 'pet',
        weight: 0.043,
        unit: 'kg',
        date: '2000-07-02',
        createdAt: now,
        updatedAt: now,
      ),
      WeightRecord(
        id: 'older',
        petId: 'pet',
        weight: 42,
        unit: 'g',
        date: '2000-06-24',
        createdAt: now,
        updatedAt: now,
      ),
    ]);
    expect(state.filteredRecords, isEmpty);
    expect(state.latestWeight, isNull);
    expect(state.latestWeightAcrossHistory, closeTo(43, 0.00001));
    expect(state.changeAcrossHistory, closeTo(1, 0.00001));
    expect(state.copyWith(range: WeightRange.year).latestWeightAcrossHistory,
        state.latestWeightAcrossHistory);
  });

  test(
      'demo samples seed once; deleting all does not resurrect, new pets empty',
      () async {
    const petId = 'pet-mango';
    final weights = InMemoryWeightRepository(seedMock: true);
    final expenses = InMemoryExpenseRepository(seedMock: true);
    final events = InMemoryEventRepository(seedMock: true);
    const now = '2026-12-28T12:20';
    // Create before listing must not displace sample history.
    final added = await expenses.createExpense(
        petId, const ExpenseDraft(amount: 12, category: 'food', date: now));
    final created = await events.createEvent(
        petId,
        const EventDraft(
            recordType: 'other', description: 'sandbox', date: now));
    expect(await expenses.listExpenses(petId), hasLength(16));
    expect(await events.listEvents(petId), contains(created));
    expect((await expenses.listExpenses(petId)).any((r) => r.id == added.id),
        isTrue);
    for (final record in await weights.listWeights(petId)) {
      await weights.deleteWeight(petId, record.id);
    }
    for (final record in await expenses.listExpenses(petId)) {
      await expenses.deleteExpense(petId, record.id);
    }
    for (final record in await events.listEvents(petId)) {
      await events.deleteEvent(petId, record.id);
    }
    expect(await weights.listWeights(petId), isEmpty);
    expect(await expenses.listExpenses(petId), isEmpty);
    expect(await events.listEvents(petId), isEmpty);
    expect(await weights.listWeights('fresh-pet'), isEmpty);
    expect(await expenses.listExpenses('fresh-pet'), isEmpty);
    expect(await events.listEvents('fresh-pet'), isEmpty);
  });

  test(
      'demo CRUD in fresh session, no durable native media use, isolated visitor',
      () async {
    SharedPreferences.setMockInitialValues({});
    final database = AppDatabase.memory();
    final container = ProviderContainer(overrides: [
      databaseProvider.overrideWithValue(database),
      mediaLocalReadersProvider.overrideWith((ref) {
        throw StateError('demo must not access durable media reader');
      }),
      mediaUseFactoryProvider.overrideWith((ref) {
        throw StateError('demo must not access durable media claim');
      }),
    ]);
    addTearDown(() async {
      container.dispose();
      await database.close();
    });
    final session = container.read(sessionProvider.notifier);
    await session.load();
    await container
        .read(petStateProvider.notifier)
        .addPet(const PetDraft(name: 'Isolated visitor'));
    await _loadRecords(container);
    final visitorId = container.read(petStateProvider).activePet!.id;
    await container.read(weightStateProvider.notifier).addWeight(
          const WeightDraft(weight: 79, date: '2026-12-28T12:00'),
        );
    expect(await database.select(database.weightRows).get(), hasLength(1));

    await session.enterDemoMode('sandbox');
    expect(container.read(dataModeProvider).isPersistent, isFalse);
    expect(container.read(accountStorageScopeProvider).isUsable, isFalse);
    await _loadRecords(container);
    expect(container.read(petStateProvider).activePet?.id, 'pet-mango');
    expect(container.read(weightStateProvider).latestWeightAcrossHistory, 43);
    final access = container.read(mediaAccessProvider);
    final draft = await access.beginUse(MediaUseKind.draft);
    await draft.run(() async {
      await container.read(weightStateProvider.notifier).addWeight(
            const WeightDraft(weight: 51.7, date: '2026-12-28T12:30'),
          );
      await container.read(expenseStateProvider.notifier).addRecord(
            const ExpenseDraft(
                amount: 9.5, category: 'food', date: '2026-12-28T12:30'),
          );
      await container.read(eventStateProvider.notifier).addRecord(
            const EventDraft(
                recordType: 'other',
                description: 'temporary-event',
                date: '2026-12-28T12:30'),
          );
    });
    final weight = container.read(weightStateProvider).records.first;
    final expense = container.read(expenseStateProvider).records.first;
    final event = container.read(eventStateProvider).records.first;
    await container.read(weightStateProvider.notifier).updateWeight(
          weight.id,
          const WeightDraft(weight: 52.1, date: '2026-12-28T12:30'),
        );
    await container.read(expenseStateProvider.notifier).updateRecord(
          expense.id,
          const ExpenseDraft(
              amount: 11.5, category: 'food', date: '2026-12-28T12:30'),
        );
    await container.read(eventStateProvider.notifier).updateRecord(
          event.id,
          const EventDraft(
              recordType: 'other',
              description: 'temporary-edited',
              date: '2026-12-28T12:30'),
        );
    await _loadRecords(container);
    expect(container.read(weightStateProvider).latestWeightAcrossHistory, 52.1);
    expect(container.read(expenseStateProvider).records.first.amount, 11.5);
    expect(container.read(eventStateProvider).records.first.description,
        'temporary-edited');
    expect(
        container.read(unifiedRecordsProvider).where((r) => r.id == weight.id),
        hasLength(1));
    expect(await database.select(database.weightRows).get(), hasLength(1));
    expect(await database.select(database.expenseRows).get(), isEmpty);
    expect(await database.select(database.eventRows).get(), isEmpty);
    expect(await database.select(database.nativeMediaUseRows).get(), isEmpty);

    // Normal delete and reload persist only in this demo instance.
    await container
        .read(expenseStateProvider.notifier)
        .deleteRecord(expense.id);
    await container.read(eventStateProvider.notifier).deleteRecord(event.id);
    await _loadRecords(container);
    expect(
        container.read(unifiedRecordsProvider).where((r) => r.id == expense.id),
        isEmpty);
    expect(
        container.read(unifiedRecordsProvider).where((r) => r.id == event.id),
        isEmpty);

    await session.logout();
    await expectLater(
      draft.run(() async => fail('old demo draft must not run after logout')),
      throwsA(isA<MediaAccessException>()),
    );
    await draft.close();
    await _loadRecords(container);
    expect(container.read(petStateProvider).activePet?.id, visitorId);
    expect(container.read(weightStateProvider).records.single.weight, 79);
    expect(container.read(expenseStateProvider).records, isEmpty);
    expect(container.read(eventStateProvider).records, isEmpty);

    await session.enterDemoMode('sandbox');
    await _loadRecords(container);
    expect(container.read(weightStateProvider).latestWeightAcrossHistory, 43);
    expect(container.read(weightStateProvider).records, hasLength(5));
    expect(
        container.read(unifiedRecordsProvider).where((r) => r.id == weight.id),
        isEmpty);
  });

  test('demo never reads or modifies saved backup sources and sync config',
      () async {
    SharedPreferences.setMockInitialValues({
      'access_token': 'demo-token',
      'sync_service_mode': 'backup',
      'auto_sync': true,
      'backup_service_mode': 's3',
      'backup.s3.endpoint': 'https://qa.example.invalid',
      'backup.s3.bucket': 'isolated',
    });
    final container = ProviderContainer(overrides: [
      databaseProvider.overrideWith(
          (ref) => throw StateError('demo must not open persistent database')),
      syncChangeStoreProvider.overrideWith((ref) =>
          throw StateError('demo must not read a persistent sync queue')),
      backupSecretStoreProvider.overrideWith((ref) =>
          throw StateError('demo must not read or write backup credentials')),
    ]);
    addTearDown(container.dispose);
    await container.read(sessionProvider.notifier).load();
    final sync = container.read(syncBackupProvider.notifier);
    await sync.load();
    final initial = container.read(syncBackupProvider);
    expect(initial.serviceMode, SyncServiceMode.local);
    expect(initial.autoSync, isFalse);
    expect(initial.backupConfig.s3Endpoint, isEmpty);
    await sync.setServiceMode(SyncServiceMode.cloud);
    await sync.setBackupServiceMode(BackupServiceMode.icloud);
    await sync.setAutoSync(true);
    await sync.saveWebDavConfig(
        url: 'https://demo.invalid',
        username: 'demo',
        password: 'temporary',
        remotePath: '/temporary');
    await sync.saveS3Config(
      endpoint: 'https://demo.invalid',
      region: 'qa',
      bucket: 'temporary',
      accessKey: 'temporary',
      secretKey: 'temporary',
    );
    expect(await sync.testBackupConnection(), isFalse);
    expect(await sync.uploadBackupSnapshot(), isFalse);
    final portable = container.read(portableBackupProvider);
    expect(portable.available, isFalse);
    expect(() => portable.capture(), throwsStateError);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('sync_service_mode'), 'backup');
    expect(prefs.getBool('auto_sync'), isTrue);
    expect(prefs.getString('backup_service_mode'), 's3');
    expect(prefs.getString('backup.s3.endpoint'), 'https://qa.example.invalid');
    expect(prefs.getString('backup.s3.bucket'), 'isolated');
    expect(prefs.getString('backup.webdav.url'), isNull);
  });

  testWidgets(
      'demo export/import and sync screens visibly block durable actions',
      (tester) async {
    SharedPreferences.setMockInitialValues({'access_token': 'demo-token'});
    final container = ProviderContainer(overrides: [
      databaseProvider.overrideWith(
          (ref) => throw StateError('demo must not open durable database')),
      backupSecretStoreProvider.overrideWith((ref) =>
          throw StateError('demo must not read saved backup credentials')),
    ]);
    addTearDown(container.dispose);
    await container.read(sessionProvider.notifier).load();
    Future<void> pump(Widget screen) async {
      await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(home: screen),
      ));
      await tester.pumpAndSettle();
    }

    for (final screen in const [
      DataExportScreen(),
      DataImportScreen(),
      ConfigMigrationScreen(),
    ]) {
      await pump(screen);
      expect(find.textContaining('演示数据只在内存中'), findsOneWidget);
      expect(find.text('导出 JSON 文件'), findsNothing);
      expect(find.text('选择导入文件'), findsNothing);
      expect(find.text('导入配置'), findsNothing);
    }
    await pump(const SyncBackupScreen());
    expect(find.textContaining('不读取账号或备份凭据'), findsOneWidget);
    expect(find.byKey(const ValueKey('cloud-mode-tabs')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'real HomeScreen demo plus opens weight composer and saves to card',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'access_token': 'demo-token',
      'demo_username': 'automated-demo',
    });
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(428, 882);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final database = AppDatabase.memory();
    addTearDown(database.close);
    final container = ProviderContainer(overrides: [
      databaseProvider.overrideWithValue(database),
      mediaLocalReadersProvider.overrideWith((ref) {
        throw StateError('demo must not instantiate durable media reader');
      }),
      mediaUseFactoryProvider.overrideWith((ref) {
        throw StateError('demo must not instantiate durable media claim');
      }),
    ]);
    addTearDown(container.dispose);
    await container.read(sessionProvider.notifier).load();
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(
        locale: Locale('zh'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: HomeScreen(),
      ),
    ));
    await tester.pumpAndSettle();

    StatCard latestCard() => tester
        .widgetList<StatCard>(find.byType(StatCard))
        .firstWhere((card) => card.label == '最新体重');
    expect(latestCard().value, '43.0 g');
    expect(latestCard().change, '+1.0 g');
    await tester.tap(find.byKey(const ValueKey('bottom-add-record')));
    await tester.pumpAndSettle();
    expect(find.byType(RecordFormDialog), findsOneWidget);
    for (final key in ['5', '1', '.', '7']) {
      final button = find.text(key).last;
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      expect(button.hitTestable(), findsOneWidget);
      await tester.tap(button);
      await tester.pump();
    }
    final submit = find.text('完成');
    await tester.ensureVisible(submit);
    await tester.pumpAndSettle();
    expect(submit.hitTestable(), findsOneWidget);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.byType(RecordFormDialog), findsNothing);
    expect(latestCard().value, '51.7 g');
    final weight = container.read(weightStateProvider).records.first;
    expect(weight.weight, 51.7);

    // Open the same full-screen edit route as DetailsScreen, using a real record.
    container
        .read(recordFormProvider.notifier)
        .openEdit(weight, RecordType.weight);
    showDialog<void>(
      context: tester.element(find.byType(HomeScreen)),
      builder: (_) => const RecordFormDialog(),
    );
    await tester.pumpAndSettle();
    final update = find.text('更新');
    await tester.ensureVisible(update);
    await tester.pumpAndSettle();
    expect(update.hitTestable(), findsOneWidget);
    await tester.tap(update);
    await tester.pumpAndSettle();
    expect(find.byType(RecordFormDialog), findsNothing);
    expect(latestCard().value, '51.7 g');
    expect(container.read(weightStateProvider).records, hasLength(6));
    expect(tester.takeException(), isNull);
  });
}
