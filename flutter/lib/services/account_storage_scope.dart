import 'dart:convert';

import 'package:crypto/crypto.dart';

String normalizeAccountBackend(String value) {
  final uri = Uri.parse(value);
  if (!uri.hasAuthority ||
      !const {'http', 'https'}.contains(uri.scheme) ||
      uri.userInfo.isNotEmpty ||
      uri.hasQuery ||
      uri.hasFragment) {
    throw const FormatException('Invalid account backend');
  }
  return uri.normalizePath().toString().replaceFirst(RegExp(r'/+$'), '');
}

class AccountStorageScope {
  AccountStorageScope._(String backendUrl, this.kind, this.userId)
      : backendUrl = normalizeAccountBackend(backendUrl);

  factory AccountStorageScope.account({
    required String backendUrl,
    required String userId,
  }) {
    if (userId.trim().isEmpty) throw ArgumentError.value(userId, 'userId');
    return AccountStorageScope._(backendUrl, 'account', userId);
  }

  factory AccountStorageScope.visitor({required String backendUrl}) =>
      AccountStorageScope._(backendUrl, 'visitor', null);

  factory AccountStorageScope.unverified({required String backendUrl}) =>
      AccountStorageScope._(backendUrl, 'unverified', null);

  final String backendUrl;
  final String kind;
  final String? userId;

  bool get isAccount => kind == 'account';
  bool get isUsable => kind != 'unverified';

  String get namespace => sha256
      .convert(utf8.encode(jsonEncode([backendUrl, kind, userId])))
      .toString();

  String get databaseFileName => 'haypet_mobile.$namespace.sqlite';

  String preferenceKey(String key) => 'account.v1.$namespace.$key';

  void requireUsable() {
    if (!isUsable) {
      throw StateError('请先联网验证当前账号，再使用本地数据或同步');
    }
  }
}
