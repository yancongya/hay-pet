import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/models/photo.dart';
import 'package:haypet_mobile/models/event_record.dart';
import 'package:haypet_mobile/models/expense_record.dart';
import 'package:haypet_mobile/models/weight_record.dart';
import 'package:haypet_mobile/models/saved_record_creation.dart';
import 'package:haypet_mobile/models/sync_change.dart';
import 'package:haypet_mobile/providers/account_storage_providers.dart';
import 'package:haypet_mobile/providers/database_providers.dart';
import 'package:haypet_mobile/providers/native_media_providers.dart';
import 'package:haypet_mobile/providers/session_providers.dart';
import 'package:haypet_mobile/repositories/api_photo_repository.dart';
import 'package:haypet_mobile/repositories/api_event_repository.dart';
import 'package:haypet_mobile/repositories/api_expense_repository.dart';
import 'package:haypet_mobile/repositories/api_weight_repository.dart';
import 'package:haypet_mobile/repositories/drift_photo_repository.dart';
import 'package:haypet_mobile/repositories/drift_event_repository.dart';
import 'package:haypet_mobile/repositories/drift_expense_repository.dart';
import 'package:haypet_mobile/repositories/drift_weight_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_photo_repository.dart';
import 'package:haypet_mobile/repositories/photo_repository.dart';
import 'package:haypet_mobile/repositories/photo_repository_provider.dart'
    as photo_web;
import 'package:haypet_mobile/repositories/photo_repository_provider_io.dart'
    as photo_io;
import 'package:haypet_mobile/repositories/syncing_photo_repository.dart';
import 'package:haypet_mobile/repositories/syncing_event_repository.dart';
import 'package:haypet_mobile/repositories/syncing_expense_repository.dart';
import 'package:haypet_mobile/repositories/syncing_weight_repository.dart';
import 'package:haypet_mobile/services/account_storage_scope.dart';
import 'package:haypet_mobile/services/drift_sync_change_store.dart';
import 'package:haypet_mobile/services/media_access_service.dart';
import 'package:haypet_mobile/services/native_media_store.dart';
import 'package:haypet_mobile/services/record_creation_sync.dart';
import 'package:haypet_mobile/services/sync_engine.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _backend = 'https://native-producer.test/api/v1';
const _bytes = [1, 2, 3, 4, 5];
final _scope =
    AccountStorageScope.account(backendUrl: _backend, userId: 'account-a');
