import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/models/pet.dart';
import 'package:haypet_mobile/widgets/common/miuix_select.dart';
import 'package:haypet_mobile/providers/pet_providers.dart';
import 'package:haypet_mobile/providers/remote_pet_deletion_recovery_provider.dart';
import 'package:haypet_mobile/providers/session_providers.dart';
import 'package:haypet_mobile/providers/sync_backup_provider.dart';
import 'package:haypet_mobile/repositories/pet_repository.dart';
import 'package:haypet_mobile/screens/settings/remote_pet_recovery_screen.dart';
import 'package:haypet_mobile/services/remote_pet_deletion_recovery.dart';

final _item = RemotePetRecoveryItem(
    petId: 'source',
    petName: '保留的宠物',
    changeId: 1,
    discoveredAt: DateTime.utc(2026, 11, 5),
    pendingByType: {'weight': 1});

void main() {
  for (final dark in [false, true]) {
    testWidgets(
        'narrow ${dark ? 'dark' : 'light'} view restores and refreshes projections',
        (tester) async {
      final h = await _pump(tester, dark: dark);
      expect(find.text('1 条待同步变更'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('restore-retained-data')));
      await tester.pumpAndSettle();
      expect(h.recovery.destination?.petId, 'target');
      expect(h.sync.refreshes, 1);
      expect(find.text('处理完成'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('recovery destination wheel stages target until explicit confirm',
      (tester) async {
    final h = await _pump(tester);
    final trigger = find.byType(HayPetSelect<String>);
    await tester.ensureVisible(trigger);
    await tester.tap(trigger);
    await tester.pumpAndSettle();
    final wheel = find.byKey(const ValueKey('haypet-select-wheel'));
    expect(wheel, findsOneWidget);
    await tester.tap(find.descendant(of: wheel, matching: find.text('新建宠物档案')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('recovery-new-pet-name')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('haypet-select-confirm')));
    await tester.pumpAndSettle();
    final name = find.byKey(const ValueKey('recovery-new-pet-name'));
    expect(name, findsOneWidget);
    expect(h.recovery.destination, isNull);
    await tester.enterText(name, 'QA恢复目标');
    tester.testTextInput.hide();
    final restore = find.byKey(const ValueKey('restore-retained-data'));
    await tester.ensureVisible(restore);
    await tester.tap(restore);
    await tester.pumpAndSettle();
    expect(h.recovery.destination?.createPet, isTrue);
    expect(h.recovery.destination?.name, 'QA恢复目标');
    expect(tester.takeException(), isNull);
  });

  testWidgets('discard requires confirmation and cancellation does not discard',
      (tester) async {
    final h = await _pump(tester);
    await tester
        .ensureVisible(find.byKey(const ValueKey('discard-retained-data')));
    await tester.tap(find.byKey(const ValueKey('discard-retained-data')));
    await tester.pumpAndSettle();
    expect(find.textContaining('待同步项不会删除'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(h.recovery.discards, 0);
    await tester.tap(find.byKey(const ValueKey('discard-retained-data')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('永久丢弃'));
    await tester.pumpAndSettle();
    expect(h.recovery.discards, 1);
    expect(find.text('本机保留数据已丢弃'), findsOneWidget);
  });

  testWidgets('restoration failure remains visible after refreshing progress',
      (tester) async {
    final h = await _pump(tester);
    h.recovery.failure = StateError('附件文件缺失，原始数据仍保留');
    await tester.tap(find.byKey(const ValueKey('restore-retained-data')));
    await tester.pumpAndSettle();
    expect(find.text('附件文件缺失，原始数据仍保留'), findsOneWidget);
    expect(h.sync.refreshes, 1);
    expect(find.text('处理完成'), findsNothing);
  });

  testWidgets('pending profile restricts destination to a new named pet',
      (tester) async {
    final recovery = _Recovery()..profile = true;
    await _pump(tester, recovery: recovery);
    expect(find.byKey(const ValueKey('recovery-new-pet-name')), findsOneWidget);
    await tester.enterText(find.byType(TextField), '新档案');
    await tester
        .ensureVisible(find.byKey(const ValueKey('restore-retained-data')));
    await tester.tap(find.byKey(const ValueKey('restore-retained-data')));
    await tester.pumpAndSettle();
    expect(recovery.destination?.createPet, isTrue);
    expect(recovery.destination?.name, '新档案');
  });

  testWidgets('resume locks destination until explicit change confirmation',
      (tester) async {
    final recovery = _Recovery()..resume = true;
    await _pump(tester, recovery: recovery);
    expect(find.text('继续恢复'), findsOneWidget);
    expect(find.byType(HayPetSelect<String>), findsNothing);
    await tester.tap(find.text('更换恢复目标'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(find.byType(HayPetSelect<String>), findsNothing);
    await tester.tap(find.text('更换恢复目标'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('更换目标'));
    await tester.pumpAndSettle();
    expect(find.byType(HayPetSelect<String>), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('restore-retained-data')));
    await tester.pumpAndSettle();
    expect(recovery.restart, isTrue);
  });

  testWidgets(
      'account switch removes old contents and rejects delayed completion',
      (tester) async {
    final h = await _pump(tester);
    final delayed = Completer<RemotePetRecoveryResult>();
    h.recovery.delayed = delayed;
    await tester.tap(find.byKey(const ValueKey('restore-retained-data')));
    await tester.pump();
    h.session.replace();
    await tester.pumpAndSettle();
    expect(h.recovery.cancels, 1);
    expect(find.text('保留的宠物'), findsNothing);
    expect(find.text('登录账号已变更，请返回同步详情'), findsOneWidget);
    delayed.complete(const RemotePetRecoveryResult(
        targetPetId: 'target', recordCount: 1, deletionCount: 0));
    await tester.pumpAndSettle();
    expect(h.sync.refreshes, 0);
    expect(find.text('处理完成'), findsNothing);
  });

  testWidgets('cancel keeps original data and does not claim completion',
      (tester) async {
    final h = await _pump(tester);
    final delayed = Completer<RemotePetRecoveryResult>();
    h.recovery.delayed = delayed;
    await tester.tap(find.byKey(const ValueKey('restore-retained-data')));
    await tester.pump();
    await tester.tap(find.text('取消恢复'));
    delayed.completeError(StateError('恢复已取消，原始数据仍保留'));
    await tester.pumpAndSettle();
    expect(h.recovery.cancels, 1);
    expect(find.text('恢复已取消，原始数据仍保留'), findsOneWidget);
    expect(find.text('处理完成'), findsNothing);
  });

  testWidgets(
      'cancel releases navigation while a projection refresh is stalled',
      (tester) async {
    final h = await _pump(tester);
    final refresh = Completer<void>();
    h.sync.delayed = refresh;
    h.recovery.failure = StateError('恢复已取消，原始数据仍保留');
    await tester.tap(find.byKey(const ValueKey('restore-retained-data')));
    await tester.pump();
    await tester.pump();
    expect(find.text('取消恢复'), findsNothing);
    expect(
        tester
            .widget<PopScope>(
                find.byWidgetPredicate((widget) => widget is PopScope))
            .canPop,
        isTrue);
    expect(
        tester
            .widget<FilledButton>(
                find.byKey(const ValueKey('restore-retained-data')))
            .onPressed,
        isNull);
    await tester.pump(const Duration(seconds: 16));
    await tester.pumpAndSettle();
    expect(find.textContaining('页面数据刷新失败'), findsOneWidget);
    expect(
        tester
            .widget<FilledButton>(
                find.byKey(const ValueKey('restore-retained-data')))
            .onPressed,
        isNotNull);
    refresh.complete();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}

Future<({_Recovery recovery, _Sync sync, _Session session})> _pump(
    WidgetTester tester,
    {bool dark = false,
    _Recovery? recovery}) async {
  tester.view.physicalSize = const Size(375, 812);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final service = recovery ?? _Recovery();
  final sync = _Sync();
  final session = _Session();
  final container = ProviderContainer(overrides: [
    sessionProvider.overrideWith((ref) => session),
    remotePetDeletionRecoveryProvider.overrideWithValue(service),
    syncBackupProvider.overrideWith((ref) => sync),
    petRepositoryProvider.overrideWithValue(_Pets()),
  ]);
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
    container.dispose();
  });
  await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
          theme:
              ThemeData(brightness: dark ? Brightness.dark : Brightness.light),
          home: RemotePetRecoveryScreen(item: _item))));
  await tester.pumpAndSettle();
  return (recovery: service, sync: sync, session: session);
}

class _Recovery extends RemotePetDeletionRecovery {
  bool profile = false, resume = false, restart = false;
  int discards = 0, cancels = 0;
  Object? failure;
  RemotePetRecoveryDestination? destination;
  Completer<RemotePetRecoveryResult>? delayed;
  @override
  Future<RemotePetRecoveryPreview> preview(RemotePetRecoveryItem item) async =>
      RemotePetRecoveryPreview(
          pendingCount: 1,
          restorableCount: 1,
          dependencyCount: 0,
          deletionCount: 0,
          hasPetChanges: profile,
          canCreatePet: true,
          destination: resume
              ? const RemotePetRecoveryDestination.existing(
                  petId: 'target', name: '目标')
              : null);
  @override
  Future<RemotePetRecoveryResult> restore(
      RemotePetRecoveryItem item, RemotePetRecoveryDestination destination,
      {bool restart = false,
      void Function(RemotePetRecoveryProgress)? onProgress}) async {
    this.destination = destination;
    this.restart = restart;
    onProgress?.call(const RemotePetRecoveryProgress(
        message: '正在恢复记录', completed: 0, total: 1));
    if (failure != null) throw failure!;
    return delayed?.future ??
        Future.value(const RemotePetRecoveryResult(
            targetPetId: 'target', recordCount: 1, deletionCount: 0));
  }

  @override
  Future<void> discard(RemotePetRecoveryItem item) async {
    discards++;
  }

  @override
  void cancel() {
    cancels++;
  }
}

class _Pets implements PetRepository {
  @override
  Future<List<Pet>> listPets() async => [
        Pet(
            id: 'target',
            name: '目标',
            type: 'parrot',
            createdAt: DateTime.utc(2026),
            updatedAt: DateTime.utc(2026))
      ];
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('Unexpected pet method');
}

class _Sync extends StateNotifier<SyncBackupState>
    implements SyncBackupNotifier {
  _Sync() : super(const SyncBackupState(loading: false));
  int refreshes = 0;
  Completer<void>? delayed;
  @override
  Future<void> refreshAfterPetRecovery() async {
    refreshes++;
    await delayed?.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('Unexpected sync method');
}

class _Session extends StateNotifier<SessionState> implements SessionNotifier {
  _Session() : super(const SessionState(loading: false));
  void replace() {
    state = const SessionState(loading: false, token: 'replacement');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('Unexpected session method');
}
