import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/models/photo.dart';
import 'package:haypet_mobile/models/saved_record_creation.dart';
import 'package:haypet_mobile/models/sync_change.dart';
import 'package:haypet_mobile/repositories/api_photo_repository.dart';
import 'package:haypet_mobile/repositories/drift_photo_repository.dart';
import 'package:haypet_mobile/repositories/record_sync_coordinator.dart';
import 'package:haypet_mobile/repositories/syncing_photo_repository.dart';
import 'package:haypet_mobile/services/account_storage_scope.dart';
import 'package:haypet_mobile/services/drift_sync_change_store.dart';
import 'package:haypet_mobile/services/sync_change_builder.dart';
import 'package:haypet_mobile/services/sync_change_store.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('listPhotos', () {
    late _Harness h;
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      h = _Harness();
      await h.store.listPending();
    });
    tearDown(() => h.close());

    for (final newerFirst in [true, false]) {
      test('concurrent reads retain newer snapshot, newer first=$newerFirst',
          () async {
        await h.seed();
        final first = h.holdRead();
        final older = h.list();
        await first.started.future;
        h.recreateRepository();
        final second = h.holdRead();
        final newer = h.list();
        await second.started.future;
        if (newerFirst) {
          second.response.complete(_response([_photo(name: 'Newest')]));
          await newer;
          first.response.complete(_response([_photo(name: 'Older')]));
          await older;
        } else {
          first.response.complete(_response([_photo(name: 'Older')]));
          await older;
          second.response.complete(_response([_photo(name: 'Newest')]));
          await newer;
        }
        expect((await h.local.listPhotos(_petId)).single.name, 'Newest');
        expect(await h.store.listPending(), isEmpty);
      });
    }

    for (final action in ['update', 'delete']) {
      test('reconnected pending create can $action before first push',
          () async {
        await h.mutate('create');
        final requests = h.requests;
        h.reply = (_) async => http.Response('{"detail":"Not found"}', 404);
        await h.mutate(action, photo: _photo(name: 'Pending edit'));
        expect(h.requests, requests);
        final pending = (await h.store.listPending()).single;
        expect(pending.entityId, _photoId);
        expect(pending.action, action);
        final local = await h.local.listPhotos(_petId);
        expect(local.map((photo) => photo.name),
            action == 'delete' ? isEmpty : ['Pending edit']);
      });
    }

    for (final action in ['create', 'update', 'delete']) {
      for (final omitted in [true, false]) {
        test('preserves pending $action, remote omitted=$omitted', () async {
          if (action != 'create') await h.seed();
          await h.mutate(action);
          final before = await h.rows();
          final pending = await h.store.listPending();
          final requests = h.requests;
          h.reply =
              (_) async => _response(omitted ? [] : [_photo(name: 'Old')]);

          final result = await h.list();

          expect(result.map((photo) => photo.name),
              action == 'delete' ? isEmpty : ['Edited']);
          expect(await h.rows(), before);
          expect((await h.store.listPending()).map((item) => item.toJson()),
              pending.map((item) => item.toJson()));
          expect(h.requests, requests + 1);
        });
      }

      for (final acknowledge in [true, false]) {
        test('in-flight read preserves $action, ack=$acknowledge', () async {
          if (action != 'create') await h.seed();
          final held = h.holdRead();
          final reading = h.list();
          await held.started.future;
          h.recreateRepository();
          await h.mutate(action);
          final before = await h.rows();
          if (acknowledge) await h.acknowledge();
          held.response.complete(
              _response(action == 'create' ? [] : [_photo(name: 'Old')]));

          expect((await reading).map((photo) => photo.name),
              action == 'delete' ? isEmpty : ['Edited']);
          expect(await h.rows(), before);
          expect(await h.store.countPending(), acknowledge ? 0 : 1);
        });
      }

      test('in-flight read preserves confirmed $action without re-enqueue',
          () async {
        if (action != 'create') await h.seed();
        final held = h.holdRead(remoteWrites: true);
        final reading = h.list();
        await held.started.future;
        h.recreateRepository();
        await h.mutate(action, confirmed: true);
        final before = await h.rows();
        held.response.complete(
            _response(action == 'create' ? [] : [_photo(name: 'Old')]));

        expect(
            (await reading).map((photo) => photo.name),
            action == 'delete'
                ? isEmpty
                : [action == 'create' ? 'Edited' : 'Remote write']);
        expect(await h.rows(), before);
        expect(await h.store.listPending(), isEmpty);
      });

      for (final failure in ['write', 'commit']) {
        test('failed $action $failure does not advance read revision',
            () async {
          if (action != 'create') await h.seed();
          final before = await h.rows();
          final held = h.holdRead(remoteWrites: true);
          final reading = h.list();
          await held.started.future;
          if (failure == 'write') {
            h.hooks.failNext = true;
          } else {
            h.hooks.afterWrite = () => h.interceptor.failNext = true;
          }
          await expectLater(
              h.mutate(action, confirmed: true), throwsStateError);
          expect(await h.rows(), before);
          expect(h.requests, action == 'create' ? 1 : 2);
          expect(h.hooks.writes, 1);
          h.hooks.afterWrite = null;
          expect(await h.store.listPending(), isEmpty);
          held.response.complete(_response([_photo(name: 'Accepted')]));

          expect((await reading).single.name, 'Accepted');
          expect((await h.local.listPhotos(_petId)).single.name, 'Accepted');
          expect(await h.store.listPending(), isEmpty);
        });
      }
    }

    test('create then delete and ack cannot resurrect an absent ID', () async {
      final held = h.holdRead();
      final reading = h.list();
      await held.started.future;
      await h.mutate('create');
      h.recreateRepository();
      await h.mutate('delete');
      await h.acknowledge();
      held.response.complete(_response([_photo(name: 'Resurrected')]));

      expect(await reading, isEmpty);
      expect(await h.local.getPhoto(_petId, _photoId), isNull);
    });

    test('committed same-value edit and ack still invalidates old read',
        () async {
      await h.seed();
      final before = await h.rows();
      final held = h.holdRead();
      final reading = h.list();
      await held.started.future;
      await h.mutate('update', photo: _photo());
      expect(await h.rows(), before);
      await h.acknowledge();
      held.response.complete(_response([_photo(name: 'Old')]));

      expect((await reading).single.name, 'Local');
      expect(await h.rows(), before);
    });

    for (final fields in <Map<String, dynamic>>[
      {'name': 'Changed'},
      {'tags': <String>[], 'is_favorite': false},
      {
        'metadata': {
          'camera': 'Changed',
          'nested': {'rating': 5}
        }
      },
      {'url': '/uploads/new.mp4', 'type': 'video', 'duration_seconds': 20},
      {'record_id': null, 'record_type': null, 'category': null},
      {'created_at': '2026-11-05T00:00:01Z'},
    ]) {
      test('fingerprint protects external ${fields.keys.join(',')} edit',
          () async {
        await h.seed();
        final held = h.holdRead();
        final reading = h.list();
        await held.started.future;
        final changed = PetPhoto.fromJson({..._data(_photo()), ...fields});
        await guardRecordCache(h.db, () => h.local.upsertPhoto(changed));
        final before = await h.rows();
        held.response.complete(_response([_photo(name: 'Old')]));

        expect(_data((await reading).single), _data(changed));
        expect(await h.rows(), before);
      });
    }

    test('clean missing response removes only the requested pet cache',
        () async {
      await h.seed();
      await h.seed(photo: _photo(id: 'other', petId: 'other-pet'));
      h.reply = (_) async => _response([]);

      expect(await h.list(), isEmpty);
      expect(await h.local.listPhotos(_petId), isEmpty);
      expect((await h.local.listPhotos('other-pet')).single.id, 'other');
    });

    test('pending delete hides a retained cache row', () async {
      await h.seed();
      await h.store.enqueue(photoSyncChange(photo: _photo(), action: 'delete'));
      final before = await h.rows();
      h.reply = (_) async => _response([_photo(name: 'Old')]);

      expect(await h.list(), isEmpty);
      expect(await h.rows(), before);
      h.available = false;
      expect(await h.list(), isEmpty);
    });

    test('another entity or account queue does not suppress clean data',
        () async {
      await h.seed();
      final change = photoSyncChange(photo: _photo(), action: 'delete');
      await h.store.enqueue(PendingSyncChange(
        localId: 'other-entity',
        entityType: 'event',
        entityId: _photoId,
        action: 'delete',
        updatedAt: change.updatedAt,
      ));
      final other = SyncChangeStore.scoped(AccountStorageScope.account(
          backendUrl: _backend, userId: 'other-account'));
      await other.enqueue(change);
      await const SyncChangeStore().enqueue(change);
      h.reply = (_) async => _response([_photo(name: 'Fresh')]);

      expect((await h.list()).single.name, 'Fresh');
      expect(await other.countPending(), 1);
      expect(await const SyncChangeStore().countPending(), 1);
    });

    for (final error in <Object>[
      http.ClientException('offline'),
      const SocketException('offline'),
      TimeoutException('offline'),
    ]) {
      test('${error.runtimeType} returns current pending-safe cache', () async {
        await h.seed();
        final held = h.holdRead();
        final reading = h.list();
        await held.started.future;
        await h.mutate('update');
        held.response.completeError(error);

        expect((await reading).single.name, 'Edited');
        expect(await h.store.countPending(), 1);
      });
    }

    for (final error in <Object>[
      ApiException(statusCode: 403, message: 'forbidden'),
      const FormatException('bad data'),
      StateError('unexpected failure'),
    ]) {
      test('${error.runtimeType} is not an offline read', () async {
        await h.seed();
        final before = await h.rows();
        h.reply = (_) async => throw error;
        await expectLater(h.list(), throwsA(same(error)));
        expect(await h.rows(), before);
      });
    }

    test('invalid ownership rejects the full merge before writes', () async {
      await h.seed();
      final before = await h.rows();
      h.reply = (_) async => _response([
            _photo(name: 'Accepted first'),
            _photo(id: 'wrong', petId: 'other-pet'),
          ]);
      await expectLater(h.list(), throwsFormatException);
      expect(h.hooks.writes, 0);
      expect(await h.rows(), before);
    });

    for (final failure in [false, true]) {
      test('stale remote ${failure ? 'failure' : 'success'} is rejected',
          () async {
        await h.seed();
        final before = await h.rows();
        final held = h.holdRead();
        final rejected = expectLater(h.list(), _staleSession);
        await held.started.future;
        h.active = false;
        if (failure) {
          held.response.completeError(http.ClientException('old session'));
        } else {
          held.response.complete(_response([_photo(name: 'Old session')]));
        }
        await rejected;
        expect(h.hooks.writes, 0);
        expect(await h.rows(), before);
      });
    }

    test('cache merge is atomic and does not mark a failed read as committed',
        () async {
      await h.seed();
      final before = await h.rows();
      final held = h.holdRead();
      final older = h.list();
      await held.started.future;
      h.reply = (_) async => _response([
            _photo(name: 'First'),
            _photo(id: 'second', name: 'Second'),
          ]);
      h.hooks.failOnWrite = 2;
      await expectLater(h.list(), throwsStateError);
      expect(await h.rows(), before);
      held.response.complete(_response([_photo(name: 'After rollback')]));

      expect((await older).single.name, 'After rollback');
      expect((await h.local.listPhotos(_petId)).single.name, 'After rollback');
    });
  });

  for (final action in ['create', 'update', 'delete']) {
    test('list keeps initial pending $action after acknowledgement', () async {
      SharedPreferences.setMockInitialValues({});
      final h = _Harness();
      addTearDown(h.close);
      if (action != 'create') await h.seed();
      await h.mutate(action);
      final before = await h.rows();
      final held = h.holdRead();
      final listing = h.repository.listPhotos(_petId);
      await held.started.future;
      await h.acknowledge();
      held.response.complete(_response([_photo(name: 'Old')]));

      expect((await listing).map((photo) => photo.name),
          action == 'delete' ? isEmpty : ['Edited']);
      expect(await h.rows(), before);
    });
  }
}

