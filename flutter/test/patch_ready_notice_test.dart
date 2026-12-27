import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/services/patch_update_service.dart';
import 'package:haypet_mobile/widgets/common/patch_ready_notice.dart';

class TestPatchNotifier extends PatchUpdateNotifier {
  TestPatchNotifier() : super(null);
  void emit(PatchUpdateState value) => state = value;
}

void main() {
  const updateMessage = '热更新已下载，保存当前操作后重启应用即可生效。';
  const rollbackMessage = '补丁已撤回，保存当前操作后重启应用即可恢复基包。';

  testWidgets('only observed transitions announce once and never close app',
      (tester) async {
    final notifier = TestPatchNotifier();
    final container = ProviderContainer(overrides: [
      patchUpdateProvider.overrideWith((ref) => notifier),
    ]);
    addTearDown(container.dispose);
    final visible = ValueNotifier(true);
    addTearDown(visible.dispose);
    await tester.binding.setSurfaceSize(const Size(320, 720));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        home: ValueListenableBuilder<bool>(
          valueListenable: visible,
          builder: (_, unlocked, __) => unlocked
              ? const PatchReadyNotice(
                  child: Scaffold(body: Text('editor stays open')))
              : const Scaffold(body: Text('locked')),
        ),
      ),
    ));
    for (final phase in [
      PatchPhase.unavailable,
      PatchPhase.idle,
      PatchPhase.checking,
      PatchPhase.downloading,
      PatchPhase.retry,
      PatchPhase.restartRequired,
    ]) {
      notifier.emit(PatchUpdateState(phase, current: 1, next: 1));
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);
    }

    notifier.emit(const PatchUpdateState(PatchPhase.restartRequired,
        current: 1, next: 2));
    await tester.pumpAndSettle();
    expect(find.text(updateMessage), findsOneWidget);
    expect(find.text('editor stays open'), findsOneWidget);
    await tester.tap(find.text('稍后'));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);

    // Same observed transition is not repeated on resume/rebuild/remount.
    notifier.emit(const PatchUpdateState(PatchPhase.restartRequired,
        current: 1, next: 2));
    await tester.pumpAndSettle();
    visible.value = false;
    await tester.pumpAndSettle();
    visible.value = true;
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);

    // A rollback that arrives while locked must wait until the gate opens.
    visible.value = false;
    await tester.pumpAndSettle();
    notifier
        .emit(const PatchUpdateState(PatchPhase.restartRequired, current: 2));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
    visible.value = true;
    await tester.pumpAndSettle();
    expect(find.text(rollbackMessage), findsOneWidget);
    expect(find.text('editor stays open'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a cold-start pending first patch can be dismissed safely',
      (tester) async {
    final notifier = TestPatchNotifier()
      ..emit(const PatchUpdateState(PatchPhase.restartRequired, next: 1));
    await tester.pumpWidget(ProviderScope(
      overrides: [patchUpdateProvider.overrideWith((ref) => notifier)],
      child: const MaterialApp(
        home: PatchReadyNotice(child: Scaffold(body: Text('home'))),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text(updateMessage), findsOneWidget);
    await tester.tap(find.text('稍后'));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
    expect(find.text('home'), findsOneWidget);
  });
}
