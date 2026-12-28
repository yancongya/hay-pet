import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/models/ai_chat.dart';
import 'package:haypet_mobile/models/event_record.dart';
import 'package:haypet_mobile/models/expense_record.dart';
import 'package:haypet_mobile/models/pet.dart';
import 'package:haypet_mobile/models/photo.dart';
import 'package:haypet_mobile/models/weight_record.dart';
import 'package:haypet_mobile/providers/ai_chat_provider.dart';
import 'package:haypet_mobile/providers/session_providers.dart';
import 'package:haypet_mobile/providers/account_storage_providers.dart';
import 'package:haypet_mobile/providers/event_providers.dart';
import 'package:haypet_mobile/providers/expense_providers.dart';
import 'package:haypet_mobile/providers/pet_providers.dart';
import 'package:haypet_mobile/providers/photo_providers.dart';
import 'package:haypet_mobile/providers/weight_providers.dart';
import 'package:haypet_mobile/repositories/event_repository.dart';
import 'package:haypet_mobile/repositories/expense_repository.dart';
import 'package:haypet_mobile/repositories/pet_repository.dart';
import 'package:haypet_mobile/repositories/photo_repository.dart';
import 'package:haypet_mobile/repositories/weight_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('chat message IDs are unique even when the clock has identical values',
      () {
    final tick = DateTime.utc(2026, 12, 27, 7, 33);
    final ids = List.generate(100, (_) => aiChatMessageId(now: tick));
    expect(ids.toSet(), hasLength(ids.length));
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('AI chat sends local fallback reply when no model is configured',
      () async {
    final container = ProviderContainer(
      overrides: [
        aiChatHttpClientProvider.overrideWithValue(
          MockClient((_) async => http.Response('Unavailable', 503)),
        ),
        aiChatApiClientProvider.overrideWithValue(
          ApiClient(baseUrl: 'http://test.local/api/v1'),
        ),
        petRepositoryProvider.overrideWithValue(_FakePetRepository()),
        weightRepositoryProvider.overrideWithValue(_FakeWeightRepository()),
        expenseRepositoryProvider.overrideWithValue(_FakeExpenseRepository()),
        eventRepositoryProvider.overrideWithValue(_FakeEventRepository()),
        photoRepositoryProvider.overrideWithValue(_FakePhotoRepository()),
      ],
    );
    addTearDown(container.dispose);

    await container.read(sessionProvider.notifier).load();
    final notifier = container.read(aiChatProvider.notifier);
    await notifier.load();
    await container.read(petStateProvider.notifier).loadPets();
    await container.read(weightStateProvider.notifier).loadWeights();
    await container.read(expenseStateProvider.notifier).loadExpenses();
    await container.read(eventStateProvider.notifier).loadEvents();

    await notifier.send('帮我分析体重趋势');

    final messages = container.read(aiChatProvider).messages;
    expect(messages, hasLength(3));
    expect(messages.map((message) => message.id).toSet(), hasLength(3));
    expect(messages[1].role, AIChatRole.user);
    expect(messages[1].content, '帮我分析体重趋势');
    expect(messages.last.role, AIChatRole.assistant);
    expect(messages.last.localFallback, isTrue);
    expect(messages.last.content, contains('小绿'));
    expect(messages.last.content, contains('43.0g'));
  });

  test('AI conversations stay in the selected server and account namespace',
      () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await container.read(sessionProvider.notifier).load();
    const a = 'https://a.example.test/api/v1';
    const b = 'https://b.example.test/api/v1';
    Future<void> connect(String url) async {
      expect(await container.read(serverEndpointActionsProvider).select(url),
          isTrue);
      await container.read(sessionProvider.notifier).load();
      expect(
          await container
              .read(sessionProvider.notifier)
              .setToken('same-token', verifiedUserId: 'same-user'),
          isTrue);
    }

    await connect(a);
    final scopeA = container.read(accountStorageScopeProvider);
    final prefs = await SharedPreferences.getInstance();
    final msg = AIChatMessage(
        id: 'a-only',
        role: AIChatRole.user,
        content: 'Only on A',
        createdAt: DateTime.utc(2026));
    await prefs.setString(scopeA.preferenceKey('ai.chat.messages.v1'),
        jsonEncode([msg.toJson()]));
    await container.read(aiChatProvider.notifier).load();
    expect(container.read(aiChatProvider).messages.single.content, 'Only on A');
    await connect(b);
    await container.read(aiChatProvider.notifier).load();
    expect(
        container
            .read(aiChatProvider)
            .messages
            .any((m) => m.content == 'Only on A'),
        isFalse);
    await connect(a);
    await container.read(aiChatProvider.notifier).load();
    expect(container.read(aiChatProvider).messages.single.content, 'Only on A');
  });

  test('AI chat applies SSE deltas and tool call details', () async {
    final sse = [
      'event: meta',
      'data: {"mode":"real_local","tool_calls":[{"name":"get_pet_account_context","arguments":{"pet_id":"pet-1"},"result":{"counts":{"weights":1}},"status":"success","duration":4}]}',
      '',
      'event: delta',
      'data: {"content":"小绿"}',
      '',
      'event: delta',
      'data: {"content":" 43g"}',
      '',
      'event: done',
      'data: {"content":"小绿 43g","tool_calls":[{"name":"get_pet_account_context","arguments":{"pet_id":"pet-1"},"result":{"counts":{"weights":1}},"status":"success","duration":4}]}',
      '',
    ].join('\n');
    String? requestedPath;
    final client = MockClient((request) async {
      requestedPath = request.url.path;
      return http.Response.bytes(
        utf8.encode(sse),
        200,
        headers: {'content-type': 'text/event-stream; charset=utf-8'},
      );
    });
    final container = ProviderContainer(
      overrides: [
        aiChatHttpClientProvider.overrideWithValue(client),
        apiBaseUrlProvider.overrideWithValue('http://test.local/api/v1'),
        aiChatApiClientProvider.overrideWithValue(
          ApiClient(baseUrl: 'http://test.local/api/v1'),
        ),
        petRepositoryProvider.overrideWithValue(_FakePetRepository()),
        weightRepositoryProvider.overrideWithValue(_FakeWeightRepository()),
        expenseRepositoryProvider.overrideWithValue(_FakeExpenseRepository()),
        eventRepositoryProvider.overrideWithValue(_FakeEventRepository()),
        photoRepositoryProvider.overrideWithValue(_FakePhotoRepository()),
      ],
    );
    addTearDown(container.dispose);
    await container.read(sessionProvider.notifier).load();
    await container
        .read(sessionProvider.notifier)
        .setToken('test-token', verifiedUserId: 'test-user');
    await container.read(aiChatProvider.notifier).load();
    await container.read(petStateProvider.notifier).loadPets();

    await container.read(aiChatProvider.notifier).send('健康总结');

    expect(requestedPath, '/api/v1/ai-chat/chat/stream');
    expect(container.read(aiChatProvider).error, isNull);
    final message = container.read(aiChatProvider).messages.last;
    expect(message.content, startsWith('小绿 43g'));
    expect(message.toolCalls, hasLength(1));
    expect(message.toolCalls.first.name, 'get_pet_account_context');
    expect(message.toolCalls.first.result, isA<Map<String, dynamic>>());
  });
}