const _petId = 'pet-1';
const _photoId = 'photo-1';
const _backend = 'http://test.local/api/v1';
final _staleSession = throwsA(isA<StateError>()
    .having((error) => error.message, 'message', contains('Session changed')));

PetPhoto _photo({
  String id = _photoId,
  String petId = _petId,
  String name = 'Local',
}) =>
    PetPhoto(
      id: id,
      petId: petId,
      name: name,
      url: '/uploads/photo.jpg',
      recordId: 'record-1',
      recordType: 'event',
      category: 'daily',
      tags: const ['tag-a', 'tag-b'],
      mimeType: 'image/jpeg',
      sizeBytes: 300,
      storageKey: 'photos/photo.jpg',
      metadata: const {'camera': 'test'},
      isFavorite: true,
      takenAt: '2026-11-04T12:00:00Z',
      createdAt: DateTime.utc(2026, 11, 5),
    );

Map<String, dynamic> _data(PetPhoto photo) =>
    photoSyncChange(photo: photo, action: 'create').data!;

http.Response _response(List<PetPhoto> photos) =>
    http.Response(jsonEncode(photos.map(_data).toList()), 200);

class _Harness {
  _Harness() {
    db = AppDatabase(NativeDatabase.memory().interceptWith(interceptor));
    local = DriftPhotoRepository(db);
    transport = MockClient((request) {
      requests++;
      return reply(request);
    });
    api = ApiClient(
      baseUrl: _backend,
      httpClient: transport,
      tokenProvider: () async => 'test-account',
    );
    recreateRepository();
  }

