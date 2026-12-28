import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:xml/xml.dart';

import '../providers/sync_backup_provider.dart';
import 'icloud_backup_transport.dart';

class RemoteBackupFile {
  const RemoteBackupFile({required this.name, this.size, this.modifiedAt});
  final String name;
  final int? size;
  final DateTime? modifiedAt;
}

class CloudBackupService {
  const CloudBackupService({http.Client? client}) : _client = client;
  final http.Client? _client;
  static const maxBackupBytes = 128 * 1024 * 1024;
  static const _maxListBytes = 2 * 1024 * 1024;
  static const _maxPages = 100;

  static bool isBackupName(String name) =>
      RegExp(r'^haypet-backup-[0-9A-Za-z_-]{8,100}\.(json|zip)$')
          .hasMatch(name);

  Future<List<RemoteBackupFile>> listBackups({
    required BackupServiceMode mode,
    required BackupServiceConfig config,
  }) async {
    final prefix = _remotePrefix(config, mode);
    final entries = <RemoteBackupFile>[];
    switch (mode) {
      case BackupServiceMode.icloud:
        for (final row in await const ICloudBackupTransport().list()) {
          final name = row['name'];
          if (name is! String || !isBackupName(name)) continue;
          entries.add(RemoteBackupFile(
              name: name,
              size: row['size'] is int ? row['size'] as int : null));
        }
        break;
      case BackupServiceMode.webdav:
        final dir = _webDavUri(config, prefix);
        final response = await _webDavRequest(
            method: 'PROPFIND',
            uri: dir,
            config: config,
            headers: {'Depth': '1'});
        if (response.statusCode != 207) {
          _throwHttpError('WebDAV 备份列表读取失败', response);
        }
        for (final item
            in _xmlElements(XmlDocument.parse(response.body), 'response')) {
          final href = _xmlValue(item, 'href');
          if (href == null) continue;
          final uri = dir.resolve(href);
          if (uri.origin != dir.origin ||
              uri.hasQuery ||
              uri.hasFragment ||
              uri.pathSegments.isEmpty) {
            continue;
          }
          final name = uri.pathSegments.last;
          // Ignore cross-origin, sibling and nested entries; never follow a returned URL.
          if (!isBackupName(name) ||
              uri != _webDavUri(config, '$prefix$name')) {
            continue;
          }
          entries.add(RemoteBackupFile(
              name: name,
              size: int.tryParse(_xmlValue(item, 'getcontentlength') ?? '')));
        }
        break;
      case BackupServiceMode.s3:
        String? token;
        for (var page = 0; page < _maxPages; page++) {
          final uri = _s3Query(_s3Uri(config, ''), {
            'list-type': '2',
            'prefix': prefix,
            'delimiter': '/',
            if (token != null) 'continuation-token': token,
          });
          final response = await _request('GET', uri,
              headers: _signS3(
                  method: 'GET',
                  uri: uri,
                  config: config,
                  headers: {'Host': uri.authority}));
          if (response.statusCode != 200) {
            _throwHttpError('S3 备份列表读取失败', response);
          }
          final doc = XmlDocument.parse(response.body);
          for (final item in _xmlElements(doc, 'Contents')) {
            final key = _xmlValue(item, 'Key');
            if (key == null || !key.startsWith(prefix)) continue;
            final name = key.substring(prefix.length);
            if (!isBackupName(name)) continue;
            entries.add(RemoteBackupFile(
                name: name,
                size: int.tryParse(_xmlValue(item, 'Size') ?? ''),
                modifiedAt:
                    DateTime.tryParse(_xmlValue(item, 'LastModified') ?? '')));
          }
          if (_xmlValue(doc, 'IsTruncated') != 'true') break;
          final next = _xmlValue(doc, 'NextContinuationToken');
          if (next == null ||
              next.isEmpty ||
              next == token ||
              page == _maxPages - 1) {
            throw const FormatException('S3 备份列表分页不完整');
          }
          token = next;
        }
        break;
    }
    final unique = {for (final entry in entries) entry.name: entry}
        .values
        .toList()
      ..sort((a, b) => b.name.compareTo(a.name));
    return List.unmodifiable(unique);
  }

  Future<Uint8List> downloadBackup({
    required BackupServiceMode mode,
    required BackupServiceConfig config,
    required String fileName,
  }) async {
    if (!isBackupName(fileName)) throw const FormatException('无效备份文件名');
    final key = _remoteBackupPath(config, mode, fileName);
    late final http.Response response;
    switch (mode) {
      case BackupServiceMode.icloud:
        final bytes = await const ICloudBackupTransport().get(fileName);
        if (bytes.length > maxBackupBytes) {
          throw const FormatException('远端文件超过可处理大小');
        }
        return bytes;
      case BackupServiceMode.webdav:
        response = await _webDavRequest(
            method: 'GET',
            uri: _webDavUri(config, key),
            config: config,
            limit: maxBackupBytes);
        break;
      case BackupServiceMode.s3:
        final uri = _s3Uri(config, key);
        response = await _request('GET', uri,
            headers: _signS3(
                method: 'GET',
                uri: uri,
                config: config,
                headers: {'Host': uri.authority}),
            limit: maxBackupBytes);
        break;
    }
    if (response.statusCode != 200) _throwHttpError('备份下载失败', response);
    if (response.bodyBytes.isEmpty) throw const FormatException('备份文件为空');
    return response.bodyBytes;
  }

