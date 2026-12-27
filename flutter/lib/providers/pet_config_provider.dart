import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/client.dart';
import '../models/pet_config.dart';
import '../repositories/api_pet_config_repository.dart';
import '../repositories/default_pet_config.dart';
import '../repositories/pet_config_repository.dart';
import '../utils/user_facing_error.dart';
import 'cloud_account_provider.dart';
import 'session_providers.dart';

final petConfigRepositoryProvider = Provider<PetConfigRepository>((ref) {
  final session = ref.watch(sessionProvider);
  final account = ref.watch(cloudAccountProvider);
  var active = true;
  ref.onDispose(() => active = false);
  return ApiPetConfigRepository(
    ref.watch(accountApiClientProvider),
    verifiedAccountId: account.isConnected ? account.userId : null,
    isCurrentSession: () =>
        active &&
        identical(ref.read(sessionProvider), session) &&
        identical(ref.read(cloudAccountProvider), account),
  );
});

class PetConfigState {
  const PetConfigState({
    required this.config,
    this.loading = false,
    this.error,
    this.source = PetConfigSource.bundled,
  });

  final PetConfig config;
  final bool loading;
  final String? error;
  final PetConfigSource source;
  bool get fromFallback => source != PetConfigSource.backend;
  bool get fromCache => source == PetConfigSource.cache;

  PetConfigState copyWith({
    PetConfig? config,
    bool? loading,
    String? error,
    PetConfigSource? source,
  }) {
    return PetConfigState(
      config: config ?? this.config,
      loading: loading ?? this.loading,
      error: error,
      source: source ?? this.source,
    );
  }
}

class PetConfigNotifier extends StateNotifier<PetConfigState> {
  PetConfigNotifier(this._repository, this._ref, this._session, this._account)
      : super(PetConfigState(config: defaultPetConfig)) {
    load();
  }

  final PetConfigRepository _repository;
  final Ref _ref;
  final SessionState _session;
  final CloudAccountState _account;
  int _request = 0;
  Future<void>? _pending;
  DateTime? _lastAttemptAt;

  bool _isCurrent(int request) =>
      mounted &&
      request == _request &&
      identical(_ref.read(sessionProvider), _session) &&
      identical(_ref.read(cloudAccountProvider), _account);

  Future<void> load({bool forceRefresh = false}) async {
    if (!mounted) return;
    if (!forceRefresh && _pending != null) return _pending;
    final request = ++_request;
    final pending = _load(request, forceRefresh: forceRefresh);
    _pending = pending;
    try {
      await pending;
    } finally {
      if (request == _request) _pending = null;
    }
  }

  /// Background refresh on foreground transition, without a polling timer.
  /// Manual refresh still uses load(forceRefresh: true).
  Future<void> refreshIfStale({DateTime? now}) async {
    if (!mounted ||
        !_session.isReal ||
        !_account.isConnected ||
        _pending != null) {
      return;
    }
    final observed = now ?? DateTime.now();
    final previous = _lastAttemptAt;
    if (previous != null &&
        observed.difference(previous) < const Duration(seconds: 30)) {
      return;
    }
    await load(forceRefresh: true);
  }

  Future<void> _load(int request, {required bool forceRefresh}) async {
    if (!_isCurrent(request)) return;
    if (_session.loading || _account.status == CloudAccountStatus.checking) {
      state = PetConfigState(config: defaultPetConfig, loading: true);
      return;
    }
    if (!_session.isReal || !_account.isConnected) {
      state = PetConfigState(
        config: defaultPetConfig,
        error: _session.isReal ? _account.message : null,
      );
      return;
    }
    _lastAttemptAt = DateTime.now();
    state = state.copyWith(loading: true);
    try {
      final result =
          await _repository.loadConfigResult(forceRefresh: forceRefresh);
      if (!_isCurrent(request)) return;
      state = PetConfigState(
        config: result.config,
        source: result.source,
        error: result.error == null
            ? null
            : userFacingError(result.error!, fallback: '宠物配置加载失败，请稍后重试'),
      );
      _reportAuthenticationFailure(result.error);
    } catch (error) {
      if (!_isCurrent(request)) return;
      state = PetConfigState(
        config: defaultPetConfig,
        error: userFacingError(error, fallback: '宠物配置加载失败，请稍后重试'),
      );
      _reportAuthenticationFailure(error);
    }
  }

  void _reportAuthenticationFailure(Object? error) {
    if (error is ApiException &&
        (error.statusCode == 401 || error.statusCode == 403)) {
      _ref.read(cloudAccountProvider.notifier).reportFailure(error);
    }
  }
}

final petConfigProvider =
    StateNotifierProvider<PetConfigNotifier, PetConfigState>((ref) {
  final session = ref.watch(sessionProvider);
  final account = ref.watch(cloudAccountProvider);
  return PetConfigNotifier(
    ref.watch(petConfigRepositoryProvider),
    ref,
    session,
    account,
  );
});
