import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

import '../providers/sync_backup_provider.dart';

class CloudBackupService {
  const CloudBackupService();

  Future<void> testConnection({
    required BackupServiceMode mode,
    required BackupServiceConfig config,
  }) async {
    switch (mode) {
      case BackupServiceMode.webdav:
        await _testWebDav(config);
      case BackupServiceMode.s3:
        await _testS3(config);
      case BackupServiceMode.supabase:
        await _testSupabase(config);
    }
  }

  Future<void> uploadBackup({
    required BackupServiceMode mode,
    required BackupServiceConfig config,
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
  }) async {
    final remotePath = _remoteBackupPath(config, fileName);
    switch (mode) {
      case BackupServiceMode.webdav:
        await _uploadWebDav(config, remotePath, bytes, mimeType);
      case BackupServiceMode.s3:
        await _uploadS3(config, remotePath, bytes, mimeType);
      case BackupServiceMode.supabase:
        await _uploadSupabase(config, remotePath, bytes, mimeType);
    }
  }

  Future<void> _testWebDav(BackupServiceConfig config) async {
    final uri = Uri.parse(config.webdavUrl.trim());
    final response = await _webDavRequest(
      method: 'OPTIONS',
      uri: uri,
      config: config,
    ).timeout(const Duration(seconds: 10));
    if (response.statusCode == 200 || response.statusCode == 204) {
      if (response.headers.containsKey('dav') ||
          response.headers.containsKey('allow')) {
        return;
      }
      throw Exception('服务器未返回 WebDAV 能力信息');
    }
    _throwHttpError('WebDAV 连接测试失败', response);
  }

  Future<void> _uploadWebDav(
    BackupServiceConfig config,
    String remotePath,
    Uint8List bytes,
    String mimeType,
  ) async {
    final baseUri = Uri.parse(config.webdavUrl.trim());
    final target = baseUri.resolve(remotePath);
    final response = await _webDavRequest(
      method: 'PUT',
      uri: target,
      config: config,
      body: bytes,
      headers: {
        'Content-Type': mimeType,
        'Content-Length': '${bytes.length}',
      },
    ).timeout(const Duration(seconds: 30));
    if (response.statusCode == 200 ||
        response.statusCode == 201 ||
        response.statusCode == 204) {
      return;
    }
    _throwHttpError('WebDAV 上传失败', response);
  }

  Future<http.Response> _webDavRequest({
    required String method,
    required Uri uri,
    required BackupServiceConfig config,
    Map<String, String>? headers,
    Object? body,
  }) async {
    final request = http.Request(method, uri);
    final credentials = base64Encode(
      utf8.encode('${config.webdavUsername}:${config.webdavPassword}'),
    );
    request.headers.addAll({
      'Authorization': 'Basic $credentials',
      ...?headers,
    });
    if (body is List<int>) request.bodyBytes = body;
    final streamed = await request.send();
    return http.Response.fromStream(streamed);
  }

  Future<void> _testSupabase(BackupServiceConfig config) async {
    final uri = Uri.parse(
      '${_trimRight(config.supabaseUrl)}/storage/v1/object/list/${Uri.encodeComponent(config.supabaseBucket)}',
    );
    final response = await http
        .post(
          uri,
          headers: _supabaseHeaders(config, contentType: 'application/json'),
          body: jsonEncode({'limit': 1, 'offset': 0}),
        )
        .timeout(const Duration(seconds: 10));
    if (response.statusCode == 200) return;
    _throwHttpError('Supabase Storage 连接测试失败', response);
  }

  Future<void> _uploadSupabase(
    BackupServiceConfig config,
    String remotePath,
    Uint8List bytes,
    String mimeType,
  ) async {
    final objectPath =
        remotePath.startsWith('/') ? remotePath.substring(1) : remotePath;
    final uri = Uri.parse(
      '${_trimRight(config.supabaseUrl)}/storage/v1/object/${Uri.encodeComponent(config.supabaseBucket)}/${_encodePath(objectPath)}',
    );
    final response = await http
        .post(
          uri,
          headers: {
            ..._supabaseHeaders(config, contentType: mimeType),
            'x-upsert': 'true',
          },
          body: bytes,
        )
        .timeout(const Duration(seconds: 30));
    if (response.statusCode == 200 || response.statusCode == 201) return;
    _throwHttpError('Supabase Storage 上传失败', response);
  }

  Map<String, String> _supabaseHeaders(
    BackupServiceConfig config, {
    required String contentType,
  }) {
    return {
      'apikey': config.supabaseAnonKey,
      'Authorization': 'Bearer ${config.supabaseAnonKey}',
      'Content-Type': contentType,
    };
  }

  Future<void> _testS3(BackupServiceConfig config) async {
    final uri = _s3Uri(config, '');
    final signed = _signS3(
      method: 'GET',
      uri: uri.replace(queryParameters: {'list-type': '2'}),
      config: config,
      headers: {'Host': uri.host},
    );
    final response = await http
        .get(uri.replace(queryParameters: {'list-type': '2'}), headers: signed)
        .timeout(const Duration(seconds: 10));
    if (response.statusCode == 200) return;
    _throwHttpError('S3 连接测试失败', response);
  }

