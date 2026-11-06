import 'dart:async';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../api/client.dart';
import 'media_use.dart';

typedef MediaLocalReaders = ({
  Future<String?> Function(String source) readUrl,
  Future<Uint8List?> Function(String source) readBytes,
});

// Classify even malformed managed references so they never become public URLs.
bool isManagedLocalMedia(String source) =>
    source.trimLeft().toLowerCase().startsWith('local-media:');

enum MediaAccessFailure {
  unauthenticated,
  forbidden,
  notFound,
  staleSession,
  invalidSource,
  invalidGrant,
  redirected,
  tooLarge,
  emptyMedia,
  timeout,
  transport,
}

/// Safe to persist in recovery errors: contains no URL, body, token or cause.
class MediaAccessException extends ApiException {
  MediaAccessException(this.kind, {int? statusCode})
      : super(statusCode: statusCode ?? 0, message: _mediaFailureMessage(kind));

  final MediaAccessFailure kind;

  @override
  String toString() => message;
}

String _mediaFailureMessage(MediaAccessFailure kind) => switch (kind) {
      MediaAccessFailure.unauthenticated => '登录状态已失效，请重新登录后读取媒体',
      MediaAccessFailure.forbidden => '当前账号无权读取此媒体',
      MediaAccessFailure.notFound => '媒体不存在或已被删除',
      MediaAccessFailure.staleSession => '账号或登录状态已变更，请重新读取媒体',
      MediaAccessFailure.invalidSource => '媒体地址无效，无法读取',
      MediaAccessFailure.invalidGrant => '媒体授权无效或已过期，请重试',
      MediaAccessFailure.redirected => '媒体地址发生重定向，已停止读取',
      MediaAccessFailure.tooLarge => '媒体文件超过允许的读取大小',
      MediaAccessFailure.emptyMedia => '媒体文件为空，无法读取',
      MediaAccessFailure.timeout => '媒体读取超时，请检查网络后重试',
      MediaAccessFailure.transport => '媒体读取失败，请检查网络后重试',
    };

/// Ephemeral grants belong to this captured client/session, never to a model.
class MediaAccessService {
  MediaAccessService({
    required ApiClient client,
    required bool Function() isCurrentSession,
    bool authenticated = true,
    Future<String?> Function(String source)? localUrlReader,
    Future<Uint8List?> Function(String source)? localBytesReader,
    MediaUseFactory? localUseFactory,
    http.Client? downloadClient,
    DateTime Function()? now,
    this.maxDownloadBytes = 100 * 1024 * 1024,
    this.downloadTimeout = const Duration(minutes: 2),
  })  : _client = client,
        _isCurrentSession = isCurrentSession,
        _authenticated = authenticated,
        _localUrlReader = localUrlReader,
        _localBytesReader = localBytesReader,
        _localUseFactory = localUseFactory,
        _downloads = downloadClient ?? http.Client(),
        _now = now ?? DateTime.now,
        _origin = Uri.parse(client.baseUrl) {
    if (!const {'http', 'https'}.contains(_origin.scheme) ||
        !_origin.hasAuthority ||
        _origin.userInfo.isNotEmpty ||
        _origin.hasQuery ||
        _origin.hasFragment) {
      throw const FormatException('Invalid media origin');
    }
  }

  final ApiClient _client;
  final bool Function() _isCurrentSession;
  final bool _authenticated;
  final Future<String?> Function(String source)? _localUrlReader;
  final Future<Uint8List?> Function(String source)? _localBytesReader;
  final MediaUseFactory? _localUseFactory;
  final http.Client _downloads;
  final DateTime Function() _now;
  final Uri _origin;
  final int maxDownloadBytes;
  final Duration downloadTimeout;
  final _grants = <String, _MediaGrant>{};
  final _pending = <String, Future<_MediaGrant>>{};
  bool _disposed = false;

  bool get isCurrentSession => !_disposed && _isCurrentSession();

  Future<MediaUse> beginUse(MediaUseKind kind,
      {Iterable<String> sources = const []}) async {
    _checkSession();
    final use = await _localUseFactory?.call(kind, sources: sources) ??
        MediaUse(beforeRun: () async => _checkSession());
    if (!isCurrentSession) {
      await use.close();
      _checkSession();
    }
    return use;
  }

  void _checkSession() {
    if (!isCurrentSession) {
      throw MediaAccessException(MediaAccessFailure.staleSession);
    }
  }

  bool _sameOrigin(Uri uri) =>
      uri.scheme == _origin.scheme &&
      uri.host == _origin.host &&
      uri.port == _origin.port &&
      uri.userInfo.isEmpty;