  Iterable<XmlElement> _xmlElements(XmlNode node, String name) =>
      node.descendants
          .whereType<XmlElement>()
          .where((e) => e.name.local == name);
  String? _xmlValue(XmlNode node, String name) =>
      _xmlElements(node, name).firstOrNull?.innerText.trim();

  Future<http.Response> _request(
    String method,
    Uri uri, {
    Map<String, String>? headers,
    List<int>? body,
    int limit = _maxListBytes,
  }) async {
    _validateEndpoint(uri);
    final client = _client ?? http.Client();
    try {
      final request = http.Request(method, uri)..followRedirects = false;
      request.headers.addAll(headers ?? {});
      if (body != null) request.bodyBytes = body;
      final streamed =
          await client.send(request).timeout(const Duration(seconds: 30));
      final buffer = BytesBuilder(copy: false);
      if ((streamed.contentLength ?? 0) > limit) {
        await streamed.stream.listen((_) {}).cancel();
        throw const FormatException('远端文件超过可处理大小');
      }
      await for (final bytes
          in streamed.stream.timeout(const Duration(seconds: 30))) {
        if (buffer.length + bytes.length > limit) {
          throw const FormatException('远端文件超过可处理大小');
        }
        buffer.add(bytes);
      }
      return http.Response.bytes(buffer.takeBytes(), streamed.statusCode,
          headers: streamed.headers);
    } finally {
      if (_client == null) client.close();
    }
  }

  void _validateEndpoint(Uri uri) {
    if (uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.fragment.isNotEmpty ||
        (uri.scheme != 'https' &&
            !(uri.scheme == 'http' &&
                !kReleaseMode &&
                (uri.host == 'localhost' ||
                    uri.host == '127.0.0.1' ||
                    uri.host == '::1')))) {
      throw const FormatException('请使用 HTTPS 服务地址；调试环境只允许本机 HTTP');
    }
  }

  Uri _baseUri(String value, {bool implicitHttps = false}) {
    final input = value.trim();
    final uri = Uri.parse(
        implicitHttps && !input.contains('://') ? 'https://$input' : input);
    _validateEndpoint(uri);
    if (uri.hasQuery ||
        uri.pathSegments.any((part) =>
            part == '.' ||
            part == '..' ||
            part.contains('/') ||
            part.contains('\\'))) {
      throw const FormatException('服务地址包含不支持的路径或参数');
    }
    return uri;
  }

  Uri _webDavUri(BackupServiceConfig config, String key) {
    final base = _baseUri(config.webdavUrl);
    return base.replace(pathSegments: [
      ...base.pathSegments.where((e) => e.isNotEmpty),
      ...key.split('/').where((e) => e.isNotEmpty),
      if (key.endsWith('/')) ''
    ]);
  }

  void _validateBucket(String bucket) {
    if (!RegExp(r'^[A-Za-z0-9][A-Za-z0-9._-]{0,99}$').hasMatch(bucket)) {
      throw const FormatException('无效存储桶名称');
    }
  }

  Future<void> testConnection({
    required BackupServiceMode mode,
    required BackupServiceConfig config,
  }) async {
    switch (mode) {
      case BackupServiceMode.icloud:
        await const ICloudBackupTransport().test();
        break;
      case BackupServiceMode.webdav:
        await _testWebDav(config);
      case BackupServiceMode.s3:
        await _testS3(config);
    }
  }

  Future<void> uploadBackup({
    required BackupServiceMode mode,
    required BackupServiceConfig config,
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
  }) async {
    if (!isBackupName(fileName) || bytes.length > maxBackupBytes) {
      throw const FormatException('备份文件名或大小无效');
    }
    final remotePath = _remoteBackupPath(config, mode, fileName);
    switch (mode) {
      case BackupServiceMode.icloud:
        await const ICloudBackupTransport().put(fileName, bytes);
        break;
      case BackupServiceMode.webdav:
        await _uploadWebDav(config, remotePath, bytes, mimeType);
      case BackupServiceMode.s3:
        await _uploadS3(config, remotePath, bytes, mimeType);
    }
  }

  Future<void> _testWebDav(BackupServiceConfig config) async {
    final uri = _webDavUri(config, '/');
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
    await _ensureWebDavDirectory(config);
    final target = _webDavUri(config, remotePath);
    final response = await _webDavRequest(
      method: 'PUT',
      uri: target,
      config: config,
      body: bytes,
      headers: {
        'Content-Type': mimeType,
        'Content-Length': '${bytes.length}',
        'If-None-Match': '*',
      },
    ).timeout(const Duration(seconds: 30));
    if (response.statusCode == 200 ||
        response.statusCode == 201 ||
        response.statusCode == 204) {
      return;
    }
    _throwHttpError('WebDAV 上传失败', response);
  }

