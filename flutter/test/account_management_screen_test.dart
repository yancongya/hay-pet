import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/providers/account_management_provider.dart';
import 'package:haypet_mobile/providers/data_mode_provider.dart';
import 'package:haypet_mobile/providers/session_providers.dart';
import 'package:haypet_mobile/repositories/repository_source.dart';
import 'package:haypet_mobile/screens/settings/account_management_screens.dart';

const _realMode = DataModeInfo(
  sessionMode: SessionMode.real,
  repositorySource: RepositorySource.remote,
  storageLabel: 'api',
  displayLabel: '登录账号',
  description: '测试真实账号',
  isPersistent: true,
);

class _PermissionDeniedMembers extends MemberManagementNotifier {
  _PermissionDeniedMembers(super.ref) {
    state = const MemberManagementState(
      loading: false,
      permissionDenied: true,
      error: '需要管理员权限',
    );
  }

  @override
  Future<void> refresh() async {}
}

class _VersionedDevices extends DeviceManagementNotifier {
  _VersionedDevices(super.ref) {
    state = const DeviceManagementState(
        loading: false,
        total: 2,
        onlineCount: 1,
        currentDeviceId: 'web',
        devices: [
          ManagedDevice(
              id: 'web',
              name: 'Flutter Web',
              platform: 'web',
              appVersion: '2.0.0+42',
              deviceModel: 'Web preview',
              osVersion: 'Web',
              isOnline: true),
          ManagedDevice(
              id: 'android',
              name: 'Legacy Android',
              platform: 'android',
              appVersion: 'flutter-preview'),
        ]);
  }
  @override
  Future<void> refresh() async {}
}

void main() {
  testWidgets(
      'device rows expose genuine reported version and legacy unknown on narrow screen',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 882));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(ProviderScope(overrides: [
      dataModeProvider.overrideWithValue(_realMode),
      deviceManagementProvider.overrideWith(_VersionedDevices.new),
    ], child: const MaterialApp(home: DeviceManagementScreen())));
    await tester.pumpAndSettle();
    expect(find.textContaining('版本 2.0.0+42'), findsOneWidget);
    expect(find.textContaining('版本未知'), findsOneWidget);
    expect(find.textContaining('flutter-preview'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('non-admin member page hides administrator actions',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(428, 882));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dataModeProvider.overrideWithValue(_realMode),
          memberManagementProvider.overrideWith(_PermissionDeniedMembers.new),
        ],
        child: const MaterialApp(home: MemberManagementScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('需要管理员权限'), findsOneWidget);
    expect(find.text('添加成员'), findsNothing);
    expect(find.text('刷新成员列表'), findsNothing);
    expect(find.textContaining('/auth/members'), findsNothing);
  });
}
