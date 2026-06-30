import '../models/pet.dart';

abstract class PetRepository {
  Future<List<Pet>> listPets();

  Future<Pet?> getPet(String id);

  Future<Pet> createPet(PetDraft draft);

  Future<Pet> updatePet(String id, PetDraft draft);

  Future<void> deletePet(String id);
}
