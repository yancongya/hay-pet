import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/models/event_record.dart';
import 'package:haypet_mobile/models/expense_record.dart';
import 'package:haypet_mobile/models/pet.dart';
import 'package:haypet_mobile/models/photo.dart';
import 'package:haypet_mobile/models/sync_change.dart';
import 'package:haypet_mobile/models/weight_record.dart';
import 'package:haypet_mobile/providers/account_storage_providers.dart';
import 'package:haypet_mobile/providers/event_providers.dart';
import 'package:haypet_mobile/providers/expense_providers.dart';
import 'package:haypet_mobile/providers/pet_providers.dart';
import 'package:haypet_mobile/providers/photo_providers.dart';
import 'package:haypet_mobile/providers/session_providers.dart';
import 'package:haypet_mobile/providers/sync_backup_provider.dart';
import 'package:haypet_mobile/providers/weight_providers.dart';
import 'package:haypet_mobile/repositories/in_memory_event_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_expense_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_pet_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_photo_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_weight_repository.dart';
import 'package:haypet_mobile/services/sync_change_store.dart';
import 'package:haypet_mobile/services/account_settings_store.dart';
import 'package:haypet_mobile/services/sync_pull_applier.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:haypet_mobile/services/settings_field_protocol.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _sources = ['pets', 'weight', 'expense', 'event', 'photo'];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final syncNow in [false, true]) {
    for (final action in ['delete', 'update']) {
      test('rejected pet $action refreshes unchanged selection, pull=$syncNow',
          () async {
        final harness = await _Harness.create(action: action);
        addTearDown(harness.dispose);
        final before = harness.notifiers;
        final photos = harness.container.read(photoStateProvider.notifier);
        photos.setSearchQuery('kept filter');
        photos.setSourceFilter(PhotoSourceFilter.manual);
        expect(harness.container.read(weightStateProvider).records, isEmpty);
        expect(harness.container.read(photoStateProvider).photos.single.name,
            'Before restoration');

        expect(
            await (syncNow
                ? harness.sync.syncNow()
                : harness.sync.pushChanges()),
            isTrue);

        expect(harness.calls,
            ['push', 'commit', ..._sources, if (syncNow) 'pull']);
        for (var index = 0; index < before.length; index++) {
          expect(harness.notifiers[index], same(before[index]));
        }
        harness.expectRestored();
        expect(harness.container.read(photoStateProvider).searchQuery,
            'kept filter');
        expect(harness.container.read(photoStateProvider).sourceFilter,
            PhotoSourceFilter.manual);
        expect(harness.state.lastPushRejected, 1);
        expect(harness.state.lastPushResults.single.isRejected, isTrue);
        expect(harness.state.pushing, isFalse);
        expect(harness.state.error, isNull);
        expect(harness.state.lastSyncCursor, syncNow ? 0 : isNull);
      });
    }
  }

  test('restored final pet is selected before reading its children', () async {
    final harness = await _Harness.create(withPet: false);
    addTearDown(harness.dispose);
    expect(harness.container.read(petStateProvider).activePet, isNull);

    expect(await harness.sync.syncNow(), isTrue);

    expect(harness.calls.take(3), ['push', 'commit', 'pets']);
    for (final source in _sources.skip(1)) {
      expect(harness.calls, contains(source));
    }
    harness.expectRestored();
    expect(harness.calls.last, 'pull');
  });

  for (final (entityType, status) in [
    ('pet', 'accepted'),
    ('pet', 'skipped'),
    ('event', 'rejected'),
  ]) {
    test('$entityType $status does not trigger compensation refresh', () async {
      final harness =
          await _Harness.create(entityType: entityType, status: status);
      addTearDown(harness.dispose);

      expect(await harness.sync.pushChanges(), isTrue);

      expect(harness.calls, ['push', 'commit']);
      expect(
          harness.container.read(petStateProvider).activePet?.name, 'Before');
      expect(harness.state.error, isNull);
    });
  }

  for (final failure in ['http', 'reconcile']) {
    test('$failure failure cannot trigger restoration refresh or pull',
        () async {
      final harness = await _Harness.create();
      addTearDown(harness.dispose);
      harness.httpStatus = failure == 'http' ? 503 : 200;
      harness.failReconcile = failure == 'reconcile';

      expect(await harness.sync.syncNow(), isFalse);

      expect(harness.calls, ['push']);
      expect(harness.restored, isFalse);
      expect(harness.state.pushing, isFalse);
      expect(harness.state.lastPushAt, isNull);
      expect(harness.state.error, isNotNull);
    });
  }

  for (final source in _sources) {
    test('$source refresh failure stops the chain without starting pull',
        () async {
      final harness = await _Harness.create();
      addTearDown(harness.dispose);
      harness.failedSource = source;

      expect(await harness.sync.syncNow(), isFalse);

      expect(harness.restored, isTrue);
      expect(harness.calls,
          ['push', 'commit', ..._sources.take(_sources.indexOf(source) + 1)]);
      expect(harness.state.pushing, isFalse);
      expect(harness.state.lastSyncCursor, isNull);
      expect(harness.state.error, isNotNull);
    });

    test('session change during $source refresh stops old-account publication',
        () async {
      final harness = await _Harness.create();
      addTearDown(harness.dispose);
      harness.blockedSource = source;
      final pending = harness.sync.syncNow();
      await harness.started.future.timeout(const Duration(seconds: 2));
      await harness.container
          .read(sessionProvider.notifier)
          .setToken('account-b', verifiedUserId: 'account-b');
      await harness.container.pump();
      harness.release.complete();

      expect(await pending, isFalse);

      expect(harness.calls,
          ['push', 'commit', ..._sources.take(_sources.indexOf(source) + 1)]);
      expect(harness.state.pushing, isFalse);
      expect(harness.state.lastPushAt, isNull);
      expect(harness.state.lastPushResults, isEmpty);
      expect(harness.state.lastSyncCursor, isNull);
      expect(harness.state.error, isNull);
      expect(harness.container.read(petStateProvider).activePet, isNull);
      expect(harness.container.read(weightStateProvider).records, isEmpty);
      expect(harness.container.read(expenseStateProvider).records, isEmpty);
      expect(harness.container.read(eventStateProvider).records, isEmpty);
      expect(harness.container.read(photoStateProvider).photos, isEmpty);
    });
  }
}

