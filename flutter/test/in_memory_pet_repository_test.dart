import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/models/pet.dart';
import 'package:haypet_mobile/repositories/in_memory_pet_repository.dart';

void main() {
  test('rapid local pet creation produces independently addressable IDs',
      () async {
    final repository = InMemoryPetRepository();
    final pets = [
      for (var i = 0; i < 256; i++)
        await repository.createPet(PetDraft(name: 'Pet $i')),
    ];
    expect(pets.map((pet) => pet.id).toSet(), hasLength(pets.length));
    await repository.deletePet(pets.first.id);
    expect(await repository.getPet(pets.last.id), isNotNull);
    expect(await repository.listPets(), hasLength(pets.length - 1));
  });
}
