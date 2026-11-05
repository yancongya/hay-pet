import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/pet.dart';
import '../models/saved_record_creation.dart';
import '../repositories/pet_repository.dart';
import '../repositories/pet_repository_provider.dart'
    if (dart.library.io) '../repositories/pet_repository_provider_io.dart';
import '../utils/user_facing_error.dart';

final petRepositoryProvider = Provider<PetRepository>((ref) {
  return createPetRepository(ref);
});

class PetState {
  final List<Pet> pets;
  final String? activePetId;
  final bool loading;
  final String? error;

  const PetState({
    this.pets = const [],
    this.activePetId,
    this.loading = false,
    this.error,
  });

  Pet? get activePet {
    if (activePetId == null) return pets.firstOrNull;
    return pets.where((pet) => pet.id == activePetId).firstOrNull ??
        pets.firstOrNull;
  }

  PetState copyWith({
    List<Pet>? pets,
    String? activePetId,
    bool? loading,
    String? error,
  }) {
    return PetState(
      pets: pets ?? this.pets,
      activePetId: activePetId ?? this.activePetId,
      loading: loading ?? this.loading,
      error: error,
    );
  }
}

class PetNotifier extends StateNotifier<PetState> {
  PetNotifier(this._repository) : super(const PetState()) {
    loadPets();
  }

  final PetRepository _repository;
  int _loadRevision = 0;

  Future<void> loadPets() async {
    if (!mounted) return;
    final revision = ++_loadRevision;
    state = state.copyWith(loading: true);
    try {
      final pets = await _repository.listPets();
      if (!mounted || revision != _loadRevision) return;
      state = PetState(
        pets: pets,
        activePetId: pets.any((pet) => pet.id == state.activePetId)
            ? state.activePetId
            : pets.firstOrNull?.id,
      );
    } catch (error) {
      if (!mounted || revision != _loadRevision) return;
      state = state.copyWith(
        loading: false,
        error: userFacingError(error, fallback: '宠物档案加载失败，请稍后重试'),
      );
    }
  }

  void setActivePet(String id) {
    state = state.copyWith(activePetId: id);
  }

  Future<void> addPet(PetDraft draft) async {
    _checkMounted();
    final saved =
        await recoverSavedRecord<Pet>(() => _repository.createPet(draft));
    if (!mounted) return;
    final pet = saved.record;
    _loadRevision++;
    state = state.copyWith(
      pets: [...state.pets.where((item) => item.id != pet.id), pet],
      activePetId: state.activePetId ?? pet.id,
      loading: false,
      error: saved.warning,
    );
  }

  Future<void> updatePet(String id, PetDraft draft) async {
    _checkMounted();
    final updated = await _repository.updatePet(id, draft);
    if (!mounted) return;
    _loadRevision++;
    state = state.copyWith(
      pets: [
        for (final pet in state.pets) pet.id == id ? updated : pet,
      ],
      loading: false,
    );
  }

  Future<void> deletePet(String id) async {
    _checkMounted();
    await _repository.deletePet(id);
    if (!mounted) return;
    _loadRevision++;
    final pets = state.pets.where((pet) => pet.id != id).toList();
    state = PetState(
      pets: pets,
      activePetId:
          state.activePetId == id ? pets.firstOrNull?.id : state.activePetId,
    );
  }

  void _checkMounted() {
    if (!mounted) throw StateError('登录账号已变更，请重试');
  }
}

final petStateProvider = StateNotifierProvider<PetNotifier, PetState>((ref) {
  return PetNotifier(ref.watch(petRepositoryProvider));
});
