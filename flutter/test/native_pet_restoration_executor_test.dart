import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/models/pet.dart';
import 'package:haypet_mobile/models/photo.dart';
import 'package:haypet_mobile/models/weight_record.dart';
import 'package:haypet_mobile/repositories/drift_pet_repository.dart';
import 'package:haypet_mobile/repositories/drift_photo_repository.dart';
import 'package:haypet_mobile/repositories/drift_weight_repository.dart';
import 'package:haypet_mobile/repositories/photo_repository.dart';
import 'package:haypet_mobile/services/account_storage_scope.dart';
import 'package:haypet_mobile/services/drift_sync_change_store.dart';
import 'package:haypet_mobile/services/media_access_service.dart';
import 'package:haypet_mobile/services/native_pet_restoration_job.dart';
import 'package:haypet_mobile/services/native_remote_pet_deletion_recovery.dart';
import 'package:haypet_mobile/services/remote_pet_deletion_recovery.dart';
import 'package:haypet_mobile/services/sync_change_builder.dart';
import 'package:haypet_mobile/services/sync_engine.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

final _scope = AccountStorageScope.account(
    backendUrl: 'https://restore.test/api/v1', userId: 'account-a');
final _time = DateTime.utc(2026, 11, 5, 1, 2, 3, 456, 789);
const _target =
    RemotePetRecoveryDestination.existing(petId: 'target', name: '目标');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Harness h;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    h = await _Harness.create();
  });
  tearDown(() => h.close());

  test(
      'restores selected roots with new IDs and leaves suppression after reopen',
      () async {
    await h.seed();
    final item = (await h.recovery.list()).single;
    final preview = await h.recovery.preview(item);
    expect(preview.restorableCount, 1);
    expect(preview.canCreatePet, isTrue);
    final result = await h.recovery.restore(item, _target);
    expect(result.targetPetId, 'target');
    expect(result.recordCount, 1);
    expect(h.serverWeights, hasLength(1));
    final restored = h.serverWeights.values.single;
    expect(restored['id'], isNot('old-weight'));
    expect(restored['pet_id'], 'target');
    expect(restored['weight'], 52.75);
    expect(restored['notes'], '原始记录');
    expect((await h.store.listPending()), isEmpty);
    await h.reopen();
    expect(await h.recovery.list(), isEmpty);
    expect(await h.recovery.isSuppressed('source'), isTrue);
    expect((await h.marker()).snapshotJson, isNull);
    expect((await h.marker()).restorationJson, isNull);
    expect((await DriftWeightRepository(h.db).listWeights('target')).single.id,
        restored['id']);
  });

  for (final phase in ['before-submit', 'after-commit', 'readback']) {
    test(
        '$phase failure retains original bytes and resumes identical requests after reopen',
        () async {
      await h.seed();
      final item = (await h.recovery.list()).single;
      final original = (await h.marker()).snapshotJson;
      h.fail = phase;
      await expectLater(h.recovery.restore(item, _target), throwsA(anything));
      expect((await h.marker()).snapshotJson, original);
      final prepared = h.job.requests.values.single.toPushJson();
      await h.reopen();
      h.fail = null;
      await h.recovery.restore(item, _target);
      expect(h.pushes.last, prepared);
      expect(h.serverWeights, hasLength(1));
      expect(await h.recovery.list(), isEmpty);
    });
  }

  test('a target missing on server retains snapshot without submitting records',
      () async {
    await h.seed();
    h.serverPets.remove('target');
    final item = (await h.recovery.list()).single;
    await expectLater(
        h.recovery.restore(item, _target), throwsA(isA<ApiException>()));
    expect(h.pushes, isEmpty);
    expect((await h.marker()).snapshotJson, isNotNull);
  });

  test('target deletion during final verification retains original', () async {
    await h.seed();
    h.onReadWeight = () => h.serverPets.remove('target');
    final item = (await h.recovery.list()).single;
    await expectLater(
        h.recovery.restore(item, _target), throwsA(isA<ApiException>()));
    expect(h.serverWeights, hasLength(1));
    expect((await h.marker()).snapshotJson, isNotNull);
  });

  test(
      'same-account target changes require explicit restart and preserve previous attempts',
      () async {
    await h.seed();
    final item = (await h.recovery.list()).single;
    h.fail = 'after-commit';
    await expectLater(h.recovery.restore(item, _target), throwsA(anything));
    final oldId = h.serverWeights.keys.single;
    const other =
        RemotePetRecoveryDestination.existing(petId: 'other', name: '另一个');
    h.serverPets['other'] = _petJson('other');
    await expectLater(h.recovery.restore(item, other), throwsStateError);
    expect(h.job.plan.targetPetId, 'target');
    h.fail = 'before-submit';
    await expectLater(
        h.recovery.restore(item, other, restart: true), throwsA(anything));
    expect(h.job.plan.targetPetId, 'other');
    expect(h.job.previousAttempts.single['target_pet_id'], 'target');
    expect(h.serverWeights.containsKey(oldId), isTrue);
    h.fail = null;
    await h.recovery.restore(item, other);
    expect(h.serverWeights, hasLength(2));
  });

  test(
      'discard clears only source snapshot and progress, not previous target copies or queue',
      () async {
    await h.seed();
    final item = (await h.recovery.list()).single;
    h.fail = 'after-commit';
    await expectLater(h.recovery.restore(item, _target), throwsA(anything));
    final pending =
        (await h.store.listPending()).map((row) => row.toJson()).toList();
    await h.recovery.discard(item);
    expect((await h.marker()).snapshotJson, isNull);
    expect((await h.marker()).restorationJson, isNull);
    expect(h.serverWeights, hasLength(1));
    expect((await h.store.listPending()).map((row) => row.toJson()), pending);
    expect(await h.recovery.isSuppressed('source'), isTrue);
  });

  test('new profile requires a new pet and keeps complete profile fields',
      () async {
    await h.seed(profile: true);
    final item = (await h.recovery.list()).single;
    expect((await h.recovery.preview(item)).hasPetChanges, isTrue);
    await expectLater(h.recovery.restore(item, _target), throwsFormatException);
    final result = await h.recovery.restore(
        item, const RemotePetRecoveryDestination.newPet(name: '恢复后的宠物'));
    final restored = h.serverPets[result.targetPetId]!;
    expect(restored['name'], '恢复后的宠物');
    expect(restored['personality_tags'], ['亲人']);
    expect(restored['medical_history'], '病史保留');
    expect(restored['birth_date'], '2024-01-02');
    expect(h.pushes.first['entity_type'], 'pet');
    expect(result.recordCount, 2);
  });

  test('media copied once and record attachments use server canonical IDs',
      () async {
    await h.seed(media: true);
    final item = (await h.recovery.list()).single;
    await h.recovery.restore(item, _target);
    expect(h.uploads, 1);
    final weight = h.serverWeights.values.single;
    final photo = h.serverPhotos.values.single;
    expect(photo['id'], startsWith('canonical-'));
    expect(photo['id'], isNot('old-photo'));
    expect(photo['record_id'], weight['id']);
    expect(weight['images'], [photo['url']]);
    expect(photo['url'], '/uploads/account-a/target/copy-1.png');
    expect(photo['tags'], ['最爱']);
    expect(photo['is_favorite'], isTrue);
    expect((photo['metadata'] as Map)['caption'], '保留文字');
    expect(jsonEncode(h.pushes), isNot(contains('access=')));
    expect(jsonEncode(h.pushes), isNot(contains('/source/picture.png')));
  });

  test('attachment update uses exact server version even ahead of local clock',
      () async {
    await h.seed(media: true);
    h.photoVersion = DateTime.now().toUtc().add(const Duration(days: 1));
    final item = (await h.recovery.list()).single;
    await h.recovery.restore(item, _target);
    final request =
        h.pushes.singleWhere((row) => row['entity_type'] == 'photo');
    expect(request['updated_at'],
        h.photoVersion.add(const Duration(microseconds: 1)).toIso8601String());
    expect(_map(request['data'])['expected_updated_at'],
        h.photoVersion.toIso8601String());
    expect(
        _map(request['data'])['require_unmodified_record_attachment'], isTrue);
  });

  test('legacy server without attachment version retains original and progress',
      () async {
    await h.seed(media: true);
    h.omitPhotoVersion = true;
    final item = (await h.recovery.list()).single;
    await expectLater(h.recovery.restore(item, _target), throwsStateError);
    expect(h.pushes.where((row) => row['entity_type'] == 'photo'), isEmpty);
    expect((await h.marker()).snapshotJson, isNotNull);
    expect(h.job.requests.values.map((row) => row.entityType), ['weight']);
  });

  for (final phase in ['before-read', 'before-push']) {
    test('attachment $phase edit is not overwritten by restoration', () async {
      await h.seed(media: true);
      Future<void> edit() async {
        final photo = h.serverPhotos.values.single;
        photo['name'] = '另一个设备修改';
        photo['updated_at'] = h.photoVersion
            .add(const Duration(microseconds: 1))
            .toIso8601String();
        await DriftPhotoRepository(h.db).upsertPhoto(PetPhoto.fromJson(photo));
      }

      if (phase == 'before-read') {
        h.onReadPhotos = () async {
          await edit();
          h.onReadPhotos = null;
        };
      } else {
        h.beforePush = () async {
          if (h.serverPhotos.isNotEmpty) await edit();
        };
      }
      final item = (await h.recovery.list()).single;
      await expectLater(h.recovery.restore(item, _target), throwsStateError);
      expect(h.serverPhotos.values.single['name'], '另一个设备修改');
      expect(
          (await DriftPhotoRepository(h.db)
                  .getPhoto('target', h.serverPhotos.keys.single))
              ?.name,
          '另一个设备修改');
      expect(await h.store.listPending(), isEmpty);
      expect((await h.marker()).snapshotJson, isNotNull);
      final exact = h.job.requests.values.last.toPushJson();
      h.beforePush = null;
      await h.reopen();
      expect(
          (await DriftPhotoRepository(h.db)
                  .getPhoto('target', h.serverPhotos.keys.single))
              ?.name,
          '另一个设备修改');
      await expectLater(h.recovery.restore(item, _target), throwsStateError);
      expect(h.pushes.last, exact);
      expect(await h.store.listPending(), isEmpty);
    });
  }

  test('attachment accepted response loss reuses exact guarded request',
      () async {
    await h.seed(media: true);
    h.afterPush = () {
      if (h.pushes.last['entity_type'] == 'photo') h.fail = 'after-commit';
    };
    final item = (await h.recovery.list()).single;
    await expectLater(h.recovery.restore(item, _target), throwsA(anything));
    final exact = h.pushes.last;
    expect((await h.marker()).snapshotJson, isNotNull);
    h.afterPush = null;
    h.fail = null;
    await h.reopen();
    await h.recovery.restore(item, _target);
    expect(h.pushes.last, exact);
    expect(h.serverPhotos, hasLength(1));
  });

  test('accepted guarded copy leaves a newer local edit and its outbox intact',
      () async {
    await h.seed(media: true);
    h.afterAsyncPush = () async {
      if (h.pushes.last['entity_type'] != 'photo') return;
      final edited = PetPhoto.fromJson(h.serverPhotos.values.single)
          .copyWith(name: '本机后续修改');
      await DriftPhotoRepository(h.db).upsertPhoto(edited);
      await h.store.enqueue(photoSyncChange(photo: edited, action: 'update'));
    };
    final item = (await h.recovery.list()).single;
    await h.recovery.restore(item, _target);
    await h.reopen();
    final id = h.serverPhotos.keys.single;
    expect((await DriftPhotoRepository(h.db).getPhoto('target', id))?.name,
        '本机后续修改');
    expect((await h.store.listPending()).single.data?['name'], '本机后续修改');
    expect(h.serverPhotos[id]?['name'], '附件');
  });

  test(
      'missing binary retains source and does not fabricate local media success',
      () async {
    await h.seed(media: true);
    h.binaryStatus = 404;
    final item = (await h.recovery.list()).single;
    await expectLater(h.recovery.restore(item, _target),
        throwsA(isA<MediaAccessException>()));
    expect(h.uploads, 0);
    expect(h.serverWeights, isEmpty);
    expect((await h.marker()).snapshotJson, isNotNull);
  });

  test('upload checkpoint is reused after failure and reopened database',
      () async {
    await h.seed(media: true);
    final item = (await h.recovery.list()).single;
    h.fail = 'after-commit';
    await expectLater(h.recovery.restore(item, _target), throwsA(anything));
    expect(h.uploads, 1);
    await h.reopen();
    h.fail = null;
    await h.recovery.restore(item, _target);
    expect(h.uploads, 1);
    expect(h.serverPhotos, hasLength(1));
  });

  test('waiting for push gate is cancellable without releasing earlier work',
      () async {
    await h.seed();
    final item = (await h.recovery.list()).single;
    final held = Completer<void>();
    final entered = Completer<void>();
    final prior =
        SyncEngine(apiClient: h.api, store: h.store).withPushLock((_) async {
      entered.complete();
      await held.future;
    });
    await entered.future;
    final recovery = h.makeRecovery();
    final attempt = recovery.restore(item, _target);
    final assertion = expectLater(attempt, throwsStateError);
    recovery.cancel();
    await assertion.timeout(const Duration(seconds: 2));
    var subsequentEntered = false;
    final subsequent = SyncEngine(apiClient: h.api, store: h.store)
        .withPushLock((_) async => subsequentEntered = true);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(subsequentEntered, isFalse);
    expect((await h.marker()).restorationJson, isNull);
    held.complete();
    await prior;
    await subsequent;
    expect(h.pushes, isEmpty);
    expect((await h.marker()).snapshotJson, isNotNull);
  });
  for (final cancel in [false, true]) {
    test(
        '${cancel ? 'cancel' : 'timeout'} releases push gate and late commit cannot resolve source',
        () async {
      await h.seed();
      final item = (await h.recovery.list()).single;
      final blocked = Completer<void>();
      final started = Completer<void>();
      h.beforePush = () async {
        started.complete();
        await blocked.future;
      };
      final recovery = h.makeRecovery(
          timeout: cancel
              ? const Duration(seconds: 5)
              : const Duration(milliseconds: 40));
      final result = recovery.restore(item, _target);
      final assertion = expectLater(result, throwsA(anything));
      await started.future;
      if (cancel) recovery.cancel();
      await assertion;
      await SyncEngine(apiClient: h.api, store: h.store)
          .withPushLock((_) async => true)
          .timeout(const Duration(seconds: 2));
      blocked.complete();
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect((await h.marker()).snapshotJson, isNotNull);
      expect(await h.store.listPending(), hasLength(1));
      h.beforePush = null;
      await h.recovery.restore(item, _target);
      expect(h.serverWeights, hasLength(1));
    });
  }

  test(
      'account switch after remote commit keeps old outbox and snapshot unchanged',
      () async {
    await h.seed();
    final item = (await h.recovery.list()).single;
    h.afterPush = () => h.active = false;
    await expectLater(h.recovery.restore(item, _target), throwsA(anything));
    expect((await h.marker()).snapshotJson, isNotNull);
    expect(await h.store.listPending(), hasLength(1));
    expect(h.job.completed, isEmpty);
    h.active = true;
    h.afterPush = null;
    await h.recovery.restore(item, _target);
    expect(h.serverWeights, hasLength(1));
  });

  test('new queued edit is never replaced by a recovery retry', () async {
    await h.seed();
    final item = (await h.recovery.list()).single;
    h.fail = 'after-commit';
    await expectLater(h.recovery.restore(item, _target), throwsA(anything));
    final original = (await h.store.listPending()).single;
    final edited = original.copyWith(
        localId: 'new-edit', data: {...original.data!, 'notes': '后来的编辑'});
    await h.store.enqueue(edited);
    h.fail = null;
    await expectLater(h.recovery.restore(item, _target), throwsStateError);
    expect((await h.store.listPending()).single.toJson(), edited.toJson());
    expect((await h.marker()).snapshotJson, isNotNull);
  });

  test('request and local row roll back together when queue persistence fails',
      () async {
    await h.seed();
    final item = (await h.recovery.list()).single;
    final original = (await h.marker()).snapshotJson;
    await h.db.customStatement(
        "CREATE TRIGGER fail_restore_queue BEFORE INSERT ON sync_outbox_rows BEGIN SELECT RAISE(ABORT, 'queue failure'); END");
    await expectLater(h.recovery.restore(item, _target), throwsA(anything));
    expect(await h.store.listPending(), isEmpty);
    expect(await DriftWeightRepository(h.db).listWeights('target'), isEmpty);
    expect((await h.marker()).snapshotJson, original);
    expect(h.job.requests, isEmpty);
    expect(h.pushes, isEmpty);
    await h.reopen();
    await h.db.customStatement('DROP TRIGGER fail_restore_queue');
    await h.recovery.restore(item, _target);
    expect(h.serverWeights, hasLength(1));
  });

  test('failure clearing source is resumable without another push', () async {
    await h.seed();
    final item = (await h.recovery.list()).single;
    final original = (await h.marker()).snapshotJson;
    await h.db.customStatement(
        "CREATE TRIGGER fail_restore_finish BEFORE UPDATE ON remote_pet_deletion_rows WHEN NEW.snapshot_json IS NULL BEGIN SELECT RAISE(ABORT, 'finish failure'); END");
    await expectLater(h.recovery.restore(item, _target), throwsA(anything));
    expect((await h.marker()).snapshotJson, original);
    expect(h.job.completed, hasLength(1));
    final pushes = h.pushes.length;
    await h.reopen();
    await h.db.customStatement('DROP TRIGGER fail_restore_finish');
    await h.recovery.restore(item, _target);
    expect(h.pushes, hasLength(pushes));
    expect((await h.marker()).snapshotJson, isNull);
  });

  for (final field in [
    'entity_type',
    'entity_id',
    'local_id',
    'action',
    'pet_id',
    'completed'
  ]) {
    test('corrupt durable $field never executes or clears original data',
        () async {
      await h.seed();
      final item = (await h.recovery.list()).single;
      h.fail = 'before-submit';
      await expectLater(h.recovery.restore(item, _target), throwsA(anything));
      final marker = await h.marker();
      final value = _map(jsonDecode(marker.restorationJson!));
      final request = _map(value['requests']).values.single as Map;
      switch (field) {
        case 'entity_type':
          request[field] = 'expense';
        case 'entity_id':
          request[field] = 'foreign-record';
        case 'local_id':
          request[field] = 'foreign-queued-request';
        case 'action':
          request[field] = 'delete';
        case 'pet_id':
          (request['data'] as Map)[field] = 'foreign-pet';
        case 'completed':
          value[field] = ['unknown-step'];
      }
      await (h.db.update(h.db.remotePetDeletionRows)
            ..where((row) => row.petId.equals('source')))
          .write(RemotePetDeletionRowsCompanion(
              restorationJson: Value(jsonEncode(value))));
      h.fail = null;
      await expectLater(
          h.recovery.restore(item, _target), throwsA(isA<FormatException>()));
      expect(h.pushes, isEmpty);
      final stored = await h.db.select(h.db.remotePetDeletionRows).getSingle();
      expect(stored.snapshotJson, marker.snapshotJson);
      expect(stored.restorationJson, jsonEncode(value));
    });
  }

  test(
      'v13 migration adds nullable restoration state without rewriting original bytes',
      () async {
    await h.seed();
    final snapshot = (await h.marker()).snapshotJson;
    await h.db.close();
    final file = h.directory
        .listSync()
        .whereType<File>()
        .singleWhere((file) => file.path.endsWith('.sqlite'));
    final raw = sqlite.sqlite3.open(file.path);
    raw.execute(
        'ALTER TABLE remote_pet_deletion_rows DROP COLUMN restoration_json');
    raw.execute(
        'ALTER TABLE account_settings_rows DROP COLUMN field_versions_json');
    raw.execute('DROP TABLE native_media_rows');
    raw.execute('DROP TABLE native_media_states');
    raw.execute('PRAGMA user_version = 13');
    raw.close();
    h.db = AppDatabase.open(scope: _scope, directory: h.directory);
    expect((await h.marker()).snapshotJson, snapshot);
    expect((await h.marker()).restorationJson, isNull);
    expect(
        (await h.db.customSelect('PRAGMA user_version').getSingle())
            .read<int>('user_version'),
        16);
  });
}