  late final store = DriftSyncChangeStore(db,
      scope: AccountStorageScope.account(
          backendUrl: _backend, userId: 'test-account'));
  final hooks = _WriteHooks();
  final interceptor = _CommitInterceptor();
  late final AppDatabase db;
  late final DriftPhotoRepository local;
  late final MockClient transport;
  late final ApiClient api;
  late SyncingPhotoRepository repository;
  Future<http.Response> Function(http.Request) reply =
      (_) async => throw http.ClientException('controlled outage');
  bool active = true;
  bool available = true;
  int requests = 0;

  void recreateRepository() {
    repository = SyncingPhotoRepository(
      local: _PhotoCache(db, hooks),
      database: db,
      remote: ApiPhotoRepository(api),
      hasRemoteSession: () async => available,
      isCurrentSession: () => active,
      changeStore: store,
    );
  }

  Future<void> seed({PetPhoto? photo}) => local.upsertPhoto(photo ?? _photo());

  Future<List<PetPhoto>> list() => repository.listPhotos(_petId);

  Future<void> mutate(String action,
      {PetPhoto? photo, bool confirmed = false}) async {
    final changed = photo ?? _photo(name: 'Edited');
    switch (action) {
      case 'create':
        if (confirmed) {
          final saved = await repository.createPhoto(_petId, changed);
          expect(_data(saved), _data(changed));
        } else {
          await expectLater(
            repository.createPhoto(_petId, changed),
            throwsA(isA<SavedRecordCreation<PetPhoto>>()
                .having(
                    (saved) => _data(saved.record), 'record', _data(changed))
                .having((saved) => saved.cause, 'cause',
                    isA<http.ClientException>())),
          );
        }
      case 'update':
        await repository.updatePhoto(_petId, changed);
      case 'delete':
        await repository.deletePhoto(_petId, changed.id);
      default:
        throw ArgumentError.value(action);
    }
    final pending = await store.listPending();
    if (confirmed) {
      expect(pending, isEmpty);
    } else {
      expect(pending, hasLength(1));
      expect(pending.single.entityType, 'photo');
      expect(pending.single.entityId, changed.id);
      expect(pending.single.action, action);
      expect(pending.single.data,
          action == 'delete' ? {'pet_id': _petId} : _data(changed));
    }
  }