final _ioProvider = Provider<PhotoRepository>(photo_io.createPhotoRepository);
final _webProvider = Provider<PhotoRepository>(photo_web.createPhotoRepository);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final previousWarning = driftRuntimeOptions.dontWarnAboutMultipleDatabases;
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);
  tearDownAll(() =>
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = previousWarning);
  late _Harness h;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    h = await _Harness.open();
  });
  tearDown(() => h.close());

  for (final type in ['weight', 'expense', 'event']) {
    for (final status in [401, 403, 422]) {
      test('mapped $type HTTP $status returns the durable saved identity',
          () async {
        final staged = await h.upload();
        final source = staged['url'] as String;
        h.available = true;
        h.pushStatus = status;
        const date = '2026-11-06T10:00:00Z';
        final outcome = await recoverSavedRecord<Object>(() => switch (type) {
              'weight' => SyncingWeightRepository(
                      local: DriftWeightRepository(h.db),
                      remote: ApiWeightRepository(h.api),
                      hasRemoteSession: () async => true,
                      changeStore: h.store)
                  .createWeight('pet',
                      WeightDraft(weight: 42, date: date, images: [source])),
              'expense' => SyncingExpenseRepository(
                      local: DriftExpenseRepository(h.db),
                      remote: ApiExpenseRepository(h.api),
                      hasRemoteSession: () async => true,
                      changeStore: h.store)
                  .createExpense(
                      'pet',
                      ExpenseDraft(
                          amount: 10,
                          category: 'food',
                          date: date,
                          images: [source])),
              _ => SyncingEventRepository(
                      local: DriftEventRepository(h.db),
                      remote: ApiEventRepository(h.api),
                      hasRemoteSession: () async => true,
                      changeStore: h.store)
                  .createEvent(
                      'pet',
                      EventDraft(
                          recordType: 'general',
                          description: 'Retained',
                          date: date,
                          images: [source])),
            });
        expect(outcome.warning, SavedRecordCreation.warning);
        final (id, images) = switch (outcome.record) {
          WeightRecord row => (row.id, row.images),
          ExpenseRecord row => (row.id, row.images),
          EventRecord row => (row.id, row.images),
          _ => throw StateError('Unexpected saved record'),
        };
        expect(images.single, startsWith('/uploads/'));
        final pending = (await h.store.listPending()).single;
        expect(pending.entityId, id);
        expect(pending.data!['images'], images);
        final chunks = h.chunkCount;
        await h.reopen();
        h.pushStatus = null;
        expect((await h.engine.pushPending()).accepted, 1);
        expect(await h.store.listPending(), isEmpty);
        expect(h.chunkCount, chunks);
        final rows = switch (type) {
          'weight' => await DriftWeightRepository(h.db).listWeights('pet'),
          'expense' => await DriftExpenseRepository(h.db).listExpenses('pet'),
          _ => await DriftEventRepository(h.db).listEvents('pet'),
        };
        expect(rows, hasLength(1));
      });
    }
  }

  for (final format in {
    'png': ('image', 'image/png', 'manual'),
    'mov': ('video', 'video/quicktime', 'manual'),
    'm4a': ('audio', 'audio/mp4', 'course'),
  }.entries) {
    test('offline ${format.key} stages readable bytes before photo creation',
        () async {
      final upload = await h.upload(filename: 'picked.${format.key}');
      expect(upload['url'], startsWith('local-media://${_scope.namespace}/'));
      expect(upload['type'], format.value.$1);
      expect(upload['mime_type'], format.value.$2);
      expect(upload['size_bytes'], _bytes.length);
      expect(upload['storage_key'], isNull);
      expect(await h.media.readLocalBytes(upload['url'] as String), _bytes);
      final fileUrl = await h.media.readLocalUrl(upload['url'] as String);
      expect(await File.fromUri(Uri.parse(fileUrl!)).readAsBytes(), _bytes);
      expect(await h.store.listPending(), isEmpty);
      expect(await h.local.listPhotos('pet'), isEmpty);

      final saved = await h.createPending(upload, source: format.value.$3);
      final pending = (await h.store.listPending()).single;
      expect(pending.entityId, saved.id);
      expect(pending.data!['url'], upload['url']);
      expect(pending.data!['size_bytes'], _bytes.length);
      expect(pending.data!['mime_type'], format.value.$2);
      expect(pending.data!['source'], format.value.$3);
      expect(h.requests, isEmpty);
      await h.reopen();
      expect((await h.store.listPending()).single.toJson(), pending.toJson());
      expect((await h.local.getPhoto('pet', saved.id))!.url, upload['url']);
      expect(await h.media.readLocalBytes(upload['url'] as String), _bytes);
    });
  }

  test('same name and identical input still have separate files and task keys',
      () async {
    final first = await h.upload();
    final second = await h.upload();
    final third = await h.upload(bytes: [9, 8, 7]);
    final urls = [first, second, third].map((item) => item['url'] as String);
    expect(urls.toSet(), hasLength(3));
    final rows = await h.db.select(h.db.nativeMediaRows).get();
    expect(rows.map((row) => row.uploadKey).toSet(), hasLength(3));
    expect(await h.media.readLocalBytes(first['url'] as String), _bytes);
    expect(await h.media.readLocalBytes(second['url'] as String), _bytes);
    expect(await h.media.readLocalBytes(third['url'] as String), [9, 8, 7]);
  });

  test('producer freezes picker bytes before its first asynchronous boundary',
      () async {
    final bytes = List<int>.of(_bytes);
    final pending = h.upload(bytes: bytes);
    bytes.fillRange(0, bytes.length, 9);
    final uploaded = await pending;
    expect(await h.media.readLocalBytes(uploaded['url'] as String), _bytes);
  });

  for (final failure in <Object>[
    http.ClientException('lost connection'),
    const SocketException('offline'),
    TimeoutException('upload timeout'),
    for (final status in [500, 502, 503, 504])
      ApiException(statusCode: status, message: 'retryable service error'),
  ]) {
    test(
        'retryable $failure returns indexed local bytes without a private queue',
        () async {
      h.available = true;
      h.mediaError = failure;
      final upload = await h.upload();
      expect(isManagedLocalMedia(upload['url'] as String), isTrue);
      expect(await h.media.readLocalBytes(upload['url'] as String), _bytes);
      expect((await h.db.select(h.db.nativeMediaRows).getSingle()).receiptJson,
          isNull);
      expect(await h.store.listPending(), isEmpty);
      expect(await h.local.listPhotos('pet'), isEmpty);
    });
  }

  for (final status in [
    400,
    401,
    403,
    404,
    408,
    409,
    413,
    415,
    422,
    429,
    501,
    505
  ]) {
    test('HTTP $status does not masquerade as a successful upload', () async {
      h.available = true;
      h.mediaStatus = status;
      await expectLater(
          h.upload(),
          throwsA(isA<ApiException>()
              .having((e) => e.statusCode, 'status', status)));
      final row = await h.db.select(h.db.nativeMediaRows).getSingle();
      expect(await h.media.readLocalBytes(h.source(row)), _bytes);
      expect(row.receiptJson, isNull);
      expect(await h.store.listPending(), isEmpty);
      expect(await h.local.listPhotos('pet'), isEmpty);
    });
  }

  test('invalid files and uncached pets fail before HTTP or index creation',
      () async {
    h.available = true;
    for (final filename in ['', '../escape.png', 'bad.exe']) {
      await expectLater(h.upload(filename: filename), throwsFormatException);
    }
    await expectLater(h.upload(bytes: []), throwsFormatException);
    await expectLater(h.upload(petId: 'missing'), throwsStateError);
    expect(await h.db.select(h.db.nativeMediaRows).get(), isEmpty);
    expect(h.requests, isEmpty);
  });

  for (final invalid in <String, Map<String, dynamic>>{
    'input hash': {'input_sha256': 'invalid'},
    'canonical path': {'url': 'local://pet/stored.jpg'},
    'foreign owner': {
      'url': '/uploads/account-b/pet/stored.jpg',
      'storage_key': 'account-b/pet/stored.jpg',
    },
    'media type': {'type': 'audio'},
  }.entries) {
    test('${invalid.key} receipt failure never falls back to local success',
        () async {
      h.available = true;
      h.receiptPatch = invalid.value;
      await expectLater(h.upload(),
          throwsA(anyOf(isA<FormatException>(), isA<MediaAccessException>())));
      expect(await h.local.listPhotos('pet'), isEmpty);
      expect(await h.store.listPending(), isEmpty);
      expect(await h.db.select(h.db.nativeMediaRows).get(), hasLength(1));
    });
  }

  for (final action in ['create', 'update']) {
    test('pending parent $action defers media HTTP after staging', () async {
      h.available = true;
      await h.store.enqueue(_parent(action));
      final upload = await h.upload();
      expect(isManagedLocalMedia(upload['url'] as String), isTrue);
      expect(await h.media.readLocalBytes(upload['url'] as String), _bytes);
      expect((await h.store.listPending()).single.toJson(),
          _parent(action).toJson());
      expect(h.requests, isEmpty);
    });
  }

  test(
      'online result preserves canonical metadata and immutable original bytes',
      () async {
    h.available = true;
    final upload = await h.upload();
    expect(upload['url'], startsWith('/uploads/account-a/pet/'));
    expect(upload['size_bytes'], 3);
    expect(upload['mime_type'], 'image/jpeg');
    expect(upload['storage_key'], endsWith('.jpg'));
    final row = await h.db.select(h.db.nativeMediaRows).getSingle();
    expect(row.originalName, 'picked.png');
    expect(row.sizeBytes, _bytes.length);
    expect(row.mimeType, 'image/png');
    expect(row.inputSha256, sha256.convert(_bytes).toString());
    expect(await h.media.readLocalBytes(upload['url'] as String), _bytes);
    expect(h.keys, [row.uploadKey]);
    expect(h.chunkCount, 1);
    expect(await h.store.listPending(), isEmpty);
  });

  test(
      'lost completion reopens and resumes the same task through the existing gate',
      () async {
    h.available = true;
    h.loseCompletion = true;
    final upload = await h.upload();
    expect(isManagedLocalMedia(upload['url'] as String), isTrue);
    final mediaRow = await h.db.select(h.db.nativeMediaRows).getSingle();
    h.available = false;
    final saved = await h.createPending(upload);
    await h.reopen();
    final summary = await h.engine.pushPending();
    expect(summary.accepted, 1);
    expect(summary.rejected, 0);
    expect(h.keys, [mediaRow.uploadKey, mediaRow.uploadKey]);
    expect(h.chunkCount, 1);
    expect(await h.store.listPending(), isEmpty);
    final current = (await h.local.getPhoto('pet', saved.id))!;
    expect(current.url, startsWith('/uploads/account-a/pet/'));
    expect(current.sizeBytes, 3);
    expect(current.mimeType, 'image/jpeg');
    expect(await h.media.readLocalBytes(current.url), _bytes);
  });

  test('parent confirmation precedes media and photo push after reopen',
      () async {
    h.available = true;
    await h.store.enqueue(_parent('create'));
    final upload = await h.upload();
    h.available = false;
    final saved = await h.createPending(upload);
    await h.reopen();
    final summary = await h.engine.pushPending();
    expect(summary.accepted, 2);
    expect(h.events, [
      'push:pet',
      'media:session',
      'media:chunk',
      'media:complete',
      'push:photo'
    ]);
    expect(await h.store.listPending(), isEmpty);
    expect((await h.local.getPhoto('pet', saved.id))!.url,
        startsWith('/uploads/account-a/pet/'));
  });

  test('create requires exact indexed references with matching account and pet',
      () async {
    final upload = await h.upload();
    final url = upload['url'] as String;
    final otherScope =
        AccountStorageScope.account(backendUrl: _backend, userId: 'account-b');
    for (final source in [
      'local://pet/picked.png',
      'file:///tmp/picked.png',
      url.replaceFirst(_scope.namespace, otherScope.namespace),
      'local-media://${_scope.namespace}/${List.filled(32, '0').join()}.png',
      '$url?x=1',
      url.replaceAll('.png', '.jpg'),
    ]) {
      await expectLater(
          h.repository.createPhoto('pet', _photo({...upload, 'url': source})),
          throwsA(anything));
    }
    await h.pet('other');
    await expectLater(
        h.repository.createPhoto('other', _photo(upload, petId: 'other')),
        throwsFormatException);
    for (final fields in [
      {'type': 'audio'},
      {'mime_type': 'image/jpeg'},
      {'size_bytes': 999},
      {'storage_key': 'account-a/pet/forged.png'},
    ]) {
      await expectLater(
          h.repository.createPhoto('pet', _photo({...upload, ...fields})),
          throwsFormatException);
    }
    expect(await h.local.listPhotos('pet'), isEmpty);
    expect(await h.store.listPending(), isEmpty);
    expect(h.requests, isEmpty);
    expect((await h.createPending(upload)).url, url);
  });

  for (final damage in ['missing', 'corrupt']) {
    test('indexed but $damage file is not a valid create reference', () async {
      final upload = await h.upload();
      final file = File.fromUri(
          Uri.parse((await h.media.readLocalUrl(upload['url'] as String))!));
      if (damage == 'missing') {
        await file.delete();
      } else {
        await file.writeAsBytes(List.filled(_bytes.length, 0));
      }
      await expectLater(h.repository.createPhoto('pet', _photo(upload)),
          throwsA(isA<MediaAccessException>()));
      expect(await h.local.listPhotos('pet'), isEmpty);
      expect(await h.store.listPending(), isEmpty);
    });
  }

  test('preparation failure is saved/unconfirmed, never a backend rejection',
      () async {
    final upload = await h.upload();
    h.available = true;
    h.mediaStatus = 403;
    late SavedRecordCreation<PetPhoto> outcome;
    try {
      await h.repository.createPhoto('pet', _photo(upload));
      fail('Expected saved creation warning');
    } on SavedRecordCreation<PetPhoto> catch (error) {
      outcome = error;
    }
    expect(outcome.cause, isA<RecordCreationUnconfirmed>());
    expect(outcome.record.url, upload['url']);
    final summary = await h.engine.pushPending();
    expect(summary.rejected, 0);
    expect(summary.results.single.isDeferred, isTrue);
    expect(h.events.where((event) => event.startsWith('push:')), isEmpty);
    expect((await h.store.listPending()).single.entityId, outcome.record.id);
  });

  for (final rejection in ['HTTP', 'receipt']) {
    test(
        '$rejection rejection after canonical mapping retains the saved identity',
        () async {
      final upload = await h.upload();
      h.available = true;
      h.pushStatus = rejection == 'HTTP' ? 422 : null;
      h.pushReason = rejection == 'receipt' ? 'invalid_photo_payload' : null;
      String? originalLocalId;
      h.beforeMedia = (_) async {
        originalLocalId ??= (await h.store.listPending()).single.localId;
      };
      SavedRecordCreation<PetPhoto>? failure;
      try {
        await h.repository.createPhoto('pet', _photo(upload));
        fail('Expected saved creation warning');
      } on SavedRecordCreation<PetPhoto> catch (error) {
        failure = error;
      }
      final saved = failure.record;
      expect(saved.url, startsWith('/uploads/account-a/pet/'));
      expect(saved.sizeBytes, 3);
      final pending = (await h.store.listPending()).single;
      expect(pending.localId, originalLocalId);
      expect(pending.entityId, saved.id);
      expect(pending.data!['url'], saved.url);
      expect((await h.local.getPhoto('pet', saved.id))!.url, saved.url);
      await h.reopen();
      expect((await h.store.listPending()).single.localId, originalLocalId);
      expect(await h.media.readLocalBytes(saved.url), _bytes);
    });
  }

  test('unchanged canonical creation still rolls back on definitive rejection',
      () async {
    h.available = true;
    final upload = await h.upload();
    h.pushStatus = 422;
    await expectLater(h.repository.createPhoto('pet', _photo(upload)),
        throwsA(isA<ApiException>()));
    expect(await h.local.listPhotos('pet'), isEmpty);
    expect(await h.store.listPending(), isEmpty);
    expect(await h.media.readLocalBytes(upload['url'] as String), _bytes);
  });

  test('deleting a pending photo retains bytes and pushes only its tombstone',
      () async {
    final upload = await h.upload();
    final saved = await h.createPending(upload);
    await h.repository.deletePhoto('pet', saved.id);
    final tombstone = (await h.store.listPending()).single;
    expect(tombstone.action, 'delete');
    expect(tombstone.data, {'pet_id': 'pet'});
    expect(await h.local.getPhoto('pet', saved.id), isNull);
    await h.engine.pushPending();
    expect(h.events, ['push:photo']);
    expect(h.chunkCount, 0);
    expect(await h.media.readLocalBytes(upload['url'] as String), _bytes);
  });

  test('deleted pet cannot stage files or save a previously staged reference',
      () async {
    final upload = await h.upload();
    await h.suppressPet();
    h.available = true;
    await expectLater(h.upload(), throwsStateError);
    await expectLater(
        h.repository.createPhoto('pet', _photo(upload)), throwsStateError);
    expect(await h.db.select(h.db.nativeMediaRows).get(), hasLength(1));
    expect(await h.media.readLocalBytes(upload['url'] as String), _bytes);
    expect(h.requests, isEmpty);
    expect(await h.store.listPending(), isEmpty);
  });

  for (final failure in [false, true]) {
    test(
        'pet deletion during ${failure ? 'failed' : 'completed'} upload is not success',
        () async {
      h.available = true;
      if (failure) {
        h.beforeMedia = (_) => h.suppressPet();
        h.mediaError = const SocketException('lost connection');
      } else {
        h.afterComplete = h.suppressPet;
      }
      await expectLater(h.upload(), throwsStateError);
      final row = await h.db.select(h.db.nativeMediaRows).getSingle();
      expect(row.receiptJson, failure ? isNull : isNotNull);
      expect(await h.media.readLocalBytes(h.source(row)), _bytes);
      expect(await h.local.listPhotos('pet'), isEmpty);
    });
  }

  for (final phase in ['stage', 'token', 'response']) {
    test('account change during $phase never publishes old account success',
        () async {
      h.available = true;
      if (phase == 'stage') {
        h.media.afterStage = () async {
          h.active = false;
        };
      } else if (phase == 'token') {
        h.onToken = () async {
          h.active = false;
        };
      } else {
        h.afterComplete = () async {
          h.active = false;
        };
      }
      await expectLater(h.upload(), throwsStateError);
      if (phase != 'response') expect(h.requests, isEmpty);
      h.active = true;
      final row = await h.db.select(h.db.nativeMediaRows).getSingle();
      expect(await h.media.readLocalBytes(h.source(row)), _bytes);
      expect(await h.store.listPending(), isEmpty);
    });
  }

  test(
      'media injection rejects foreign databases and namespaces before staging',
      () async {
    final other = await _Harness.open(
        scope: AccountStorageScope.account(
            backendUrl: _backend, userId: 'account-b'));
    addTearDown(other.close);
    for (final media in [
      other.media,
      NativeMediaStore(h.db, scope: other.scope, directory: h.directory),
    ]) {
      final repository = h.repositoryWith(media);
      await expectLater(
          repository.uploadMedia('pet', filename: 'picked.png', bytes: _bytes),
          throwsStateError);
    }
    await expectLater(
        DriftPhotoRepository(h.db, media: other.media)
            .uploadMedia('pet', filename: 'picked.png', bytes: _bytes),
        throwsStateError);
    expect(await h.db.select(h.db.nativeMediaRows).get(), isEmpty);
    expect(await other.db.select(other.db.nativeMediaRows).get(), isEmpty);
  });

  test('unconfigured Drift upload fails instead of returning local://',
      () async {
    await expectLater(
        DriftPhotoRepository(h.db)
            .uploadMedia('pet', filename: 'picked.png', bytes: _bytes),
        throwsStateError);
    expect(await h.db.select(h.db.nativeMediaRows).get(), isEmpty);
  });

  test('native provider uses its injected media store for account and visitor',
      () async {
    final account = _container(h);
    addTearDown(account.dispose);
    await account.read(sessionProvider.notifier).load();
    await account
        .read(sessionProvider.notifier)
        .setToken('test-token', verifiedUserId: 'account-a');
    h.mediaStatus = 503;
    final upload = await account
        .read(_ioProvider)
        .uploadMedia('pet', filename: 'picked.png', bytes: _bytes);
    expect(h.media.staged, 1);
    expect(await h.media.readLocalBytes(upload['url'] as String), _bytes);

    final visitor = await _Harness.open(
        scope: AccountStorageScope.visitor(backendUrl: _backend));
    addTearDown(visitor.close);
    final container = _container(visitor);
    addTearDown(container.dispose);
    await container.read(sessionProvider.notifier).load();
    await container.read(sessionProvider.notifier).setToken(null);
    final local = await container
        .read(_ioProvider)
        .uploadMedia('pet', filename: 'picked.png', bytes: _bytes);
    expect(visitor.media.staged, 1);
    expect(
        local['url'], startsWith('local-media://${visitor.scope.namespace}/'));
    expect(await visitor.media.readLocalBytes(local['url'] as String), _bytes);
    await expectLater(h.media.readLocalBytes(local['url'] as String),
        throwsA(isA<MediaAccessException>()));
    expect(visitor.requests, isEmpty);
  });

  test('demo and Web providers do not instantiate native file storage',
      () async {
    final container = ProviderContainer(overrides: [
      sessionProvider
          .overrideWith((ref) => SessionNotifier(backendUrl: _backend)),
      accountApiClientProvider.overrideWithValue(h.api),
      nativeMediaStoreProvider
          .overrideWith((ref) => throw StateError('native media used')),
      databaseProvider
          .overrideWith((ref) => throw StateError('native DB used')),
    ]);
    addTearDown(container.dispose);
    await container.read(sessionProvider.notifier).load();
    await container.read(sessionProvider.notifier).setToken('demo-token');
    expect(container.read(_ioProvider), isA<InMemoryPhotoRepository>());
    expect(container.read(_webProvider), isA<InMemoryPhotoRepository>());
    await container
        .read(sessionProvider.notifier)
        .setToken('test-token', verifiedUserId: 'account-a');
    expect(container.read(_webProvider), isA<ApiPhotoRepository>());
  });
}

