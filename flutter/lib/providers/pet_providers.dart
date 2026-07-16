import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/pet.dart';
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

  Future<void> loadPets() async {
    state = state.copyWith(loading: true);
    try {
      final pets = await _repository.listPets();
      state = PetState(
        pets: pets,
        activePetId: state.activePetId ?? pets.firstOrNull?.id,
      );
    } catch (error) {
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
    final pet = await _repository.createPet(draft);
    state = state.copyWith(
      pets: [...state.pets, pet],
      activePetId: state.activePetId ?? pet.id,
    );
  }

  Future<void> updatePet(String id, PetDraft draft) async {
    final updated = await _repository.updatePet(id, draft);
    state = state.copyWith(
      pets: [
        for (final pet in state.pets) pet.id == id ? updated : pet,
      ],
    );
  }

  Future<void> deletePet(String id) async {
    await _repository.deletePet(id);
    final pets = state.pets.where((pet) => pet.id != id).toList();
    state = PetState(
      pets: pets,
      activePetId:
          state.activePetId == id ? pets.firstOrNull?.id : state.activePetId,
    );
  }
}

final petStateProvider = StateNotifierProvider<PetNotifier, PetState>((ref) {
  return PetNotifier(ref.watch(petRepositoryProvider));
});
