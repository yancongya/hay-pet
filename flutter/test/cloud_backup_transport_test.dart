import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/providers/sync_backup_provider.dart';
import 'package:haypet_mobile/services/cloud_backup_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const name = 'haypet-backup-20261227-235900.json';
const other = 'haypet-backup-20261227-235901.zip';
const cfg = BackupServiceConfig(
  webdavUrl: 'https://nas.example.test/dav/',
  webdavUsername: 'qa',
  webdavPassword: 'synthetic',
  s3Endpoint: 'https://s3.example.test:9443',
  s3Bucket: 'qa-bucket',
  s3AccessKey: 'access-test',
  s3SecretKey: 'secret-test',
);
void main() {
  test('WebDAV obeys configured base path and filters foreign entries',
      () async {
    final service = CloudBackupService(client: MockClient((req) async {
      expect(req.followRedirects, false);
      expect(req.url.host, 'nas.example.test');
      expect(req.headers['Authorization'], 'Basic cWE6c3ludGhldGlj');
      if (req.method == 'PROPFIND') {
        expect(req.url.path, '/dav/HayPet/');
        expect(req.headers['Depth'], '1');
        return http.Response(
            '<d:multistatus xmlns:d="DAV:"><d:response><d:href>/dav/HayPet/$name</d:href><d:propstat><d:prop><d:getcontentlength>2</d:getcontentlength></d:prop></d:propstat></d:response><d:response><d:href>/dav/Other/$other</d:href></d:response><d:response><d:href>https://evil.example.test/dav/HayPet/$name</d:href></d:response><d:response><d:href>/dav/HayPet/sub/$other</d:href></d:response></d:multistatus>',
            207);
      }
      expect(req.url.path, '/dav/HayPet/$name');
      return http.Response('{}', 200);
    }));
    final list =
        await service.listBackups(mode: BackupServiceMode.webdav, config: cfg);
    expect(list.map((f) => f.name), [name]);
    expect(list.single.size, 2);
    final data = await service.downloadBackup(
        mode: BackupServiceMode.webdav, config: cfg, fileName: name);
    expect(utf8.decode(data), '{}');
  });

  test('S3 pagination signs exact host and uses only selected prefix',
      () async {
    var calls = 0;
    final service = CloudBackupService(client: MockClient((req) async {
      expect(req.followRedirects, false);
      expect(req.headers['Host'], 's3.example.test:9443');
      expect(req.headers['Authorization'],
          contains('AWS4-HMAC-SHA256 Credential=access-test/'));
      if (req.url.queryParameters.containsKey('list-type')) {
        expect(req.url.path, '/qa-bucket');
        expect(req.url.queryParameters['prefix'], 'HayPet/');
        calls++;
        if (calls == 1) {
          return http.Response(
              '<ListBucketResult><Contents><Key>HayPet/$name</Key><Size>2</Size></Contents><Contents><Key>Other/$other</Key></Contents><IsTruncated>true</IsTruncated><NextContinuationToken>t+1/=</NextContinuationToken></ListBucketResult>',
              200);
        }
        expect(req.url.queryParameters['continuation-token'], 't+1/=');
        return http.Response(
            '<ListBucketResult><Contents><Key>HayPet/$other</Key></Contents><IsTruncated>false</IsTruncated></ListBucketResult>',
            200);
      }
      expect(req.url.path, '/qa-bucket/HayPet/$name');
      return http.Response('{}', 200);
    }));
    expect(
        (await service.listBackups(mode: BackupServiceMode.s3, config: cfg))
            .map((f) => f.name),
        [other, name]);
    expect(calls, 2);
    expect(
        utf8.decode(await service.downloadBackup(
            mode: BackupServiceMode.s3, config: cfg, fileName: name)),
        '{}');
  });

  test('invalid filenames and credential-bearing endpoints fail before request',
      () async {
    final service = CloudBackupService(
        client:
            MockClient((req) async => throw StateError('must not request')));
    for (final mode in BackupServiceMode.values) {
      await expectLater(
          service.downloadBackup(mode: mode, config: cfg, fileName: '../$name'),
          throwsFormatException);
    }
    await expectLater(
        service.listBackups(
            mode: BackupServiceMode.webdav,
            config: const BackupServiceConfig(
                webdavUrl: 'https://user:pass@evil.example.test')),
        throwsFormatException);
  });

  test('redirect and server bodies do not leak or follow', () async {
    final service = CloudBackupService(client: MockClient((req) async {
      expect(req.followRedirects, false);
      return http.Response('remote echoed secret-test', 302,
          headers: {'location': 'https://evil.example.test/'});
    }));
    await expectLater(
        service.downloadBackup(
            mode: BackupServiceMode.s3, config: cfg, fileName: name),
        throwsA(predicate((Object e) =>
            e.toString().contains('302') &&
            !e.toString().contains('secret-test'))));
  });
}
