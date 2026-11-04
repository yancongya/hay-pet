import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/models/pet.dart';
import 'package:haypet_mobile/repositories/drift_pet_repository.dart';
import 'package:haypet_mobile/repositories/pet_repository.dart';
import 'package:haypet_mobile/repositories/syncing_pet_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test('SyncingPetRepository uses local data without remote session', () async {
    final database = AppDatabase.memory();
    addTearDown(database.close);
    final local = DriftPetRepository(database);
    final repository = SyncingPetRepository(
      local: local,
      remote: _FakeRemoteRepository([
        _pet(id: 'remote-pet', name: 'Remote'),
      ]),
      hasRemoteSession: () async => false,
    );

    final pets = await repository.listPets();

    expect(pets, isEmpty);
    expect(pets.map((pet) => pet.id), isNot(contains('remote-pet')));
  });

  test('SyncingPetRepository pulls remote pets into local cache', () async {
    final database = AppDatabase.memory();
    addTearDown(database.close);
    final local = DriftPetRepository(database);
    final repository = SyncingPetRepository(
      local: local,
      remote: _FakeRemoteRepository([
        _pet(id: 'remote-pet', name: 'Remote'),
      ]),
      hasRemoteSession: () async => true,
    );

    final pets = await repository.listPets();
    final cached = await local.getPet('remote-pet');

    expect(pets.map((pet) => pet.id), ['remote-pet']);
    expect(cached?.name, 'Remote');
  });
}

class _FakeRemoteRepository implements PetRepository {
  _FakeRemoteRepository(this.pets);

  final List<Pet> pets;

  @override
  Future<List<Pet>> listPets() async => pets;

  @override
  Future<Pet?> getPet(String id) async =>
      pets.where((pet) => pet.id == id).firstOrNull;

  @override
  Future<Pet> createPet(PetDraft draft) async =>
      _pet(id: 'remote-created', name: draft.name);

  @override
  Future<Pet> updatePet(String id, PetDraft draft) async =>
      _pet(id: id, name: draft.name);

  @override
  Future<void> deletePet(String id) async {}
}

Pet _pet({required String id, required String name}) {
  final now = DateTime(2026, 6, 29, 10);
  return Pet(
    id: id,
    name: name,
    type: 'parrot',
    species: 'budgerigar',
    gender: 'unknown',
    createdAt: now,
    updatedAt: now,
  );
}