PetPhoto _photo(Map<String, dynamic> upload,
        {String petId = 'pet', String source = 'manual'}) =>
    PetPhoto(
      id: '',
      petId: petId,
      name: upload['name'] as String,
      url: upload['url'] as String,
      type: upload['type'] as String,
      source: source,
      mimeType: upload['mime_type'] as String?,
      sizeBytes: upload['size_bytes'] as int?,
      storageKey: upload['storage_key'] as String?,
      createdAt: DateTime.utc(2026, 11, 6),
    );

PendingSyncChange _parent(String action) => PendingSyncChange(
    localId: 'parent-$action',
    entityType: 'pet',
    entityId: 'pet',
    action: action,
    updatedAt: DateTime.utc(2026, 11, 6),
    data: {'id': 'pet', 'name': 'Pet'});

ProviderContainer _container(_Harness h) => ProviderContainer(overrides: [
      sessionProvider
          .overrideWith((ref) => SessionNotifier(backendUrl: _backend)),
      accountApiClientProvider.overrideWithValue(h.api),
      accountStorageScopeProvider.overrideWithValue(h.scope),
      databaseProvider.overrideWithValue(h.db),
      nativeMediaStoreProvider.overrideWithValue(h.media),
      syncChangeStoreProvider.overrideWithValue(h.store),
    ]);

