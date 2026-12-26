import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/models/pet.dart';
import 'package:haypet_mobile/repositories/drift_pet_repository.dart';

void main() {
  late AppDatabase database;
  late DriftPetRepository repository;

  setUp(() {
    database = AppDatabase.memory();
    repository = DriftPetRepository(database);
  });

  tearDown(() async {
    await database.close();
  });

  test('retains and clears profile fields after reopening Drift', () async {
    final directory = await Directory.systemTemp.createTemp('pet-reopen-');
    addTearDown(() => directory.delete(recursive: true));
    final file = File('${directory.path}/pets.sqlite');
    final first = AppDatabase(NativeDatabase(file));
    final firstRepo = DriftPetRepository(first);
    final created = await firstRepo.createPet(const PetDraft(
      name: '重开',
      personalityTags: ['共同'],
      habitTags: ['共同', '习惯'],
      birthDate: '2020-01-01',
      neutered: false,
      allergies: '花粉',
    ));
    await first.close();
    final second = AppDatabase(NativeDatabase(file));
    final secondRepo = DriftPetRepository(second);
    final reopened = (await secondRepo.getPet(created.id))!;
    expect(reopened.personalityTags, ['共同']);
    expect(reopened.habitTags, ['共同', '习惯']);
    expect(reopened.neutered, isFalse);
    expect(reopened.allergies, '花粉');
    await secondRepo.updatePet(
        created.id,
        const PetDraft(
          name: '重开',
          personalityTags: [],
          habitTags: ['共同', '习惯'],
          neutered: false,
        ));
    await second.close();
    final third = AppDatabase(NativeDatabase(file));
    addTearDown(third.close);
    final cleared = (await DriftPetRepository(third).getPet(created.id))!;
    expect(cleared.personalityTags, isEmpty);
    expect(cleared.habitTags, ['共同', '习惯']);
    expect(cleared.birthDate, isNull);
    expect(cleared.allergies, isNull);
    expect(cleared.neutered, isFalse);
  });

  test('creates updates and deletes pets with Drift', () async {
    final created = await repository.createPet(
      const PetDraft(
        name: '栗子',
        type: 'parrot',
        species: 'cockatiel',
        color: 'yellow',
        gender: 'female',
        personalityTags: ['亲人'],
        habitTags: ['唱歌'],
        birthDate: '2020-01-01',
        neutered: false,
      ),
    );

    expect(created.name, '栗子');
    expect(created.personalityTags, ['亲人']);
    expect(created.habitTags, ['唱歌']);
    expect(created.neutered, isFalse);
    expect(await repository.getPet(created.id), isNotNull);

    final updated = await repository.updatePet(
      created.id,
      const PetDraft(
        name: '小栗子',
        type: 'parrot',
        species: 'cockatiel',
        color: 'yellow',
        gender: 'female',
        personalityTags: ['亲人', '活泼'],
      ),
    );
    expect(updated.name, '小栗子');
    expect(
        (await repository.getPet(created.id))?.personalityTags, ['亲人', '活泼']);

    final cleared = await repository.updatePet(
      created.id,
      const PetDraft(name: '小栗子', type: 'parrot'),
    );
    expect(cleared.species, isNull);
    expect(cleared.color, isNull);
    expect(cleared.birthDate, isNull);
    expect(cleared.personalityTags, isEmpty);
    expect(cleared.habitTags, isEmpty);
    expect((await repository.getPet(created.id))?.habitTags, isEmpty);

    await repository.deletePet(created.id);
    expect(await repository.getPet(created.id), isNull);
  });
}