class _Harness {
  _Harness(this.directory) {
    db = AppDatabase.open(scope: _scope, directory: directory);
    client = MockClient(_respond);
    api = ApiClient(
        baseUrl: _scope.backendUrl,
        httpClient: client,
        tokenProvider: () async => 'test-session');
    media = MediaAccessService(
        client: api,
        isCurrentSession: () => active,
        downloadClient: MockClient(
            (_) async => http.Response.bytes([1, 2, 3], binaryStatus)));
  }
  static Future<_Harness> create() async =>
      _Harness(await Directory.systemTemp.createTemp('haypet-restoration-'));
  final Directory directory;
  late AppDatabase db;
  late final ApiClient api;
  late final MockClient client;
  late final MediaAccessService media;
  bool active = true;
  bool omitPhotoVersion = false;
  DateTime photoVersion = _time;
  String? fail;
  int binaryStatus = 200;
  int uploads = 0;
  Future<void> Function()? beforePush;
  Future<void> Function()? afterAsyncPush;
  void Function()? afterPush, onReadWeight;
  Future<void> Function()? onReadPhotos;
  final serverPets = <String, Map<String, dynamic>>{
    'target': _petJson('target')
  };
  final serverWeights = <String, Map<String, dynamic>>{};
  final serverPhotos = <String, Map<String, dynamic>>{};
  final pushes = <Map<String, dynamic>>[];
  final receipts = <String>{};
  NativePetRestorationJob? _latestJob;
  NativePetRestorationJob get job => _latestJob!;
  DriftSyncChangeStore get store => DriftSyncChangeStore(db, scope: _scope);
  NativeRemotePetDeletionRecovery get recovery => makeRecovery();
  NativeRemotePetDeletionRecovery makeRecovery(
          {Duration timeout = const Duration(seconds: 5)}) =>
      NativeRemotePetDeletionRecovery(
          store: store,
          apiClient: api,
          isCurrentSession: () => active,
          media: media,
          photos: _Uploads(this),
          restorationIoTimeout: timeout);