class _Harness {
  _Harness(this.directory, this.scope) {
    transport = MockClient(_respond);
    api = ApiClient(
        baseUrl: _backend,
        httpClient: transport,
        tokenProvider: () async {
          await onToken?.call();
          return 'test-token';
        });
  }

  static Future<_Harness> open({AccountStorageScope? scope}) async {
    final h = _Harness(
        await Directory.systemTemp.createTemp('haypet-media-producer-'),
        scope ?? _scope);
    await h.bind();
    await h.pet('pet');
    return h;
  }

  final Directory directory;
  final AccountStorageScope scope;
  late final http.Client transport;
  late final ApiClient api;
  late AppDatabase db;
  late _Transactions transactions;
  late _ObservedMediaStore media;
  late DriftPhotoRepository local;
  late DriftSyncChangeStore store;
  late SyncingPhotoRepository repository;
  bool available = false, active = true, loseCompletion = false;
  Object? mediaError;
  int? mediaStatus, pushStatus;
  String? pushReason;
  Map<String, dynamic> receiptPatch = {};
  Future<void> Function()? onToken, afterComplete;
  Future<void> Function(http.Request)? beforeMedia;
  final requests = <http.Request>[];
  final events = <String>[];
  final keys = <String>[];
  final tasks = <String, _UploadTask>{};
  int chunkCount = 0;

