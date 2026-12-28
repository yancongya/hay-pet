import 'dart:io';
import 'dart:typed_data';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/providers/sync_backup_provider.dart';
import 'package:haypet_mobile/services/cloud_backup_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  final path = Platform.environment['HAYPET_R4_SIGV4_VECTOR'];
  test('capture synthetic SigV4 requests for independent AWS SDK verification',
      () async {
    final vectors = <Map<String, dynamic>>[];
    final service = CloudBackupService(client: MockClient((req) async {
      vectors.add({
        'method': req.method,
        'url': req.url.toString(),
        'headers': req.headers,
        'body': base64Encode(req.bodyBytes)
      });
      if (req.method == 'GET' &&
          req.url.queryParameters.containsKey('list-type')) {
        return http.Response(
            '<ListBucketResult><IsTruncated>false</IsTruncated></ListBucketResult>',
            200);
      }
      return http.Response('{}', 200);
    }));
    const config = BackupServiceConfig(
        s3Endpoint: 'https://s3.example.test:9443',
        s3Region: 'us-east-1',
        s3Bucket: 'qa-bucket',
        s3AccessKey: 'SYNTHETICKEY',
        s3SecretKey: 'synthetic-secret',
        s3RemotePath: '/QA 空间');
    const name = 'haypet-backup-20261228-002500.json';
    await service.listBackups(mode: BackupServiceMode.s3, config: config);
    await service.uploadBackup(
        mode: BackupServiceMode.s3,
        config: config,
        fileName: name,
        bytes: Uint8List.fromList([123, 125]),
        mimeType: 'application/json');
    await service.downloadBackup(
        mode: BackupServiceMode.s3, config: config, fileName: name);
    File(path!).writeAsStringSync(jsonEncode(vectors));
    expect(vectors.length, 3);
  }, skip: path == null);
}
