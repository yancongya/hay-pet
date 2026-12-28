import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/providers/sync_backup_provider.dart';
import 'package:haypet_mobile/services/cloud_backup_service.dart';

void main() {
  final url = Platform.environment['HAYPET_R4_LIVE_S3'];
  final access = Platform.environment['HAYPET_R4_S3_ACCESS_KEY'] ?? 'S3RVER';
  final secret = Platform.environment['HAYPET_R4_S3_SECRET_KEY'] ?? 'S3RVER';
  final strict = Platform.environment['HAYPET_R4_LIVE_S3_STRICT'] == '1';
  test('live isolated S3 transfers bytes and rejects unauthorized access',
      () async {
    final config = BackupServiceConfig(
        s3Endpoint: url!,
        s3Region: 'us-east-1',
        s3Bucket: 'qa-bucket',
        s3AccessKey: access,
        s3SecretKey: secret);
    const service = CloudBackupService(),
        name = 'haypet-backup-20261228-002400-live.json';
    final data =
        Uint8List.fromList(utf8.encode('{"schema":"heypet-qa","test":true}'));
    await service.testConnection(mode: BackupServiceMode.s3, config: config);
    await service.uploadBackup(
        mode: BackupServiceMode.s3,
        config: config,
        fileName: name,
        bytes: data,
        mimeType: 'application/json');
    expect(
        (await service.listBackups(mode: BackupServiceMode.s3, config: config))
            .map((f) => f.name),
        contains(name));
    expect(
        await service.downloadBackup(
            mode: BackupServiceMode.s3, config: config, fileName: name),
        data);
    final wrong = BackupServiceConfig(
        s3Endpoint: url,
        s3Region: 'us-east-1',
        s3Bucket: 'qa-bucket',
        s3AccessKey: 'UNKNOWN-QA-KEY',
        s3SecretKey: 'incorrect');
    await expectLater(
        service.downloadBackup(
            mode: BackupServiceMode.s3, config: wrong, fileName: name),
        throwsException);
    if (strict) {
      final wrongSecret = BackupServiceConfig(
          s3Endpoint: url,
          s3Region: 'us-east-1',
          s3Bucket: 'qa-bucket',
          s3AccessKey: access,
          s3SecretKey: 'qa-incorrect-secret');
      await expectLater(
          service.downloadBackup(
              mode: BackupServiceMode.s3, config: wrongSecret, fileName: name),
          throwsException);
    }
  }, skip: url == null);
}