  Future<void> bind() async {
    transactions = _Transactions();
    db = AppDatabase(
        NativeDatabase(File('${directory.path}/${scope.databaseFileName}'))
            .interceptWith(transactions));
    media = _ObservedMediaStore(db,
        scope: scope,
        directory: directory,
        isCurrentSession: () => active,
        checkOutsideTransaction: transactions.checkIdle);
    local = DriftPhotoRepository(db, media: media);
    store = DriftSyncChangeStore(db, scope: scope, media: media);
    await store.listPending();
    repository = repositoryWith(media);
  }

  SyncingPhotoRepository repositoryWith(NativeMediaStore media) =>
      SyncingPhotoRepository(
          local: local,
          remote: ApiPhotoRepository(api),
          database: db,
          media: media,
          changeStore: store,
          hasRemoteSession: () async => available,
          isCurrentSession: () => active);

  SyncEngine get engine =>
      SyncEngine(apiClient: api, store: store, isCurrentSession: () => active);

  Future<Map<String, dynamic>> upload(
          {String petId = 'pet',
          String filename = 'picked.png',
          List<int> bytes = _bytes}) =>
      repository.uploadMedia(petId, filename: filename, bytes: bytes);

  Future<PetPhoto> createPending(Map<String, dynamic> upload,
      {String source = 'manual'}) async {
    final saved = await recoverSavedRecord<PetPhoto>(
        () => repository.createPhoto('pet', _photo(upload, source: source)));
    expect(saved.warning, SavedRecordCreation.warning);
    return saved.record;
  }

