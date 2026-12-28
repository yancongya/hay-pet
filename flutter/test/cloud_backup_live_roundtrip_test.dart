import 'dart:convert';
import 'dart:io';
import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/providers/sync_backup_provider.dart';
import 'package:haypet_mobile/services/account_storage_scope.dart';
import 'package:haypet_mobile/services/cloud_backup_service.dart';
import 'package:haypet_mobile/services/native_backup_package.dart';
import 'package:haypet_mobile/services/native_media_store.dart';

void main() {
  final backend = Platform.environment['HAYPET_R4_E2E_BACKUP'];
  test(
      'portable backup real provider round trip across isolated databases and media',
      () async {
    final mode =
        backend == 'dav' ? BackupServiceMode.webdav : BackupServiceMode.s3;
    final config = BackupServiceConfig(
        webdavUrl: 'http://127.0.0.1:18105/dav',
        webdavUsername: 'qa',
        webdavPassword: 'qa-synthetic',
        webdavRemotePath: '/HayPet/new',
        s3Endpoint: Platform.environment['HAYPET_R4_LIVE_S3'] ??
            'http://127.0.0.1:18106',
        s3AccessKey:
            Platform.environment['HAYPET_R4_S3_ACCESS_KEY'] ?? 'S3RVER',
        s3SecretKey:
            Platform.environment['HAYPET_R4_S3_SECRET_KEY'] ?? 'S3RVER',
        s3Bucket: 'qa-bucket',
        s3Region: 'us-east-1',
        s3RemotePath: '/HayPet/real');
    final source = AppDatabase.memory(), target = AppDatabase.memory();
    addTearDown(source.close);
    addTearDown(target.close);
    final a = await Directory.systemTemp.createTemp('heypet-e2e-src-');
    final b = await Directory.systemTemp.createTemp('heypet-e2e-dst-');
    addTearDown(() => a.delete(recursive: true));
    addTearDown(() => b.delete(recursive: true));
    final scopeA = AccountStorageScope.visitor(
        backendUrl: 'https://source.example.test/api/v1');
    final scopeB = AccountStorageScope.visitor(
        backendUrl: 'https://target.example.test/api/v1');
    final aStore = NativeMediaStore(source, scope: scopeA, directory: a);
    final bStore = NativeMediaStore(target, scope: scopeB, directory: b);
    final date = DateTime.utc(2026, 12, 28);
    await source.into(source.petRows).insert(PetRowsCompanion.insert(
        id: 'pet-a', name: 'QA', createdAt: date, updatedAt: date));
    final png = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAusB9Y9Zp9sAAAAASUVORK5CYII=');
    final staged =
        await aStore.stage('pet-a', filename: 'avatar.png', bytes: png);
    await source
        .update(source.petRows)
        .write(PetRowsCompanion(avatarUrl: Value(staged['url'] as String)));
    await source.into(source.weightRows).insert(WeightRowsCompanion.insert(
        id: 'weight-a',
        petId: 'pet-a',
        weight: 55,
        date: '2026-12-28',
        createdAt: date,
        updatedAt: date));
    final pkg = await PortableNativeBackup.capture(source, scopeA, aStore,
        isCurrent: () => true);
    const service = CloudBackupService();
    await service.testConnection(mode: mode, config: config);
    await service.uploadBackup(
        mode: mode,
        config: config,
        fileName: pkg.fileName,
        bytes: pkg.bytes,
        mimeType: pkg.mimeType);
    expect(
        (await service.listBackups(mode: mode, config: config))
            .map((v) => v.name),
        contains(pkg.fileName));
    final downloaded = await service.downloadBackup(
        mode: mode, config: config, fileName: pkg.fileName);
    expect(downloaded, pkg.bytes);
    final restored = await PortableNativeBackup.parse(downloaded)
        .restore(target, scopeB, bStore, isCurrent: () => true);
    expect(restored.added, 2);
    expect((await target.select(target.weightRows).get()).single.weight, 55);
    final avatar =
        (await target.select(target.petRows).get()).single.avatarUrl!;
    expect(await bStore.readLocalBytes(avatar), png);
    expect(avatar, startsWith('local-media://${scopeB.namespace}/'));
  }, skip: backend == null);
}
