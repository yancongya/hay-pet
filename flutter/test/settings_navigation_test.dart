import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/providers/data_mode_provider.dart';
import 'package:haypet_mobile/providers/pet_providers.dart';
import 'package:haypet_mobile/providers/session_providers.dart';
import 'package:haypet_mobile/repositories/in_memory_pet_repository.dart';
import 'package:haypet_mobile/repositories/repository_source.dart';
import 'package:haypet_mobile/screens/settings/settings_screen.dart';

const _visitorMode = DataModeInfo(
  sessionMode: SessionMode.visitor,
  repositorySource: RepositorySource.local,
  storageLabel: 'memory',
  displayLabel: '访客模式',
  description: '测试模式',
  isPersistent: false,
);

Widget _settingsApp() {
  return ProviderScope(
    overrides: [
      dataModeProvider.overrideWithValue(_visitorMode),
      petRepositoryProvider.overrideWithValue(InMemoryPetRepository()),
    ],
    child: const MaterialApp(home: SettingsScreen()),
  );
}

void main() {
  testWidgets('personalization sheet can be closed explicitly at desktop width',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(626, 882));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_settingsApp());
    await tester.pumpAndSettle();
    final personalization =
        find.byKey(const ValueKey('settings-personalization'));
    await tester.scrollUntilVisible(personalization, 200);
    await tester.tap(personalization);
    await tester.pumpAndSettle();
    expect(find.text('外观模式'), findsOneWidget);
    final close = find.byTooltip('关闭个性化设置');
    expect(close.hitTestable(), findsOneWidget);
    await tester.tap(close);
    await tester.pumpAndSettle();
    expect(find.text('外观模式'), findsNothing);
    expect(personalization.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('settings critical entries navigate to real subpages',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(428, 882));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_settingsApp());
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('settings-app-lock')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('settings-cloud-service')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('sync-backup-screen')), findsOneWidget);

    await tester.tap(find.byIcon(Icons.arrow_back_ios_new).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-sync')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('sync-detail-screen')), findsOneWidget);

    await tester.tap(find.byIcon(Icons.arrow_back_ios_new).first);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('settings-devices')),
      300,
    );
    await tester.ensureVisible(find.byKey(const ValueKey('settings-devices')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('settings-devices')).hitTestable(),
        findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('settings-devices')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('device-management-screen')),
      findsOneWidget,
    );

    await tester.tap(find.byIcon(Icons.arrow_back_ios_new).first);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('settings-members')),
      300,
    );
    await tester.ensureVisible(find.byKey(const ValueKey('settings-members')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('settings-members')).hitTestable(),
        findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('settings-members')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('member-management-screen')),
      findsOneWidget,
    );

    await tester.tap(find.byIcon(Icons.arrow_back_ios_new).first);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('关于 HeyPet'), 300);
    await tester.ensureVisible(find.text('关于 HeyPet'));
    await tester.pumpAndSettle();
    expect(find.text('关于 HeyPet').hitTestable(), findsOneWidget);
    await tester.tap(find.text('关于 HeyPet'));
    await tester.pumpAndSettle();
    expect(find.text('项目说明'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.arrow_back_ios_new).first);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('使用帮助'), 300);
    await tester.ensureVisible(find.text('使用帮助'));
    await tester.pumpAndSettle();
    expect(find.text('使用帮助').hitTestable(), findsOneWidget);
    await tester.tap(find.text('使用帮助'));
    await tester.pumpAndSettle();
    expect(find.text('多端同步'), findsOneWidget);
  });
}
