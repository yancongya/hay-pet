import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/models/local_storage_stats.dart';
import 'package:haypet_mobile/models/pet_config.dart';
import 'package:haypet_mobile/providers/account_storage_providers.dart';
import 'package:haypet_mobile/providers/cloud_account_provider.dart';
import 'package:haypet_mobile/providers/event_providers.dart';
import 'package:haypet_mobile/providers/expense_providers.dart';
import 'package:haypet_mobile/providers/pet_config_provider.dart';
import 'package:haypet_mobile/providers/pet_providers.dart';
import 'package:haypet_mobile/providers/session_providers.dart';
import 'package:haypet_mobile/providers/storage_stats_provider.dart';
import 'package:haypet_mobile/providers/weight_providers.dart';
import 'package:haypet_mobile/repositories/in_memory_event_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_expense_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_pet_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_weight_repository.dart';
import 'package:haypet_mobile/repositories/pet_config_repository.dart';
import 'package:haypet_mobile/screens/settings/data_management_detail_screens.dart';
import 'package:haypet_mobile/screens/settings/settings_subpage_widgets.dart';
import 'package:haypet_mobile/services/account_storage_scope.dart';
import 'package:haypet_mobile/services/drift_account_settings_store.dart';
import 'package:haypet_mobile/services/drift_sync_change_store.dart';
import 'package:haypet_mobile/services/media_use.dart';
import 'package:haypet_mobile/services/native_media_store.dart';
import 'package:haypet_mobile/services/sync_change_store.dart';
import 'package:haypet_mobile/utils/media_cleanup.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/media_access_fixture.dart';