  Future<void> _ensureWebDavDirectory(BackupServiceConfig config) async {
    final parts = _remotePrefix(config, BackupServiceMode.webdav)
        .split('/')
        .where((e) => e.isNotEmpty);
    var prefix = '';
    for (final part in parts) {
      prefix += '$part/';
      final uri = _webDavUri(config, prefix);
      final probe = await _webDavRequest(
          method: 'PROPFIND',
          uri: uri,
          config: config,
          headers: {'Depth': '0'});
      if (probe.statusCode == 207) continue;
      if (probe.statusCode != 404) _throwHttpError('WebDAV 目录检查失败', probe);
      final create =
          await _webDavRequest(method: 'MKCOL', uri: uri, config: config);
      if (create.statusCode == 201) continue;
      if (create.statusCode == 405) {
        final existing = await _webDavRequest(
            method: 'PROPFIND',
            uri: uri,
            config: config,
            headers: {'Depth': '0'});
        if (existing.statusCode == 207) continue;
      }
      _throwHttpError('WebDAV 目录创建失败', create);
    }
  }

  Future<http.Response> _webDavRequest({
    required String method,
    required Uri uri,
    required BackupServiceConfig config,
    Map<String, String>? headers,
    Object? body,
    int limit = _maxListBytes,
  }) async {
    final credentials = base64Encode(
        utf8.encode('${config.webdavUsername}:${config.webdavPassword}'));
    return _request(method, uri,
        headers: {'Authorization': 'Basic $credentials', ...?headers},
        body: body is List<int> ? body : null,
        limit: limit);
  }

  Future<void> _testS3(BackupServiceConfig config) async {
    final uri = _s3Query(_s3Uri(config, ''), {
      'list-type': '2',
      'prefix': _remotePrefix(config, BackupServiceMode.s3),
      'max-keys': '1'
    });
    final signed = _signS3(
        method: 'GET',
        uri: uri,
        config: config,
        headers: {'Host': uri.authority});
    final response = await _request('GET', uri, headers: signed);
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
      'Host': uri.authority,
      'Content-Type': mimeType,
      'Content-Length': '${bytes.length}',
      'If-None-Match': '*',
    };
    final signed = _signS3(
      method: 'PUT',
      uri: uri,
      config: config,
      headers: headers,
      payloadBytes: bytes,
    );
    final response = await _request('PUT', uri, headers: signed, body: bytes);
    if (response.statusCode == 200 || response.statusCode == 204) return;
    _throwHttpError('S3 上传失败', response);
  }

  Uri _s3Uri(BackupServiceConfig config, String key) {
    final base = _baseUri(config.s3Endpoint, implicitHttps: true);
    _validateBucket(config.s3Bucket);
    if (base.pathSegments.any((part) => part.isNotEmpty)) {
      throw const FormatException('S3 Endpoint 不应包含路径');
    }
    return base.replace(pathSegments: [
      config.s3Bucket,
      ...key.split('/').where((e) => e.isNotEmpty)
    ]);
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
      uri.pathSegments.isEmpty
          ? '/'
          : '/${uri.pathSegments.map(_awsEncode).join('/')}',
      canonicalQuery
          .map((entry) => '${_awsEncode(entry.key)}=${_awsEncode(entry.value)}')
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

  String _remoteBackupPath(
      BackupServiceConfig config, BackupServiceMode mode, String fileName) {
    if (!isBackupName(fileName)) throw const FormatException('无效备份文件名');
    return '${_remotePrefix(config, mode)}$fileName';
  }

  String _remotePrefix(BackupServiceConfig config, BackupServiceMode mode) {
    final configured = switch (mode) {
      BackupServiceMode.webdav => config.webdavRemotePath,
      BackupServiceMode.s3 => config.s3RemotePath,
      BackupServiceMode.icloud => 'HayPet',
    };
    final raw = configured.trim().isEmpty ? 'HayPet' : configured.trim();
    final parts = raw.split('/').where((part) => part.isNotEmpty).toList();
    if (parts.isEmpty ||
        parts.any((part) =>
            part == '.' ||
            part == '..' ||
            part.contains('\\') ||
            part.contains('%') ||
            part.contains('?') ||
            part.contains('#') ||
            RegExp(r'[\x00-\x1f\x7f]').hasMatch(part))) {
      throw const FormatException('无效备份目录');
    }
    return '${parts.join('/')}/';
  }

  Never _throwHttpError(String title, http.Response response) {
    // Never echo remote bodies that may contain credentials or signed URLs.
    throw Exception('$title (${response.statusCode})');
  }

  Uri _s3Query(Uri uri, Map<String, String> params) {
    final entries = params.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    // Uri.queryParameters uses form-style + for whitespace; SigV4 signs RFC3986 %20.
    return uri.replace(
        query: entries
            .map((e) => '${_awsEncode(e.key)}=${_awsEncode(e.value)}')
            .join('&'));
  }

  String _awsEncode(String value) => Uri.encodeComponent(value)
      .replaceAll('!', '%21')
      .replaceAll("'", '%27')
      .replaceAll('(', '%28')
      .replaceAll(')', '%29')
      .replaceAll('*', '%2A');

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
