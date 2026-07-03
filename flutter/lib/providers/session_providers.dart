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
    this.loading = true,
  });

  final SessionMode mode;
  final String? token;
  final bool loading;

  bool get isVisitor => mode == SessionMode.visitor;
  bool get isDemo => mode == SessionMode.demo;
  bool get isReal => mode == SessionMode.real;

  SessionState copyWith({
    SessionMode? mode,
    String? token,
    bool? loading,
  }) {
    return SessionState(
      mode: mode ?? this.mode,
      token: token ?? this.token,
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
    state = SessionState(
      mode: sessionModeForToken(token),
      token: token,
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
    state = SessionState(
      mode: sessionModeForToken(token),
      token: token,
      loading: false,
    );
  }
}

final sessionProvider =
    StateNotifierProvider<SessionNotifier, SessionState>((ref) {
  return SessionNotifier();
});
