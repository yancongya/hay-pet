import 'package:flutter/foundation.dart'
    show debugDefaultTargetPlatformOverride, TargetPlatform;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/services/icloud_backup_transport.dart';
import 'package:haypet_mobile/services/cloud_backup_service.dart';
import 'package:haypet_mobile/providers/sync_backup_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(ICloudBackupTransport.channel, null);
  });
  test('Android does not expose iCloud or invoke the channel', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    expect(iCloudBackupSupported, false);
    expect(const BackupServiceConfig().isConfigured(BackupServiceMode.icloud),
        false);
    await expectLater(
        const ICloudBackupTransport().test(), throwsUnsupportedError);
  });
  test('iOS adapter lists, uploads and downloads with checked name and channel',
      () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    const name = 'haypet-backup-20261228-002200.json';
    final calls = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(ICloudBackupTransport.channel, (call) async {
      calls.add(call.method);
      switch (call.method) {
        case 'test':
          return null;
        case 'list':
          return [
            {'name': name, 'size': 2},
            {'name': '../wrong.json', 'size': 2}
          ];
        case 'upload':
          expect(call.arguments['name'], name);
          expect(call.arguments['bytes'], [123, 125]);
          return null;
        case 'download':
          expect(call.arguments['name'], name);
          return Uint8List.fromList([123, 125]);
      }
      throw StateError('Unexpected channel');
    });
    expect(iCloudBackupSupported, true);
    const service = CloudBackupService(), config = BackupServiceConfig();
    await service.testConnection(
        mode: BackupServiceMode.icloud, config: config);
    expect(
        (await service.listBackups(
                mode: BackupServiceMode.icloud, config: config))
            .single
            .name,
        name);
    await service.uploadBackup(
        mode: BackupServiceMode.icloud,
        config: config,
        fileName: name,
        bytes: Uint8List.fromList([123, 125]),
        mimeType: 'application/json');
    expect(
        await service.downloadBackup(
            mode: BackupServiceMode.icloud, config: config, fileName: name),
        [123, 125]);
    await expectLater(
        service.downloadBackup(
            mode: BackupServiceMode.icloud,
            config: config,
            fileName: '../$name'),
        throwsFormatException);
    expect(calls, ['test', 'list', 'upload', 'download']);
  });
}
