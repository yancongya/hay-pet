import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/models/pet.dart';
import 'package:haypet_mobile/repositories/api_pet_repository.dart';
import 'package:haypet_mobile/repositories/drift_pet_repository.dart';
import 'package:haypet_mobile/repositories/syncing_pet_repository.dart';
import 'package:haypet_mobile/services/account_storage_scope.dart';
import 'package:haypet_mobile/services/drift_sync_change_store.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test('SyncingPetRepository uses local data without remote session', () async {
    final database = AppDatabase.memory();
    addTearDown(database.close);
    final local = DriftPetRepository(database);
    final transport = MockClient((request) async {
      fail('A visitor must not request ${request.url}');
    });
    addTearDown(transport.close);
    final repository = SyncingPetRepository(
      local: local,
      database: database,
      changeStore: DriftSyncChangeStore(database, scope: _scope),
      remote: ApiPetRepository(ApiClient(httpClient: transport)),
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
    final queue = DriftSyncChangeStore(database, scope: _scope);
    final transport = MockClient((request) async {
      expect(request.method, 'GET');
      expect(request.url.path, '/api/v1/pets');
      final remote = _pet(id: 'remote-pet', name: 'Remote');
      return http.Response(
          jsonEncode([
            {
              ...remote.toJson(),
              'created_at': remote.createdAt.toUtc().toIso8601String(),
              'updated_at': remote.updatedAt.toUtc().toIso8601String(),
            },
          ]),
          200);
    });
    addTearDown(transport.close);
    final repository = SyncingPetRepository(
      local: local,
      database: database,
      changeStore: queue,
      remote: ApiPetRepository(ApiClient(
          baseUrl: _scope.backendUrl,
          httpClient: transport,
          tokenProvider: () async => 'account-a')),
      hasRemoteSession: () async => true,
    );

    final pets = await repository.listPets();
    final cached = await local.getPet('remote-pet');

    expect(pets.map((pet) => pet.id), ['remote-pet']);
    expect(cached?.name, 'Remote');
    expect(await queue.listPending(), isEmpty);
  });
}

final _scope = AccountStorageScope.account(
    backendUrl: 'https://pet-repository.test/api/v1', userId: 'account-a');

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