  String? _privatePath(String original) {
    final uri = Uri.tryParse(original);
    if (uri == null) throw const FormatException('Invalid media URL');
    final relative = !uri.hasScheme && !uri.hasAuthority;
    if (!relative && !_sameOrigin(uri)) return null;
    final rawPath = original.split(RegExp('[?#]')).first;
    if (!uri.path.startsWith('/uploads/')) {
      // URI normalization must not turn traversal into an unrelated public URL.
      if (rawPath.contains('/uploads/')) {
        throw const FormatException('Ambiguous upload path');
      }
      return null;
    }
    if (original != original.trim() ||
        rawPath.contains('%') ||
        rawPath.contains('\\') ||
        rawPath.contains(RegExp(r'(^|/)\.{1,2}(/|$)')) ||
        uri.path.contains('//') ||
        !RegExp(r'^/uploads/[A-Za-z0-9_./-]+$').hasMatch(uri.path) ||
        uri.path.endsWith('/')) {
      throw const FormatException('Ambiguous upload path');
    }
    return uri.path;
  }

  bool isPrivateMedia(String original) => _privatePath(original) != null;

  Future<String> readUrl(String original, {bool refresh = false}) async {
    try {
      final url = await _readUrl(original, refresh: refresh);
      _checkSession();
      return url;
    } catch (error) {
      throw _safeFailure(error);
    }
  }

  Future<String> _readUrl(String original, {bool refresh = false}) async {
    _checkSession();
    final managed = isManagedLocalMedia(original);
    final path = _privatePath(original);
    if (managed || path != null) {
      final local = await _readLocal(
          managed ? original : path!, _localUrlReader,
          managed: managed);
      if (local != null) {
        final uri = Uri.tryParse(local);
        if (!local.startsWith('file:///') ||
            uri == null ||
            uri.scheme != 'file' ||
            !uri.hasAbsolutePath ||
            uri.host.isNotEmpty ||
            uri.userInfo.isNotEmpty ||
            uri.hasQuery ||
            uri.hasFragment) {
          throw const FormatException('Invalid local media result');
        }
        return local;
      }
    }
    if (path == null) {
      final uri = Uri.tryParse(original);
      if (uri?.queryParameters.containsKey('access') == true ||
          uri?.userInfo.isNotEmpty == true) {
        throw const FormatException('Foreign media grant');
      }
      return original;
    }
    return _readRemoteUrl(path, refresh: refresh);
  }

  Future<T?> _readLocal<T>(
      String source, Future<T?> Function(String source)? reader,
      {required bool managed}) async {
    _checkSession();
    if (reader == null) {
      if (managed) {
        throw MediaAccessException(MediaAccessFailure.invalidSource);
      }
      return null;
    }
    final value = await reader(source).timeout(downloadTimeout);
    _checkSession();
    if (value == null && managed) {
      throw MediaAccessException(MediaAccessFailure.notFound, statusCode: 404);
    }
    return value;
  }

  Future<String> _readRemoteUrl(String path, {bool refresh = false}) async {
    _checkSession();
    if (!_authenticated) {
      throw MediaAccessException(MediaAccessFailure.unauthenticated,
          statusCode: 401);
    }
    if (refresh) _grants.remove(path);
    final cached = _grants[path];
    if (cached != null &&
        cached.expiresAt
            .isAfter(_now().toUtc().add(const Duration(seconds: 30)))) {
      return cached.url;
    }
    final pending = _pending[path] ??= _requestGrant(path);
    try {
      final grant = await pending;
      _checkSession();
      return grant.url;
    } finally {
      if (identical(_pending[path], pending)) _pending.remove(path);
    }
  }

  Future<_MediaGrant> _requestGrant(String path) async {
    _checkSession();
    final response = await _client
        .post('/media/read-urls',
            body: {
              'paths': [path]
            },
            beforeSend: () async => _checkSession())
        .timeout(downloadTimeout);
    _checkSession();
    final items = response is Map ? response['items'] : null;
    if (items is! List || items.length != 1) {
      throw MediaAccessException(MediaAccessFailure.invalidGrant);
    }
    final item = items.single;
    if (item is! Map || item['path'] != path || item['url'] is! String) {
      throw MediaAccessException(MediaAccessFailure.invalidGrant);
    }
    final raw = item['url'] as String;
    final url = _origin.resolve(raw);
    final expiry = DateTime.tryParse(item['expires_at']?.toString() ?? '');
    final access = url.queryParametersAll['access'];
    if (!_sameOrigin(url) ||
        _privatePath(raw) != path ||
        url.hasFragment ||
        url.queryParameters.length != 1 ||
        access == null ||
        access.length != 1 ||
        access.single.isEmpty ||
        expiry == null ||
        !expiry.isUtc ||
        !expiry.isAfter(_now().toUtc()) ||
        expiry.isAfter(_now().toUtc().add(const Duration(minutes: 11)))) {
      throw MediaAccessException(MediaAccessFailure.invalidGrant);
    }
    final grant = _MediaGrant(url.toString(), expiry);
    if (_grants.length >= 256) _grants.remove(_grants.keys.first);
    _grants[path] = grant;
    return grant;
  }