  Future<RemotePetDeletionRow> marker() async {
    final row = await db.select(db.remotePetDeletionRows).getSingle();
    if (row.restorationJson != null) {
      _latestJob = NativePetRestorationJob.fromJson(
          _map(jsonDecode(row.restorationJson!)));
    }
    return row;
  }

  Future<void> seed({bool profile = false, bool media = false}) async {
    await store.listPending();
    final pet = Pet.fromJson(_petJson('source'));
    await DriftPetRepository(db).upsertPet(pet);
    await DriftPetRepository(db).upsertPet(Pet.fromJson(_petJson('target')));
    final weight = WeightRecord(
        id: 'old-weight',
        petId: 'source',
        weight: 52.75,
        unit: 'g',
        date: '2026-11-05',
        notes: '原始记录',
        images: media ? ['/uploads/account-a/source/picture.png'] : [],
        createdAt: _time,
        updatedAt: _time);
    await DriftWeightRepository(db).upsertWeight(weight);
    await store.enqueue(weightSyncChange(record: weight, action: 'update'));
    if (profile) await store.enqueue(petSyncChange(pet: pet, action: 'update'));
    if (media) {
      await db.into(db.photoRows).insert(PhotoRowsCompanion.insert(
          id: 'old-photo',
          petId: 'source',
          name: '附件',
          url: weight.images.single,
          source: const Value('record'),
          recordType: const Value('weight'),
          recordId: const Value('old-weight'),
          tagsJson: const Value('["最爱"]'),
          isFavorite: const Value(true),
          sizeBytes: const Value(3),
          mimeType: const Value('image/png'),
          storageKey: const Value('account-a/source/picture.png'),
          metadataJson: const Value('{"caption":"保留文字"}'),
          createdAt: _time));
    }
    expect(await recovery.prepare(), 1);
  }

