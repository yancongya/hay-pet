import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/client.dart';
import '../models/pet_config.dart';
import '../repositories/api_pet_config_repository.dart';
import '../repositories/default_pet_config.dart';
import '../repositories/pet_config_repository.dart';
import '../utils/user_facing_error.dart';
import 'session_providers.dart';

final petConfigRepositoryProvider = Provider<PetConfigRepository>((ref) {
  return ApiPetConfigRepository(apiClient);
});

class PetConfigState {
  const PetConfigState({
    required this.config,
    this.loading = false,
    this.error,
    this.fromFallback = true,
  });

  final PetConfig config;
  final bool loading;
  final String? error;
  final bool fromFallback;

  PetConfigState copyWith({
    PetConfig? config,
    bool? loading,
    String? error,
    bool? fromFallback,
  }) {
    return PetConfigState(
      config: config ?? this.config,
      loading: loading ?? this.loading,
      error: error,
      fromFallback: fromFallback ?? this.fromFallback,
    );
  }
}

class PetConfigNotifier extends StateNotifier<PetConfigState> {
  PetConfigNotifier(this._repository, this._ref)
      : super(PetConfigState(config: defaultPetConfig)) {
    load();
  }

  final PetConfigRepository _repository;
  final Ref _ref;

  Future<void> load({bool forceRefresh = false}) async {
    state = state.copyWith(loading: true);
    try {
      final session = _ref.read(sessionProvider);
      final config = session.isDemo || session.isVisitor
          ? defaultPetConfig
          : await _repository.loadConfig(forceRefresh: forceRefresh);
      state = PetConfigState(
        config: config,
        fromFallback: !session.isReal,
      );
    } catch (error) {
      state = state.copyWith(
        loading: false,
        error: userFacingError(error, fallback: '宠物配置加载失败，请稍后重试'),
        fromFallback: true,
      );
    }
  }
}

final petConfigProvider =
    StateNotifierProvider<PetConfigNotifier, PetConfigState>((ref) {
  ref.watch(sessionProvider.select((state) => state.mode));
  return PetConfigNotifier(ref.watch(petConfigRepositoryProvider), ref);
});
