import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
  });

  final SessionMode mode;
  final String? token;
  final String? demoName;
  final bool loading;

  bool get isVisitor => mode == SessionMode.visitor;
  bool get isDemo => mode == SessionMode.demo;
  bool get isReal => mode == SessionMode.real;

  SessionState copyWith({
    SessionMode? mode,
    String? token,
    String? demoName,
    bool? loading,
  }) {
    return SessionState(
      mode: mode ?? this.mode,
      token: token ?? this.token,
      demoName: demoName ?? this.demoName,
      loading: loading ?? this.loading,
    );
  }
}

class SessionNotifier extends StateNotifier<SessionState> {
  SessionNotifier() : super(const SessionState()) {
    load();
  }

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('access_token');
    final demoName = prefs.getString('demo_username');
    state = SessionState(
      mode: sessionModeForToken(token),
      token: token,
      demoName: demoName,
      loading: false,
    );
  }

  Future<void> setToken(String? token) async {
    final prefs = await SharedPreferences.getInstance();
    if (token == null || token.isEmpty) {
      await prefs.remove('access_token');
    } else {
      await prefs.setString('access_token', token);
    }
    if (token != 'demo-token') {
      await prefs.remove('demo_username');
    }
    state = SessionState(
      mode: sessionModeForToken(token),
      token: token,
      demoName: token == 'demo-token' ? state.demoName : null,
      loading: false,
    );
  }

  Future<void> enterDemoMode(String displayName) async {
    final name = displayName.trim().isEmpty
        ? '\u6e38\u5ba2\u4f53\u9a8c'
        : displayName.trim();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('access_token', 'demo-token');
    await prefs.setString('demo_username', name);
    state = SessionState(
      mode: SessionMode.demo,
      token: 'demo-token',
      demoName: name,
      loading: false,
    );
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('access_token');
    await prefs.remove('refresh_token');
    await prefs.remove('demo_username');
    state = const SessionState(loading: false);
  }
}

final sessionProvider =
    StateNotifierProvider<SessionNotifier, SessionState>((ref) {
  return SessionNotifier();
});
