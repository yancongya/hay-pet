import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../api/client.dart';
import '../utils/user_facing_error.dart';
import 'session_providers.dart';

enum CloudAccountStatus {
  signedOut,
  checking,
  connected,
  expired,
  forbidden,
  unavailable,
}

class CloudAccountState {
  const CloudAccountState(this.status,
      {this.message, this.userId, this.retryable = false});

  final CloudAccountStatus status;
  final String? message;
  final String? userId;
  final bool retryable;

  bool get isConnected => status == CloudAccountStatus.connected;
}

class CloudAccountNotifier extends StateNotifier<CloudAccountState> {
  CloudAccountNotifier(
      this._client, this._session, this._isCurrentSession, this._bindIdentity)
      : super(CloudAccountState(_session.loading || _session.isReal
            ? CloudAccountStatus.checking
            : CloudAccountStatus.signedOut)) {
    if (!_session.loading && _session.isReal) verify();
  }

  final ApiClient _client;
  final SessionState _session;
  final bool Function() _isCurrentSession;
  final Future<bool> Function(String userId, bool Function() isCurrent)
      _bindIdentity;
  int _request = 0;

  bool get _isCurrent => mounted && _isCurrentSession();

  Future<bool> verify() async {
    if (!_isCurrent || _session.loading || !_session.isReal) return false;
    final request = ++_request;
    state = const CloudAccountState(CloudAccountStatus.checking);
    try {
      final user = await _client.get('/auth/me').timeout(
            const Duration(seconds: 10),
          );
      if (!_isCurrent || request != _request) return false;
      if (user is! Map<String, dynamic> ||
          user['id'] is! String ||
          (user['id'] as String).isEmpty) {
        throw const FormatException('Invalid account response');
      }
      if (user['is_enabled'] == false) {
        throw ApiException(statusCode: 403, message: '账号已被禁用');
      }
      if (!await _bindIdentity(
          user['id'] as String, () => _isCurrent && request == _request)) {
        if (!_isCurrent || request != _request) return false;
        throw StateError('账号身份与当前服务地址不一致，请重新登录');
      }
      if (!_isCurrent || request != _request) return false;
      state = CloudAccountState(
        CloudAccountStatus.connected,
        userId: user['id'] as String,
      );
      return true;
    } catch (error) {
      if (!_isCurrent || request != _request) return false;
      reportFailure(error);
      return false;
    }
  }

  void reportFailure(Object error) {
    if (!_isCurrent) return;
    ++_request;
    // Authentication failures never change the local data mode or its stores.
    state = CloudAccountState(
      switch (error) {
        ApiException(statusCode: 401) => CloudAccountStatus.expired,
        ApiException(statusCode: 403) => CloudAccountStatus.forbidden,
        _ => CloudAccountStatus.unavailable,
      },
      retryable: isRetryableCloudFailure(error),
      message: error is TimeoutException || error is http.ClientException
          ? '无法连接服务器，请检查网络后重试'
          : userFacingError(error, fallback: '账号验证失败，请稍后重试'),
    );
  }
}

/// Only transport failures and temporary server failures are retryable.
/// Invalid identity/response and explicit permission failures require attention.
bool isRetryableCloudFailure(Object error) =>
    error is TimeoutException ||
    error is http.ClientException ||
    (error is ApiException &&
        error.statusCode >= 500 &&
        error.statusCode < 600);

final cloudAccountProvider =
    StateNotifierProvider.autoDispose<CloudAccountNotifier, CloudAccountState>(
        (ref) {
  ref.watch(sessionProvider.select((session) => (
        session.authRevision,
        session.mode,
        session.loading,
        session.token,
      )));
  final session = ref.read(sessionProvider);
  final client = ref.watch(accountApiClientProvider);
  return CloudAccountNotifier(
    client,
    session,
    () =>
        ref.read(sessionProvider).authRevision == session.authRevision &&
        ref.read(sessionProvider).token == session.token,
    (userId, isCurrent) =>
        ref.read(sessionProvider.notifier).bindVerifiedAccount(
              userId,
              expectedSession: session,
              backendUrl: client.baseUrl,
              isCurrentRequest: isCurrent,
            ),
  );
});