  Future<void> pet(String id) => db
      .into(db.petRows)
      .insert(PetRowsCompanion.insert(
          id: id,
          name: 'Pet',
          createdAt: DateTime.utc(2026, 11, 6),
          updatedAt: DateTime.utc(2026, 11, 6)))
      .then((_) {});

  Future<void> suppressPet() async {
    await db.into(db.petDeletionRows).insert(PetDeletionRowsCompanion.insert(
        petId: 'pet',
        namespace: scope.namespace,
        requestJson: '{}',
        childIdsJson: '{}'));
  }

  String source(NativeMediaRow row) =>
      'local-media://${scope.namespace}/${row.id}.${row.extension}';

  Future<http.Response> _respond(http.Request request) async {
    transactions.checkIdle();
    requests.add(request);
    final path = request.url.path;
    if (path.contains('/media/')) {
      // Verify production staging, not just an in-memory mock result, before HTTP.
      final rows = await db.select(db.nativeMediaRows).get();
      expect(rows, isNotEmpty);
      for (final row in rows) {
        expect(await media.readLocalBytes(source(row)), isNotEmpty);
      }
      await beforeMedia?.call(request);
      if (mediaError != null) throw mediaError!;
      if (mediaStatus != null) return http.Response('{}', mediaStatus!);
      if (path.endsWith('/upload-sessions')) {
        events.add('media:session');
        final input = jsonDecode(request.body) as Map<String, dynamic>;
        final key = input['upload_key'] as String;
        keys.add(key);
        final task = tasks.putIfAbsent(
            key, () => _UploadTask('s${tasks.length}', input));
        expect(input, task.input);
        return _json({
          ...input,
          'id': task.id,
          'chunk_size': 100,
          'received': task.received ? [0] : [],
          'state': task.receipt == null ? 'uploading' : 'completed',
          'result': task.receipt
        });
      }
      final task =
          tasks.values.singleWhere((task) => path.contains('/${task.id}/'));
      if (path.contains('/chunks/')) {
        events.add('media:chunk');
        chunkCount++;
        expect(request.bodyBytes, _bytes);
        task.received = true;
        return _json({});
      }
      if (path.endsWith('/complete')) {
        events.add('media:complete');
        task.receipt = {
          'name': 'stored.jpg',
          'type': 'image',
          'mime_type': 'image/jpeg',
          'url': '/uploads/${scope.userId}/pet/${task.id}.jpg',
          'storage_key': '${scope.userId}/pet/${task.id}.jpg',
          'size_bytes': 3,
          'original_size_bytes': _bytes.length,
          'input_sha256': task.input['sha256'],
          'stored_sha256': sha256.convert([8, 9, 10]).toString(),
          'compressed': true,
          ...receiptPatch,
        };
        await afterComplete?.call();
        if (loseCompletion) {
          loseCompletion = false;
          throw http.ClientException('Lost completion response');
        }
        return _json(task.receipt!);
      }
    }
    if (path.endsWith('/sync/push')) {
      final changes = ((jsonDecode(request.body) as Map)['changes'] as List)
          .cast<Map<String, dynamic>>();
      for (final change in changes) {
        events.add('push:${change['entity_type']}');
        expect(jsonEncode(change), isNot(contains('local-media:')));
      }
      if (pushStatus != null) return http.Response('{}', pushStatus!);
      return _json({
        'results': changes
            .map((change) => {
                  'entity_type': change['entity_type'],
                  'entity_id': change['entity_id'],
                  'status': pushReason == null ? 'accepted' : 'rejected',
                  if (pushReason != null) 'reason': pushReason,
                })
            .toList()
      });
    }
    throw StateError('Unexpected request ${request.method} $path');
  }

