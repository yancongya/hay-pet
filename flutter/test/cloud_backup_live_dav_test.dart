import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/providers/sync_backup_provider.dart';
import 'package:haypet_mobile/services/cloud_backup_service.dart';

void main() {
  final url = Platform.environment['HAYPET_R4_LIVE_DAV'];
  test('real WebDAV backup connection, upload, list, download and no overwrite',
      () async {
    final config = BackupServiceConfig(
        webdavUrl: url!,
        webdavUsername: 'qa',
        webdavPassword: 'qa-synthetic',
        webdavRemotePath: '/HayPet');
    const service = CloudBackupService();
    const name = 'haypet-backup-20261228-000600-live.json';
    final bytes =
        Uint8List.fromList(utf8.encode('{"schema":"haypet.qa","test":true}'));
    await service.testConnection(
        mode: BackupServiceMode.webdav, config: config);
    await service.uploadBackup(
        mode: BackupServiceMode.webdav,
        config: config,
        fileName: name,
        bytes: bytes,
        mimeType: 'application/json');
    final list = await service.listBackups(
        mode: BackupServiceMode.webdav, config: config);
    expect(list.map((e) => e.name), contains(name));
    expect(
        await service.downloadBackup(
            mode: BackupServiceMode.webdav, config: config, fileName: name),
        bytes);
    await expectLater(
        service.uploadBackup(
            mode: BackupServiceMode.webdav,
            config: config,
            fileName: name,
            bytes: Uint8List.fromList([0]),
            mimeType: 'application/json'),
        throwsException);
    expect(
        await service.downloadBackup(
            mode: BackupServiceMode.webdav, config: config, fileName: name),
        bytes);
  }, skip: url == null);
}
