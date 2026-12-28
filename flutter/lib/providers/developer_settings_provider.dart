import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/client.dart';
import 'session_providers.dart';
import '../utils/user_facing_error.dart';
import 'data_mode_provider.dart';

class PersonalAccessTokenInfo {
  const PersonalAccessTokenInfo({
    required this.id,
    required this.name,
    required this.prefix,
    required this.scopes,
    this.expiresAt,
    this.lastUsedAt,
    this.createdAt,
  });

  final String id;
  final String name;
  final String prefix;
  final List<String> scopes;
  final DateTime? expiresAt;
  final DateTime? lastUsedAt;
  final DateTime? createdAt;

  factory PersonalAccessTokenInfo.fromJson(Map<String, dynamic> json) {
    return PersonalAccessTokenInfo(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '未命名 Token',
      prefix: json['prefix']?.toString() ?? '',
      scopes:
          (json['scopes'] as List?)?.map((item) => item.toString()).toList() ??
              const [],
      expiresAt: DateTime.tryParse(json['expires_at']?.toString() ?? ''),
      lastUsedAt: DateTime.tryParse(json['last_used_at']?.toString() ?? ''),
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
    );
  }
}

class McpCallLogInfo {
  const McpCallLogInfo({
    required this.id,
    required this.toolName,
    required this.status,
    this.patName,
    this.patPrefix,
    this.argsSummary,
    this.errorMessage,
    this.durationMs,
    this.clientIp,
    this.calledAt,
  });

  final String id;
  final String toolName;
  final String status;
  final String? patName;
  final String? patPrefix;
  final String? argsSummary;
  final String? errorMessage;
  final int? durationMs;
  final String? clientIp;
  final DateTime? calledAt;

  factory McpCallLogInfo.fromJson(Map<String, dynamic> json) {
    return McpCallLogInfo(
      id: json['id']?.toString() ?? '',
      toolName: json['tool_name']?.toString() ?? 'unknown',
      status: json['status']?.toString() ?? 'unknown',
      patName: json['pat_name']?.toString(),
      patPrefix: json['pat_prefix']?.toString(),
      argsSummary: json['args_summary']?.toString(),
      errorMessage: json['error_message']?.toString(),
      durationMs: (json['duration_ms'] as num?)?.toInt(),
      clientIp: json['client_ip']?.toString(),
      calledAt: DateTime.tryParse(json['called_at']?.toString() ?? ''),
    );
  }
}

class McpCallStats {
  const McpCallStats({
    this.total = 0,
    this.recent24h = 0,
    this.avgDurationMs = 0,
  });

  final int total;
  final int recent24h;
  final int avgDurationMs;

  factory McpCallStats.fromJson(Map<String, dynamic> json) {
    return McpCallStats(
      total: (json['total'] as num?)?.toInt() ?? 0,
      recent24h: (json['recent_24h'] as num?)?.toInt() ?? 0,
      avgDurationMs: (json['avg_duration_ms'] as num?)?.toInt() ?? 0,
    );
  }
}

class DeveloperSettingsState {
  const DeveloperSettingsState({
    this.loading = true,
    this.mutating = false,
    this.error,
    this.createdToken,
    this.pats = const [],
    this.calls = const [],
    this.stats = const McpCallStats(),
  });

  final bool loading;
  final bool mutating;
  final String? error;
  final String? createdToken;
  final List<PersonalAccessTokenInfo> pats;
  final List<McpCallLogInfo> calls;
  final McpCallStats stats;

  DeveloperSettingsState copyWith({
    bool? loading,
    bool? mutating,
    String? error,
    String? createdToken,
    List<PersonalAccessTokenInfo>? pats,
    List<McpCallLogInfo>? calls,
    McpCallStats? stats,
  }) {
    return DeveloperSettingsState(
      loading: loading ?? this.loading,
      mutating: mutating ?? this.mutating,
      error: error,
      createdToken: createdToken,
      pats: pats ?? this.pats,
      calls: calls ?? this.calls,
      stats: stats ?? this.stats,
    );
  }
}

