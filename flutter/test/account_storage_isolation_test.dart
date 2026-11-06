import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/models/pet.dart';
import 'package:haypet_mobile/models/sync_change.dart';
import 'package:haypet_mobile/providers/account_storage_providers.dart';
import 'package:haypet_mobile/providers/database_providers.dart';
import 'package:haypet_mobile/providers/native_media_providers.dart';
import 'package:haypet_mobile/providers/session_providers.dart';
import 'package:haypet_mobile/repositories/drift_pet_repository.dart';
import 'package:haypet_mobile/services/account_identity_store.dart';
import 'package:haypet_mobile/services/account_storage_scope.dart';
import 'package:haypet_mobile/services/sync_change_store.dart';
import 'package:haypet_mobile/services/drift_sync_change_store.dart';
import 'package:haypet_mobile/services/media_access_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

const backend = 'https://example.test/api/v1';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('namespace is stable by backend/user, separate from visitor and tokens',
      () {
    final a = _scope('a');
    expect(_scope('a').namespace, a.namespace);
    expect(
        AccountStorageScope.account(backendUrl: '$backend/', userId: 'a')
            .namespace,
        a.namespace);
    expect(_scope('b').namespace, isNot(a.namespace));
    expect(
        AccountStorageScope.account(backendUrl: '$backend/other', userId: 'a')
            .namespace,
        isNot(a.namespace));
    expect(AccountStorageScope.visitor(backendUrl: backend).namespace,
        isNot(a.namespace));
    expect(_scope('../private/secret').databaseFileName,
        matches(RegExp(r'^haypet_mobile\.[a-f0-9]{64}\.sqlite$')));
  });

  test(
      'A/B/visitor queues survive relogin without consuming ambiguous legacy data',
      () async {
    const legacy = SyncChangeStore();
    await legacy.enqueue(_change('legacy'));
    final a = SyncChangeStore.scoped(_scope('a'));
    final b = SyncChangeStore.scoped(_scope('b'));
    final visitor = SyncChangeStore.scoped(
        AccountStorageScope.visitor(backendUrl: backend));
    expect(await a.listPending(), isEmpty);
    await a.enqueue(_change('a'));
    await b.enqueue(_change('b'));
    await visitor.enqueue(_change('visitor'));
    expect(
        (await SyncChangeStore.scoped(_scope('a')).listPending())
            .single
            .entityId,
        'a');
    await a.clear();
    expect((await b.listPending()).single.entityId, 'b');
    expect((await visitor.listPending()).single.entityId, 'visitor');
    expect((await legacy.listPending()).single.entityId, 'legacy');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('sync.pending_count'), 1);
    expect(prefs.getInt(_scope('b').preferenceKey('pending_count')), 1);
  });

  test(
      'push reconciliation never acknowledges an identical ID in another account',
      () async {
    final a = SyncChangeStore.scoped(_scope('a'));
    final b = SyncChangeStore.scoped(_scope('b'));
    final same = _change('same');
    await a.enqueue(same);
    await b.enqueue(same);
    await a
        .reconcilePush(submitted: [same], acknowledgedLocalIds: {same.localId});
    expect(await a.listPending(), isEmpty);
    expect((await b.listPending()).single.toJson(), same.toJson());
  });

  test(
      'actual database files isolate A/B/visitor and leave the old file byte-identical',
      () async {
    final dir =
        await Directory.systemTemp.createTemp('haypet-account-storage-');
    addTearDown(() => dir.delete(recursive: true));
    final oldFile = File('${dir.path}/haypet_mobile.sqlite');
    final legacy = AppDatabase(NativeDatabase(oldFile));
    await DriftPetRepository(legacy).createPet(const PetDraft(name: 'legacy'));
    await legacy.close();
    final oldBytes = await oldFile.readAsBytes();
    for (final scope in [
      _scope('a'),
      _scope('b'),
      AccountStorageScope.visitor(backendUrl: backend)
    ]) {
      final db = AppDatabase.open(scope: scope, directory: dir);
      final repo = DriftPetRepository(db);
      expect(await repo.listPets(), isEmpty);
      await repo.createPet(PetDraft(name: scope.userId ?? 'visitor'));
      await db.close();
    }
    for (final user in ['a', 'b', 'a']) {
      final db = AppDatabase.open(scope: _scope(user), directory: dir);
      expect((await DriftPetRepository(db).listPets()).single.name, user);
      await db.close();
    }
    expect(await oldFile.readAsBytes(), oldBytes);
  });

  test('unverified identity cannot open a database or read/write a queue',
      () async {
    final scope = AccountStorageScope.unverified(backendUrl: backend);
    final dir =
        await Directory.systemTemp.createTemp('haypet-unverified-storage-');
    addTearDown(() => dir.delete(recursive: true));
    final db = AppDatabase.open(scope: scope, directory: dir);
    await expectLater(DriftPetRepository(db).listPets(), throwsStateError);
    await db.close();
    final store = SyncChangeStore.scoped(scope);
    await expectLater(store.listPending(), throwsStateError);
    await expectLater(store.enqueue(_change('blocked')), throwsStateError);
    expect(await dir.list().toList(), isEmpty);
  });

  test(
      'production providers retain A data through B, visitor and token renewal',
      () async {
    final dir = await Directory.systemTemp.createTemp('haypet-provider-scope-');
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'getApplicationDocumentsDirectory');
      return dir.path;
    });
    addTearDown(() async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
      await dir.delete(recursive: true);
    });
    final container = _container();
    final session = container.read(sessionProvider.notifier);
    await session.setToken('a-token', verifiedUserId: 'a');
    final aDb = container.read(databaseProvider);
    final aStore = container.read(syncChangeStoreProvider);
    expect(
        aStore,
        isA<DriftSyncChangeStore>()
            .having((store) => store.database, 'database', same(aDb)));
    final pet =
        await DriftPetRepository(aDb).createPet(const PetDraft(name: 'A'));
    await aStore.enqueue(_change('a'));
    final aMedia = container.read(nativeMediaStoreProvider);
    const bytes = [1, 2, 3];
    final staged =
        await aMedia.stage(pet.id, filename: 'local.png', bytes: bytes);
    final source = staged['url'] as String;
    final beforeRenewal = (await aStore.listPending()).single.toJson();

    await session.setToken('a-renewed', verifiedUserId: 'a');
    expect(container.read(databaseProvider), same(aDb));
    final renewedStore = container.read(syncChangeStoreProvider);
    expect(renewedStore, isNot(same(aStore)));
    expect(
        renewedStore,
        isA<DriftSyncChangeStore>()
            .having((store) => store.database, 'database', same(aDb)));
    expect((await renewedStore.listPending()).single.toJson(), beforeRenewal);
    await expectLater(
        aMedia.readLocalBytes(source),
        throwsA(isA<MediaAccessException>().having((error) => error.kind,
            'failure', MediaAccessFailure.staleSession)));
    expect(
        await container.read(nativeMediaStoreProvider).readLocalBytes(source),
        bytes);
    expect((await DriftPetRepository(aDb).getPet(pet.id))?.name, 'A');

    await session.setToken('b-token', verifiedUserId: 'b');
    final bDb = container.read(databaseProvider);
    expect(bDb, isNot(same(aDb)));
    expect(await DriftPetRepository(bDb).listPets(), isEmpty);
    expect(
        await container.read(syncChangeStoreProvider).listPending(), isEmpty);
    await expectLater(
        container.read(nativeMediaStoreProvider).readLocalBytes(source),
        throwsA(isA<MediaAccessException>()));
    await DriftPetRepository(bDb).createPet(const PetDraft(name: 'B'));
    await container.read(syncChangeStoreProvider).enqueue(_change('b'));

    await session.logout();
    final visitorDb = container.read(databaseProvider);
    expect(await DriftPetRepository(visitorDb).listPets(), isEmpty);
    await DriftPetRepository(visitorDb)
        .createPet(const PetDraft(name: 'Visitor'));
    expect(
        await container.read(syncChangeStoreProvider).listPending(), isEmpty);

    await session.setToken('a-renewed');
    final reopenedA = container.read(databaseProvider);
    expect((await DriftPetRepository(reopenedA).listPets()).single.id, pet.id);
    expect(
        await container.read(nativeMediaStoreProvider).readLocalBytes(source),
        bytes);
    expect(
        (await container.read(syncChangeStoreProvider).listPending())
            .single
            .entityId,
        'a');
    await reopenedA.close();
    container.dispose();
    await Future<void>.delayed(Duration.zero);

    final restart = _container();
    await restart.read(sessionProvider.notifier).load();
    expect(restart.read(accountStorageScopeProvider).userId, 'a');
    final restored = restart.read(databaseProvider);
    expect(await restart.read(nativeMediaStoreProvider).readLocalBytes(source),
        bytes);
    expect((await DriftPetRepository(restored).listPets()).single.id, pet.id);
    expect(
        (await restart.read(syncChangeStoreProvider).listPending())
            .single
            .entityId,
        'a');
    await restored.close();
    restart.dispose();
    await Future<void>.delayed(Duration.zero);
    expect(await File('${dir.path}/haypet_mobile.sqlite').exists(), isFalse);
    expect((await dir.list().toList()).whereType<File>(), hasLength(3));
  });

  test('unverified provider queries fail but transition and disposal are safe',
      () async {
    final container = _container();
    final session = container.read(sessionProvider.notifier);
    await session.setToken('unverified');
    final lockedDb = container.read(databaseProvider);
    for (var attempt = 0; attempt < 2; attempt++) {
      await expectLater(
          DriftPetRepository(lockedDb).listPets(), throwsStateError);
    }
    await session.setToken('verified', verifiedUserId: 'a');
    expect(container.read(databaseProvider), isNot(same(lockedDb)));
    await lockedDb.close();
    container.dispose();
    await Future<void>.delayed(Duration.zero);
  });

  test(
      'verified token binding restores owner offline but never guesses from JWT claims',
      () async {
    final dir = await Directory.systemTemp.createTemp('haypet-token-storage-');
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async => dir.path);
    addTearDown(() async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
      await dir.delete(recursive: true);
    });
    final container = _container();
    addTearDown(container.dispose);
    final session = container.read(sessionProvider.notifier);
    await session.setToken('a-token', verifiedUserId: 'a');
    final first = container.read(accountStorageScopeProvider);
    await container.read(syncChangeStoreProvider).enqueue(_change('owned-a'));
    await session.setToken('b-token', verifiedUserId: 'b');
    expect(
        await container.read(syncChangeStoreProvider).listPending(), isEmpty);
    await session.setToken('renewed-a-token', verifiedUserId: 'a');
    expect(
        container.read(accountStorageScopeProvider).namespace, first.namespace);
    expect(
        (await container.read(syncChangeStoreProvider).listPending())
            .single
            .entityId,
        'owned-a');
    await session.load();
    expect(container.read(accountStorageScopeProvider).userId, 'a');
    await session.logout();
    expect(container.read(accountStorageScopeProvider).isAccount, isFalse);
    expect(
        await container.read(syncChangeStoreProvider).listPending(), isEmpty);
    await session.setToken('eyJhbGciOiJub25lIn0.eyJzdWIiOiJhIn0.');
    expect(container.read(accountStorageScopeProvider).isUsable, isFalse);
  });

  test('token bindings cannot follow the same token to a different backend',
      () async {
    const identities = AccountIdentityStore();
    await identities.remember(backendUrl: backend, token: 'token', userId: 'a');
    expect(await identities.lookup(backendUrl: backend, token: 'token'), 'a');
    expect(
        await identities.lookup(
            backendUrl: 'https://other.test/api/v1', token: 'token'),
        isNull);
    expect(await identities.lookup(backendUrl: backend, token: 'different'),
        isNull);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys().any((key) => key.contains('token')), isFalse);
  });

  test('late auth/me identity cannot attach itself to a replacement session',
      () async {
    final container = _container();
    addTearDown(container.dispose);
    final notifier = container.read(sessionProvider.notifier);
    await notifier.setToken('a');
    final a = container.read(sessionProvider);
    await notifier.setToken('b', verifiedUserId: 'b');
    expect(
        await notifier.bindVerifiedAccount('a',
            expectedSession: a, backendUrl: backend),
        isFalse);
    expect(container.read(accountStorageScopeProvider).userId, 'b');
  });
}

ProviderContainer _container() => ProviderContainer(overrides: [
      apiBaseUrlProvider.overrideWithValue(backend),
    ]);

AccountStorageScope _scope(String user) =>
    AccountStorageScope.account(backendUrl: backend, userId: user);

PendingSyncChange _change(String id) => PendingSyncChange(
      localId: id,
      entityType: 'event',
      entityId: id,
      action: 'create',
      updatedAt: DateTime.utc(2026, 11, 5),
      data: {'description': id},
    );