  _HeldRead holdRead({bool remoteWrites = false}) {
    final held = _HeldRead();
    reply = (request) async {
      if (request.method == 'GET') {
        held.started.complete();
        return held.response.future;
      }
      if (!remoteWrites) throw http.ClientException('controlled outage');
      if (request.method == 'DELETE') return http.Response('', 204);
      if (request.method == 'POST') {
        expect(request.url.path, '/api/v1/sync/push');
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        final changes = body['changes'] as List<dynamic>;
        expect(changes, hasLength(1));
        expect(changes.single['entity_type'], 'photo');
        expect(changes.single['entity_id'], _photoId);
        expect(changes.single['action'], 'create');
        return http.Response(
            jsonEncode({
              'results': [
                {
                  'entity_type': 'photo',
                  'entity_id': changes.single['entity_id'],
                  'status': 'accepted',
                },
              ],
            }),
            200);
      }
      expect(request.method, 'PUT');
      expect(request.url.path, '/api/v1/pets/$_petId/photos/$_photoId');
      return http.Response(
          jsonEncode(_data(_photo(name: 'Remote write'))), 200);
    };
    return held;
  }

  Future<void> acknowledge() async {
    final submitted = await store.listPending();
    expect(submitted, isNotEmpty);
    await store.reconcilePush(
      submitted: submitted,
      acknowledgedLocalIds: submitted.map((item) => item.localId).toSet(),
    );
    expect(await store.listPending(), isEmpty);
  }

  Future<List<Map<String, dynamic>>> rows() async =>
      (await db.select(db.photoRows).get()).map((row) => row.toJson()).toList();

  Future<void> close() async {
    transport.close();
    await db.close();
  }
}

class _HeldRead {
  final started = Completer<void>();
  final response = Completer<http.Response>();
}

class _WriteHooks {
  bool failNext = false;
  int? failOnWrite;
  int writes = 0;
  void Function()? afterWrite;

  Future<T> write<T>(Future<T> Function() operation) async {
    final result = await operation();
    writes++;
    if (failNext || writes == failOnWrite) {
      failNext = false;
      throw StateError('Controlled cache write failure');
    }
    afterWrite?.call();
    return result;
  }
}

class _PhotoCache extends DriftPhotoRepository {
  _PhotoCache(super.database, this.hooks);
  final _WriteHooks hooks;

  @override
  Future<PetPhoto> createPhoto(String petId, PetPhoto photo) =>
      hooks.write(() => super.createPhoto(petId, photo));

  @override
  Future<PetPhoto> updatePhoto(String petId, PetPhoto photo) =>
      hooks.write(() => super.updatePhoto(petId, photo));

  @override
  Future<void> deletePhoto(String petId, String id) =>
      hooks.write(() => super.deletePhoto(petId, id));
}

class _CommitInterceptor extends QueryInterceptor {
  bool failNext = false;

  @override
  Future<void> commitTransaction(TransactionExecutor inner) {
    if (failNext) {
      failNext = false;
      throw StateError('Controlled commit failure');
    }
    return super.commitTransaction(inner);
  }
}
