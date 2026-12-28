import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../api/client.dart';
import '../api/endpoints.dart';
import '../services/account_identity_store.dart';
import '../services/account_storage_scope.dart';
import '../services/session_credential_store.dart';
import 'server_endpoints_provider.dart';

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
    this.backendUrl,
  });

  final SessionMode mode;
  final String? token;
  final String? demoName;
  final bool loading;
  final int authRevision;
  final String? accountUserId;
  final String? accountBackend;
  final String? backendUrl;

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
      backendUrl: backendUrl,
    );
  }
}

class SessionNotifier extends StateNotifier<SessionState> {
  SessionNotifier(
      {this.backendUrl = hayPetApiBaseUrl, SessionCredentialStore? credentials})
      : _credentials = credentials ?? SessionCredentialStore(),
        super(SessionState(backendUrl: normalizeAccountBackend(backendUrl))) {
    load();
  }

  static int _sequence = 0;
  int _revision = 0;
  int _nextRevision() => _revision = ++_sequence;
  final String backendUrl;
  final _identities = const AccountIdentityStore();
  final SessionCredentialStore _credentials;

  bool _isCurrent(int revision) => mounted && revision == _revision;

  Future<void> load() async {
    final revision = _nextRevision();
    final credential = await _credentials.read(backendUrl);
    if (!_isCurrent(revision)) return;
    final token = credential.token;
    final demoName = credential.demoName;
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
      backendUrl: normalizeAccountBackend(backendUrl),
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
                state.token != expectedSession.token ||
                state.backendUrl != expectedSession.backendUrl))) {
      return false;
    }
    final revision = _nextRevision();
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
    final saved = await _credentials.write(
      backendUrl,
      SessionCredential(
          token: token,
          demoName: token == 'demo-token' ? state.demoName : null),
      isCurrent: () => _isCurrent(revision),
    );
    if (!saved || !_isCurrent(revision)) return false;
    state = SessionState(
      mode: sessionModeForToken(token),
      token: token,
      demoName: token == 'demo-token' ? state.demoName : null,
      loading: false,
      authRevision: revision,
      backendUrl: normalizeAccountBackend(backendUrl),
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
    final revision = _nextRevision();
    final name = displayName.trim().isEmpty
        ? '\u6e38\u5ba2\u4f53\u9a8c'
        : displayName.trim();
    final saved = await _credentials.write(
      backendUrl,
      SessionCredential(token: 'demo-token', demoName: name),
      isCurrent: () => _isCurrent(revision),
    );
    if (!saved || !_isCurrent(revision)) return;
    state = SessionState(
      mode: SessionMode.demo,
      token: 'demo-token',
      demoName: name,
      loading: false,
      authRevision: revision,
      backendUrl: normalizeAccountBackend(backendUrl),
    );
  }

  Future<void> logout() async {
    final revision = _nextRevision();
    final saved = await _credentials.write(
      backendUrl,
      const SessionCredential(),
      isCurrent: () => _isCurrent(revision),
    );
    if (!saved || !_isCurrent(revision)) return;
    state = SessionState(
        loading: false,
        authRevision: revision,
        backendUrl: normalizeAccountBackend(backendUrl));
  }
}

final sessionCredentialStoreProvider =
    Provider<SessionCredentialStore>((ref) => SessionCredentialStore());

final sessionProvider =
    StateNotifierProvider<SessionNotifier, SessionState>((ref) {
  return SessionNotifier(
      backendUrl: ref.watch(apiBaseUrlProvider),
      credentials: ref.watch(sessionCredentialStoreProvider));
});

final apiBaseUrlProvider = Provider<String>((ref) => ref
    .watch(serverEndpointsProvider.select((settings) => settings.effective)));

final serverConfiguredProvider = Provider<bool>((ref) {
  final settings = ref.watch(serverEndpointsProvider);
  // Explicit overrides remain useful for local and integration test clients.
  return settings.configured ||
      ref.watch(apiBaseUrlProvider) != hayPetApiBaseUrl;
});

/// Changing the active backend signs out first and retains all old stores.
class ServerEndpointActions {
  ServerEndpointActions(this._ref);
  final Ref _ref;

  Future<bool> _signOut() async {
    final notifier = _ref.read(sessionProvider.notifier);
    await notifier.logout();
    if (!identical(_ref.read(sessionProvider.notifier), notifier)) return false;
    final session = _ref.read(sessionProvider);
    return session.isVisitor && !session.loading;
  }

  Future<bool> select(String? address) => _ref
      .read(serverEndpointsProvider.notifier)
      .select(address, signOut: _signOut);

  Future<bool> remove(String address) => _ref
      .read(serverEndpointsProvider.notifier)
      .remove(address, signOut: _signOut);
}

final serverEndpointActionsProvider =
    Provider<ServerEndpointActions>((ref) => ServerEndpointActions(ref));

final accountApiClientProvider = Provider<ApiClient>((ref) {
  final session = ref.watch(sessionProvider
      .select((value) => (value.token, value.loading, value.backendUrl)));
  final backend = ref.watch(apiBaseUrlProvider);
  final token = !session.$2 &&
          (session.$3 == null || session.$3 == normalizeAccountBackend(backend))
      ? session.$1
      : null;
  final client = http.Client();
  ref.onDispose(client.close);
  // Each request belongs to the session that created this client.
  return ApiClient(
      baseUrl: backend, httpClient: client, tokenProvider: () async => token);
});