class _Harness {
  _Harness({
    required this.withPet,
    required this.entityType,
    required this.status,
  });

  final bool withPet;
  final String entityType;
  final String status;
  final calls = <String>[];
  final started = Completer<void>();
  final release = Completer<void>();
  bool restored = false;
  bool failReconcile = false;
  int httpStatus = 200;
  String? failedSource;
  String? blockedSource;
  late final pets = _Pets(this);
  late final weights = _Weights(this);
  late final expenses = _Expenses(this);
  late final events = _Events(this);
  late final photos = _Photos(this);
  late final Pet pet;
  late final ProviderContainer container;

  SyncBackupNotifier get sync => container.read(syncBackupProvider.notifier);
  SyncBackupState get state => container.read(syncBackupProvider);
  List<Object> get notifiers => [
        container.read(petStateProvider.notifier),
        container.read(weightStateProvider.notifier),
        container.read(expenseStateProvider.notifier),
        container.read(eventStateProvider.notifier),
        container.read(photoStateProvider.notifier),
      ];

  static Future<_Harness> create({
    bool withPet = true,
    String entityType = 'pet',
    String status = 'rejected',
    String action = 'delete',
  }) async {
    SharedPreferences.setMockInitialValues({
      'access_token': 'account-a',
      'auto_sync': false,
    });
    final harness =
        _Harness(withPet: withPet, entityType: entityType, status: status);
    harness.pet = await harness.pets.createPet(const PetDraft(name: 'Before'));
    await harness.weights.createWeight(
        harness.pet.id, const WeightDraft(weight: 42, date: '2026-11-05'));
    await harness.expenses.createExpense(harness.pet.id,
        const ExpenseDraft(amount: 7, category: 'food', date: '2026-11-05'));
    await harness.events.createEvent(
        harness.pet.id,
        const EventDraft(
            recordType: 'other',
            description: 'Restored event',
            date: '2026-11-05'));
    await harness.photos.createPhoto(
        harness.pet.id,
        PetPhoto(
          id: 'photo-a',
          petId: harness.pet.id,
          name: 'Before restoration',
          url: '/uploads/test.png',
          createdAt: DateTime.utc(2026, 11, 5),
        ));
    harness.container = ProviderContainer(overrides: [
      syncChangeStoreProvider.overrideWith(
          (ref) => _Store(ref.watch(accountStorageScopeProvider), harness)),
      accountSettingsStoreProvider.overrideWith((ref) =>
          AccountSettingsStore(ref.watch(accountStorageScopeProvider))),
      petRepositoryProvider.overrideWith((ref) =>
          ref.watch(sessionProvider).token == 'account-a'
              ? harness.pets
              : InMemoryPetRepository()),
      weightRepositoryProvider.overrideWith((ref) =>
          ref.watch(sessionProvider).token == 'account-a'
              ? harness.weights
              : InMemoryWeightRepository()),
      expenseRepositoryProvider.overrideWith((ref) =>
          ref.watch(sessionProvider).token == 'account-a'
              ? harness.expenses
              : InMemoryExpenseRepository()),
      eventRepositoryProvider.overrideWith((ref) =>
          ref.watch(sessionProvider).token == 'account-a'
              ? harness.events
              : InMemoryEventRepository()),
      photoRepositoryProvider.overrideWith((ref) =>
          ref.watch(sessionProvider).token == 'account-a'
              ? harness.photos
              : InMemoryPhotoRepository()),
      accountApiClientProvider.overrideWith((ref) {
        final token = ref.watch(sessionProvider.select((state) => state.token));
        return ApiClient(
          tokenProvider: () async => token,
          httpClient: MockClient(harness.handle),
        );
      }),
      syncPullApplierProvider.overrideWithValue(const SyncPullApplier()),
    ]);
    await harness.container.read(sessionProvider.notifier).load();
    await harness.container
        .read(sessionProvider.notifier)
        .setToken('account-a', verifiedUserId: 'account-a');
    await harness.container.read(petStateProvider.notifier).loadPets();
    await harness.container.read(weightStateProvider.notifier).loadWeights();
    await harness.container.read(expenseStateProvider.notifier).loadExpenses();
    await harness.container.read(eventStateProvider.notifier).loadEvents();
    await harness.container
        .read(photoStateProvider.notifier)
        .load(withPet ? harness.pet.id : null);
    await harness.container.read(syncChangeStoreProvider).enqueue(
          PendingSyncChange(
            localId: 'pending-a',
            entityType: entityType,
            entityId: harness.pet.id,
            action: action,
            updatedAt: DateTime.utc(2026, 11, 5),
          ),
        );
    await harness.sync.load();
    await harness.container.pump();
    harness.calls.clear();
    return harness;
  }

