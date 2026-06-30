import '../models/pet.dart';
import 'pet_repository.dart';

class InMemoryPetRepository implements PetRepository {
  final List<Pet> _pets = [
    Pet(
      id: 'pet-mango',
      name: '芒果',
      type: 'parrot',
      species: 'budgerigar',
      color: 'green',
      gender: 'male',
      birthDate: '2024-04-12',
      contractDate: '2024-07-01',
      notes: '活泼，喜欢早上唱歌。',
      createdAt: DateTime.parse('2026-01-01T08:00:00Z'),
      updatedAt: DateTime.parse('2026-06-01T08:00:00Z'),
    ),
    Pet(
      id: 'pet-luna',
      name: '露娜',
      type: 'cat',
      species: 'british_shorthair',
      color: 'blue',
      gender: 'female',
      birthDate: '2023-10-03',
      contractDate: '2024-01-20',
      notes: '胆小但亲人，偏爱湿粮。',
      createdAt: DateTime.parse('2026-01-02T08:00:00Z'),
      updatedAt: DateTime.parse('2026-06-02T08:00:00Z'),
    ),
  ];

  @override
  Future<List<Pet>> listPets() async {
    return List.unmodifiable(_pets);
  }

  @override
  Future<Pet?> getPet(String id) async {
    return _pets.where((pet) => pet.id == id).firstOrNull;
  }

  @override
  Future<Pet> createPet(PetDraft draft) async {
    final now = DateTime.now();
    final pet = Pet(
      id: 'pet-${now.microsecondsSinceEpoch}',
      name: draft.name,
      type: draft.type,
      species: draft.species,
      color: draft.color,
      gender: draft.gender,
      birthDate: draft.birthDate,
      contractDate: draft.contractDate,
      notes: draft.notes,
      createdAt: now,
      updatedAt: now,
    );
    _pets.add(pet);
    return pet;
  }

  @override
  Future<Pet> updatePet(String id, PetDraft draft) async {
    final index = _pets.indexWhere((pet) => pet.id == id);
    if (index == -1) {
      throw StateError('Pet not found: $id');
    }
    final updated = _pets[index].copyWith(
      name: draft.name,
      type: draft.type,
      species: draft.species,
      color: draft.color,
      gender: draft.gender,
      birthDate: draft.birthDate,
      contractDate: draft.contractDate,
      notes: draft.notes,
      updatedAt: DateTime.now(),
    );
    _pets[index] = updated;
    return updated;
  }

  @override
  Future<void> deletePet(String id) async {
    _pets.removeWhere((pet) => pet.id == id);
  }
}
