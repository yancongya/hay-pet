import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/models/event_record.dart';
import 'package:haypet_mobile/providers/account_storage_providers.dart';
import 'package:haypet_mobile/providers/event_providers.dart';
import 'package:haypet_mobile/providers/pet_providers.dart';
import 'package:haypet_mobile/providers/session_providers.dart';
import 'package:haypet_mobile/providers/settings_providers.dart';
import 'package:haypet_mobile/providers/weight_providers.dart';
import 'package:haypet_mobile/repositories/in_memory_event_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_pet_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_weight_repository.dart';
import 'package:haypet_mobile/screens/settings/settings_screen.dart';
import 'package:haypet_mobile/services/account_settings_store.dart';
import 'package:haypet_mobile/services/account_storage_scope.dart';
import 'package:haypet_mobile/services/settings_field_protocol.dart';
import 'package:haypet_mobile/services/sync_change_store.dart';
import 'package:haypet_mobile/utils/weight_units.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _backend = 'https://settings-widget.test/api/v1';

void main() {
  late ProviderContainer container;
  late _ControlledStore store;
  late SyncChangeStore queue;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final scope =
        AccountStorageScope.account(backendUrl: _backend, userId: 'a');
    store = _ControlledStore(scope);
    queue = SyncChangeStore.scoped(scope);
    container = ProviderContainer(overrides: [
      apiBaseUrlProvider.overrideWithValue(_backend),
      accountApiClientProvider.overrideWithValue(_SettingsApi()),
      accountSettingsStoreProvider.overrideWithValue(store),
      syncChangeStoreProvider.overrideWithValue(queue),
      petRepositoryProvider.overrideWithValue(InMemoryPetRepository()),
      weightStateProvider.overrideWith((ref) => _WeightNotifier(ref)),
      eventStateProvider.overrideWith((ref) => _AuditNotifier(ref)),
    ]);
    await container
        .read(sessionProvider.notifier)
        .setToken('token-a', verifiedUserId: 'a');
  });
  tearDown(() => container.dispose());

  Future<void> open(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(428, 882));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: Consumer(
            builder: (context, ref, child) => MaterialApp(
                  theme: ThemeData.light(),
                  darkTheme: ThemeData.dark(),
                  themeMode: ref.watch(settingsProvider).materialThemeMode,
                  home: const SettingsScreen(),
                ))));
    await tester.pumpAndSettle();
    await tester
        .ensureVisible(find.byKey(const ValueKey('settings-personalization')));
    await tester.tap(find.byKey(const ValueKey('settings-personalization')));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String label) async {
    await tester.tap(find.text(label).last);
    await tester.pumpAndSettle();
  }

  testWidgets('open switches repaint and media edits preserve latest sibling',
      (tester) async {
    await open(tester);
    await tap(tester, '显示系统日志');
    expect(tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        isFalse);
    await tap(tester, '显示系统日志');
    expect(tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        isTrue);
    await tap(tester, '媒体与附件');
    await container
        .read(settingsProvider.notifier)
        .updateMedia(const MediaSettings(maxVideoSize: 100));
    await tester.pumpAndSettle();
    expect(find.text('视频上限 100MB'), findsOneWidget);
    await tap(tester, '允许视频附件');
    expect(tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        isFalse);
    expect(container.read(settingsProvider).media.maxVideoSize, 100);
    expect((await queue.listPending()).last.entityId, 'media.allow_video');
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'grouped media choice queues both leaves and retains concurrent video change',
      (tester) async {
    await open(tester);
    await tap(tester, '媒体与附件');
    await tap(tester, '头像/封面大小');
    await container
        .read(settingsProvider.notifier)
        .updateMedia(const MediaSettings(allowVideo: false));
    await tester.pumpAndSettle();
    await tap(tester, '3 MB');
    final media = container.read(settingsProvider).media;
    expect(media.maxAvatarSize, 3);
    expect(media.maxCoverSize, 3);
    expect(media.allowVideo, isFalse);
    expect((await queue.listPending()).map((e) => e.entityId),
        ['media.allow_video', 'media.max_avatar_size', 'media.max_cover_size']);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'choice sheets follow live state and update theme, language, unit and date',
      (tester) async {
    await open(tester);
    await tap(tester, '外观模式');
    await tap(tester, '暗色模式');
    expect(Theme.of(tester.element(find.byType(SettingsScreen))).brightness,
        Brightness.dark);
    await tester.tap(find.byKey(const ValueKey('settings-personalization')));
    await tester.pumpAndSettle();
    await tap(tester, '语言');
    await tap(tester, 'English');
    expect(container.read(settingsProvider).language, HayPetLanguage.en);
    await tester.tap(find.byKey(const ValueKey('settings-personalization')));
    await tester.pumpAndSettle();
    await tap(tester, '记录偏好');
    await tap(tester, '体重单位');
    await tap(tester, '千克 kg');
    expect(container.read(settingsProvider).weightUnit, WeightUnit.kilogram);
    await tester.tap(find.byKey(const ValueKey('settings-personalization')));
    await tester.pumpAndSettle();
    await tap(tester, '记录偏好');
    await tap(tester, '日期格式');
    await tap(tester, 'DD/MM/YYYY');
    expect(container.read(settingsProvider).dateFormat, 'DD/MM/YYYY');
    expect((await queue.listPending()).map((e) => e.entityId),
        ['theme', 'language', 'weight_unit', 'date_format']);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'failed switch and choice restore state and display Chinese error',
      (tester) async {
    await open(tester);
    store.fail = true;
    await tap(tester, '显示系统日志');
    expect(container.read(settingsProvider).showSystemLogs, isTrue);
    expect(find.text('设置保存失败，请重试'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tap(tester, '外观模式');
    await tap(tester, '暗色模式');
    expect(container.read(settingsProvider).themeMode, HayPetThemeMode.system);
    expect(find.text('暗色模式'), findsOneWidget);
    expect(await queue.listPending(), isEmpty);
    expect(tester.takeException(), isNull);
  });
}

class _ControlledStore extends AccountSettingsStore {
  _ControlledStore(super.scope);
  bool fail = false;
  @override
  Future<Map<String, dynamic>> saveFields(Map<String, dynamic> patch,
      {required SyncChangeStore changeStore,
      bool enqueue = true,
      bool Function()? isCurrentSession}) {
    if (fail) throw StateError('controlled storage failure');
    return super.saveFields(patch,
        changeStore: changeStore,
        enqueue: enqueue,
        isCurrentSession: isCurrentSession);
  }
}

class _SettingsApi extends ApiClient {
  _SettingsApi() : super(baseUrl: _backend);
  @override
  Future<dynamic> get(String path) async => {
        'protocol_version': 2,
        'settings': settingsPatch(settingsDefaults),
        'field_versions': <String, dynamic>{},
      };
}

class _WeightNotifier extends WeightNotifier {
  _WeightNotifier(Ref ref) : super(InMemoryWeightRepository(), ref);
  @override
  Future<void> loadWeights() async {}
}

class _AuditNotifier extends EventNotifier {
  _AuditNotifier(Ref ref) : super(InMemoryEventRepository(), ref);
  @override
  Future<void> loadEvents() async {}
  @override
  Future<void> addRecord(EventDraft draft) async {}
}