  Future<void> beforeRead(String source) async {
    calls.add(source);
    if (blockedSource == source) {
      if (!started.isCompleted) started.complete();
      await release.future;
    }
    if (failedSource == source) throw StateError('$source unavailable');
  }

  Future<http.Response> handle(http.Request request) async {
    if (request.url.path.endsWith('/auth/me')) {
      return _json({'id': request.headers['Authorization']!.split(' ').last});
    }
    if (request.url.path.endsWith('/sync/push')) {
      calls.add('push');
      return httpStatus != 200
          ? _json({'detail': 'offline'}, httpStatus)
          : _json({
              'results': [
                {
                  'entity_type': entityType,
                  'entity_id': pet.id,
                  'status': status,
                  'reason': 'test result',
                },
              ],
            });
    }
    if (request.url.path.endsWith('/settings') && request.method == 'GET') {
      return _json({
        'protocol_version': 2,
        'settings': settingsPatch(settingsDefaults),
        'field_versions': <String, dynamic>{}
      });
    }
    if (request.url.path.endsWith('/sync/pull')) {
      calls.add('pull');
      return _json({'changes': [], 'cursor': 0, 'has_more': false});
    }
    fail('Unexpected request ${request.method} ${request.url.path}');
  }

  void expectRestored() {
    expect(container.read(petStateProvider).activePet?.id, pet.id);
    expect(container.read(petStateProvider).activePet?.name, 'Restored');
    expect(container.read(weightStateProvider).records.single.weight, 42);
    expect(container.read(expenseStateProvider).records.single.amount, 7);
    expect(container.read(eventStateProvider).records.single.description,
        'Restored event');
    expect(container.read(photoStateProvider).photos.single.name, 'Restored');
  }