class DeveloperSettingsNotifier extends StateNotifier<DeveloperSettingsState> {
  DeveloperSettingsNotifier(this._ref)
      : _client = _ref.watch(accountApiClientProvider),
        super(const DeveloperSettingsState()) {
    refresh();
  }

  final Ref _ref;
  final ApiClient _client;

  Future<void> refresh({bool keepCreatedToken = false}) async {
    final dataMode = _ref.read(dataModeProvider);
    if (!dataMode.isReal) {
      state = const DeveloperSettingsState(loading: false);
      return;
    }
    state = state.copyWith(
      loading: true,
      error: null,
      createdToken: keepCreatedToken ? state.createdToken : null,
    );
    try {
      final results = await Future.wait([
        _client.get('/pats'),
        _client.get('/mcp-calls?page=1&page_size=10'),
        _client.get('/mcp-calls/stats'),
      ]);
      if (!mounted) return;
      final pats = results[0] is List
          ? (results[0] as List)
              .whereType<Map<String, dynamic>>()
              .map(PersonalAccessTokenInfo.fromJson)
              .toList()
          : <PersonalAccessTokenInfo>[];
      final callsData = results[1] is Map<String, dynamic>
          ? results[1] as Map<String, dynamic>
          : <String, dynamic>{};
      final calls = callsData['items'] is List
          ? (callsData['items'] as List)
              .whereType<Map<String, dynamic>>()
              .map(McpCallLogInfo.fromJson)
              .toList()
          : <McpCallLogInfo>[];
      final stats = results[2] is Map<String, dynamic>
          ? McpCallStats.fromJson(results[2] as Map<String, dynamic>)
          : const McpCallStats();
      state = state.copyWith(
        loading: false,
        pats: pats,
        calls: calls,
        stats: stats,
        error: null,
        createdToken: keepCreatedToken ? state.createdToken : null,
      );
    } catch (error) {
      if (!mounted) return;
      state = state.copyWith(
        loading: false,
        error: userFacingError(error, fallback: '开发者数据加载失败，请稍后重试'),
      );
    }
  }

  Future<bool> createPat({
    required String name,
    required List<String> scopes,
    int? expiresInDays,
  }) async {
    state = state.copyWith(mutating: true, error: null, createdToken: null);
    try {
      final data = await _client.post(
        '/pats',
        body: {
          'name': name,
          'scopes': scopes,
          'expires_in_days': expiresInDays,
        },
      );
      if (!mounted) return false;
      final token =
          data is Map<String, dynamic> ? data['token']?.toString() : null;
      state = state.copyWith(
        mutating: false,
        createdToken: token,
        error: null,
      );
      await refresh(keepCreatedToken: token != null);
      return true;
    } catch (error) {
      if (!mounted) return false;
      state = state.copyWith(
        mutating: false,
        error: userFacingError(error, fallback: '访问令牌创建失败，请稍后重试'),
      );
      return false;
    }
  }

  Future<bool> revokePat(String id) async {
    state = state.copyWith(mutating: true, error: null, createdToken: null);
    try {
      await _client.delete('/pats/$id');
      if (!mounted) return false;
      state = state.copyWith(mutating: false, error: null);
      await refresh();
      return true;
    } catch (error) {
      if (!mounted) return false;
      state = state.copyWith(
        mutating: false,
        error: userFacingError(error, fallback: '访问令牌撤销失败，请稍后重试'),
      );
      return false;
    }
  }

  void clearCreatedToken() {
    state = state.copyWith(createdToken: null);
  }
}

final developerSettingsProvider =
    StateNotifierProvider<DeveloperSettingsNotifier, DeveloperSettingsState>(
  (ref) => DeveloperSettingsNotifier(ref),
);
