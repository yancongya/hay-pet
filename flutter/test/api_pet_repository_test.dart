import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/models/pet.dart';
import 'package:haypet_mobile/repositories/api_pet_repository.dart';
import 'package:http/http.dart' as http;

void main() {
  test('pet sync snapshots encode an unselected species as an empty string',
      () {
    final pet = Pet(
      id: 'minimal-pet',
      name: 'Minimal',
      type: 'parrot',
      createdAt: DateTime.utc(2026, 11, 5),
      updatedAt: DateTime.utc(2026, 11, 5),
    );
    expect(pet.toJson()['species'], '');
    expect(pet.toJson()['color'], isNull);
    expect(
        pet.copyWith(species: 'budgerigar').toJson()['species'], 'budgerigar');
  });

  for (final method in ['POST', 'PUT']) {
    test('minimal pet $method explicitly creates or clears species', () async {
      final client = _FakeClient((request) async {
        expect(request.method, method);
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        expect(body['species'], '');
        expect(body['color'], isNull);
        expect(body['personality_tags'], ['calm']);
        expect(body['habit_tags'], ['morning']);
        expect(body['birth_date'], isNull);
        expect(body['allergies'], isNull);
        expect(body['neutered'], isFalse);
        return http.Response(
          jsonEncode({
            ...body,
            'id': 'minimal-pet',
            'created_at': '2026-11-05T08:00:00.123456Z',
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      addTearDown(client.close);
      final repository = ApiPetRepository(ApiClient(
        baseUrl: 'http://test.local/api/v1',
        httpClient: client,
        tokenProvider: () async => 'test-token',
      ));
      const draft = PetDraft(
        name: 'Minimal',
        personalityTags: ['calm'],
        habitTags: ['morning'],
        neutered: false,
      );
      final pet = method == 'POST'
          ? await repository.createPet(draft)
          : await repository.updatePet('minimal-pet', draft);
      expect(pet.species, '');
      expect(pet.personalityTags, ['calm']);
      expect(pet.habitTags, ['morning']);
      expect(pet.neutered, isFalse);
    });
  }

  test('ApiPetRepository maps FastAPI pets and uses bearer token', () async {
    final client = _FakeClient((request) async {
      expect(request.method, 'GET');
      expect(request.url.path, '/api/v1/pets');
      expect(request.headers['Authorization'], 'Bearer test-token');
      return http.Response(
        jsonEncode([
          {
            'id': 'pet-api',
            'user_id': 'user-1',
            'name': 'Mango',
            'type': 'parrot',
            'species': 'budgerigar',
            'color': 'green',
            'gender': 'male',
            'birth_date': '2024-04-12',
            'contract_date': '2024-07-01',
            'band_number': 'A001',
            'birthplace': 'Home',
            'breeder': 'Hay',
            'avatar_url': null,
            'cover_url': null,
            'notes': 'Sings',
            'personality_tags': ['活泼'],
            'habit_tags': ['爱唱歌'],
            'created_at': '2026-06-29T10:00:00',
          },
        ]),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });
    final repository = ApiPetRepository(
      ApiClient(
        baseUrl: 'http://test.local/api/v1',
        httpClient: client,
        tokenProvider: () async => 'test-token',
      ),
    );

    final pets = await repository.listPets();

    expect(pets, hasLength(1));
    expect(pets.single.id, 'pet-api');
    expect(pets.single.updatedAt, pets.single.createdAt);
    expect(pets.single.personalityTags, ['活泼']);
    expect(pets.single.habitTags, ['爱唱歌']);
  });

  test('ApiPetRepository creates and updates pets with backend paths',
      () async {
    final methods = <String>[];
    final client = _FakeClient((request) async {
      methods.add('${request.method} ${request.url.path}');
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      expect(body['name'], 'Mango');
      expect(body['birth_date'], '2024-04-12');
      expect(body['personality_tags'], ['活泼']);
      expect(body['avatar_url'], '/defaults/bird-avatar-green.svg');
      return http.Response(
        jsonEncode({
          'id': 'pet-api',
          'user_id': 'user-1',
          'name': body['name'],
          'type': body['type'],
          'species': body['species'] ?? '',
          'color': body['color'],
          'gender': body['gender'],
          'birth_date': body['birth_date'],
          'contract_date': body['contract_date'],
          'band_number': body['band_number'],
          'birthplace': body['birthplace'],
          'breeder': body['breeder'],
          'avatar_url': body['avatar_url'],
          'cover_url': body['cover_url'],
          'notes': body['notes'],
          'personality_tags': body['personality_tags'],
          'habit_tags': body['habit_tags'],
          'created_at': '2026-06-29T10:00:00',
        }),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });
    final repository = ApiPetRepository(
      ApiClient(
        baseUrl: 'http://test.local/api/v1',
        httpClient: client,
        tokenProvider: () async => null,
      ),
    );
    const draft = PetDraft(
      name: 'Mango',
      species: 'budgerigar',
      birthDate: '2024-04-12',
      avatarUrl: '/defaults/bird-avatar-green.svg',
      personalityTags: ['活泼'],
    );

    await repository.createPet(draft);
    await repository.updatePet('pet-api', draft);

    expect(methods, ['POST /api/v1/pets', 'PUT /api/v1/pets/pet-api']);
  });
}

class _FakeClient extends http.BaseClient {
  _FakeClient(this._handler);

  final Future<http.Response> Function(http.Request request) _handler;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final body = await request.finalize().bytesToString();
    final copied = http.Request(request.method, request.url)
      ..headers.addAll(request.headers)
      ..body = body;
    final response = await _handler(copied);
    return http.StreamedResponse(
      Stream.value(response.bodyBytes),
      response.statusCode,
      headers: response.headers,
      reasonPhrase: response.reasonPhrase,
    );
  }
}
