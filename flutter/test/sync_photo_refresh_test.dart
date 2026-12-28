import 'package:haypet_mobile/services/session_credential_store.dart';
import 'dart:async';

import 'package:haypet_mobile/services/sync_change_store.dart';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/app.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/l10n/app_localizations.dart';
import 'package:haypet_mobile/models/pet.dart';
import 'package:haypet_mobile/models/sync_change.dart';
import 'package:haypet_mobile/models/sync_apply_result.dart';
import 'package:haypet_mobile/models/weight_record.dart';
import 'package:haypet_mobile/providers/cloud_account_provider.dart';
import 'package:haypet_mobile/providers/account_storage_providers.dart';
import 'package:haypet_mobile/providers/database_providers.dart';
import 'package:haypet_mobile/providers/event_providers.dart';
import 'package:haypet_mobile/providers/expense_providers.dart';
import 'package:haypet_mobile/providers/pet_providers.dart';
import 'package:haypet_mobile/providers/photo_providers.dart';
import 'package:haypet_mobile/providers/remote_pet_deletion_recovery_provider.dart';
import 'package:haypet_mobile/providers/session_providers.dart';
import 'package:haypet_mobile/providers/settings_providers.dart';
import 'package:haypet_mobile/providers/sync_backup_provider.dart';
import 'package:haypet_mobile/providers/unified_records_provider.dart';
import 'package:haypet_mobile/providers/user_tag_providers.dart';
import 'package:haypet_mobile/providers/weight_providers.dart';
import 'package:haypet_mobile/repositories/api_photo_repository.dart';
import 'package:haypet_mobile/repositories/api_pet_repository.dart';
import 'package:haypet_mobile/repositories/drift_pet_repository.dart';
import 'package:haypet_mobile/repositories/drift_weight_repository.dart';
import 'package:haypet_mobile/repositories/syncing_pet_repository.dart';
import 'package:haypet_mobile/repositories/drift_photo_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_event_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_expense_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_pet_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_user_tag_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_weight_repository.dart';
import 'package:haypet_mobile/screens/photos/photos_screen.dart';
import 'package:haypet_mobile/screens/settings/sync_backup_screen.dart';
import 'package:haypet_mobile/services/sync_pull_applier.dart';
import 'package:haypet_mobile/services/account_settings_store.dart';
import 'package:haypet_mobile/services/settings_field_protocol.dart';
import 'package:haypet_mobile/services/sync_change_builder.dart';
import 'package:haypet_mobile/services/sync_realtime_service.dart';
import 'package:haypet_mobile/utils/weight_units.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_websocket_channel.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('pet pull refreshes the existing catalog notifier before cursor commit',
      () async {
    final harness = await _Harness.create();
    addTearDown(harness.dispose);
    final notifier = harness.container.read(petStateProvider.notifier);
    await harness.pets
        .updatePet(harness.pet.id, const PetDraft(name: 'Remote rename'));
    harness.onPull = (_) async => _page([
          {
            'entity_type': 'pet',
            'entity_id': harness.pet.id,
            'action': 'update'
          }
        ], 1);
    expect(await harness.sync.pullChanges(), isTrue);
    expect(harness.container.read(petStateProvider.notifier), same(notifier));
    expect(harness.container.read(petStateProvider).activePet?.name,
        'Remote rename');
    expect(harness.state.lastSyncCursor, 1);
  });

  for (final splitPage in [false, true]) {
    test(
        'parent deletion refreshes selection before child reads, split=$splitPage',
        () async {
      final harness = await _Harness.create();
      addTearDown(harness.dispose);
      final survivor =
          await harness.pets.createPet(const PetDraft(name: 'Survivor'));
      final notifier = harness.container.read(petStateProvider.notifier);
      await notifier.loadPets();
      notifier.setActivePet(harness.pet.id);
      await harness.pets.deletePet(harness.pet.id);
      harness.photos = [harness.photo(petId: survivor.id)];
      final child = {
        'entity_type': 'photo',
        'entity_id': 'removed-photo',
        'action': 'delete',
        'data': {'pet_id': harness.pet.id},
      };
      final parent = {
        'entity_type': 'pet',
        'entity_id': harness.pet.id,
        'action': 'delete',
      };
      harness.onPull = (request) async {
        if (splitPage && request.url.queryParameters['cursor'] == '0') {
          return _page([child], 1, hasMore: true);
        }
        return _page([if (!splitPage) child, parent], 2);
      };
      expect(await harness.sync.pullChanges(), isTrue);
      expect(harness.container.read(petStateProvider.notifier), same(notifier));
      expect(
          harness.container.read(petStateProvider).activePet?.id, survivor.id);
      expect(harness.photoReads, [survivor.id]);
      expect(harness.state.lastSyncCursor, 2);
      expect(harness.state.error, isNull);
    });
  }

  test('failed pet refresh keeps the cursor and retries the catalog', () async {
    final harness = await _Harness.create();
    addTearDown(harness.dispose);
    harness.pets.failReads = true;
    harness.onPull = (_) async => _page([
          {
            'entity_type': 'pet',
            'entity_id': harness.pet.id,
            'action': 'update'
          }
        ], 1);
    expect(await harness.sync.pullChanges(), isFalse);
    expect(harness.state.lastSyncCursor, isNull);
    expect(harness.state.error, isNotNull);
    expect(
        harness.container.read(petStateProvider).activePet?.id, harness.pet.id);
    harness.pets.failReads = false;
    expect(await harness.sync.pullChanges(), isTrue);
    expect(harness.cursors, ['0', '0']);
    expect(harness.state.lastSyncCursor, 1);
  });

  test('native pending tree is preserved before sparse cascade pages apply',
      () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final harness = await _Harness.create(database: db, nativePets: true);
    addTearDown(harness.dispose);
    final survivor =
        await harness.pets.createPet(const PetDraft(name: 'Survivor'));
    final notifier = harness.container.read(petStateProvider.notifier);
    await notifier.loadPets();
    notifier.setActivePet(harness.pet.id);
    final local = await DriftWeightRepository(db).createWeight(
      harness.pet.id,
      const WeightDraft(
          weight: 44.5, unit: 'g', date: '2026-11-05', notes: 'offline-unsent'),
    );
    final queue = harness.container.read(syncChangeStoreProvider);
    await queue.enqueue(weightSyncChange(record: local, action: 'create'));
    await db.into(db.photoRows).insert(PhotoRowsCompanion.insert(
          id: 'cached-photo',
          petId: harness.pet.id,
          name: 'Keep dependency context',
          url: '/uploads/source.jpg',
          createdAt: DateTime.utc(2026, 11, 5),
        ));
    var deleted = false;
    final order = <String>[];
    harness.onEvidence = (request) async {
      order.add('proof');
      expect(request.url.queryParametersAll['pet_id'], [harness.pet.id]);
      return _json({
        'deletions': [
          if (deleted)
            {
              'entity_type': 'pet',
              'entity_id': harness.pet.id,
              'action': 'delete',
              'data': null,
              'change_id': 2,
              'updated_at': '2026-11-05T12:00:00Z',
            }
        ]
      });
    };
    harness.onPull = (request) async {
      order.add('pull');
      if (!deleted) {
        deleted = true;
        await harness.pets.deletePet(harness.pet.id);
        harness.missingPhotoOwners.add(harness.pet.id);
        harness.photos = [harness.photo(petId: survivor.id)];
      }
      if (request.url.queryParameters['cursor'] == '0') {
        return _page([
          {
            'entity_type': 'photo',
            'entity_id': 'cached-photo',
            'action': 'delete',
          }
        ], 1, hasMore: true);
      }
      return _page([
        {
          'entity_type': 'pet',
          'entity_id': harness.pet.id,
          'action': 'delete',
        }
      ], 2);
    };
    harness.photoReads.clear();
    final pulled = await harness.sync.pullChanges();
    expect(pulled, isTrue, reason: harness.state.error);
    expect(order.take(2), ['pull', 'proof']);
    expect(harness.state.lastSyncCursor, 2);
    expect(harness.state.error, isNull);
    expect(harness.container.read(petStateProvider).activePet?.id, survivor.id);
    expect(harness.photoReads, isNotEmpty);
    expect(harness.photoReads, everyElement(survivor.id));
    expect(await queue.listPending(), isEmpty);
    final items =
        await harness.container.read(remotePetDeletionRecoveryProvider).list();
    expect(items.single.pendingCount, 1);
    final marker = await db.select(db.remotePetDeletionRows).getSingle();
    final saved = jsonDecode(marker.snapshotJson!) as Map;
    expect(saved['photo'].single['id'], 'cached-photo');
    expect(saved['weight'].single['notes'], 'offline-unsent');
    expect(await DriftPetRepository(db).getPet(harness.pet.id), isNull);
  });

  test('deleting the final pet clears loaded media without a stale owner read',
      () async {
    final harness = await _Harness.create();
    addTearDown(harness.dispose);
    await harness.container
        .read(photoStateProvider.notifier)
        .load(harness.pet.id);
    expect(harness.container.read(photoStateProvider).photos, isNotEmpty);
    harness.photoReads.clear();
    await harness.pets.deletePet(harness.pet.id);
    harness.onPull = (_) async => _page([
          {
            'entity_type': 'pet',
            'entity_id': harness.pet.id,
            'action': 'delete'
          }
        ], 1);
    expect(await harness.sync.pullChanges(), isTrue);
    expect(harness.container.read(petStateProvider).activePet, isNull);
    expect(harness.container.read(photoStateProvider).petId, isNull);
    expect(harness.container.read(photoStateProvider).photos, isEmpty);
    expect(harness.photoReads, isEmpty);
    expect(harness.state.lastSyncCursor, 1);
  });

  test(
      'session replacement during catalog refresh cannot commit the old cursor',
      () async {
    final harness = await _Harness.create();
    addTearDown(harness.dispose);
    harness.pets.gate = Completer<void>();
    harness.pets.started = Completer<void>();
    harness.onPull = (_) async => _page([
          {
            'entity_type': 'pet',
            'entity_id': harness.pet.id,
            'action': 'update'
          }
        ], 99);
    final pending = harness.sync.pullChanges();
    await harness.pets.started!.future;
    await harness.container
        .read(sessionProvider.notifier)
        .setToken('account-b', verifiedUserId: 'test-user');
    harness.pets.gate!.complete();
    expect(await pending, isFalse);
    expect(harness.state.lastSyncCursor, isNull);
    expect(harness.state.error, isNull);
    expect(harness.photoReads, isEmpty);
  });

  for (final type in ['pet', 'user_tag', 'photo']) {
    test('pending $type defers the page cursor until the queue resolves',
        () async {
      final database = AppDatabase.memory();
      final harness = await _Harness.create(database: database);
      addTearDown(database.close);
      addTearDown(harness.dispose);
      final queue = harness.container.read(syncChangeStoreProvider);
      await queue.enqueue(PendingSyncChange(
          localId: 'local-$type',
          entityType: type,
          entityId: 'deleted-entity',
          action: 'delete',
          updatedAt: DateTime.utc(2026, 11, 5)));
      harness.onPull = (_) async => _page([
            {
              'entity_type': type,
              'entity_id': 'deleted-entity',
              'action': 'delete',
            }
          ], 1);
      expect(await harness.sync.pullChanges(), isFalse);
      expect(harness.state.lastSyncCursor, isNull);
      expect(await queue.listPending(), hasLength(1));
      await queue.clear();
      expect(await harness.sync.pullChanges(), isTrue);
      expect(harness.cursors, ['0', '0']);
      expect(harness.state.lastSyncCursor, 1);
    });
  }

  test('settings pull refreshes other leaves while preserving pending fields',
      () async {
    final database = AppDatabase.memory();
    final harness = await _Harness.create(database: database);
    addTearDown(database.close);
    addTearDown(harness.dispose);
    final queue = harness.container.read(syncChangeStoreProvider);
    final store = harness.container.read(accountSettingsStoreProvider);
    await store.saveFields({'theme': 'dark'}, changeStore: queue);
    final pending = (await queue.listPending()).single.toJson();
    harness.onPull = (_) async => _page([
          {
            'entity_type': 'settings',
            'entity_id': 'preferences',
            'action': 'update',
            'change_id': 1,
            'updated_at': '2026-11-05T01:00:00Z',
            'data': {'weight_unit': 'kg', 'theme': 'light', 'language': 'en'},
          }
        ], 1);
    expect(await harness.sync.pullChanges(), isTrue);
    expect(harness.state.lastSyncCursor, 1);
    expect(harness.container.read(settingsProvider).themeMode,
        HayPetThemeMode.dark);
    expect(harness.container.read(settingsProvider).weightUnit,
        WeightUnit.kilogram);
    expect(
        harness.container.read(settingsProvider).language, HayPetLanguage.en);
    expect((await queue.listPending()).single.toJson(), pending);
    await queue.clear();
    harness.onSettings = (_) async => _json({
          'protocol_version': 2,
          'settings': settingsPatch({
            ...settingsDefaults,
            'theme': 'light',
            'weight_unit': 'kg',
            'language': 'en',
          }),
          'field_versions': {
            for (final field in ['theme', 'weight_unit', 'language'])
              field: {'revision': 1, 'updated_at': '2026-11-05T01:00:00Z'},
          },
        });
    harness.onPull = (_) async => _page([], 1);
    expect(await harness.sync.pullChanges(), isTrue);
    final settings = harness.container.read(settingsProvider);
    expect(settings.weightUnit, WeightUnit.kilogram);
    expect(settings.themeMode, HayPetThemeMode.light);
    expect(settings.language, HayPetLanguage.en);
    expect(
        harness.container.read(weightStateProvider).unit, WeightUnit.kilogram);
    expect(harness.state.lastSyncCursor, 1);
    expect(harness.cursors, ['0', '1']);
  });

  test('native settings without a version retain data and the pull cursor',
      () async {
    final database = AppDatabase.memory();
    final harness = await _Harness.create(database: database);
    addTearDown(database.close);
    addTearDown(harness.dispose);
    await harness.container.read(settingsProvider.notifier).refreshRemote();
    final before = (await database.select(database.accountSettingsRows).get())
        .map((row) => row.toJson())
        .toList();
    harness.onPull = (_) async => _page([
          {
            'entity_type': 'settings',
            'entity_id': 'theme',
            'action': 'update',
            'data': {'theme': 'dark'},
          }
        ], 1);
    expect(await harness.sync.pullChanges(), isFalse);
    expect(harness.state.lastSyncCursor, isNull);
    expect(
        (await database.select(database.accountSettingsRows).get())
            .map((row) => row.toJson())
            .toList(),
        before);
    expect(harness.state.error, isNotNull);
  });

  test('settings snapshot failure retains the cursor and retries before pull',
      () async {
    final harness = await _Harness.create();
    addTearDown(harness.dispose);
    harness.onSettings = (_) async => _json({'detail': 'unavailable'}, 503);
    expect(await harness.sync.pullChanges(), isFalse);
    expect(harness.cursors, isEmpty);
    expect(harness.state.lastSyncCursor, isNull);
    expect(harness.state.error, isNotNull);
    harness.onSettings = null;
    harness.onPull = (_) async => _page([], 7);
    expect(await harness.sync.pullChanges(), isTrue);
    expect(harness.cursors, ['0']);
    expect(harness.state.lastSyncCursor, 7);
    expect(harness.state.error, isNull);
  });

  test('session replacement during settings GET never starts an old pull',
      () async {
    final harness = await _Harness.create();
    addTearDown(harness.dispose);
    await harness.container.read(settingsProvider.notifier).refreshRemote();
    final started = Completer<void>();
    final response = Completer<http.Response>();
    harness.onSettings = (_) {
      if (!started.isCompleted) started.complete();
      return response.future;
    };
    final pending = harness.sync.pullChanges();
    await started.future;
    harness.onSettings = null;
    await harness.container
        .read(sessionProvider.notifier)
        .setToken('account-b', verifiedUserId: 'test-user-b');
    response.complete(_json({
      'protocol_version': 2,
      'settings': settingsPatch({...settingsDefaults, 'theme': 'dark'}),
      'field_versions': {
        'theme': {'revision': 99, 'updated_at': '2026-11-05T01:00:00Z'},
      },
    }));
    expect(await pending, isFalse);
    expect(harness.pullTokens, isEmpty);
    expect(harness.state.lastSyncCursor, isNull);
    expect(
        (await harness.container
            .read(accountSettingsStoreProvider)
            .read())['theme'],
        isNot('dark'));
  });

  test('acknowledged settings ignore an older page while advancing its cursor',
      () async {
    final database = AppDatabase.memory();
    final harness = await _Harness.create(database: database);
    addTearDown(database.close);
    addTearDown(harness.dispose);
    final store = harness.container.read(accountSettingsStoreProvider);
    final queue = harness.container.read(syncChangeStoreProvider);
    await store.update({'theme': 'dark'}, afterPersist: (snapshot) async {
      await queue
          .enqueue(await store.createSyncChange(key: 'theme', data: snapshot));
    });
    final pending = await queue.listPending();
    await queue.reconcilePush(submitted: pending, acknowledgedLocalIds: {
      pending.single.localId
    }, acknowledgedVersions: {
      pending.single.localId: pending.single.updatedAt
    });
    harness.onPull = (_) async => _page([
          {
            'entity_type': 'settings',
            'entity_id': 'theme',
            'action': 'update',
            'change_id': 1,
            'updated_at': pending.single.updatedAt
                .subtract(const Duration(microseconds: 1))
                .toUtc()
                .toIso8601String(),
            'data': {'theme': 'light'},
          }
        ], 1);
    expect(await harness.sync.pullChanges(), isTrue);
    expect(harness.state.lastSyncCursor, 1);
    expect(harness.container.read(settingsProvider).themeMode,
        HayPetThemeMode.dark);
    expect(await store.read(), {'theme': 'dark'});
    expect(await queue.listPending(), isEmpty);
  });

  test('unknown-only settings never write credentials or stall native cursor',
      () async {
    final database = AppDatabase.memory();
    final harness = await _Harness.create(database: database);
    addTearDown(database.close);
    addTearDown(harness.dispose);
    harness.onPull = (_) async => _page([
          {
            'entity_type': 'settings',
            'entity_id': 'future-preferences',
            'action': 'update',
            'data': {'future_field': true, 'access_token': 'untrusted'},
          }
        ], 1);
    expect(await harness.sync.pullChanges(), isTrue);
    expect(harness.state.lastSyncCursor, 1);
    expect(harness.state.lastAppliedChanges, 0);
    expect(harness.state.lastApplySkipped, 1);
    expect(
        (await SessionCredentialStore()
                .read(harness.container.read(apiBaseUrlProvider)))
            .token,
        'account-a');
  });

  test('photo pull updates the existing notifier and native cache', () async {
    final database = AppDatabase.memory();
    final harness = await _Harness.create(
      applier: SyncPullApplier(database: database),
    );
    addTearDown(database.close);
    addTearDown(harness.dispose);
    final photos = harness.container.read(photoStateProvider.notifier);
    await photos.load(harness.pet.id);
    photos.setSearchQuery('photo');
    photos.setSourceFilter(PhotoSourceFilter.manual);
    photos.toggleTag('private-tag');
    photos.setTimeScope(PhotoTimeScope.year);
    photos.setViewMode(PhotoViewMode.timeline);
    photos.previousPeriod();
    final before = harness.container.read(photoStateProvider);

    harness.photos = [harness.photo(favorite: true)];
    harness.onPull = (_) async => _page([harness.change()], 1);
    expect(await harness.sync.pullChanges(), isTrue);

    final after = harness.container.read(photoStateProvider);
    expect(harness.container.read(photoStateProvider.notifier), same(photos));
    expect(after.photos.single.isFavorite, isTrue);
    expect(after.searchQuery, before.searchQuery);
    expect(after.sourceFilter, before.sourceFilter);
    expect(after.activeTags, before.activeTags);
    expect(after.timeScope, before.timeScope);
    expect(after.currentYear, before.currentYear);
    expect(after.currentMonth, before.currentMonth);
    expect(after.viewMode, before.viewMode);
    expect(harness.photoReads, [harness.pet.id, harness.pet.id]);
    final cached =
        await DriftPhotoRepository(database).listPhotos(harness.pet.id);
    expect(cached.single.isFavorite, isTrue);
    expect(harness.state.lastAppliedChanges, 1);
    expect(harness.state.lastSyncCursor, 1);
  });

  test('native idempotent deletes and unsupported operations are not failures',
      () async {
    final database = AppDatabase.memory();
    final harness = await _Harness.create(database: database);
    addTearDown(database.close);
    addTearDown(harness.dispose);
    harness.onPull = (_) async => _page([
          {
            'entity_type': 'photo',
            'entity_id': 'already-gone',
            'action': 'delete'
          },
          {
            'entity_type': 'future-entity',
            'entity_id': 'unsupported',
            'action': 'update',
            'data': {}
          },
          {
            'entity_type': 'settings',
            'entity_id': 'settings',
            'action': 'delete'
          },
        ], 3);
    expect(await harness.sync.pullChanges(), isTrue);
    expect(harness.state.lastSyncCursor, 3);
    expect(harness.state.lastAppliedChanges, 1);
    expect(harness.state.lastApplySkipped, 2);
    expect(harness.state.error, isNull);

    harness.onPull = (_) async => _page([
          {
            'entity_type': 'photo',
            'entity_id': 'invalid',
            'action': 'update',
            'data': {}
          },
        ], 4);
    expect(await harness.sync.pullChanges(), isFalse);
    expect(harness.state.lastSyncCursor, 3);
    expect(harness.state.error, isNotNull);
  });

  test('concurrent notifications coalesce and all cursor pages are drained',
      () async {
    final harness = await _Harness.create();
    addTearDown(harness.dispose);
    final first = Completer<http.Response>();
    final started = Completer<void>();
    harness.onPull = (request) async {
      final cursor = request.url.queryParameters['cursor'];
      if (cursor == '0') {
        started.complete();
        return first.future;
      }
      if (cursor == '1') return _page([harness.change(id: 'second')], 2);
      fail('Unexpected cursor $cursor');
    };
    final pending = harness.sync.pullChanges();
    await started.future;
    final joins = List.generate(8, (_) => harness.sync.pullChanges());
    expect(joins.every((future) => identical(future, pending)), isTrue);
    first.complete(_page([harness.change()], 1, hasMore: true));
    expect(await pending, isTrue);
    expect(await Future.wait(joins), everyElement(isTrue));
    expect(harness.cursors, ['0', '1']);
    expect(harness.state.lastPulledChanges, 2);
    expect(harness.state.lastSyncHasMore, isFalse);
    expect(harness.state.syncing, isFalse);
  });

  test('a notification during the final page causes one trailing pull',
      () async {
    final harness = await _Harness.create();
    addTearDown(harness.dispose);
    final response = Completer<http.Response>();
    final started = Completer<void>();
    harness.onPull = (_) async {
      if (harness.cursors.length == 1) {
        started.complete();
        return response.future;
      }
      return _page([harness.change()], 1);
    };
    final pending = harness.sync.pullChanges();
    await started.future;
    final joined = harness.sync.pullChanges();
    response.complete(_page([], 0));
    expect(await pending, isTrue);
    expect(await joined, isTrue);
    expect(harness.cursors, ['0', '0']);
    expect(harness.state.lastSyncCursor, 1);
  });

  for (final failure in [
    'http',
    'apply',
    'skipped',
    'photo',
    'cursor',
    'schema'
  ]) {
    test('$failure failure retains the last committed page for retry',
        () async {
      final applier = _Applier();
      final harness = await _Harness.create(applier: applier);
      addTearDown(harness.dispose);
      var failSecondPage = true;
      harness.onPull = (request) async {
        if (request.url.queryParameters['cursor'] == '0') {
          return _page([harness.change()], 1, hasMore: true);
        }
        if (failSecondPage) {
          if (failure == 'http') return _json({'detail': 'offline'}, 503);
          if (failure == 'apply') applier.fail = true;
          if (failure == 'skipped') applier.skip = true;
          if (failure == 'photo') harness.photoFailure = true;
          if (failure == 'cursor') return _page([], 1, hasMore: true);
          if (failure == 'schema') return _json({'changes': []});
        }
        return _page([harness.change(id: 'second')], 2);
      };
      expect(await harness.sync.pullChanges(), isFalse);
      expect(harness.state.lastSyncCursor, 1);
      expect(harness.state.lastSyncHasMore, isTrue);
      expect(harness.state.syncing, isFalse);
      expect(harness.state.error, isNotNull);
      failSecondPage = false;
      applier.fail = false;
      applier.skip = false;
      harness.photoFailure = false;
      expect(await harness.sync.pullChanges(), isTrue);
      expect(harness.cursors, ['0', '1', '1']);
      expect(harness.state.lastSyncCursor, 2);
      expect(harness.state.error, isNull);
    });
  }

  for (final failure in [false, true]) {
    test('late old-session ${failure ? 'error' : 'page'} is discarded',
        () async {
      final applier = _Applier();
      final harness = await _Harness.create(applier: applier);
      addTearDown(harness.dispose);
      harness.onPull = (_) async => _page([], 8);
      expect(await harness.sync.pullChanges(), isTrue);
      final response = Completer<http.Response>();
      final started = Completer<void>();
      harness.onPull = (request) async {
        if (request.headers['Authorization'] == 'Bearer account-a') {
          started.complete();
          return response.future;
        }
        return _page([], 3);
      };
      final old = harness.sync.pullChanges();
      await started.future;
      await harness.container
          .read(sessionProvider.notifier)
          .setToken('account-b', verifiedUserId: 'test-user');
      expect(harness.state.lastSyncCursor, isNull);
      expect(harness.state.lastSyncAt, isNull);
      expect(harness.state.syncing, isFalse);
      expect(await harness.sync.pullChanges(), isTrue);
      response.complete(failure
          ? _json({'detail': 'old error'}, 401)
          : _page([harness.change()], 999, hasMore: true));
      expect(await old, isFalse);
      expect(harness.cursors, ['0', '8', '0']);
      expect(harness.state.lastSyncCursor, 3);
      expect(harness.state.error, isNull);
      expect(applier.calls, isEmpty);
      expect(harness.photoReads, isEmpty);
    });
  }

  test('logout and relogin with the same token do not revive an old pull',
      () async {
    final harness = await _Harness.create();
    addTearDown(harness.dispose);
    final response = Completer<http.Response>();
    final started = Completer<void>();
    harness.onPull = (_) async {
      started.complete();
      return response.future;
    };
    final old = harness.sync.pullChanges();
    await started.future;
    final session = harness.container.read(sessionProvider.notifier);
    await session.logout();
    await session.setToken('account-a');
    response.complete(_page([harness.change()], 9));
    expect(await old, isFalse);
    expect(harness.state.lastSyncCursor, isNull);
    expect(harness.photoReads, isEmpty);
  });

  test('current pet is resolved after the pull response, not before it',
      () async {
    final harness = await _Harness.create();
    addTearDown(harness.dispose);
    final second = await harness.pets.createPet(const PetDraft(name: 'Second'));
    await harness.container.read(petStateProvider.notifier).loadPets();
    final response = Completer<http.Response>();
    final started = Completer<void>();
    harness.onPull = (_) async {
      started.complete();
      return response.future;
    };
    final pending = harness.sync.pullChanges();
    await started.future;
    harness.container.read(petStateProvider.notifier).setActivePet(second.id);
    harness.photos = [harness.photo(petId: second.id)];
    response.complete(_page([harness.change()], 1));
    expect(await pending, isTrue);
    expect(harness.photoReads, [second.id]);
    expect(harness.container.read(photoStateProvider).petId, second.id);
  });

  for (final entity in ['weight', 'expense', 'event']) {
    for (final action in ['create', 'update', 'delete']) {
      test('$entity $action refreshes attachment photos', () async {
        final harness = await _Harness.create();
        addTearDown(harness.dispose);
        harness.onPull = (_) async => _page([
              {
                'entity_type': entity,
                'entity_id': 'record-1',
                'action': action,
                'data': action == 'delete'
                    ? null
                    : {
                        'images': action == 'update' ? [] : ['/uploads/new.png']
                      },
              }
            ], 1);
        expect(await harness.sync.pullChanges(), isTrue);
        expect(harness.photoReads, [harness.pet.id]);
      });
    }
  }

  test('unrelated changes do not reload the album', () async {
    final harness = await _Harness.create();
    addTearDown(harness.dispose);
    harness.onPull = (_) async => _page([
          {'entity_type': 'pet', 'entity_id': 'pet', 'action': 'update'},
          {
            'entity_type': 'weight',
            'entity_id': 'weight',
            'action': 'create',
            'data': {'weight': 42}
          },
        ], 1);
    expect(await harness.sync.pullChanges(), isTrue);
    expect(harness.photoReads, isEmpty);
  });

  test(
      'bounded drain retains the continuation cursor and reports remaining work',
      () async {
    final harness = await _Harness.create();
    addTearDown(harness.dispose);
    harness.onPull = (request) async => _page([
          {
            'entity_type': 'settings',
            'entity_id': 'settings',
            'action': 'update'
          },
        ], int.parse(request.url.queryParameters['cursor']!) + 1,
            hasMore: true);
    expect(await harness.sync.pullChanges(), isFalse);
    expect(harness.cursors, hasLength(100));
    expect(harness.state.lastSyncCursor, 100);
    expect(harness.state.lastSyncHasMore, isTrue);
    expect(harness.state.error, isNotNull);
    harness.onPull = (_) async => _page([], 100);
    expect(await harness.sync.pullChanges(), isTrue);
    expect(harness.cursors.last, '100');
  });

  for (final fails in [false, true]) {
    test(
        'session switch during apply rejects late ${fails ? 'errors' : 'success'}',
        () async {
      final applier = _Applier()..gate = Completer<void>();
      final harness = await _Harness.create(applier: applier);
      addTearDown(harness.dispose);
      harness.onPull = (_) async => _page([harness.change()], 9);
      final pending = harness.sync.pullChanges();
      await applier.started.future;
      await harness.container
          .read(sessionProvider.notifier)
          .setToken('account-b', verifiedUserId: 'test-user');
      applier.fail = fails;
      applier.gate!.complete();
      expect(await pending, isFalse);
      expect(harness.state.lastSyncCursor, isNull);
      expect(harness.state.error, isNull);
      expect(harness.photoReads, isEmpty);
    });
  }

  test('late photo repository response cannot populate the next session',
      () async {
    final harness = await _Harness.create();
    addTearDown(harness.dispose);
    harness.photoGate = Completer<http.Response>();
    harness.onPull = (_) async => _page([harness.change()], 9);
    final pending = harness.sync.pullChanges();
    await harness.photoStarted.future;
    final oldPhotos = harness.container.read(photoStateProvider.notifier);
    await harness.container
        .read(sessionProvider.notifier)
        .setToken('account-b', verifiedUserId: 'test-user');
    expect(harness.container.read(photoStateProvider.notifier),
        isNot(same(oldPhotos)));
    harness.photoGate!.complete(_json(harness.photos));
    expect(await pending, isFalse);
    expect(harness.container.read(photoStateProvider).photos, isEmpty);
    expect(harness.state.lastSyncCursor, isNull);
    expect(harness.state.error, isNull);
  });

  test('attachment deletion refreshes projections without resurrecting media',
      () async {
    final harness = await _Harness.create(recordProjection: true);
    addTearDown(harness.dispose);
    harness.photos = [];
    final record = await harness.weights.createWeight(
        harness.pet.id,
        const WeightDraft(
            weight: 42, date: '2026-11-03', images: ['/uploads/old.png']));
    final records = harness.container.read(weightStateProvider.notifier);
    await records.loadWeights();
    final photos = harness.container.read(photoStateProvider.notifier);
    await photos.load(harness.pet.id);
    photos.mergeRecordAttachments(
        harness.container.read(recordAttachmentPhotosProvider));
    await photos.load(harness.pet.id, forceRefresh: true);
    expect(harness.container.read(photoStateProvider).photos.single.url,
        '/uploads/old.png');
    await harness.weights.deleteWeight(harness.pet.id, record.id);
    harness.onPull = (_) async => _page([
          {
            'entity_type': 'weight',
            'entity_id': record.id,
            'action': 'delete',
            'data': null
          },
        ], 1);
    expect(await harness.sync.pullChanges(), isTrue);
    expect(harness.container.read(weightStateProvider.notifier), same(records));
    expect(harness.container.read(photoStateProvider.notifier), same(photos));
    expect(harness.container.read(weightStateProvider).records, isEmpty);
    expect(harness.container.read(photoStateProvider).photos, isEmpty);
  });

  test('failed record refresh does not acknowledge attachment changes',
      () async {
    final harness = await _Harness.create(recordProjection: true);
    addTearDown(harness.dispose);
    await harness.container.read(weightStateProvider.notifier).loadWeights();
    harness.weights.failReads = true;
    harness.onPull = (_) async => _page([
          {'entity_type': 'weight', 'entity_id': 'record', 'action': 'delete'},
        ], 1);
    expect(await harness.sync.pullChanges(), isFalse);
    expect(harness.state.lastSyncCursor, isNull);
    expect(harness.state.error, isNotNull);
    harness.weights.failReads = false;
    expect(await harness.sync.pullChanges(), isTrue);
    expect(harness.cursors, ['0', '0']);
  });

  test('old record refresh cannot read or reload the next account providers',
      () async {
    final harness = await _Harness.create(recordProjection: true);
    addTearDown(harness.dispose);
    await harness.container.read(weightStateProvider.notifier).loadWeights();
    final gate = Completer<void>();
    harness.weights.gate = gate;
    harness.onPull = (_) async => _page([
          {'entity_type': 'weight', 'entity_id': 'record', 'action': 'delete'},
        ], 1);
    final pending = harness.sync.pullChanges();
    await harness.weights.started.future;
    await harness.container
        .read(sessionProvider.notifier)
        .setToken('account-b', verifiedUserId: 'test-user');
    gate.complete();
    expect(await pending, isFalse);
    expect(harness.nextWeights.reads, 0);
    expect(harness.photoReads, isEmpty);
    expect(harness.state.lastSyncCursor, isNull);
    expect(harness.state.error, isNull);
  });

  test('pet switch during record refresh retries the uncommitted page',
      () async {
    final harness = await _Harness.create(recordProjection: true);
    addTearDown(harness.dispose);
    final second = await harness.pets.createPet(const PetDraft(name: 'Second'));
    await harness.container.read(petStateProvider.notifier).loadPets();
    await harness.container.read(weightStateProvider.notifier).loadWeights();
    final gate = Completer<void>();
    harness.weights.gate = gate;
    harness.onPull = (_) async => _page([
          {'entity_type': 'weight', 'entity_id': 'record', 'action': 'delete'},
        ], 1);
    final pending = harness.sync.pullChanges();
    await harness.weights.started.future;
    harness.container.read(petStateProvider.notifier).setActivePet(second.id);
    harness.weights.gate = null;
    gate.complete();
    expect(await pending, isTrue);
    expect(harness.cursors, ['0', '0']);
    expect(harness.photoReads, [second.id]);
    expect(harness.container.read(photoStateProvider).petId, second.id);
  });

  testWidgets('startup and transport reconnect catch up without another event',
      (tester) async {
    final harness = await _Harness.create(autoSync: true);
    addTearDown(harness.dispose);
    await tester.pump();
    expect(harness.channels, hasLength(1));
    harness.onPull = (_) async => _page([harness.change()], 1);
    await tester.pump(const Duration(milliseconds: 900));
    expect(harness.cursors, ['0']);
    expect(harness.photoReads, [harness.pet.id]);
    harness.photos = [harness.photo(favorite: true)];
    harness.onPull = (_) async => _page([harness.change()], 2);
    await harness.channels.single.closeFromServer(1006);
    await tester.pump(const Duration(seconds: 1));
    expect(harness.channels, hasLength(2));
    await tester.pump(const Duration(milliseconds: 900));
    expect(harness.cursors, ['0', '1']);
    expect(harness.container.read(photoStateProvider).photos.single.isFavorite,
        isTrue);
    await tester.pump(const Duration(minutes: 2));
    expect(harness.cursors, hasLength(2), reason: 'No polling loop');
    harness.dispose();
  });

  testWidgets('auto-sync off cancels queued and in-flight automatic work',
      (tester) async {
    final harness = await _Harness.create(autoSync: true);
    addTearDown(harness.dispose);
    await tester.pump();
    await harness.sync.setAutoSync(false);
    await tester.pump(const Duration(seconds: 2));
    expect(harness.cursors, isEmpty);
    expect(await harness.sync.pullChanges(automatic: true), isFalse);

    final response = Completer<http.Response>();
    harness.onPull = (_) => response.future;
    await harness.sync.setAutoSync(true);
    final pending = harness.sync.pullChanges(automatic: true);
    await tester.pump();
    await harness.sync.setAutoSync(false);
    response.complete(_page([harness.change()], 10));
    expect(await pending, isFalse);
    expect(harness.state.lastSyncCursor, isNull);
    expect(harness.photoReads, isEmpty);
    await tester.pump(const Duration(minutes: 1));
    expect(harness.cursors, hasLength(1));

    harness.onPull = (_) async => _page([harness.change()], 11);
    expect(await harness.sync.pullChanges(), isTrue,
        reason: 'Manual sync remains available with auto-sync off');
    harness.dispose();
  });

  for (final status in [401, 403]) {
    testWidgets(
        'HTTP $status cancels realtime retries and preserves the session',
        (tester) async {
      final harness = await _Harness.create(autoSync: true);
      addTearDown(harness.dispose);
      await tester.pump();
      expect(harness.channels, hasLength(1));
      final prefs = await SharedPreferences.getInstance();
      final tokenBefore = (await SessionCredentialStore()
              .read(harness.container.read(apiBaseUrlProvider)))
          .token;
      final pendingBefore = prefs.getString('sync.pending_changes.v1');
      await harness.channels.single.closeFromServer(1006);
      harness.onAccount = (_) async => _json({'detail': '账号认证已失效'}, status);
      expect(
          await harness.container.read(cloudAccountProvider.notifier).verify(),
          isFalse);
      await tester.pump();
      expect(harness.state.realtime.status, SyncRealtimeStatus.error);
      expect(harness.state.realtime.error, contains('重新登录'));
      expect(harness.state.autoSync, isTrue);
      expect(harness.container.read(sessionProvider).token, 'account-a');
      await harness.sync.configureRealtime();
      await tester.pump(const Duration(minutes: 2));
      expect(harness.channels, hasLength(1));
      expect(harness.cursors, isEmpty);
      expect(
          (await SessionCredentialStore()
                  .read(harness.container.read(apiBaseUrlProvider)))
              .token,
          tokenBefore);
      expect(prefs.getString('sync.pending_changes.v1'), pendingBefore);
      harness.onAccount = (_) async => _json({'id': 'test-user'});
      await harness.container
          .read(sessionProvider.notifier)
          .setToken('replacement');
      for (var step = 0; step < 10 && harness.channels.length < 2; step++) {
        await tester.pump(const Duration(milliseconds: 10));
      }
      expect(harness.container.read(cloudAccountProvider).isConnected, isTrue);
      expect(harness.channels, hasLength(2));
      expect(harness.channelTokens.last, 'replacement');
      expect(harness.state.realtime.status, SyncRealtimeStatus.connected);
      harness.dispose();
    });
  }

  testWidgets(
      'account rejection cancels an automatic pull before late readback',
      (tester) async {
    final harness = await _Harness.create(autoSync: true);
    addTearDown(harness.dispose);
    await tester.pump();
    final response = Completer<http.Response>();
    harness.onPull = (_) => response.future;
    final pending = harness.sync.pullChanges(automatic: true);
    await tester.pump();
    harness.onAccount = (_) async => _json({'detail': '登录状态已失效'}, 401);
    await harness.container.read(cloudAccountProvider.notifier).verify();
    response.complete(_page([harness.change()], 99));
    expect(await pending, isFalse);
    expect(harness.state.lastSyncCursor, isNull);
    expect(harness.photoReads, isEmpty);
    expect(harness.state.syncing, isFalse);
    harness.dispose();
  });

  testWidgets('hidden handshake denial is checked through HTTP before retrying',
      (tester) async {
    final harness = await _Harness.create(autoSync: true);
    addTearDown(harness.dispose);
    await tester.pump();
    final handshake = Completer<void>();
    harness.nextHandshake = handshake.future;
    harness.onAccount = (_) async => _json({'detail': '登录状态已失效'}, 401);
    await harness.channels.single.closeFromServer(1006);
    await tester.pump(const Duration(seconds: 1));
    handshake.completeError(http.ClientException('handshake rejected'));
    for (var step = 0;
        step < 10 && !harness.state.realtime.isAuthenticationRejected;
        step++) {
      await tester.pump(const Duration(milliseconds: 10));
    }
    expect(harness.state.realtime.isAuthenticationRejected, isTrue);
    expect(harness.state.realtime.authStatusCode, 401);
    expect(harness.state.realtime.authCloseCode, isNull);
    final attempts = harness.channels.length;
    await tester.pump(const Duration(minutes: 2));
    expect(harness.channels, hasLength(attempts));
    harness.dispose();
  });

  testWidgets('switching session cancels queued old-token notifications',
      (tester) async {
    final harness = await _Harness.create(autoSync: true);
    addTearDown(harness.dispose);
    await tester.pump();
    harness.channels.single.receive('{"type":"sync_change"}');
    await tester.pump();
    await harness.container
        .read(sessionProvider.notifier)
        .setToken('account-b');
    await tester.pump(const Duration(milliseconds: 900));
    expect(harness.pullTokens, ['Bearer account-b']);
    expect(harness.channelTokens, ['account-a', 'account-b']);
    await harness.container.read(sessionProvider.notifier).logout();
    await tester.pump(const Duration(minutes: 1));
    expect(harness.pullTokens, hasLength(1));
    expect(harness.state.lastSyncCursor, isNull);
    harness.dispose();
  });

  for (final (enabled, token) in [
    (true, 'account-a'),
    (false, 'account-a'),
    (true, null),
    (true, 'demo-token'),
  ]) {
    testWidgets('HayPetApp owns saved auto_sync=$enabled for $token',
        (tester) async {
      final harness = await _Harness.create(
        autoSync: enabled,
        token: token,
        startSync: false,
        withPet: false,
      );
      addTearDown(harness.dispose);
      expect(harness.container.exists(syncBackupProvider), isFalse);
      await tester.pumpWidget(UncontrolledProviderScope(
        container: harness.container,
        child: const HayPetApp(),
      ));
      await tester.pumpAndSettle();
      expect(harness.container.exists(syncBackupProvider), isTrue);
      expect(find.byType(SyncBackupScreen), findsNothing);
      final shouldConnect = enabled && token == 'account-a';
      expect(harness.channels, hasLength(shouldConnect ? 1 : 0));
      await tester.pump(const Duration(seconds: 1));
      expect(harness.cursors, hasLength(shouldConnect ? 1 : 0));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      harness.dispose();
    });
  }

  testWidgets('realtime refresh keeps the open preview and its filters',
      (tester) async {
    tester.view.physicalSize = const Size(375, 882);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final harness = await _Harness.create(autoSync: true);
    addTearDown(harness.dispose);
    harness.onPull = (_) async => _page([], 0);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: harness.container,
      child: const MaterialApp(
        locale: Locale('zh'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: Scaffold(body: PhotosScreen()),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    final photos = harness.container.read(photoStateProvider.notifier);
    photos.setSearchQuery('photo');
    photos.setSourceFilter(PhotoSourceFilter.manual);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Test photo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Test photo'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('关闭预览'), findsOneWidget);
    expect(find.byTooltip('收藏').hitTestable(), findsOneWidget);
    harness.photos = [harness.photo(favorite: true)];
    harness.onPull = (_) async => _page([harness.change()], 1);
    harness.channels.single.receive('{"type":"sync_change"}');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pumpAndSettle();
    expect(find.byTooltip('关闭预览'), findsOneWidget);
    expect(find.byTooltip('取消收藏').hitTestable(), findsOneWidget);
    expect(harness.container.read(photoStateProvider.notifier), same(photos));
    expect(harness.container.read(photoStateProvider).searchQuery, 'photo');
    expect(harness.container.read(photoStateProvider).sourceFilter,
        PhotoSourceFilter.manual);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    harness.dispose();
  });
}

class _Applier extends SyncPullApplier {
  bool fail = false;
  bool skip = false;
  final calls = <List<dynamic>>[];
  final started = Completer<void>();
  Completer<void>? gate;

  @override
  Future<SyncApplySummary> applyChanges(List<dynamic> changes) async {
    calls.add(changes);
    if (!started.isCompleted) started.complete();
    await gate?.future;
    if (fail) throw StateError('apply failed');
    return SyncApplySummary(
      applied: skip ? 0 : changes.length,
      skipped: skip ? changes.length : 0,
    );
  }
}

class _Weights extends InMemoryWeightRepository {
  bool failReads = false;
  int reads = 0;
  final started = Completer<void>();
  Completer<void>? gate;

  @override
  Future<List<WeightRecord>> listWeights(String petId) async {
    reads++;
    if (gate != null) {
      if (!started.isCompleted) started.complete();
      await gate!.future;
    }
    if (failReads) throw StateError('record source unavailable');
    return super.listWeights(petId);
  }
}

class _Pets extends InMemoryPetRepository {
  bool failReads = false;
  Completer<void>? gate, started;

  @override
  Future<List<Pet>> listPets() async {
    if (started?.isCompleted == false) started!.complete();
    await gate?.future;
    if (failReads) throw StateError('catalog unavailable');
    return super.listPets();
  }
}

class _Harness {
  final pets = _Pets();
  final weights = _Weights();
  final nextWeights = _Weights();
  late final Pet pet;
  late final ProviderContainer container;
  final channels = <FakeWebSocketChannel>[];
  Future<void>? nextHandshake;
  final channelTokens = <String?>[];
  final cursors = <String?>[];
  final pullTokens = <String?>[];
  final photoReads = <String>[];
  List<Map<String, dynamic>> photos = [];
  bool photoFailure = false;
  final photoStarted = Completer<void>();
  Completer<http.Response>? photoGate;
  Future<http.Response> Function(http.Request)? onPull;
  Future<http.Response> Function(http.Request)? onAccount;
  Future<http.Response> Function(http.Request)? onEvidence;
  Future<http.Response> Function(http.Request)? onSettings;
  final missingPhotoOwners = <String>{};

  SyncBackupNotifier get sync => container.read(syncBackupProvider.notifier);
  SyncBackupState get state => container.read(syncBackupProvider);

  static Future<_Harness> create({
    bool autoSync = false,
    String? token = 'account-a',
    SyncPullApplier? applier,
    bool startSync = true,
    bool withPet = true,
    bool recordProjection = false,
    AppDatabase? database,
    bool nativePets = false,
  }) async {
    SharedPreferences.setMockInitialValues({
      'auto_sync': autoSync,
      'current_device_id': 'test-device',
      if (token != null) 'access_token': token,
    });
    final harness = _Harness();
    if (withPet) {
      harness.pet = await harness.pets.createPet(const PetDraft(name: 'Test'));
      harness.photos = [harness.photo()];
    }
    harness.container = ProviderContainer(overrides: [
      // API/UI harnesses use Web preference storage; cases supplying a native
      // database keep the production Drift-backed queue provider.
      if (database == null)
        syncChangeStoreProvider.overrideWith((ref) =>
            SyncChangeStore.scoped(ref.watch(accountStorageScopeProvider))),
      if (database == null)
        accountSettingsStoreProvider.overrideWith((ref) =>
            AccountSettingsStore(ref.watch(accountStorageScopeProvider))),
      if (database != null) databaseProvider.overrideWithValue(database),
      if (nativePets)
        petRepositoryProvider.overrideWith((ref) => SyncingPetRepository(
              local: DriftPetRepository(database!),
              remote: ApiPetRepository(ref.watch(accountApiClientProvider)),
              changeStore: ref.watch(syncChangeStoreProvider),
              hasRemoteSession: () async => true,
            ))
      else
        petRepositoryProvider.overrideWithValue(harness.pets),
      weightRepositoryProvider.overrideWith((ref) =>
          ref.watch(sessionProvider).token == 'account-b'
              ? harness.nextWeights
              : harness.weights),
      expenseRepositoryProvider.overrideWithValue(InMemoryExpenseRepository()),
      eventRepositoryProvider.overrideWithValue(InMemoryEventRepository()),
      userTagRepositoryProvider.overrideWithValue(InMemoryUserTagRepository()),
      if (!recordProjection) unifiedRecordsProvider.overrideWithValue(const []),
      photoRepositoryProvider.overrideWith(
          (ref) => ApiPhotoRepository(ref.watch(accountApiClientProvider))),
      accountApiClientProvider.overrideWith((ref) {
        final token = ref.watch(sessionProvider.select((state) => state.token));
        return ApiClient(
          tokenProvider: () async => token,
          httpClient: MockClient(harness.handle),
        );
      }),
      if (applier != null || database == null)
        syncPullApplierProvider.overrideWithValue(applier ?? _Applier()),
      syncRealtimeChannelFactoryProvider.overrideWithValue((uri) {
        harness.channelTokens.add(uri.queryParameters['token']);
        final channel = FakeWebSocketChannel(ready: harness.nextHandshake);
        harness.nextHandshake = null;
        harness.channels.add(channel);
        return channel;
      }),
    ]);
    await harness.container.read(sessionProvider.notifier).load();
    if (token != null && sessionModeForToken(token) == SessionMode.real) {
      await harness.container
          .read(sessionProvider.notifier)
          .setToken(token, verifiedUserId: 'test-user');
    }
    await harness.container.read(petStateProvider.notifier).loadPets();
    if (startSync) {
      final loaded = Completer<void>();
      final subscription =
          harness.container.listen(syncBackupProvider, (_, state) {
        if (!state.loading && !loaded.isCompleted) loaded.complete();
      }, fireImmediately: true);
      await loaded.future;
      subscription.close();
    }
    return harness;
  }

  Future<http.Response> handle(http.Request request) async {
    if (request.url.path.endsWith('/settings') && request.method == 'GET') {
      return await onSettings?.call(request) ??
          _json({
            'protocol_version': 2,
            'settings': settingsPatch(settingsDefaults),
            'field_versions': <String, dynamic>{},
          });
    }
    if (request.url.path.endsWith('/devices') && request.method == 'POST') {
      return _json({'device_id': 'scoped-test-device'});
    }
    if (request.url.path.endsWith('/sync/pull')) {
      cursors.add(request.url.queryParameters['cursor']);
      pullTokens.add(request.headers['Authorization']);
      return await onPull?.call(request) ?? _page([], 0);
    }
    if (request.url.path.endsWith('/sync/pet-deletions')) {
      return await onEvidence?.call(request) ?? _json({'deletions': []});
    }
    if (request.url.path.endsWith('/pets') && request.method == 'GET') {
      return _json((await pets.listPets())
          .map((pet) => {
                ...pet.toJson(),
                'created_at': pet.createdAt.toUtc().toIso8601String(),
                'updated_at': pet.updatedAt.toUtc().toIso8601String(),
              })
          .toList());
    }
    if (request.url.path.endsWith('/photos')) {
      final petId = request.url.pathSegments.reversed.skip(1).first;
      photoReads.add(petId);
      if (missingPhotoOwners.contains(petId)) {
        return _json({'detail': 'Pet not found'}, 404);
      }
      if (!photoStarted.isCompleted) photoStarted.complete();
      if (photoGate != null) return photoGate!.future;
      if (photoFailure) return _json({'detail': 'offline'}, 503);
      return _json(photos.where((photo) => photo['pet_id'] == petId).toList());
    }
    if (request.url.path.endsWith('/auth/me')) {
      return await onAccount?.call(request) ?? _json({'id': 'test-user'});
    }
    fail('Unexpected request ${request.method} ${request.url.path}');
  }

  Map<String, dynamic> photo({bool favorite = false, String? petId}) => {
        'id': 'photo-1',
        'pet_id': petId ?? pet.id,
        'name': 'Test photo',
        'url':
            'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAADIAAAAyCAYAAAAeP4ixAAAASElEQVR42u3PMQ0AMAgAsGFjL/4tYQU08JLWQSN/9TsgREREREREREREREREREREREREREREREREREREREREREREREREREQ2BgNuaUcSjuqqAAAAAElFTkSuQmCC',
        'created_at': '2026-11-03T00:00:00Z',
        'is_favorite': favorite,
        'tags': ['private-tag'],
      };

  Map<String, dynamic> change({String id = 'photo-1'}) => {
        'entity_type': 'photo',
        'entity_id': id,
        'action': 'update',
        'data': {...photos.first, 'id': id},
      };

  bool _disposed = false;

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    container.dispose();
  }
}

http.Response _page(List<dynamic> changes, int cursor,
        {bool hasMore = false}) =>
    _json({'changes': changes, 'cursor': cursor, 'has_more': hasMore});

http.Response _json(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status,
        headers: {'content-type': 'application/json; charset=utf-8'});