const _backend = 'https://storage-widget.example/api/v1';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({'access_token': 'global-poison'});
  });

  for (final outcome in ['success', 'failure', 'account switch']) {
    testWidgets('cleanup confirmation preserves ownership on $outcome',
        (tester) async {
      final scope =
          AccountStorageScope.account(backendUrl: _backend, userId: 'user-a');
      final gate = _CleanupGate();
      late Directory root;
      late AppDatabase db;
      late NativeMediaStore media;
      late DriftSyncChangeStore queue;
      late File file;
      var active = true;
      await tester.runAsync(() async {
        root = await Directory.systemTemp.createTemp('haypet-cleanup-ui-');
        db = AppDatabase(
            NativeDatabase(File('${root.path}/db.sqlite')).interceptWith(gate));
        media = NativeMediaStore(db,
            scope: scope, directory: root, isCurrentSession: () => active);
        queue = DriftSyncChangeStore(db, scope: scope, media: media);
        await queue.listPending();
        await DriftAccountSettingsStore(db, scope: scope, changeStore: queue)
            .read();
        await db.into(db.petRows).insert(PetRowsCompanion.insert(
            id: 'pet',
            name: 'Pet',
            createdAt: DateTime.utc(2026),
            updatedAt: DateTime.utc(2026)));
        final draft = await media.beginUse(MediaUseKind.draft);
        final input = await draft.run(
            () => media.stage('pet', filename: 'audio.wav', bytes: [1, 2, 3]));
        await draft.close();
        file = File(
            '${root.path}/haypet_media/${scope.namespace}/${Uri.parse(input['url'] as String).pathSegments.single}');
      });
      addTearDown(() async {
        if (!gate.proceed.isCompleted) gate.proceed.complete();
        await db.close();
        await root.delete(recursive: true);
      });
      final h = _Harness(changeStore: queue);
      h.scan = media.scanForCleanup;
      final stats = h.container.listen(localStorageStatsProvider, (_, __) {});
      addTearDown(stats.close);
      await h.pump(tester, screen: const DataCleanupScreen());
      await pumpUntilMedia(
          tester, () => h.container.read(orphanMediaScanProvider).hasValue,
          reason: 'The real local index must finish scanning');
      await tester.scrollUntilVisible(find.text('删除孤儿媒体文件'), 200);
      await tester.tap(find.text('删除孤儿媒体文件'));
      await tester.pumpAndSettle();
      expect(find.textContaining('云端文件、业务记录'), findsOneWidget);
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      expect(await tester.runAsync(file.exists), isTrue);
      expect(gate.entered, isFalse);

      await tester.tap(find.text('删除孤儿媒体文件'));
      await tester.pumpAndSettle();
      gate.enabled = true;
      gate.fail = outcome == 'failure';
      await tester.tap(find.widgetWithText(FilledButton, '删除'));
      await pumpUntilMedia(tester, () => gate.entered,
          reason: 'The confirmed cleanup must reach its durable intent');
      expect(
          tester
              .widget<FilledButton>(find.widgetWithText(FilledButton, '删除'))
              .onPressed,
          isNull);
      expect(
          tester
              .widget<TextButton>(find.widgetWithText(TextButton, '取消'))
              .onPressed,
          isNull);
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.byType(AlertDialog), findsOneWidget);
      if (outcome == 'account switch') {
        active = false;
        h.session.replace(_session('user-b', 'token-b', 2));
      }
      gate.proceed.complete();
      await pumpUntilMedia(
          tester, () => find.byType(AlertDialog).evaluate().isEmpty,
          reason: 'Completion must dismiss the busy dialog');
      expect(await tester.runAsync(file.exists), outcome != 'success');
      if (outcome == 'success') {
        expect(find.text('已回收 1 个本机媒体文件'), findsOneWidget);
      } else if (outcome == 'failure') {
        expect(find.textContaining('清理中断'), findsOneWidget);
      } else {
        expect(find.text('账号或页面已变更，请重新查看清理结果'), findsOneWidget);
      }
      if (outcome != 'account switch') {
        expect(h.scans, 2);
        expect(h.measurements, 2);
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets(
      'refresh refetches both providers; rebuilds do not start requests',
      (tester) async {
    final h = _Harness();
    h.reply = (_) async => _cloud(bytes: h.requests.length * 100);
    h.measure =
        (namespace) async => _local(namespace, bytes: h.measurements * 10);
    await h.pump(tester);
    expect(h.requests, hasLength(1));
    expect(h.measurements, 1);
    expect(_summary('账号云端存储').value, '100 B');
    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();
    expect(h.requests, hasLength(1));
    expect(h.measurements, 1);

    await tester.tap(find.byKey(const ValueKey('refresh-storage-stats')));
    await tester.pumpAndSettle();
    expect(h.requests, hasLength(2));
    expect(h.measurements, 2);
    expect(_summary('账号云端存储').value, '200 B');
    await _showLocal(tester);
    expect(_summary('本机存储快照').value, '20 B');
    expect(h.requests.map((r) => r.headers['Authorization']),
        everyElement('Bearer token-a'));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'cloud and local loading are independent and errors are localized',
      (tester) async {
    final h = _Harness();
    final cloud = Completer<Map<String, dynamic>>();
    final local = Completer<LocalStorageStats?>();
    h.reply = (_) => cloud.future;
    h.measure = (_) => local.future;
    await h.pump(tester);
    expect(_summary('账号云端存储').value, '读取中');
    expect(_summary('本机存储快照').value, '测量中');

    cloud.completeError(StateError('private server English failure'));
    local.complete(_local(h.namespace, bytes: 321));
    await tester.pumpAndSettle();
    expect(_summary('账号云端存储').value, '暂无法读取');
    expect(_summary('本机存储快照').value, '321 B');
    expect(find.textContaining('private server'), findsNothing);
    expect(find.text('本地存储估算'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('native errors never fall back to cloud or attachment estimates',
      (tester) async {
    final h = _Harness();
    h.measure = (_) async => throw StateError('raw native error');
    await h.pump(tester);
    expect(_summary('账号云端存储').value, '400 B');
    await _showLocal(tester);
    expect(_summary('本机存储快照').value, '测量失败');
    expect(find.textContaining('raw native'), findsNothing);
    expect(find.text('本地存储估算'), findsNothing);
  });

  testWidgets('unavailable local measurement is explicit, not zero bytes',
      (tester) async {
    final h = _Harness();
    h.measure = (_) async => null;
    await h.pump(tester);
    await _showLocal(tester);
    final summary = _summary('本机存储快照');
    expect(summary.value, '不可用');
    expect(summary.subtitle, contains(kIsWeb ? '浏览器不支持' : '仅原生本地分区'));
    expect(summary.subtitle, isNot(contains('估算')));
  });

  testWidgets('empty measurements display honest independent zero states',
      (tester) async {
    final h = _Harness();
    h.reply = (_) async => _cloud(bytes: 0);
    h.measure = (namespace) async => _local(namespace, bytes: 0);
    await h.pump(tester);
    expect(_summary('账号云端存储').value, '0 B');
    expect(_summary('账号云端存储').subtitle, contains('暂无云端数据'));
    await _showLocal(tester);
    expect(_summary('本机存储快照').value, '0 B');
    expect(_summary('本机存储快照').subtitle, contains('暂无本机数据'));
  });

  testWidgets('legacy response stays a reference, not a new exact measurement',
      (tester) async {
    final h = _Harness();
    h.reply = (_) async => {
          'user_id': 'user-a',
          'total_bytes': 500,
          'media_bytes': 300,
        };
    await h.pump(tester);
    final summary = _summary('账号云端存储');
    expect(summary.value, '参考 500 B');
    expect(summary.subtitle, contains('旧版统计'));
    expect(find.text('未提供'), findsWidgets);
    expect(find.text('云端统计不完整'), findsOneWidget);
  });

  testWidgets('malformed v2 success response displays unavailable, not zero',
      (tester) async {
    final h = _Harness();
    h.reply = (_) async => {..._cloud(), 'media_bytes': -1};
    await h.pump(tester);
    expect(_summary('账号云端存储').value, '暂无法读取');
    expect(find.textContaining('Invalid measured'), findsNothing);
  });

  testWidgets(
      'cleanup shares one scan and keeps deletion disabled on error/retry',
      (tester) async {
    final h = _Harness();
    final pending = Completer<OrphanMediaScanResult>();
    h.scan = () => pending.future;
    await h.pump(tester, screen: const DataCleanupScreen());
    expect(h.scans, 1);
    expect(find.text('检查中'), findsOneWidget);
    pending.completeError(StateError('private scan failure'));
    await tester.pumpAndSettle();
    expect(find.text('检查失败'), findsOneWidget);
    expect(find.text('检查中'), findsNothing);
    expect(find.textContaining('private scan'), findsNothing);
    await tester.scrollUntilVisible(find.text('删除孤儿媒体文件'), 200);
    SettingsInfoTile deleteTile() =>
        tester.widget<SettingsInfoTile>(find.byWidgetPredicate((widget) =>
            widget is SettingsInfoTile && widget.title == '删除孤儿媒体文件'));
    expect(deleteTile().onTap, isNull);
    const reason = '仍有宠物删除恢复数据，暂不能清理快照中的媒体';
    h.scan = () async => const OrphanMediaScanResult(
        available: false, files: [], reason: reason);
    await tester.scrollUntilVisible(find.text('刷新媒体保护状态'), 200);
    await tester.tap(find.text('刷新媒体保护状态'));
    await tester.pumpAndSettle();
    expect(h.scans, 2);
    expect(deleteTile().onTap, isNull);
    expect(deleteTile().subtitle, reason);
    expect(find.textContaining('可释放'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final width in [320.0, 390.0]) {
    testWidgets('partial snapshot, long pet names and totals fit width $width',
        (tester) async {
      final h = _Harness();
      h.reply = (_) async => {
            ..._cloud(bytes: 987654321000),
            'measurement_complete': false,
            'warnings': ['unsafe_or_unreadable_file', 'inventory_changed'],
            'pending_upload_bytes': 100,
            'total_bytes': 987654321100,
            'account_structured_bytes': 200,
            'pets': [
              {
                'pet_id': 'long-name-pet',
                'pet_name': '一个用于验证窄屏布局且名字特别长的宠物档案',
                'record_count': 123456,
                'media_bytes': 200,
                'total_bytes': 350,
                'categories': {
                  'weights': {'count': 123456, 'bytes': 150},
                  'media': {'count': 2, 'bytes': 200},
                },
              },
            ],
          };
      h.measure =
          (namespace) async => _local(namespace, bytes: 333, partial: true);
      await h.pump(tester, width: width, textScale: 1.3);
      expect(_summary('账号云端存储').value, startsWith('参考 '));
      expect(_summary('账号云端存储').subtitle, contains('待上传临时文件'));
      expect(find.textContaining('unsafe_or_unreadable_file'), findsNothing);
      expect(find.textContaining('inventory_changed'), findsNothing);
      expect(find.text('本地存储估算'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(find.text('云端统计不完整'), 200);
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(find.text('体重记录'), 200);
      expect(tester.takeException(), isNull);
      await _showLocal(tester);
      expect(_summary('本机存储快照').value, '已测得 333 B');
      expect(_summary('本机存储快照').subtitle, contains('不含全部偏好或缓存'));
      await tester.scrollUntilVisible(find.text('本机测量不完整'), 200);
      expect(find.text('缺失 1 项 · 安全跳过 2 项 · 测量时变化 3 项'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  for (final renewal in [false, true]) {
    for (final failure in [false, true]) {
      testWidgets(
          'UI hides previous account during ${renewal ? 'renewal' : 'switch'} '
          'and ignores late ${failure ? 'error' : 'data'}', (tester) async {
        final h = _Harness();
        await h.pump(tester);
        expect(_summary('账号云端存储').value, '400 B');
        final old = Completer<Map<String, dynamic>>();
        final next = Completer<Map<String, dynamic>>();
        h.reply = (request) =>
            request.headers['Authorization'] == 'Bearer token-a'
                ? old.future
                : next.future;
        await tester.tap(find.byKey(const ValueKey('refresh-storage-stats')));
        await tester.pumpAndSettle();
        expect(_summary('账号云端存储').value, '读取中');
        h.session
            .replace(_session(renewal ? 'user-a' : 'user-b', 'token-next', 2));
        await tester.pumpAndSettle();
        expect(_summary('账号云端存储').value, '读取中');
        expect(find.text('400 B'), findsNothing);
        if (failure) {
          old.completeError(StateError('old private account error'));
        } else {
          old.complete(_cloud(bytes: 999));
        }
        await tester.pumpAndSettle();
        expect(_summary('账号云端存储').value, '读取中');
        expect(find.textContaining('old private'), findsNothing);
        expect(find.text('999 B'), findsNothing);
        next.complete(
            {..._cloud(bytes: 222), 'user_id': renewal ? 'user-a' : 'user-b'});
        await tester.pumpAndSettle();
        expect(_summary('账号云端存储').value, '222 B');
        expect(tester.takeException(), isNull);
      });
    }
  }
}

SummaryCard _summary(String title) => find
    .byWidgetPredicate(
        (widget) => widget is SummaryCard && widget.title == title)
    .evaluate()
    .single
    .widget as SummaryCard;

Future<void> _showLocal(WidgetTester tester) async {
  await tester.scrollUntilVisible(find.text('本机存储快照'), 250);
  await tester.pumpAndSettle();
}

SessionState _session(String user, String token, int revision) => SessionState(
      mode: SessionMode.real,
      token: token,
      loading: false,
      accountUserId: user,
      accountBackend: _backend,
      authRevision: revision,
    );

class _CleanupGate extends QueryInterceptor {
  bool enabled = false;
  bool entered = false;
  bool fail = false;
  final proceed = Completer<void>();

  @override
  Future<int> runInsert(
      QueryExecutor executor, String statement, List<Object?> args) async {
    if (enabled && statement.contains('"native_media_retirement_rows"')) {
      entered = true;
      await proceed.future;
      if (fail) throw StateError('Injected journal failure');
    }
    return super.runInsert(executor, statement, args);
  }
}

class _TestSession extends SessionNotifier {
  _TestSession() : super(backendUrl: _backend) {
    state = _session('user-a', 'token-a', 1);
  }

  @override
  Future<void> load() async {}

  void replace(SessionState next) => state = next;
}

class _Harness {
  _Harness({SyncChangeStore? changeStore}) {
    transport = MockClient((request) async {
      requests.add(request);
      return http.Response(jsonEncode(await reply(request)), 200,
          headers: {'content-type': 'application/json; charset=utf-8'});
    });
    container = ProviderContainer(overrides: [
      if (changeStore != null)
        syncChangeStoreProvider.overrideWithValue(changeStore),
      sessionProvider.overrideWith((ref) => session),
      apiBaseUrlProvider.overrideWithValue(_backend),
      accountApiClientProvider.overrideWith((ref) {
        final token = ref.watch(sessionProvider.select((s) => s.token));
        return ApiClient(
            baseUrl: _backend,
            httpClient: transport,
            tokenProvider: () async => token);
      }),
      localStorageMeasurementProvider.overrideWith((ref) {
        final scope = ref.watch(accountStorageScopeProvider);
        return () {
          measurements++;
          return measure(scope.namespace);
        };
      }),
      orphanMediaScanProvider.overrideWith((ref) {
        scans++;
        return scan();
      }),
      petRepositoryProvider.overrideWithValue(InMemoryPetRepository()),
      weightRepositoryProvider.overrideWithValue(InMemoryWeightRepository()),
      expenseRepositoryProvider.overrideWithValue(InMemoryExpenseRepository()),
      eventRepositoryProvider.overrideWithValue(InMemoryEventRepository()),
      petConfigProvider.overrideWith((ref) => _StaticConfig(ref)),
    ]);
    addTearDown(() {
      container.dispose();
      transport.close();
    });
  }

  final session = _TestSession();
  final requests = <http.Request>[];
  late final MockClient transport;
  late final ProviderContainer container;
  int measurements = 0;
  int scans = 0;
  Future<Map<String, dynamic>> Function(http.Request) reply =
      (_) async => _cloud();
  Future<LocalStorageStats?> Function(String) measure =
      (namespace) async => _local(namespace);
  Future<OrphanMediaScanResult> Function() scan = () async =>
      const OrphanMediaScanResult(
          available: false, files: [], reason: '媒体安全保护中');

  String get namespace => container.read(accountStorageScopeProvider).namespace;

  Widget app(
          {double textScale = 1,
          Widget screen = const StorageManagementScreen()}) =>
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: screen,
        ),
      );

  Future<void> pump(WidgetTester tester,
      {double width = 390,
      double textScale = 1,
      Widget screen = const StorageManagementScreen()}) async {
    await tester.binding.setSurfaceSize(Size(width, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(app(textScale: textScale, screen: screen));
    await tester.pumpAndSettle();
  }
}

class _StaticConfig extends PetConfigNotifier {
  _StaticConfig(Ref ref)
      : super(_UnusedConfig(), ref, ref.read(sessionProvider),
            const CloudAccountState(CloudAccountStatus.signedOut));

  @override
  Future<void> load({bool forceRefresh = false}) async {}
}

class _UnusedConfig implements PetConfigRepository {
  @override
  Future<PetConfig> loadConfig({bool forceRefresh = false}) =>
      throw StateError('No config request expected');

  @override
  Future<PetConfigLoadResult> loadConfigResult({bool forceRefresh = false}) =>
      throw StateError('No config request expected');
}

Map<String, dynamic> _cloud({int bytes = 400}) => {
      'user_id': 'user-a',
      'schema_version': 2,
      'pet_count': 0,
      'record_count': 0,
      'structured_bytes': bytes,
      'media_bytes': 0,
      'total_bytes': bytes,
      'media_file_count': 0,
      'unassigned_media_bytes': 0,
      'pending_upload_bytes': 0,
      'measurement_complete': true,
      'warnings': <String>[],
    };

LocalStorageStats _local(String namespace,
        {int bytes = 30, bool partial = false}) =>
    LocalStorageStats(
      namespace: namespace,
      structuredBytes: bytes,
      indexedMediaBytes: 0,
      unindexedMediaBytes: 0,
      pendingMediaBytes: 0,
      fileCount: 0,
      unindexedFileCount: 0,
      missingFileCount: partial ? 1 : 0,
      unsafeEntryCount: partial ? 2 : 0,
      changedFileCount: partial ? 3 : 0,
      petMediaBytes: const {},
      measuredAt: DateTime.utc(2026, 11, 6),
    );
