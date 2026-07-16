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

  test('creates updates and deletes pets with Drift', () async {
    final created = await repository.createPet(
      const PetDraft(
        name: '栗子',
        type: 'parrot',
        species: 'cockatiel',
        color: 'yellow',
        gender: 'female',
        personalityTags: ['亲人'],
      ),
    );

    expect(created.name, '栗子');
    expect(created.personalityTags, ['亲人']);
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

    await repository.deletePet(created.id);
    expect(await repository.getPet(created.id), isNull);
  });
}
