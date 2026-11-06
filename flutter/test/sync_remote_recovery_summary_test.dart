import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/models/sync_change.dart';
import 'package:haypet_mobile/providers/account_storage_providers.dart';
import 'package:haypet_mobile/providers/remote_pet_deletion_recovery_provider.dart';
import 'package:haypet_mobile/providers/session_providers.dart';
import 'package:haypet_mobile/providers/sync_backup_provider.dart';
import 'package:haypet_mobile/screens/settings/settings_subpage_widgets.dart';
import 'package:haypet_mobile/screens/settings/sync_detail_screen.dart';
import 'package:haypet_mobile/services/remote_pet_deletion_recovery.dart';
import 'package:haypet_mobile/services/sync_change_store.dart';

const _recoveryKey = ValueKey('remote-pet-recovery-section');
const _sessionA = SessionState(
  mode: SessionMode.real,
  loading: false,
  authRevision: 1,
  accountUserId: 'account-a',
);
const _sessionB = SessionState(
  mode: SessionMode.real,
  loading: false,
  authRevision: 2,
  accountUserId: 'account-b',
);

void main() {
  testWidgets('deferred media shows localized pending state without rejection',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(375, 812));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    const reason = '媒体上传未完成，文件和记录已保留在本机';
    final harness = await _pumpScreen(tester,
        queue:
            _Queue(() async => [_change('audio').copyWith(lastError: reason)]));
    harness.sync.emit(const SyncBackupState(loading: false, lastPushResults: [
      SyncPushResultDetail(
          entityType: 'photo',
          entityId: 'audio',
          status: 'deferred',
          reason: reason)
    ]));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('相册 · 待上传'), 180);
    expect(find.text('待上传'), findsOneWidget);
    expect(find.textContaining(reason), findsWidgets);
    expect(find.text('后端返回了未识别的原因'), findsNothing);
    expect(find.textContaining('已拒绝'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('summary separates queue count from retained pending totals',
      (tester) async {
    await _pumpScreen(
      tester,
      queue: _Queue(() async => [_change('one'), _change('two')]),
      recovery: _Recovery(() async => [
            _item('first', '第一只宠物', {'pet': 1, 'weight': 2, 'photo': 1}),
            _item('second', '第二只宠物', {'event': 2, 'expense': 1}),
          ]),
    );

    expect(_summary(tester).value, '2 条待同步\n本机保留数据 7 条');
    expect(find.text('原宠物已在其他设备删除，本机记录已保留。'), findsOneWidget);
    expect(find.text('本机保留 4 条待同步变更'), findsOneWidget);
    expect(find.text('本机保留 3 条待同步变更'), findsOneWidget);
    final section = tester.widget<SettingsSection>(find.byKey(_recoveryKey));
    for (final tile in section.children.whereType<SettingsInfoTile>()) {
      final isRetainedItem = tile.key != null;
      expect(tile.onTap, isRetainedItem ? isNotNull : isNull);
      expect(tile.trailing, isRetainedItem ? isA<Icon>() : isNull);
    }
    expect(find.textContaining('恢复'), findsNothing);
    expect(find.textContaining('丢弃'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final noop in [false, true]) {
    testWidgets('empty list preserves existing layout, Web noop=$noop',
        (tester) async {
      await _pumpScreen(
        tester,
        recovery: noop
            ? const RemotePetDeletionRecovery()
            : _Recovery(() async => []),
      );

      expect(_summary(tester).value, '0 条待同步');
      expect(find.byKey(_recoveryKey), findsNothing);
      expect(_page(tester).children.whereType<SettingsSection>(), hasLength(4));
      await _showQueue(tester);
      expect(find.text('没有待同步变更'), findsOneWidget);
      expect(find.text('本地队列为空'), findsNWidgets(2));
    });
  }

  testWidgets('empty outbox does not describe retained work as synchronized',
      (tester) async {
    await _pumpScreen(
      tester,
      recovery: _Recovery(() async => [
            _item('one', '保留宠物', {'event': 6})
          ]),
    );

    expect(_summary(tester).value, '0 条待同步\n本机保留数据 6 条');
    await _showQueue(tester);
    expect(find.text('当前推送队列为空'), findsOneWidget);
    expect(find.text('另有 6 条变更已保留在本机，尚未同步'), findsOneWidget);
    expect(find.text('没有待同步变更'), findsNothing);
  });

  for (final failures in [(true, false), (false, true), (true, true)]) {
    testWidgets('queue/recovery errors are independent: $failures',
        (tester) async {
      final (queueFails, recoveryFails) = failures;
      await _pumpScreen(
        tester,
        queue: _Queue(() async {
          if (queueFails) throw StateError('测试队列读取失败');
          return [_change('ready')];
        }),
        recovery: _Recovery(() async {
          if (recoveryFails) throw StateError('测试保留列表读取失败');
          return [
            _item('one', '保留宠物', {'photo': 5})
          ];
        }),
      );

      expect(
        _summary(tester).value,
        '${queueFails ? '队列暂不可用' : '1 条待同步'}\n'
        '${recoveryFails ? '本机保留数量暂不可用' : '本机保留数据 5 条'}',
      );
      if (recoveryFails) {
        expect(find.text('保留列表读取失败'), findsOneWidget);
        expect(find.text('测试保留列表读取失败'), findsOneWidget);
        expect(find.text('读取失败，暂时无法确认保留数量'), findsOneWidget);
      } else {
        expect(find.text('本机保留 5 条待同步变更'), findsOneWidget);
      }
      await _showQueue(tester);
      if (queueFails) {
        expect(find.text('暂时无法确认待同步数量'), findsOneWidget);
        expect(find.text('测试队列读取失败'), findsNWidgets(2));
      } else {
        expect(find.text('失败 0 · 待推送 1'), findsOneWidget);
      }
      expect(find.text('没有待同步变更'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
      'recovery failure with empty queue never implies no retained work',
      (tester) async {
    await _pumpScreen(
      tester,
      recovery: _Recovery(() async => throw StateError('保留读取失败')),
    );
    expect(_summary(tester).value, '0 条待同步\n本机保留数量暂不可用');
    await _showQueue(tester);
    expect(find.text('当前推送队列为空'), findsOneWidget);
    expect(find.text('本机保留数据读取失败，保留数量尚未确认'), findsOneWidget);
    expect(find.text('没有待同步变更'), findsNothing);
  });

  for (final slowQueue in [true, false]) {
    testWidgets(
        'each source publishes without waiting for the other: $slowQueue',
        (tester) async {
      final pending = Completer<List<PendingSyncChange>>();
      final retained = Completer<List<RemotePetRecoveryItem>>();
      if (slowQueue) {
        retained.complete([
          _item('one', '保留宠物', {'weight': 3})
        ]);
      } else {
        pending.complete([]);
      }
      await _pumpScreen(
        tester,
        queue: _Queue(() => pending.future),
        recovery: _Recovery(() => retained.future),
      );

      if (slowQueue) {
        expect(_summary(tester).value, '正在读取待同步队列\n本机保留数据 3 条');
        expect(find.text('本机保留 3 条待同步变更'), findsOneWidget);
        pending.complete([_change('ready')]);
      } else {
        expect(_summary(tester).value, '0 条待同步');
        await _showQueue(tester);
        expect(find.text('本机保留数据数量尚未确认'), findsOneWidget);
        expect(find.text('没有待同步变更'), findsNothing);
        retained.completeError(StateError('保留读取失败'));
      }
      await tester.pumpAndSettle();
      expect(
        _summary(tester).value,
        slowQueue ? '1 条待同步\n本机保留数据 3 条' : '0 条待同步\n本机保留数量暂不可用',
      );
      expect(tester.takeException(), isNull);
    });
  }

  for (final pushing in [false, true]) {
    testWidgets('refreshes after automatic activity ends, pushing=$pushing',
        (tester) async {
      final queue = _Queue(() async => [_change('ready')]);
      final recovery = _Recovery(() async => []);
      final harness =
          await _pumpScreen(tester, queue: queue, recovery: recovery);

      harness.sync.emit(SyncBackupState(
        loading: false,
        syncing: !pushing,
        pushing: pushing,
      ));
      await tester.pump();
      expect(queue.reads, 1);
      expect(recovery.reads, 1);
      queue.read = () async => [];
      recovery.read = () async => [
            _item('one', '新增保留', {'event': 4})
          ];
      harness.sync.emit(const SyncBackupState(loading: false));
      await tester.pumpAndSettle();

      expect(queue.reads, 2);
      expect(recovery.reads, 2);
      expect(_summary(tester).value, '0 条待同步\n本机保留数据 4 条');
      expect(find.text('新增保留'), findsOneWidget);
      harness.sync.emit(const SyncBackupState(loading: false, autoSync: true));
      await tester.pump();
      expect(queue.reads, 2);
      expect(recovery.reads, 2);
    });
  }

  for (final oldFailure in [false, true]) {
    testWidgets('session change clears previous data and errors: $oldFailure',
        (tester) async {
      final nextQueue = Completer<List<PendingSyncChange>>();
      final nextRecovery = Completer<List<RemotePetRecoveryItem>>();
      final harness = await _pumpScreen(
        tester,
        queueForSession: (session) => _Queue(() async {
          if (identical(session, _sessionB)) return nextQueue.future;
          if (oldFailure) throw StateError('旧账号队列错误');
          return [_change('old')];
        }),
        recoveryForSession: (session) => _Recovery(() async {
          if (identical(session, _sessionB)) return nextRecovery.future;
          if (oldFailure) throw StateError('旧账号保留错误');
          return [
            _item('old', '旧账号宠物', {'event': 9})
          ];
        }),
      );
      expect(
        _summary(tester).value,
        oldFailure ? '队列暂不可用\n本机保留数量暂不可用' : '1 条待同步\n本机保留数据 9 条',
      );

      harness.session.replace(_sessionB);
      await tester.pump();
      expect(_summary(tester).value, '正在读取待同步队列');
      expect(find.byKey(_recoveryKey), findsNothing);
      expect(find.textContaining('旧账号'), findsNothing);
      expect(_queueTiles(tester).any((tile) => tile.subtitle.contains('旧账号')),
          isFalse);
      nextQueue.complete([]);
      nextRecovery.complete([]);
      await tester.pumpAndSettle();
      expect(_summary(tester).value, '0 条待同步');
      expect(find.byKey(_recoveryKey), findsNothing);
    });
  }

  for (final sessionChange in [false, true]) {
    for (final failure in [false, true]) {
      testWidgets(
          'ignores old async results: session=$sessionChange, failure=$failure',
          (tester) async {
        final oldQueue = Completer<List<PendingSyncChange>>();
        final oldRecovery = Completer<List<RemotePetRecoveryItem>>();
        final queue = _Queue(() => oldQueue.future);
        final recovery = _Recovery(() => oldRecovery.future);
        final harness =
            await _pumpScreen(tester, queue: queue, recovery: recovery);

        queue.read = () async => [_change('new-one'), _change('new-two')];
        recovery.read = () async => [
              _item('new', '当前宠物', {'photo': 7})
            ];
        if (sessionChange) {
          harness.session.replace(_sessionB);
        } else {
          harness.sync
              .emit(const SyncBackupState(loading: false, syncing: true));
          harness.sync.emit(const SyncBackupState(loading: false));
        }
        await tester.pumpAndSettle();
        expect(_summary(tester).value, '2 条待同步\n本机保留数据 7 条');

        if (failure) {
          oldQueue.completeError(StateError('过期队列错误'));
          oldRecovery.completeError(StateError('过期保留错误'));
        } else {
          oldQueue.complete([_change('old')]);
          oldRecovery.complete([
            _item('old', '过期宠物', {'event': 99})
          ]);
        }
        await tester.pumpAndSettle();
        expect(_summary(tester).value, '2 条待同步\n本机保留数据 7 条');
        expect(find.text('当前宠物'), findsOneWidget);
        expect(find.textContaining('过期'), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }
  }

  for (final failure in [false, true]) {
    testWidgets('ignores results after screen disposal, failure=$failure',
        (tester) async {
      final pending = Completer<List<PendingSyncChange>>();
      final retained = Completer<List<RemotePetRecoveryItem>>();
      await _pumpScreen(
        tester,
        queue: _Queue(() => pending.future),
        recovery: _Recovery(() => retained.future),
      );
      await tester.pumpWidget(const SizedBox.shrink());
      if (failure) {
        pending.completeError(StateError('页面关闭后的队列错误'));
        retained.completeError(StateError('页面关闭后的保留错误'));
      } else {
        pending.complete([]);
        retained.complete([]);
      }
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  }

  for (final scale in [1.0, 2.0]) {
    testWidgets('long names fit 375px screen at text scale $scale',
        (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(375, 812);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      const name = '一只名字很长很长并且需要完整换行显示的宠物'
          'LongUnbrokenPetNameWithoutAnySpaces0123456789';
      await _pumpScreen(
        tester,
        textScale: scale,
        recovery: _Recovery(() async => [
              _item('long', name, {'event': 12, 'photo': 34}),
              _item('unnamed', '   ', {'weight': 1}),
            ]),
      );
      expect(_summary(tester).value, '0 条待同步\n本机保留数据 47 条');
      for (final text in [name, '本机保留 46 条待同步变更', '未命名宠物']) {
        await tester.ensureVisible(find.text(text));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final bounds = tester.getRect(find.text(text));
        expect(bounds.left, greaterThanOrEqualTo(0));
        expect(bounds.right, lessThanOrEqualTo(375));
      }
      await _showQueue(tester);
      expect(tester.takeException(), isNull);
    });
  }
}

SettingsSubpageScaffold _page(WidgetTester tester) => tester
    .widget<SettingsSubpageScaffold>(find.byType(SettingsSubpageScaffold));

SummaryCard _summary(WidgetTester tester) =>
    _page(tester).children.whereType<SummaryCard>().single;

Iterable<SettingsInfoTile> _queueTiles(WidgetTester tester) => _page(tester)
    .children
    .whereType<SettingsSection>()
    .last
    .children
    .whereType<SettingsInfoTile>();

Future<void> _showQueue(WidgetTester tester) async {
  await tester.scrollUntilVisible(find.text('本地待同步队列'), 250);
  await tester.ensureVisible(find.text('本地待同步队列'));
  await tester.pumpAndSettle();
}

Future<_Harness> _pumpScreen(
  WidgetTester tester, {
  SyncChangeStore? queue,
  RemotePetDeletionRecovery? recovery,
  SyncChangeStore Function(SessionState)? queueForSession,
  RemotePetDeletionRecovery Function(SessionState)? recoveryForSession,
  double textScale = 1,
}) async {
  final session = _Session();
  final sync = _Sync();
  final container = ProviderContainer(overrides: [
    sessionProvider.overrideWith((ref) => session),
    syncBackupProvider.overrideWith((ref) => sync),
    syncChangeStoreProvider.overrideWith((ref) {
      final current = ref.watch(sessionProvider);
      return queueForSession?.call(current) ?? queue ?? _Queue(() async => []);
    }),
    remotePetDeletionRecoveryProvider.overrideWith((ref) {
      final current = ref.watch(sessionProvider);
      return recoveryForSession?.call(current) ??
          recovery ??
          const RemotePetDeletionRecovery();
    }),
  ]);
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
    container.dispose();
  });
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: MaterialApp(
      theme: ThemeData(useMaterial3: true),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: const SyncDetailScreen(),
    ),
  ));
  await tester.pump();
  return _Harness(session, sync);
}

PendingSyncChange _change(String id) => PendingSyncChange(
      localId: id,
      entityType: 'event',
      entityId: id,
      action: 'update',
      updatedAt: DateTime.utc(2026, 11, 5),
    );

RemotePetRecoveryItem _item(String id, String name, Map<String, int> counts) =>
    RemotePetRecoveryItem(
      petId: id,
      petName: name,
      changeId: 42,
      discoveredAt: DateTime.utc(2026, 11, 5),
      pendingByType: counts,
    );

class _Queue extends SyncChangeStore {
  _Queue(this.read);

  Future<List<PendingSyncChange>> Function() read;
  int reads = 0;

  @override
  Future<List<PendingSyncChange>> listPending() {
    reads++;
    return read();
  }
}

class _Recovery extends RemotePetDeletionRecovery {
  _Recovery(this.read);

  Future<List<RemotePetRecoveryItem>> Function() read;
  int reads = 0;

  @override
  Future<List<RemotePetRecoveryItem>> list() {
    reads++;
    return read();
  }

  @override
  Future<int> prepare(
          {List<Map<String, dynamic>> incomingChanges = const []}) =>
      throw UnsupportedError('Summary must remain read-only');

  @override
  Future<bool> isSuppressed(String petId) =>
      throw UnsupportedError('Summary only reads the recovery list');
}

// Implement the interfaces without starting persistence, network or SDK services.
class _Session extends StateNotifier<SessionState> implements SessionNotifier {
  _Session() : super(_sessionA);

  void replace(SessionState value) => state = value;

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnsupportedError(
      'Unexpected session call: ${invocation.memberName}');
}

class _Sync extends StateNotifier<SyncBackupState>
    implements SyncBackupNotifier {
  _Sync() : super(const SyncBackupState(loading: false));

  void emit(SyncBackupState value) => state = value;

  @override
  Future<void> configureRealtime() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('Unexpected sync call: ${invocation.memberName}');
}

class _Harness {
  const _Harness(this.session, this.sync);

  final _Session session;
  final _Sync sync;
}