class _FakePetRepository implements PetRepository {
  @override
  Future<List<Pet>> listPets() async => [
        Pet(
          id: 'pet-1',
          name: '小绿',
          type: 'parrot',
          species: 'budgerigar',
          color: 'green',
          gender: 'male',
          birthDate: '2024-04-12',
          createdAt: DateTime(2026),
          updatedAt: DateTime(2026),
        ),
      ];

  @override
  Future<Pet?> getPet(String id) async => (await listPets()).first;

  @override
  Future<Pet> createPet(PetDraft draft) => throw UnimplementedError();

  @override
  Future<Pet> updatePet(String id, PetDraft draft) =>
      throw UnimplementedError();

  @override
  Future<void> deletePet(String id) => throw UnimplementedError();
}

class _FakeWeightRepository implements WeightRepository {
  @override
  Future<List<WeightRecord>> listWeights(String petId) async => [
        WeightRecord(
          id: 'w-1',
          petId: petId,
          weight: 43,
          unit: 'g',
          date: '2026-07-02',
          notes: '状态稳定',
          createdAt: DateTime(2026, 7, 2),
          updatedAt: DateTime(2026, 7, 2),
        ),
      ];

  @override
  Future<WeightRecord?> getWeight(String petId, String id) async => null;

  @override
  Future<WeightRecord> createWeight(String petId, WeightDraft draft) =>
      throw UnimplementedError();