  /// Reads owned local media first, then same-origin canonical uploads.
  /// A missing managed reference or local read error never falls back to HTTP.
  Future<Uint8List> readBytes(String original) async {
    try {
      final bytes = await _readBytes(original);
      _checkSession();
      return bytes;
    } catch (error) {
      throw _safeFailure(error);
    }
  }

  Future<Uint8List> _readBytes(String original) async {
    _checkSession();
    final managed = isManagedLocalMedia(original);
    final path = _privatePath(original);
    if (!managed && path == null) {
      throw const FormatException('Only same-origin uploads can be downloaded');
    }
    final local = await _readLocal(
        managed ? original : path!, _localBytesReader,
        managed: managed);
    if (local != null) {
      if (local.length > maxDownloadBytes) {
        throw MediaAccessException(MediaAccessFailure.tooLarge,
            statusCode: 413);
      }
      if (local.isEmpty) {
        throw MediaAccessException(MediaAccessFailure.emptyMedia);
      }
      return local;
    }
    for (var attempt = 0; attempt < 2; attempt++) {
      // A URL callback may return file:, but only the byte callback reads it.
      final url = await _readRemoteUrl(path!, refresh: attempt > 0);
      _checkSession();
      final request = http.Request('GET', Uri.parse(url))
        ..followRedirects = false
        ..maxRedirects = 0;
      final response = await _downloads.send(request).timeout(downloadTimeout);
      if (!isCurrentSession) await response.stream.listen(null).cancel();
      _checkSession();
      if ((response.statusCode == 401 || response.statusCode == 403) &&
          attempt == 0) {
        await response.stream.listen(null).cancel();
        _checkSession();
        continue;
      }
      if (response.statusCode != 200 ||
          response.isRedirect ||
          (response.contentLength ?? 0) > maxDownloadBytes) {
        await response.stream.listen(null).cancel();
        _checkSession();
        if ((response.contentLength ?? 0) > maxDownloadBytes) {
          throw MediaAccessException(MediaAccessFailure.tooLarge,
              statusCode: 413);
        }
        if (response.isRedirect ||
            (response.statusCode >= 300 && response.statusCode < 400)) {
          throw MediaAccessException(MediaAccessFailure.redirected,
              statusCode: response.statusCode);
        }
        throw _statusFailure(response.statusCode);
      }
      final bytes = BytesBuilder(copy: false);
      final deadline = _now().add(downloadTimeout);
      await for (final chunk in response.stream.timeout(downloadTimeout)) {
        _checkSession();
        if (_now().isAfter(deadline)) {
          throw MediaAccessException(MediaAccessFailure.timeout);
        }
        if (bytes.length + chunk.length > maxDownloadBytes) {
          throw MediaAccessException(MediaAccessFailure.tooLarge,
              statusCode: 413);
        }
        bytes.add(chunk);
      }
      _checkSession();
      if (bytes.isEmpty) {
        throw MediaAccessException(MediaAccessFailure.emptyMedia);
      }
      return bytes.takeBytes();
    }
    throw MediaAccessException(MediaAccessFailure.forbidden, statusCode: 403);
  }

  MediaAccessException _statusFailure(int status) => MediaAccessException(
      switch (status) {
        401 => MediaAccessFailure.unauthenticated,
        403 => MediaAccessFailure.forbidden,
        404 || 410 => MediaAccessFailure.notFound,
        413 => MediaAccessFailure.tooLarge,
        _ => MediaAccessFailure.transport,
      },
      statusCode: status);

  MediaAccessException _safeFailure(Object error) {
    if (!isCurrentSession) {
      return MediaAccessException(MediaAccessFailure.staleSession);
    }
    if (error is MediaAccessException) return error;
    if (error is ApiException) return _statusFailure(error.statusCode);
    if (error is FormatException) {
      return MediaAccessException(MediaAccessFailure.invalidSource);
    }
    if (error is TimeoutException) {
      return MediaAccessException(MediaAccessFailure.timeout);
    }
    return MediaAccessException(MediaAccessFailure.transport);
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _grants.clear();
    _pending.clear();
    _downloads.close();
  }
}

class _MediaGrant {
  const _MediaGrant(this.url, this.expiresAt);
  final String url;
  final DateTime expiresAt;
}
