import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'account_storage_scope.dart';
import 'server_endpoint_store.dart';

const _credentialKey = 'session.credentials.v2';

class SessionCredential {
  const SessionCredential({this.token, this.demoName, this.legacy = false});
  final String? token;
  final String? demoName;
  final bool legacy;
}

/// A token is usable only against the backend that authenticated it.
/// A logout writes an explicit tombstone so old keys cannot resurrect a session.
class SessionCredentialStore {
  SessionCredentialStore();

  Future<void> _writeQueue = Future.value();

  Future<SessionCredential> read(String backendUrl,
      {bool allowLegacy = true, bool reload = false}) async {
    final prefs = await SharedPreferences.getInstance();
    if (reload) await prefs.reload();
    final backend = normalizeAccountBackend(backendUrl);
    if (prefs.containsKey(_credentialKey)) {
      try {
        final data = jsonDecode(prefs.getString(_credentialKey) ?? '');
        if (data is Map && data['backend'] == backend) {
          final token = data['token'];
          return SessionCredential(
            token: token is String && token.isNotEmpty ? token : null,
            demoName:
                data['demoName'] is String ? data['demoName'] as String : null,
          );
        }
      } catch (_) {
        // Invalid stored credentials are treated as a signed-out session.
      }
      return const SessionCredential();
    }
    // Upgrade only an existing, never-reconfigured installation.
    if (!allowLegacy || prefs.containsKey(serverEndpointPreferenceKey)) {
      return const SessionCredential();
    }
    return SessionCredential(
      token: prefs.getString('access_token'),
      demoName: prefs.getString('demo_username'),
      legacy: prefs.getString('access_token') != null,
    );
  }

  Future<bool> write(String backendUrl, SessionCredential credential,
      {required bool Function() isCurrent}) {
    // Serialize across provider instances so an obsolete login cannot
    // overwrite a newer server's credential after the switch.
    final future = _writeQueue.then((_) async {
      if (!isCurrent()) return false;
      final prefs = await SharedPreferences.getInstance();
      if (!isCurrent()) return false;
      final ok = await prefs.setString(
          _credentialKey,
          jsonEncode({
            'backend': normalizeAccountBackend(backendUrl),
            'token': credential.token,
            'demoName': credential.demoName,
          }));
      if (!ok) throw StateError('无法保存登录状态，请重试');
      // The bound record is authoritative even if legacy cleanup fails.
      await prefs.remove('access_token');
      await prefs.remove('refresh_token');
      await prefs.remove('demo_username');
      return isCurrent();
    });
    _writeQueue =
        future.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return future;
  }
}
