import '../models/pet.dart';
import 'mock_data.dart';
import 'pet_repository.dart';

class InMemoryPetRepository implements PetRepository {
  InMemoryPetRepository({bool seedMock = false})
      : _pets = seedMock ? mockPets() : [];

  final List<Pet> _pets;
  int _nextId = 0;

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
    validatePetDraftFields(draft);
    final now = DateTime.now();
    final pet = Pet(
      // Wall-clock resolution can assign identical timestamps to rapid creations.
      id: 'pet-${now.microsecondsSinceEpoch}-${_nextId++}',
      name: draft.name,
      type: draft.type,
      species: draft.species,
      color: draft.color,
      gender: draft.gender,
      birthDate: draft.birthDate,
      contractDate: draft.contractDate,
      acquisitionPrice:
          draft.clearAcquisitionPrice ? null : draft.acquisitionPrice,
      profileFieldOrder: draft.profileFieldOrder ?? const [],
      hiddenProfileFields: draft.hiddenProfileFields ?? const [],
      customProfileFields: draft.customProfileFields ?? const [],
      bandNumber: draft.bandNumber,
      birthplace: draft.birthplace,
      breeder: draft.breeder,
      avatarUrl: draft.avatarUrl,
      coverUrl: draft.coverUrl,
      notes: draft.notes,
      personalityTags: draft.personalityTags,
      habitTags: draft.habitTags,
      neutered: draft.neutered,
      allergies: draft.allergies,
      medicalHistory: draft.medicalHistory,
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
    final existing = _pets[index];
    validatePetDraftFields(draft);
    final updated = Pet(
      id: existing.id,
      name: draft.name,
      type: draft.type,
      species: draft.species,
      color: draft.color,
      gender: draft.gender,
      birthDate: draft.birthDate,
      contractDate: draft.contractDate,
      acquisitionPrice: draft.clearAcquisitionPrice
          ? null
          : draft.acquisitionPrice ?? existing.acquisitionPrice,
      profileFieldOrder: draft.profileFieldOrder ?? existing.profileFieldOrder,
      hiddenProfileFields:
          draft.hiddenProfileFields ?? existing.hiddenProfileFields,
      customProfileFields:
          draft.customProfileFields ?? existing.customProfileFields,
      bandNumber: draft.bandNumber,
      birthplace: draft.birthplace,
      breeder: draft.breeder,
      avatarUrl: draft.avatarUrl,
      coverUrl: draft.coverUrl,
      notes: draft.notes,
      personalityTags: draft.personalityTags,
      habitTags: draft.habitTags,
      neutered: draft.neutered,
      allergies: draft.allergies,
      medicalHistory: draft.medicalHistory,
      createdAt: existing.createdAt,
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