  Future<http.Response> _respond(http.Request request) async {
    final path = request.url.path;
    if (path == '/api/v1/sync/pet-deletions') {
      return _ok({
        'deletions': [
          {
            'entity_type': 'pet',
            'entity_id': 'source',
            'action': 'delete',
            'data': null,
            'change_id': 100,
            'updated_at': _time.toIso8601String(),
          }
        ]
      });
    }
    if (path == '/api/v1/media/read-urls') {
      final paths = _map(jsonDecode(request.body))['paths'] as List;
      return _ok({
        'items': [
          for (final path in paths)
            {
              'path': path,
              'url': '$path?access=test-grant',
              'expires_at': DateTime.now()
                  .toUtc()
                  .add(const Duration(minutes: 10))
                  .toIso8601String(),
            }
        ]
      });
    }
    if (path == '/api/v1/sync/push') {
      await marker();
      if (beforePush != null) await beforePush!();
      if (fail == 'before-submit') throw const SocketException('offline');
      final results = <Map<String, dynamic>>[];
      for (final raw in _map(jsonDecode(request.body))['changes'] as List) {
        final change = _map(raw);
        pushes.add(change);
        final receipt = jsonEncode(change);
        final data = _map(change['data']);
        final id = change['entity_id'] as String;
        if (!receipts.contains(receipt)) {
          if (change['entity_type'] == 'photo' &&
              (data['expected_updated_at'] != serverPhotos[id]?['updated_at'] ||
                  (data['require_unmodified_record_attachment'] == true &&
                      serverPhotos[id]?['updated_at'] !=
                          photoVersion.toIso8601String()))) {
            results.add({
              'entity_type': 'photo',
              'entity_id': id,
              'status': 'rejected',
              'reason': 'version_conflict',
            });
            continue;
          }
          receipts.add(receipt);
          switch (change['entity_type']) {
            case 'pet':
              serverPets[id] = data;
            case 'weight':
              serverWeights[id] = data;
              for (final url in data['images'] as List) {
                final photoId = 'canonical-$id';
                serverPhotos[photoId] = {
                  'id': photoId,
                  'pet_id': data['pet_id'],
                  'name': 'attachment.png',
                  'url': url,
                  'type': 'image',
                  'source': 'record',
                  'record_id': id,
                  'record_type': 'weight',
                  'category': null,
                  'tags': [],
                  'is_favorite': false,
                  'metadata': {},
                  'storage_key': (url as String).substring('/uploads/'.length),
                  'mime_type': 'image/png',
                  'size_bytes': 3,
                  'created_at': data['created_at'],
                  if (!omitPhotoVersion)
                    'updated_at': photoVersion.toIso8601String(),
                };
              }
            case 'photo':
              serverPhotos[id] = {
                ...data,
                'updated_at': change['updated_at'],
              }
                ..remove('expected_updated_at')
                ..remove('require_unmodified_record_attachment');
            default:
              throw StateError('unsupported fixture type');
          }
        }
        results.add({
          'entity_type': change['entity_type'],
          'entity_id': id,
          'status': 'accepted'
        });
      }
      afterPush?.call();
      await afterAsyncPush?.call();
      if (fail == 'after-commit') throw const SocketException('response lost');
      return _ok({'results': results});
    }
    final parts = request.url.pathSegments;
    if (parts.length >= 4 && parts[2] == 'pets') {
      final petId = parts[3];
      if (!serverPets.containsKey(petId)) return http.Response('{}', 404);
      if (parts.length == 4) return _ok(serverPets[petId]);
      if (parts[4] == 'weights') {
        if (fail == 'readback') throw const SocketException('read failed');
        onReadWeight?.call();
        final row = serverWeights[parts.last];
        return row == null ? http.Response('{}', 404) : _ok(row);
      }
      if (parts[4] == 'photos') {
        await onReadPhotos?.call();
        return _ok(serverPhotos.values
            .where((row) => row['pet_id'] == petId)
            .toList());
      }
    }
    throw StateError('Unexpected test route ${request.method} $path');
  }

