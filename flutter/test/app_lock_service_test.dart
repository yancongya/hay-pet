import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/screens/settings/app_lock_settings_screen.dart';
import 'package:haypet_mobile/services/app_lock_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('app lock only enables after supported successful authentication',
      () async {
    final service = AppLockService(
      biometricGateway: _FakeBiometric(available: true, result: true),
    );

    expect(await service.enable(), isTrue);
    expect(await service.isEnabled(), isTrue);
  });

  test('failed authentication does not enable app lock', () async {
    final service = AppLockService(
      biometricGateway: _FakeBiometric(available: true, result: false),
    );

    expect(await service.enable(), isFalse);
    expect(await service.isEnabled(), isFalse);
  });

  test('resume lock respects configured timeout', () async {
    final service = AppLockService(
      biometricGateway: _FakeBiometric(available: true, result: true),
    );
    final backgroundAt = DateTime.utc(2026, 7, 14, 8);
    await service.enable();
    await service.setTimeoutSeconds(60);
    await service.recordBackgroundAt(backgroundAt);

    expect(
      await service.shouldLock(backgroundAt.add(const Duration(seconds: 59))),
      isFalse,
    );
    expect(
      await service.shouldLock(backgroundAt.add(const Duration(seconds: 60))),
      isTrue,
    );
  });

  testWidgets('app lock settings exposes biometric availability',
      (tester) async {
    final service = AppLockService(
      biometricGateway: _FakeBiometric(available: false, result: false),
    );
    await tester.pumpWidget(
      MaterialApp(home: AppLockSettingsScreen(service: service)),
    );
    await tester.pumpAndSettle();

    expect(
        find.byKey(const ValueKey('app-lock-settings-screen')), findsOneWidget);
    expect(find.textContaining('不支持生物识别'), findsOneWidget);
  });
}

class _FakeBiometric implements BiometricGateway {
  _FakeBiometric({required this.available, required this.result});

  final bool available;
  final bool result;

  @override
  Future<bool> authenticate(String reason) async => result;

  @override
  Future<bool> isAvailable() async => available;
}