  Future<void> reopen() async {
    await db.close();
    await bind();
  }

  Future<void> close() async {
    transport.close();
    await db.close();
    await directory.delete(recursive: true);
  }
}

http.Response _json(Object value) => http.Response(jsonEncode(value), 200,
    headers: {'content-type': 'application/json'});

class _UploadTask {
  _UploadTask(this.id, this.input);
  final String id;
  final Map<String, dynamic> input;
  bool received = false;
  Map<String, dynamic>? receipt;
}

class _ObservedMediaStore extends NativeMediaStore {
  _ObservedMediaStore(super.database,
      {required super.scope,
      super.directory,
      super.isCurrentSession,
      required this.checkOutsideTransaction});
  final void Function() checkOutsideTransaction;
  Future<void> Function()? afterStage;
  int staged = 0;

  @override
  Future<Map<String, dynamic>> stage(String petId,
      {required String filename, required List<int> bytes}) async {
    checkOutsideTransaction();
    final result = await super.stage(petId, filename: filename, bytes: bytes);
    staged++;
    await afterStage?.call();
    return result;
  }

  @override
  Future<Map<String, dynamic>> upload(
      String source, ApiPhotoRepository remote) {
    checkOutsideTransaction();
    return super.upload(source, remote);
  }

  @override
  Future<Uint8List?> readLocalBytes(String source) {
    checkOutsideTransaction();
    return super.readLocalBytes(source);
  }
}

class _Transactions extends QueryInterceptor {
  final _active = <TransactionExecutor>{};
  void checkIdle() => expect(_active, isEmpty,
      reason: 'File IO and HTTP must not run in a business transaction');

  @override
  TransactionExecutor beginTransaction(QueryExecutor parent) {
    final transaction = super.beginTransaction(parent);
    _active.add(transaction);
    return transaction;
  }

  @override
  Future<void> commitTransaction(TransactionExecutor inner) async {
    try {
      await super.commitTransaction(inner);
    } finally {
      _active.remove(inner);
    }
  }

  @override
  Future<void> rollbackTransaction(TransactionExecutor inner) async {
    try {
      await super.rollbackTransaction(inner);
    } finally {
      _active.remove(inner);
    }
  }
}