  Future<void> reopen() async {
    await db.close();
    db = AppDatabase.open(scope: _scope, directory: directory);
    await marker();
  }

  Future<void> close() async {
    media.dispose();
    client.close();
    await db.close();
    await directory.delete(recursive: true);
  }
}

class _Uploads implements PhotoRepository {
  _Uploads(this.h);
  final _Harness h;
  @override
  Future<Map<String, dynamic>> uploadMedia(String petId,
      {required String filename, required List<int> bytes}) async {
    h.uploads++;
    final key = 'account-a/$petId/copy-${h.uploads}.png';
    return {
      'url': '/uploads/$key',
      'storage_key': key,
      'mime_type': 'image/png',
      'size_bytes': bytes.length
    };
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Map<String, dynamic> _petJson(String id) => {
      'id': id,
      'name': id == 'target' ? '目标' : '来源',
      'type': 'parrot',
      'species': 'budgerigar',
      'gender': 'female',
      'birth_date': '2024-01-02',
      'personality_tags': ['亲人'],
      'medical_history': '病史保留',
      'created_at': _time.toIso8601String(),
      'updated_at': _time.toIso8601String(),
    };
Map<String, dynamic> _map(Object? value) =>
    (value as Map).cast<String, dynamic>();
http.Response _ok(Object? data) => http.Response(jsonEncode(data), 200,
    headers: {'content-type': 'application/json; charset=utf-8'});
