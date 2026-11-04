import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../api/client.dart';
import '../api/endpoints.dart';
import '../services/account_identity_store.dart';
import '../services/account_storage_scope.dart';

enum SessionMode { visitor, demo, real }

const bool demoPreviewEnabled = bool.fromEnvironment(
  'HAYPET_DEMO_PREVIEW',
  defaultValue: false,
);

SessionMode sessionModeForToken(String? token) {
  if (demoPreviewEnabled) return SessionMode.demo;
  if (token == null || token.isEmpty) {
    return SessionMode.visitor;
  }
  if (token == 'demo-token' || token.startsWith('dev-mock-')) {
    return SessionMode.demo;
  }
  return SessionMode.real;
}

class SessionState {
  const SessionState({
    this.mode = SessionMode.visitor,
    this.token,
    this.demoName,
    this.loading = true,
    this.authRevision = 0,
    this.accountUserId,
    this.accountBackend,
  });

  final SessionMode mode;
  final String? token;
  final String? demoName;
  final bool loading;
  final int authRevision;
  final String? accountUserId;
  final String? accountBackend;

  bool get isVisitor => mode == SessionMode.visitor;
  bool get isDemo => mode == SessionMode.demo;
  bool get isReal => mode == SessionMode.real;

  SessionState copyWith({
    SessionMode? mode,
    String? token,
    String? demoName,
    bool? loading,
    String? accountUserId,
    String? accountBackend,
  }) {
    return SessionState(
      mode: mode ?? this.mode,
      token: token ?? this.token,
      demoName: demoName ?? this.demoName,
      loading: loading ?? this.loading,
      authRevision: authRevision,
      accountUserId: accountUserId ?? this.accountUserId,
      accountBackend: accountBackend ?? this.accountBackend,
    );
  }
}

class SessionNotifier extends StateNotifier<SessionState> {
  SessionNotifier({this.backendUrl = hayPetApiBaseUrl})
      : super(const SessionState()) {
    load();
  }

  int _revision = 0;
  final String backendUrl;
  final _identities = const AccountIdentityStore();

  bool _isCurrent(int revision) => mounted && revision == _revision;

  Future<void> load() async {
    final revision = ++_revision;
    final prefs = await SharedPreferences.getInstance();
    if (!_isCurrent(revision)) return;
    final token = prefs.getString('access_token');
    final demoName = prefs.getString('demo_username');
    final owner = sessionModeForToken(token) == SessionMode.real
        ? await _identities.lookup(backendUrl: backendUrl, token: token!)
        : null;
    if (!_isCurrent(revision)) return;
    state = SessionState(
      mode: sessionModeForToken(token),
      token: token,
      demoName: demoName,
      loading: false,
      authRevision: revision,
      accountUserId: owner,
      accountBackend:
          owner == null ? null : normalizeAccountBackend(backendUrl),
    );
  }

  Future<bool> setToken(String? token,
      {SessionState? expectedSession, String? verifiedUserId}) async {
    if (!mounted ||
        (expectedSession != null &&
            (state.authRevision != expectedSession.authRevision ||
                state.token != expectedSession.token))) {
      return false;
    }
    final revision = ++_revision;
    String? owner;
    if (sessionModeForToken(token) == SessionMode.real) {
      if (verifiedUserId != null) {
        await _identities.remember(
            backendUrl: backendUrl, token: token!, userId: verifiedUserId);
        owner = verifiedUserId;
      } else {
        owner = await _identities.lookup(backendUrl: backendUrl, token: token!);
      }
    }
    if (!_isCurrent(revision)) return false;
    final prefs = await SharedPreferences.getInstance();
    if (!_isCurrent(revision)) return false;
    if (token == null || token.isEmpty) {
      await prefs.remove('access_token');
    } else {
      await prefs.setString('access_token', token);
    }
    if (!_isCurrent(revision)) return false;
    if (token != 'demo-token') {
      await prefs.remove('demo_username');
    }
    if (!_isCurrent(revision)) return false;
    state = SessionState(
      mode: sessionModeForToken(token),
      token: token,
      demoName: token == 'demo-token' ? state.demoName : null,
      loading: false,
      authRevision: revision,
      accountUserId: owner,
      accountBackend:
          owner == null ? null : normalizeAccountBackend(backendUrl),
    );
    return true;
  }

  Future<bool> bindVerifiedAccount(String userId,
      {required SessionState expectedSession,
      required String backendUrl,
      bool Function()? isCurrentRequest}) async {
    bool isCurrent() =>
        mounted &&
        _revision == expectedSession.authRevision &&
        state.authRevision == expectedSession.authRevision &&
        state.token == expectedSession.token &&
        state.isReal &&
        (isCurrentRequest?.call() ?? true);
    if (!isCurrent()) return false;
    final backend = normalizeAccountBackend(backendUrl);
    if (backend != normalizeAccountBackend(this.backendUrl)) return false;
    if (state.accountUserId == userId && state.accountBackend == backend) {
      return true;
    }
    await _identities.remember(
        backendUrl: backend, token: expectedSession.token!, userId: userId);
    if (!isCurrent()) return false;
    state = state.copyWith(accountUserId: userId, accountBackend: backend);
    return true;
  }

  Future<void> enterDemoMode(String displayName) async {
    final revision = ++_revision;
    final name = displayName.trim().isEmpty
        ? '\u6e38\u5ba2\u4f53\u9a8c'
        : displayName.trim();
    final prefs = await SharedPreferences.getInstance();
    if (!_isCurrent(revision)) return;
    await prefs.setString('access_token', 'demo-token');
    if (!_isCurrent(revision)) return;
    await prefs.setString('demo_username', name);
    if (!_isCurrent(revision)) return;
    state = SessionState(
      mode: SessionMode.demo,
      token: 'demo-token',
      demoName: name,
      loading: false,
      authRevision: revision,
    );
  }

  Future<void> logout() async {
    final revision = ++_revision;
    final prefs = await SharedPreferences.getInstance();
    if (!_isCurrent(revision)) return;
    await prefs.remove('access_token');
    if (!_isCurrent(revision)) return;
    await prefs.remove('refresh_token');
    if (!_isCurrent(revision)) return;
    await prefs.remove('demo_username');
    if (!_isCurrent(revision)) return;
    state = SessionState(loading: false, authRevision: revision);
  }
}

final sessionProvider =
    StateNotifierProvider<SessionNotifier, SessionState>((ref) {
  return SessionNotifier(backendUrl: ref.watch(apiBaseUrlProvider));
});

final apiBaseUrlProvider = Provider<String>((ref) => hayPetApiBaseUrl);

final accountApiClientProvider = Provider<ApiClient>((ref) {
  final token = ref.watch(sessionProvider.select((session) => session.token));
  final client = http.Client();
  ref.onDispose(client.close);
  // Each request belongs to the session that created this client.
  return ApiClient(
      baseUrl: ref.watch(apiBaseUrlProvider),
      httpClient: client,
      tokenProvider: () async => token);
});