  Future<void> _uploadS3(
    BackupServiceConfig config,
    String remotePath,
    Uint8List bytes,
    String mimeType,
  ) async {
    final key =
        remotePath.startsWith('/') ? remotePath.substring(1) : remotePath;
    final uri = _s3Uri(config, key);
    final headers = {
      'Host': uri.host,
      'Content-Type': mimeType,
      'Content-Length': '${bytes.length}',
    };
    final signed = _signS3(
      method: 'PUT',
      uri: uri,
      config: config,
      headers: headers,
      payloadBytes: bytes,
    );
    final response = await http
        .put(uri, headers: signed, body: bytes)
        .timeout(const Duration(seconds: 30));
    if (response.statusCode == 200 || response.statusCode == 204) return;
    _throwHttpError('S3 上传失败', response);
  }

  Uri _s3Uri(BackupServiceConfig config, String key) {
    final endpoint = config.s3Endpoint
        .replaceFirst(RegExp(r'^https?://'), '')
        .replaceFirst(RegExp(r'/$'), '');
    final scheme = endpoint.contains('localhost') ? 'http' : 'https';
    final encodedKey = key.split('/').map(Uri.encodeComponent).join('/');
    final path = encodedKey.isEmpty
        ? '/${config.s3Bucket}'
        : '/${config.s3Bucket}/$encodedKey';
    return Uri.parse('$scheme://$endpoint$path');
  }

  Map<String, String> _signS3({
    required String method,
    required Uri uri,
    required BackupServiceConfig config,
    required Map<String, String> headers,
    List<int>? payloadBytes,
  }) {
    final now = DateTime.now().toUtc();
    final dateStamp = _dateStamp(now);
    final amzDate = _amzDate(now);
    final region =
        config.s3Region.trim().isEmpty ? 'us-east-1' : config.s3Region.trim();
    final payloadHash = _sha256Hex(payloadBytes ?? const []);
    final signedHeaders = {
      ...headers,
      'x-amz-date': amzDate,
      'x-amz-content-sha256': payloadHash,
    };
    final signedKeys = signedHeaders.keys
        .map((key) => key.toLowerCase())
        .toSet()
        .toList()
      ..sort();
    final canonicalHeaders = signedKeys.map((key) {
      final originalKey = signedHeaders.keys.firstWhere(
        (candidate) => candidate.toLowerCase() == key,
      );
      return '$key:${signedHeaders[originalKey]!.trim()}\n';
    }).join();
    final canonicalQuery = uri.queryParameters.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    final canonicalRequest = [
      method,
      uri.path.isEmpty ? '/' : uri.path,
      canonicalQuery
          .map((entry) =>
              '${Uri.encodeComponent(entry.key)}=${Uri.encodeComponent(entry.value)}')
          .join('&'),
      canonicalHeaders,
      signedKeys.join(';'),
      payloadHash,
    ].join('\n');
    final credentialScope = '$dateStamp/$region/s3/aws4_request';
    final stringToSign = [
      'AWS4-HMAC-SHA256',
      amzDate,
      credentialScope,
      _sha256StringHex(canonicalRequest),
    ].join('\n');
    final signingKey = _hmacBytes(
      _hmacBytes(
        _hmacBytes(
          _hmacBytes(utf8.encode('AWS4${config.s3SecretKey}'), dateStamp),
          region,
        ),
        's3',
      ),
      'aws4_request',
    );
    final signature = _hex(Hmac(sha256, signingKey)
        .convert(
          utf8.encode(stringToSign),
        )
        .bytes);
    return {
      ...signedHeaders,
      'Authorization': 'AWS4-HMAC-SHA256 '
          'Credential=${config.s3AccessKey}/$credentialScope, '
          'SignedHeaders=${signedKeys.join(';')}, '
          'Signature=$signature',
    };
  }

  String _remoteBackupPath(BackupServiceConfig config, String fileName) {
    final prefix = config.webdavRemotePath.trim().isEmpty
        ? '/HayPet'
        : config.webdavRemotePath.trim();
    final normalizedPrefix = prefix.endsWith('/') ? prefix : '$prefix/';
    return '$normalizedPrefix$fileName';
  }

  void _throwHttpError(String title, http.Response response) {
    final body = response.body.trim();
    final detail =
        body.isEmpty ? '' : ': ${body.substring(0, body.length.clamp(0, 220))}';
    throw Exception('$title (${response.statusCode})$detail');
  }

  String _trimRight(String value) =>
      value.trim().replaceFirst(RegExp(r'/$'), '');

  String _encodePath(String path) {
    return path.split('/').map(Uri.encodeComponent).join('/');
  }

  String _dateStamp(DateTime value) {
    return value.toIso8601String().split('T').first.replaceAll('-', '');
  }

  String _amzDate(DateTime value) {
    return '${_dateStamp(value)}T'
        '${value.hour.toString().padLeft(2, '0')}'
        '${value.minute.toString().padLeft(2, '0')}'
        '${value.second.toString().padLeft(2, '0')}Z';
  }

  String _sha256Hex(List<int> bytes) => _hex(sha256.convert(bytes).bytes);

  String _sha256StringHex(String value) => _sha256Hex(utf8.encode(value));

  List<int> _hmacBytes(List<int> key, String data) {
    return Hmac(sha256, key).convert(utf8.encode(data)).bytes;
  }

  String _hex(List<int> bytes) {
    const table = '0123456789abcdef';
    final buffer = StringBuffer();
    for (final byte in bytes) {
      buffer
        ..write(table[(byte >> 4) & 0x0f])
        ..write(table[byte & 0x0f]);
    }
    return buffer.toString();
  }
}
