import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/models/pet.dart';
import 'package:haypet_mobile/providers/pet_providers.dart';
import 'package:haypet_mobile/providers/session_providers.dart';
import 'package:haypet_mobile/repositories/in_memory_pet_repository.dart';
import 'package:haypet_mobile/repositories/pet_repository.dart';
import 'package:haypet_mobile/repositories/pet_repository_provider.dart' as web;
import 'package:haypet_mobile/repositories/weight_repository_provider.dart'
    as weights;
import 'package:haypet_mobile/repositories/expense_repository_provider.dart'
    as expenses;
import 'package:haypet_mobile/repositories/event_repository_provider.dart'
    as events;
import 'package:haypet_mobile/repositories/user_tag_repository_provider.dart'
    as tags;
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final failure in [false, true]) {
    test('disposed pet load ignores late failure=$failure', () async {
      final repository = _DelayedPets();
      final response = Completer<List<Pet>>();
      repository.listReply = () => response.future;
      final notifier = PetNotifier(repository);
      final pending = notifier.loadPets();
      notifier.dispose();
      if (failure) {
        response.completeError(StateError('old failure'));
      } else {
        response.complete([]);
      }
      await pending;
      await expectLater(
          notifier.addPet(const PetDraft(name: 'stale')), throwsStateError);
    });

    for (final action in ['create', 'update', 'delete']) {
      test('late pet load failure=$failure cannot undo $action', () async {
        final repository = _DelayedPets();
        final old = await repository.createPet(const PetDraft(name: 'old'));
        final notifier = PetNotifier(repository);
        addTearDown(notifier.dispose);
        var state = const PetState();
        notifier.addListener((value) => state = value);
        await notifier.loadPets();
        final response = Completer<List<Pet>>();
        repository.listReply = () => response.future;
        final pending = notifier.loadPets();
        switch (action) {
          case 'create':
            await notifier.addPet(const PetDraft(name: 'new'));
          case 'update':
            await notifier.updatePet(old.id, const PetDraft(name: 'new'));
          case 'delete':
            await notifier.deletePet(old.id);
        }
        final afterWrite = state.pets;
        if (failure) {
          response.completeError(StateError('stale load error'));
        } else {
          response.complete([old]);
        }
        await pending;
        expect(state.pets, afterWrite);
        expect(state.loading, isFalse);
        expect(state.error, isNull);
      });
    }
  }

  for (final action in ['create', 'update', 'delete']) {
    test('disposed pet mutation $action does not publish late state', () async {
      final repository = _DelayedPets();
      final old = await repository.createPet(const PetDraft(name: 'old'));
      final notifier = PetNotifier(repository);
      await notifier.loadPets();
      repository.writeGate = Completer<void>();
      final Future<void> pending = switch (action) {
        'create' => notifier.addPet(const PetDraft(name: 'new')),
        'update' => notifier.updatePet(old.id, const PetDraft(name: 'new')),
        _ => notifier.deletePet(old.id),
      };
      notifier.dispose();
      repository.writeGate!.complete();
      await pending;
    });
  }

  test('Flutter Web pet client retains its backend and creating credentials',
      () async {
    final requests = <http.Request>[];
    final container = ProviderContainer(overrides: [
      apiBaseUrlProvider.overrideWithValue('https://account.test/api/v1'),
      accountApiClientProvider.overrideWith((ref) {
        final token = ref.watch(sessionProvider.select((s) => s.token));
        return ApiClient(
          baseUrl: ref.watch(apiBaseUrlProvider),
          tokenProvider: () async => token,
          httpClient: MockClient((request) async {
            requests.add(request);
            return http.Response('[]', 200);
          }),
        );
      }),
    ]);
    addTearDown(container.dispose);
    final session = container.read(sessionProvider.notifier);
    await session.setToken('a', verifiedUserId: 'a');
    final provider = Provider<PetRepository>(web.createPetRepository);
    final old = container.read(provider);
    await session.setToken('b', verifiedUserId: 'b');
    await old.listPets();
    await container.read(provider).listPets();
    expect(requests.map((r) => r.headers['Authorization']),
        ['Bearer a', 'Bearer b']);
    expect(requests.map((r) => r.url.host), everyElement('account.test'));
  });

  final factories = <String, Future<void> Function() Function(Ref)>{
    'weight': (ref) {
      final repository = weights.createWeightRepository(ref);
      return () async {
        await repository.listWeights('pet');
      };
    },
    'expense': (ref) {
      final repository = expenses.createExpenseRepository(ref);
      return () async {
        await repository.listExpenses('pet');
      };
    },
    'event': (ref) {
      final repository = events.createEventRepository(ref);
      return () async {
        await repository.listEvents('pet');
      };
    },
    'user_tag': (ref) {
      final repository = tags.createUserTagRepository(ref);
      return () async {
        await repository.listTags();
      };
    },
  };
  for (final entry in factories.entries) {
    test('Flutter Web ${entry.key} retains the creating account client',
        () async {
      final requests = <http.Request>[];
      final container = ProviderContainer(overrides: [
        apiBaseUrlProvider.overrideWithValue('https://account.test/api/v1'),
        accountApiClientProvider.overrideWith((ref) {
          final token = ref.watch(sessionProvider.select((s) => s.token));
          return ApiClient(
            baseUrl: ref.watch(apiBaseUrlProvider),
            tokenProvider: () async => token,
            httpClient: MockClient((request) async {
              requests.add(request);
              return http.Response('[]', 200);
            }),
          );
        }),
      ]);
      addTearDown(container.dispose);
      final session = container.read(sessionProvider.notifier);
      await session.setToken('a', verifiedUserId: 'a');
      final provider = Provider<Future<void> Function()>(entry.value);
      final old = container.read(provider);
      await session.setToken('b', verifiedUserId: 'b');
      await old();
      await container.read(provider)();
      expect(requests.map((r) => r.headers['Authorization']),
          ['Bearer a', 'Bearer b']);
      expect(requests.map((r) => r.url.host), everyElement('account.test'));
    });
  }
}

class _DelayedPets extends InMemoryPetRepository {
  Future<List<Pet>> Function()? listReply;
  Completer<void>? writeGate;

  @override
  Future<List<Pet>> listPets() => listReply?.call() ?? super.listPets();

  @override
  Future<Pet> createPet(PetDraft draft) async {
    await writeGate?.future;
    return super.createPet(draft);
  }

  @override
  Future<Pet> updatePet(String id, PetDraft draft) async {
    await writeGate?.future;
    return super.updatePet(id, draft);
  }

  @override
  Future<void> deletePet(String id) async {
    await writeGate?.future;
    return super.deletePet(id);
  }
}