  void dispose() {
    if (!release.isCompleted) release.complete();
    container.dispose();
  }
}

// The store models the committed/throwing boundary, not native compensation.
class _Store extends SyncChangeStore {
  _Store(super.scope, this.harness) : super.scoped();

  final _Harness harness;

  @override
  Future<void> reconcilePush({
    required List<PendingSyncChange> submitted,
    Set<String> acknowledgedLocalIds = const {},
    Map<String, DateTime> acknowledgedVersions = const {},
    Map<String, String> retryErrors = const {},
    bool Function()? isCurrentSession,
  }) async {
    if (harness.failReconcile) throw StateError('restoration commit failed');
    await super.reconcilePush(
      submitted: submitted,
      acknowledgedLocalIds: acknowledgedLocalIds,
      acknowledgedVersions: acknowledgedVersions,
      retryErrors: retryErrors,
      isCurrentSession: isCurrentSession,
    );
    harness.calls.add('commit');
    harness.restored =
        harness.entityType == 'pet' && harness.status == 'rejected';
  }
}

class _Pets extends InMemoryPetRepository {
  _Pets(this.harness);
  final _Harness harness;

  @override
  Future<List<Pet>> listPets() async {
    await harness.beforeRead('pets');
    final pets = await super.listPets();
    if (harness.restored) {
      return pets.map((pet) => pet.copyWith(name: 'Restored')).toList();
    }
    return harness.withPet ? pets : [];
  }
}

class _Weights extends InMemoryWeightRepository {
  _Weights(this.harness);
  final _Harness harness;

  @override
  Future<List<WeightRecord>> listWeights(String petId) async {
    await harness.beforeRead('weight');
    return harness.restored ? await super.listWeights(petId) : [];
  }
}

class _Expenses extends InMemoryExpenseRepository {
  _Expenses(this.harness);
  final _Harness harness;

  @override
  Future<List<ExpenseRecord>> listExpenses(String petId) async {
    await harness.beforeRead('expense');
    return harness.restored ? await super.listExpenses(petId) : [];
  }
}

class _Events extends InMemoryEventRepository {
  _Events(this.harness);
  final _Harness harness;

  @override
  Future<List<EventRecord>> listEvents(String petId) async {
    await harness.beforeRead('event');
    return harness.restored ? await super.listEvents(petId) : [];
  }
}

class _Photos extends InMemoryPhotoRepository {
  _Photos(this.harness);
  final _Harness harness;

  @override
  Future<List<PetPhoto>> listPhotos(String petId) async {
    await harness.beforeRead('photo');
    final photos = await super.listPhotos(petId);
    return harness.restored
        ? photos.map((photo) => photo.copyWith(name: 'Restored')).toList()
        : photos;
  }
}

http.Response _json(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status,
        headers: {'content-type': 'application/json; charset=utf-8'});
