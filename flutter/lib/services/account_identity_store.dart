import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'account_storage_scope.dart';

// Bind only server-authenticated identities, never decoded JWT claims. The
// token fingerprint prevents a previous account from claiming a new token.
class AccountIdentityStore {
  const AccountIdentityStore();

  String _key(String backendUrl, String token) {
    final binding = jsonEncode([normalizeAccountBackend(backendUrl), token]);
    return 'account.identity.v1.${sha256.convert(utf8.encode(binding))}';
  }

  Future<String?> lookup({
    required String backendUrl,
    required String token,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final id = prefs.getString(_key(backendUrl, token));
    return id == null || id.trim().isEmpty ? null : id;
  }

  Future<void> remember({
    required String backendUrl,
    required String token,
    required String userId,
  }) async {
    if (token.isEmpty || userId.trim().isEmpty) {
      throw ArgumentError('An authenticated token and user ID are required');
    }
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString(_key(backendUrl, token), userId)) {
      throw StateError('无法保存账号身份，请重试');
    }
  }
}