  @override
  Future<WeightRecord> updateWeight(
    String petId,
    String id,
    WeightDraft draft,
  ) =>
      throw UnimplementedError();

  @override
  Future<void> deleteWeight(String petId, String id) =>
      throw UnimplementedError();
}

class _FakeExpenseRepository implements ExpenseRepository {
  @override
  Future<List<ExpenseRecord>> listExpenses(String petId) async => [
        ExpenseRecord(
          id: 'e-1',
          petId: petId,
          amount: 98,
          category: '食物',
          date: '2026-07-01',
          notes: '主粮',
          createdAt: DateTime(2026, 7),
          updatedAt: DateTime(2026, 7),
        ),
      ];

  @override
  Future<ExpenseRecord?> getExpense(String petId, String id) async => null;

  @override
  Future<ExpenseRecord> createExpense(String petId, ExpenseDraft draft) =>
      throw UnimplementedError();

  @override
  Future<ExpenseRecord> updateExpense(
    String petId,
    String id,
    ExpenseDraft draft,
  ) =>
      throw UnimplementedError();

  @override
  Future<void> deleteExpense(String petId, String id) =>
      throw UnimplementedError();
}

class _FakeEventRepository implements EventRepository {
  @override
  Future<List<EventRecord>> listEvents(String petId) async => [
        EventRecord(
          id: 'task-1',
          petId: petId,
          recordType: 'checkin',
          description: '晨间打卡',
          date: '2026-07-01',
          eventCategory: 'checkin_task',
          nextDueDate: '2026-07-01',
          createdAt: DateTime(2026, 7),
          updatedAt: DateTime(2026, 7),
        ),
      ];

  @override
  Future<EventRecord?> getEvent(String petId, String id) async => null;

  @override
  Future<EventRecord> createEvent(String petId, EventDraft draft) =>
      throw UnimplementedError();

  @override
  Future<EventRecord> updateEvent(
    String petId,
    String id,
    EventDraft draft,
  ) =>
      throw UnimplementedError();

  @override
  Future<void> deleteEvent(String petId, String id) =>
      throw UnimplementedError();
}

class _FakePhotoRepository implements PhotoRepository {
  @override
  Future<Map<String, dynamic>> uploadMedia(
    String petId, {
    required String filename,
    required List<int> bytes,
  }) =>
      throw UnimplementedError();

  @override
  Future<List<PetPhoto>> listPhotos(String petId) async => [
        PetPhoto(
          id: 'p-1',
          petId: petId,
          name: '主粮购物小票',
          url: 'https://example.com/photo.jpg',
          source: 'record',
          recordType: 'expense',
          tags: const ['食物'],
          createdAt: DateTime(2026, 7),
        ),
      ];

  @override
  Future<PetPhoto> createPhoto(String petId, PetPhoto photo) =>
      throw UnimplementedError();

  @override
  Future<PetPhoto> updatePhoto(String petId, PetPhoto photo) =>
      throw UnimplementedError();

  @override
  Future<void> deletePhoto(String petId, String id) =>
      throw UnimplementedError();
}
