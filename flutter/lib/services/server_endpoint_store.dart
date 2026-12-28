import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../api/endpoints.dart';

const serverEndpointPreferenceKey = 'server.endpoints.v1';

/// Accept only a server root or its /api/v1 endpoint. No credentials, query,
/// fragments or proxy subpaths; the server also exposes /ws at its root.
String normalizeServerEndpoint(String input, {bool allowLocalHttp = false}) {
  final text = input.trim();
  final uri = Uri.tryParse(text);
  final rawPath = RegExp(r'^[A-Za-z][A-Za-z0-9+.-]*://[^/?#]+(.*)$')
      .firstMatch(text)
      ?.group(1);
  if (text.isEmpty ||
      uri == null ||
      !uri.hasAuthority ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty ||
      uri.hasQuery ||
      uri.hasFragment ||
      uri.port < 1 ||
      uri.port > 65535 ||
      !const {'', '/', '/api/v1', '/api/v1/'}.contains(rawPath) ||
      text.contains(RegExp(r'[\s\\]'))) {
    throw const FormatException('请输入服务器根地址或 /api/v1 地址');
  }
  if (uri.scheme != 'https' &&
      !(allowLocalHttp && uri.scheme == 'http' && _localHost(uri.host))) {
    throw const FormatException('正式连接需要 HTTPS（调试仅允许本地 HTTP）');
  }
  return Uri(
    scheme: uri.scheme,
    host: uri.host.toLowerCase(),
    port: uri.hasPort ? uri.port : null,
    path: '/api/v1',
  ).toString();
}

bool _localHost(String host) {
  final name = host.toLowerCase();
  if (name == 'localhost' || name == '::1' || name.endsWith('.local')) {
    return true;
  }
  final parts = name.split('.');
  if (parts.length != 4) return false;
  final octets = parts.map(int.tryParse).toList();
  if (octets.any((v) => v == null || v < 0 || v > 255)) return false;
  final a = octets[0]!, b = octets[1]!;
  return a == 10 ||
      a == 127 ||
      (a == 192 && b == 168) ||
      (a == 172 && b >= 16 && b <= 31);
}

class ServerEndpointSettings {
  const ServerEndpointSettings({this.saved = const [], this.active});

  final List<String> saved;
  final String? active;

  String get effective => active ?? hayPetApiBaseUrl;

  bool get configured => active != null || hasExplicitHayPetApiBaseUrl;

  ServerEndpointSettings select(String? value, {bool allowLocalHttp = false}) {
    if (value == null) return ServerEndpointSettings(saved: saved);
    final normalized =
        normalizeServerEndpoint(value, allowLocalHttp: allowLocalHttp);
    return ServerEndpointSettings(
      active: normalized,
      saved: List.unmodifiable(
          [normalized, ...saved.where((v) => v != normalized)]),
    );
  }

  ServerEndpointSettings remove(String value) {
    return ServerEndpointSettings(
      active: active == value ? null : active,
      saved: List.unmodifiable(saved.where((v) => v != value)),
    );
  }
}

/// Only the address list is persisted here, never account credentials.
class ServerEndpointStore {
  const ServerEndpointStore();

  Future<ServerEndpointSettings> load({bool allowLocalHttp = false}) async {
    final prefs = await SharedPreferences.getInstance();
    try {
      final raw = prefs.getString(serverEndpointPreferenceKey);
      if (raw == null) return const ServerEndpointSettings();
      final decoded = jsonDecode(raw);
      if (decoded is! Map || decoded['saved'] is! List) {
        return const ServerEndpointSettings();
      }
      final saved = <String>{};
      for (final value in decoded['saved'] as List) {
        if (value is! String) continue;
        try {
          saved.add(
              normalizeServerEndpoint(value, allowLocalHttp: allowLocalHttp));
        } on FormatException {
          // Invalid persisted addresses never become network destinations.
        }
      }
      final active = decoded['active'];
      return ServerEndpointSettings(
        saved: List.unmodifiable(saved),
        active: active is String && saved.contains(active) ? active : null,
      );
    } catch (_) {
      return const ServerEndpointSettings();
    }
  }

  Future<void> save(ServerEndpointSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    final saved = await prefs.setString(serverEndpointPreferenceKey,
        jsonEncode({'saved': settings.saved, 'active': settings.active}));
    if (!saved) throw StateError('无法保存服务端地址，请重试');
  }
}
