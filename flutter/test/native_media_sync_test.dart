import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/models/event_record.dart';
import 'package:haypet_mobile/models/expense_record.dart';
import 'package:haypet_mobile/models/photo.dart';
import 'package:haypet_mobile/models/sync_change.dart';
import 'package:haypet_mobile/models/weight_record.dart';
import 'package:haypet_mobile/repositories/drift_event_repository.dart';
import 'package:haypet_mobile/repositories/drift_expense_repository.dart';
import 'package:haypet_mobile/repositories/drift_photo_repository.dart';
import 'package:haypet_mobile/repositories/drift_weight_repository.dart';
import 'package:haypet_mobile/repositories/record_sync_coordinator.dart';
import 'package:haypet_mobile/services/account_storage_scope.dart';
import 'package:haypet_mobile/services/media_access_service.dart';
import 'package:haypet_mobile/services/native_media_store.dart';
import 'package:haypet_mobile/services/native_media_sync.dart';
import 'package:haypet_mobile/services/sync_change_builder.dart';
import 'package:haypet_mobile/services/sync_media_references.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _base = 'https://native-media-sync.test/api/v1';
final _scope =
    AccountStorageScope.account(backendUrl: _base, userId: 'account-a');
final _version = DateTime.utc(2026, 11, 6, 8, 9, 10, 123, 456);
const _bytes = [1, 2, 3, 4, 5];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Harness h;
  setUp(() async {
    h = _Harness(await Directory.systemTemp.createTemp('haypet-media-sync-'));
    await h.open();
    await h.pet('pet');
    await h.db
        .into(h.db.syncOutboxStates)
        .insert(SyncOutboxStatesCompanion.insert(namespace: _scope.namespace));
  });
  tearDown(() => h.dispose());

  test('reference guard is field-scoped, deduplicated and delete-aware', () {
    const source = 'local-media://namespace/id.png';
    final event = _change('event', {
      'images': [source, source, '/uploads/a/p/a.png'],
      'notes': 'file:///private/note.txt',
      'description': source,
      'metadata': {'audio_id': 'photo-a', 'audio_name': source},
    });
    expect(pendingMediaReferences(event), {source});
    expect(hasDeviceOnlyMediaReferences(event), isTrue);
    expect(pendingMediaReferences(event.copyWith(action: 'delete')), isEmpty);
    expect(hasDeviceOnlyMediaReferences(event.copyWith(action: 'delete')),
        isFalse);
    final ordinary = event.copyWith(data: {...event.data!, 'images': []});
    expect(pendingMediaReferences(ordinary), isEmpty);
    expect(hasDeviceOnlyMediaReferences(ordinary), isFalse);
    expect(
        pendingMediaReferences(_change('pet', {
          'avatar_url': source,
          'cover_url': source,
          'notes': 'local://ordinary',
        })),
        {source});
    expect(
        pendingMediaReferences(_change('settings', {'url': source})), isEmpty);
    expect(pendingMediaReferences(_change('photo', {'url': source})), {source});
    for (final value in [' LOCAL-MEDIA:bad', 'local://p/a', 'FILE:///tmp/a']) {
      expect(hasDeviceOnlyMediaReferences(_change('photo', {'url': value})),
          isTrue);
      expect(
          pendingMediaReferences(_change('photo', {'url': value})).isNotEmpty,
          isManagedLocalMedia(value));
    }
    expect(
        pendingMediaReferences(_change('photo', {'url': ' LOCAL-MEDIA:bad'})),
        {' LOCAL-MEDIA:bad'});
  });

  test('no local media and deletes return the identical change without IO',
      () async {
    for (final change in [
      _change('event', {
        'images': [],
        'metadata': {
          'audio_id': 'pending-audio',
          'audio_name': 'local-media:ordinary',
          'played_seconds': 12,
        }
      }),
      _change('photo', {'url': '/uploads/account-a/pet/existing.wav'}),
      _change('weight', {
        'images': ['local-media:bad']
      }).copyWith(action: 'delete'),
    ]) {
      expect(await h.sync.prepare(change, h.client()), same(change));
    }
    expect(h.server.requests, 0);
    expect(await h.db.select(h.db.nativeMediaStates).get(), isEmpty);
  });

  for (final type in ['weight', 'expense', 'event', 'photo']) {
    test('$type maps only media and preserves exact identity across reopen',
        () async {
      final local = await h.stage();
      final change = await h.save(type, [local],
          notes: 'User text $local',
          metadata: {
            'audio_id': 'lesson-photo',
            'audio_name': local,
            'played_seconds': 7,
            'nested': {'url': local},
          });
      final original = jsonEncode(change.toJson());
      final sequence = (await h.queued()).sequence;
      final result = await h.prepare(change);
      expect(result, isNotNull);
      expect(result!.localId, change.localId);
      expect(result.updatedAt, change.updatedAt);
      expect(result.retryCount, change.retryCount);
      expect(result.lastError, change.lastError);
      expect(result.deviceId, change.deviceId);
      expect(jsonEncode(change.toJson()), original);
      expect(pendingMediaReferences(result), isEmpty);
      expect((await h.queued()).sequence, sequence);
      expect((await h.queued()).snapshotJson, jsonEncode(result.toJson()));
      final data = await h.business(type);
      if (type == 'photo') {
        expect(data!['url'], result.data!['url']);
        expect(data['name'], 'User text $local');
        expect(data['tags'], ['keep-tag']);
        expect(data['is_favorite'], isTrue);
        expect(data['metadata']['audio_name'], local);
      } else {
        expect(data!['images'], result.data!['images']);
        expect(data['notes'], 'User text $local');
        if (type == 'event') expect(data['metadata'], change.data!['metadata']);
      }
      await h.reopen();
      expect((await h.queued()).snapshotJson, jsonEncode(result.toJson()));
      expect(await h.store.readLocalBytes(local), _bytes);
      final requests = h.server.requests;
      expect(await h.prepare(result), same(result));
      expect(h.server.requests, requests);
    });
  }

  test('multiple references upload once each and preserve mixed order',
      () async {
    final a = await h.stage();
    final b = await h.stage(filename: 'second.png');
    final change =
        await h.save('event', [a, '/uploads/account-a/pet/existing.png', b, a]);
    final mapped = (await h.prepare(change))!;
    final images = mapped.data!['images'] as List;
    expect(images[0], images[3]);
    expect(images[1], '/uploads/account-a/pet/existing.png');
    expect(images[2], isNot(images[0]));
    expect(h.server.sessions, hasLength(2));
    expect(h.server.chunks, 2);
    expect(h.server.keys, hasLength(2));
  });

  test('partial photo snapshot preserves cached user metadata', () async {
    final local = await h.stage();
    final full = await h.save('photo', [
      local
    ], metadata: {
      'custom': {'name': 'keep'},
      'lesson': 'course-a',
    });
    final partial = full.copyWith(
        action: 'update',
        data: {
          'pet_id': 'pet',
          'url': local,
        },
        lastError: full.lastError);
    await h.queue(partial);
    final mapped = (await h.prepare(partial))!;
    final row = (await h.business('photo'))!;
    expect(mapped.action, 'update');
    expect(mapped.data!['metadata']['custom'], {'name': 'keep'});
    expect(row['metadata']['custom'], {'name': 'keep'});
    expect(row['metadata']['lesson'], 'course-a');
    expect(row['name'], full.data!['name']);
    expect(row['duration_seconds'], 19);
  });

  for (final type in ['weight', 'expense', 'event', 'photo']) {
    test('$type update preserves the original microsecond request identity',
        () async {
      final local = await h.stage();
      final original = await h.save(type, [local]);
      final change = original.copyWith(
          localId: '$type:record:update:${_version.microsecondsSinceEpoch}',
          action: 'update',
          lastError: original.lastError);
      await h.queue(change);
      final result = (await h.prepare(change))!;
      expect(result.action, 'update');
      expect(result.localId, change.localId);
      expect(result.updatedAt.microsecondsSinceEpoch,
          change.updatedAt.microsecondsSinceEpoch);
      expect(result.data!['created_at'], change.data!['created_at']);
      expect(result.data!['updated_at'], change.data!['updated_at']);
    });
  }

  test('photo adopts processed fields without overwriting user fields',
      () async {
    final local = await h.stage();
    final change = await h.save('photo', [
      local
    ], metadata: {
      'custom': {'name': 'keep'},
      'width': 9999,
      'height': 9999,
      'thumbnail_url': 'local://old-thumb',
      'thumbnail_storage_key': 'old',
      'compressed': false,
      'original_size_bytes': 9999,
    });
    final mapped = (await h.prepare(change))!;
    final photo = (await h.business('photo'))!;
    expect(photo['size_bytes'], 3);
    expect(photo['mime_type'], 'image/webp');
    expect(photo['type'], 'image');
    expect(photo['storage_key'], mapped.data!['storage_key']);
    expect(photo['duration_seconds'], 19);
    expect(photo['name'], change.data!['name']);
    expect(photo['metadata']['custom'], {'name': 'keep'});
    expect(photo['metadata']['width'], 32);
    expect(photo['metadata']['height'], 24);
    expect(photo['metadata']['original_size_bytes'], _bytes.length);
    expect(photo['metadata']['compressed'], isTrue);
    expect(photo['metadata']['thumbnail_url'],
        startsWith('/uploads/account-a/pet/'));
    final original = await h.db.select(h.db.nativeMediaRows).getSingle();
    expect(original.sizeBytes, _bytes.length);
    expect(original.mimeType, 'image/png');
    expect(await h.store.readLocalBytes(local), _bytes);
  });

  test('course audio keeps duration and clears stale generated thumbnails',
      () async {
    final local = await h.stage(filename: 'lesson.wav');
    final change = await h.save('photo', [
      local
    ], metadata: {
      'lesson': 'keep',
      'thumbnail_url': 'local://old',
      'thumbnail_storage_key': 'old',
      'width': 100,
      'height': 80,
    });
    final mapped = (await h.prepare(change))!;
    expect(mapped.data!['type'], 'audio');
    expect(mapped.data!['mime_type'], 'audio/wav');
    expect(mapped.data!['duration_seconds'], 19);
    expect(mapped.data!['metadata']['lesson'], 'keep');
    expect(mapped.data!['metadata']['thumbnail_url'], isNull);
    expect(mapped.data!['metadata']['thumbnail_storage_key'], isNull);
    expect(mapped.data!['metadata']['width'], isNull);
    expect(mapped.data!['metadata']['height'], isNull);
  });

  for (final phase in ['business', 'outbox', 'before-commit', 'after-commit']) {
    test('$phase failure retains bytes/receipt and atomic row/outbox state',
        () async {
      final local = await h.stage();
      final change = await h.save('photo', [local]);
      h.fault.mode = phase;
      await expectLater(h.prepare(change),
          throwsA(anyOf(isA<StateError>(), isA<CouldNotRollBackException>())));
      await h.reopen();
      final indexed = await h.db.select(h.db.nativeMediaRows).getSingle();
      expect(indexed.receiptJson, isNotNull);
      expect(await h.store.readLocalBytes(local), _bytes);
      final queued = PendingSyncChange.fromJson(
          jsonDecode((await h.queued()).snapshotJson) as Map<String, dynamic>);
      final photo = (await h.business('photo'))!;
      expect(photo['url'], queued.data!['url']);
      if (phase == 'after-commit') {
        expect(pendingMediaReferences(queued), isEmpty);
      } else {
        expect(queued.toJson(), change.toJson());
        final mapped = await h.prepare(queued);
        expect(mapped, isNotNull);
      }
      expect(h.server.chunks, 1);
      expect(h.server.keys.toSet(), {indexed.uploadKey});
    });
  }

  test('completion response loss resumes the same key after file reopen',
      () async {
    final local = await h.stage();
    final change = await h.save('weight', [local]);
    h.server.loseCompletion = true;
    await expectLater(h.prepare(change), throwsA(isA<http.ClientException>()));
    expect((await h.queued()).snapshotJson, jsonEncode(change.toJson()));
    await h.reopen();
    expect(await h.prepare(change), isNotNull);
    expect(h.server.sessions, hasLength(1));
    expect(h.server.keys.toSet(), hasLength(1));
    expect(h.server.chunks, 1);
  });

  test('second upload failure retains first receipt with no partial mapping',
      () async {
    final a = await h.stage();
    final b = await h.stage(filename: 'second.png');
    final change = await h.save('expense', [a, b]);
    h.server.failFilename = 'second.png';
    await expectLater(h.prepare(change), throwsA(isA<ApiException>()));
    expect((await h.queued()).snapshotJson, jsonEncode(change.toJson()));
    expect((await h.business('expense'))!['images'], [a, b]);
    expect(
        (await h.db.select(h.db.nativeMediaRows).get())
            .where((row) => row.receiptJson != null),
        hasLength(1));
    await h.reopen();
    h.server.failFilename = null;
    expect(await h.prepare(change), isNotNull);
    expect(h.server.chunks, 2);
    expect(h.server.sessions, hasLength(2));
  });

  for (final mutation in ['edit', 'delete', 'dequeue', 'retry', 'row-only']) {
    test('concurrent $mutation cannot be overwritten or resurrected', () async {
      final local = await h.stage();
      final change = await h.save('weight', [local]);
      h.server.afterComplete = () => guardRecordCache(h.db, () async {
            if (mutation == 'edit') {
              await h.save('weight', [], notes: 'new edit');
            } else if (mutation == 'delete') {
              await h.db.delete(h.db.weightRows).go();
              await h.queue(
                  change.copyWith(action: 'delete', data: {'pet_id': 'pet'}));
            } else if (mutation == 'dequeue') {
              await h.db.delete(h.db.syncOutboxRows).go();
            } else if (mutation == 'retry') {
              await h.queue(
                  change.copyWith(retryCount: 9, lastError: 'new error'));
            } else {
              await h.db.update(h.db.weightRows).write(
                  const WeightRowsCompanion(notes: Value('row-only edit')));
            }
          });
      expect(
          await h.prepare(change).timeout(const Duration(seconds: 3)), isNull);
      final row = await h.business('weight');
      if (mutation == 'delete') {
        expect(row, isNull);
      } else if (mutation == 'edit') {
        expect(row!['notes'], 'new edit');
        expect(row['images'], isEmpty);
      } else if (mutation == 'row-only') {
        expect(row!['notes'], 'row-only edit');
        expect(row['images'], [local]);
      } else {
        expect(row!['images'], [local]);
      }
      if (mutation == 'dequeue') {
        expect(await h.db.select(h.db.syncOutboxRows).get(), isEmpty);
      }
      if (mutation == 'retry') {
        expect(jsonDecode((await h.queued()).snapshotJson)['retry_count'], 9);
      }
      expect((await h.db.select(h.db.nativeMediaRows).getSingle()).receiptJson,
          isNotNull);
      expect(await h.store.readLocalBytes(local), _bytes);
    });
  }

  test('stale row fields reject before upload even when version is unchanged',
      () async {
    final local = await h.stage();
    final change = await h.save('photo', [local]);
    await h.db
        .update(h.db.photoRows)
        .write(const PhotoRowsCompanion(name: Value('new name')));
    expect(await h.prepare(change), isNull);
    expect(h.server.requests, 0);
    expect((await h.queued()).snapshotJson, jsonEncode(change.toJson()));
  });

  test('new exact snapshot reuses the receipt retained after a concurrent edit',
      () async {
    final local = await h.stage();
    final old = await h.save('weight', [local]);
    late PendingSyncChange newer;
    h.server.afterComplete = () async {
      newer = await h.save('weight', [local], notes: 'newer text');
    };
    expect(await h.prepare(old), isNull);
    final key = (await h.db.select(h.db.nativeMediaRows).getSingle()).uploadKey;
    await h.reopen();
    h.server.afterComplete = null;
    final result = (await h.prepare(newer))!;
    expect(result.data!['notes'], 'newer text');
    expect(h.server.keys.toSet(), {key});
    expect(h.server.chunks, 1);
    expect((await h.business('weight'))!['images'], result.data!['images']);
  });

  for (final field in ['name', 'tags', 'metadata', 'delete']) {
    test('photo $field changed during upload cannot be overwritten', () async {
      final local = await h.stage();
      final change = await h.save('photo', [local]);
      h.server.afterComplete = () async {
        if (field == 'delete') {
          await h.db.delete(h.db.photoRows).go();
          return;
        }
        await h.db.update(h.db.photoRows).write(PhotoRowsCompanion(
              name: field == 'name'
                  ? const Value('edited')
                  : const Value.absent(),
              tagsJson: field == 'tags'
                  ? const Value('["new-tag"]')
                  : const Value.absent(),
              metadataJson: field == 'metadata'
                  ? const Value('{"user":"edited"}')
                  : const Value.absent(),
            ));
      };
      expect(await h.prepare(change), isNull);
      final row = await h.business('photo');
      if (field == 'delete') {
        expect(row, isNull);
      } else {
        expect(row!['url'], local);
        expect(
            row[field],
            field == 'name'
                ? 'edited'
                : field == 'tags'
                    ? ['new-tag']
                    : {'user': 'edited'});
      }
      expect((await h.queued()).snapshotJson, jsonEncode(change.toJson()));
      expect((await h.db.select(h.db.nativeMediaRows).getSingle()).receiptJson,
          isNotNull);
    });
  }

  test('upload does not hold the file database transaction or cache gate',
      () async {
    final local = await h.stage();
    final change = await h.save('weight', [local]);
    final peer = AppDatabase(
        NativeDatabase(File('${h.directory.path}/${_scope.databaseFileName}')));
    addTearDown(peer.close);
    await peer.customSelect('SELECT 1').get();
    h.server.afterComplete = () => guardRecordCache(h.db, () async {
          await peer
              .update(peer.weightRows)
              .write(const WeightRowsCompanion(notes: Value('peer edit')));
        }).timeout(const Duration(seconds: 3));
    expect(await h.prepare(change), isNull);
    expect((await h.business('weight'))!['notes'], 'peer edit');
    expect((await h.queued()).snapshotJson, jsonEncode(change.toJson()));
  });

  test('caller map mutations during HTTP do not change the captured request',
      () async {
    final local = await h.stage();
    final change = await h.save('event', [local], notes: 'original notes');
    h.server.afterComplete = () async {
      change.data!['notes'] = 'mutated caller';
      (change.data!['images'] as List).clear();
    };
    final result = (await h.prepare(change))!;
    expect(result.data!['notes'], 'original notes');
    expect(result.data!['images'], hasLength(1));
    expect((await h.business('event'))!['notes'], 'original notes');
  });

  test('two simultaneous preparations map once without duplicate chunks',
      () async {
    final local = await h.stage();
    final change = await h.save('event', [local]);
    final entered = Completer<void>();
    final release = Completer<void>();
    h.server.afterComplete = () async {
      if (!entered.isCompleted) entered.complete();
      await release.future;
    };
    final first = h.prepare(change);
    await entered.future;
    final second = await h.prepare(change);
    release.complete();
    final results = [await first, second];
    expect(results.whereType<PendingSyncChange>(), hasLength(1));
    expect(h.server.chunks, 1);
    expect(h.server.sessions, hasLength(1));
  });

  for (final boundary in ['token', 'chunk-token', 'completion', 'mapping']) {
    test('session switch at $boundary stops publication and preserves work',
        () async {
      final local = await h.stage();
      final change = await h.save('photo', [local]);
      var tokens = 0;
      final client = h.client(tokenProvider: () async {
        tokens++;
        if ((boundary == 'token' && tokens == 1) ||
            (boundary == 'chunk-token' && tokens == 2)) {
          h.active = false;
        }
        return 'test-token';
      });
      if (boundary == 'completion') {
        h.server.afterComplete = () async {
          h.active = false;
        };
      }
      if (boundary == 'mapping') {
        h.fault.onBusinessWrite = () {
          h.active = false;
        };
      }
      expect(
          await h.sync
              .prepare(change, client, isCurrentSession: () => h.active),
          isNull);
      h.active = true;
      expect((await h.queued()).snapshotJson, jsonEncode(change.toJson()));
      expect((await h.business('photo'))!['url'], local);
      expect(await h.store.readLocalBytes(local), _bytes);
      if (boundary == 'token') expect(h.server.requests, 0);
      if (boundary == 'chunk-token') expect(h.server.chunks, 0);
      if (boundary == 'completion' || boundary == 'mapping') {
        expect(
            (await h.db.select(h.db.nativeMediaRows).getSingle()).receiptJson,
            isNotNull);
      }
    });
  }

  test('all reference ownership is checked before uploading any member',
      () async {
    await h.pet('other-pet');
    final a = await h.stage();
    final b = await h.stage(petId: 'other-pet');
    final change = await h.save('event', [a, b]);
    await expectLater(h.prepare(change), throwsA(isA<MediaAccessException>()));
    expect(h.server.requests, 0);
    expect((await h.queued()).snapshotJson, jsonEncode(change.toJson()));
  });

  test('foreign namespace, backend, marker and injected store fail closed',
      () async {
    final local = await h.stage();
    final other = AccountStorageScope.account(backendUrl: _base, userId: 'b');
    final foreign = local.replaceFirst(_scope.namespace, other.namespace);
    final wrongRef = await h.save('weight', [foreign]);
    await expectLater(
        h.prepare(wrongRef), throwsA(isA<MediaAccessException>()));
    final change = await h.save('weight', [local]);
    await expectLater(
        h.sync.prepare(change, h.client(base: 'https://other.test/api/v1')),
        throwsA(isA<MediaAccessException>()));
    expect(() => NativeMediaSync(h.db, scope: other, media: h.store),
        throwsArgumentError);
    final otherDb = AppDatabase.memory();
    addTearDown(otherDb.close);
    expect(() => NativeMediaSync(otherDb, scope: _scope, media: h.store),
        throwsArgumentError);
    await h.db
        .update(h.db.syncOutboxStates)
        .write(SyncOutboxStatesCompanion(namespace: Value(other.namespace)));
    await expectLater(h.prepare(change), throwsA(isA<MediaAccessException>()));
    expect(h.server.requests, 0);
  });

  test('malformed and unmanaged device references never reach HTTP', () async {
    final local = await h.stage();
    for (final source in [
      '$local?query=1',
      local.replaceFirst('local-media:', 'LOCAL-MEDIA:'),
      'local://pet/missing.png',
      'file:///tmp/missing.png',
    ]) {
      final change = await h.save('weight', [local, source]);
      await expectLater(h.prepare(change), throwsA(anything));
    }
    expect(h.server.requests, 0);
  });

  test('missing bytes retain the business row, outbox and index', () async {
    final local = await h.stage();
    final change = await h.save('expense', [local]);
    await File.fromUri(Uri.parse((await h.store.readLocalUrl(local))!))
        .delete();
    await expectLater(h.prepare(change), throwsA(isA<MediaAccessException>()));
    expect((await h.queued()).snapshotJson, jsonEncode(change.toJson()));
    expect((await h.business('expense'))!['images'], [local]);
    expect(await h.db.select(h.db.nativeMediaRows).get(), hasLength(1));
    expect(h.server.requests, 0);
  });

  test('unconfirmed parent blocks media without creating a parent', () async {
    final local = await h.stage();
    final change = await h.save('weight', [local]);
    await h.queue(_change('pet', {'id': 'pet', 'name': 'Pet'}, id: 'pet'));
    expect(await h.prepare(change), isNull);
    expect(h.server.requests, 0);
    expect(await h.db.select(h.db.syncOutboxRows).get(), hasLength(2));
    await expectLater(
        h.sync.prepare(
            _change('pet', {'avatar_url': local}, id: 'pet'), h.client()),
        throwsUnsupportedError);
  });

  test('parent work queued during upload defers mapping to the engine',
      () async {
    final local = await h.stage();
    final change = await h.save('weight', [local]);
    h.server.afterComplete = () =>
        h.queue(_change('pet', {'id': 'pet', 'name': 'edited'}, id: 'pet'));
    expect(await h.prepare(change), isNull);
    expect((await h.business('weight'))!['images'], [local]);
    expect(await h.db.select(h.db.syncOutboxRows).get(), hasLength(2));
    expect(h.server.sessions, hasLength(1));
  });

  test('missing cached parent does not allocate or upload anything', () async {
    final local = await h.stage();
    final change = await h.save('event', [local]);
    await h.db.delete(h.db.petRows).go();
    expect(await h.prepare(change), isNull);
    expect(h.server.requests, 0);
    expect((await h.queued()).snapshotJson, jsonEncode(change.toJson()));
  });

  test('parent deletion during transfer retains receipt without mapping',
      () async {
    final local = await h.stage();
    final change = await h.save('photo', [local]);
    h.server.afterComplete = () async {
      await h.db.into(h.db.petDeletionRows).insert(
          PetDeletionRowsCompanion.insert(
              petId: 'pet',
              namespace: _scope.namespace,
              requestJson: '{}',
              childIdsJson: '{}'));
    };
    expect(await h.prepare(change), isNull);
    expect((await h.queued()).snapshotJson, jsonEncode(change.toJson()));
    expect((await h.business('photo'))!['url'], local);
    expect((await h.db.select(h.db.nativeMediaRows).getSingle()).receiptJson,
        isNotNull);
  });

  for (final corruption in [
    {'storage_key': 'other/pet/a.webp', 'url': '/uploads/other/pet/a.webp'},
    {
      'thumbnail_storage_key': 'account-a/other/thumb.jpg',
      'thumbnail_url': '/uploads/account-a/other/thumb.jpg'
    },
    {'original_size_bytes': 99},
    {'width': -1},
  ]) {
    test('invalid processed receipt $corruption cannot map business state',
        () async {
      final local = await h.stage();
      final change = await h.save('photo', [local]);
      h.server.receiptOverride = corruption;
      await expectLater(h.prepare(change), throwsA(anything));
      expect((await h.queued()).snapshotJson, jsonEncode(change.toJson()));
      expect((await h.business('photo'))!['url'], local);
    });
  }
}

PendingSyncChange _change(String type, Map<String, dynamic> data,
        {String id = 'record'}) =>
    PendingSyncChange(
      localId: '$type:$id:create:${_version.microsecondsSinceEpoch}',
      entityType: type,
      entityId: id,
      action: 'create',
      updatedAt: _version,
      deviceId: 'device-a',
      retryCount: 2,
      lastError: 'previous transport error',
      data: data,
    );

class _Harness {
  _Harness(this.directory);
  final Directory directory;
  final fault = _Fault();
  final server = _Server();
  final clients = <http.Client>[];
  late AppDatabase db;
  bool active = true;

  NativeMediaStore get store =>
      NativeMediaStore(db, scope: _scope, directory: directory);
  NativeMediaSync get sync => NativeMediaSync(db, scope: _scope, media: store);
  Future<void> open() async {
    db = AppDatabase(
        NativeDatabase(File('${directory.path}/${_scope.databaseFileName}'))
            .interceptWith(fault));
    await db.customSelect('SELECT 1').get();
  }

  Future<void> reopen() async {
    await db.close();
    await open();
  }

  Future<void> pet(String id) => db
      .into(db.petRows)
      .insert(PetRowsCompanion.insert(
          id: id, name: 'Pet', createdAt: _version, updatedAt: _version))
      .then((_) {});
  Future<String> stage(
          {String petId = 'pet', String filename = 'source.png'}) async =>
      (await store.stage(petId, filename: filename, bytes: _bytes))['url']
          as String;
  Future<PendingSyncChange?> prepare(PendingSyncChange change) =>
      sync.prepare(change, client(), isCurrentSession: () => active);
  Future<SyncOutboxRow> queued() => db.select(db.syncOutboxRows).getSingle();
  Future<void> queue(PendingSyncChange change) async {
    await (db.delete(db.syncOutboxRows)
          ..where((row) =>
              row.entityType.equals(change.entityType) &
              row.entityId.equals(change.entityId)))
        .go();
    await db.into(db.syncOutboxRows).insert(SyncOutboxRowsCompanion.insert(
        localId: change.localId,
        entityType: change.entityType,
        entityId: change.entityId,
        snapshotJson: jsonEncode(change.toJson())));
  }

  Future<PendingSyncChange> save(String type, List<String> images,
      {String notes = 'User title',
      Map<String, dynamic> metadata = const {}}) async {
    late PendingSyncChange change;
    switch (type) {
      case 'weight':
        final record = WeightRecord(
            id: 'record',
            petId: 'pet',
            weight: 123,
            unit: 'g',
            date: '2026-11-06',
            notes: notes,
            images: images,
            createdAt: _version,
            updatedAt: _version);
        await DriftWeightRepository(db).upsertWeight(record);
        change = weightSyncChange(record: record, action: 'create');
        break;
      case 'expense':
        final record = ExpenseRecord(
            id: 'record',
            petId: 'pet',
            amount: 25,
            category: 'food',
            date: '2026-11-06',
            notes: notes,
            images: images,
            createdAt: _version,
            updatedAt: _version);
        await DriftExpenseRepository(db).upsertExpense(record);
        change = expenseSyncChange(record: record, action: 'create');
        break;
      case 'event':
        final record = EventRecord(
            id: 'record',
            petId: 'pet',
            recordType: 'lesson',
            description: notes,
            date: '2026-11-06',
            notes: notes,
            images: images,
            metadata: metadata,
            createdAt: _version,
            updatedAt: _version);
        await DriftEventRepository(db).upsertEvent(record);
        change = eventSyncChange(record: record, action: 'create');
        break;
      case 'photo':
        final audio = images.single.endsWith('.wav');
        final photo = PetPhoto(
            id: 'record',
            petId: 'pet',
            name: notes,
            url: images.single,
            type: audio ? 'audio' : 'image',
            mimeType: audio ? 'audio/wav' : 'image/png',
            sizeBytes: _bytes.length,
            durationSeconds: 19,
            tags: const ['keep-tag'],
            isFavorite: true,
            takenAt: '2026-11-06',
            category: 'course',
            metadata: metadata,
            createdAt: _version);
        await DriftPhotoRepository(db).upsertPhoto(photo);
        change = photoSyncChange(photo: photo, action: 'create');
        break;
      default:
        throw StateError('Unknown test entity');
    }
    change = change.copyWith(
        deviceId: 'device-a',
        retryCount: 2,
        lastError: 'previous transport error');
    await queue(change);
    return change;
  }

  Future<Map<String, dynamic>?> business(String type) async {
    switch (type) {
      case 'weight':
        final row = await DriftWeightRepository(db).getWeight('pet', 'record');
        return row == null
            ? null
            : weightSyncChange(record: row, action: 'create').data;
      case 'expense':
        final row =
            await DriftExpenseRepository(db).getExpense('pet', 'record');
        return row == null
            ? null
            : expenseSyncChange(record: row, action: 'create').data;
      case 'event':
        final row = await DriftEventRepository(db).getEvent('pet', 'record');
        return row == null
            ? null
            : eventSyncChange(record: row, action: 'create').data;
      case 'photo':
        final row = await DriftPhotoRepository(db).getPhoto('pet', 'record');
        return row == null
            ? null
            : photoSyncChange(photo: row, action: 'create').data;
      default:
        throw StateError('Unknown test entity');
    }
  }

  ApiClient client(
      {String base = _base, Future<String?> Function()? tokenProvider}) {
    final httpClient = MockClient(server.handle);
    clients.add(httpClient);
    return ApiClient(
        baseUrl: base,
        httpClient: httpClient,
        tokenProvider: tokenProvider ?? () async => 'test-token');
  }

  Future<void> dispose() async {
    await db.close();
    for (final client in clients) {
      client.close();
    }
    await directory.delete(recursive: true);
  }
}

class _Fault extends QueryInterceptor {
  String? mode;
  bool wroteBusiness = false;
  void Function()? onBusinessWrite;
  @override
  Future<int> runUpdate(
      QueryExecutor executor, String statement, List<Object?> args) async {
    final result = await super.runUpdate(executor, statement, args);
    final business = ['weight_rows', 'expense_rows', 'event_rows', 'photo_rows']
        .any((table) => statement.contains('"$table"'));
    if (business) {
      wroteBusiness = true;
      onBusinessWrite?.call();
    }
    if ((business && mode == 'business') ||
        (wroteBusiness &&
            statement.contains('"sync_outbox_rows"') &&
            mode == 'outbox')) {
      mode = null;
      wroteBusiness = false;
      throw StateError('Controlled mapping write failure');
    }
    return result;
  }

  @override
  Future<void> commitTransaction(TransactionExecutor inner) async {
    final fail = wroteBusiness ? mode : null;
    wroteBusiness = false;
    if (fail != null) mode = null;
    if (fail == 'before-commit') {
      throw StateError('Controlled before-COMMIT failure');
    }
    await super.commitTransaction(inner);
    if (fail == 'after-commit') {
      throw StateError('Controlled after-COMMIT failure');
    }
  }
}

class _UploadSession {
  _UploadSession(this.id, this.input);
  final String id;
  final Map<String, dynamic> input;
  bool hasChunk = false;
  Map<String, dynamic>? result;
}

class _Server {
  final sessions = <String, _UploadSession>{};
  final keys = <String>[];
  int requests = 0, chunks = 0;
  bool loseCompletion = false;
  String? failFilename;
  Future<void> Function()? afterComplete;
  Map<String, dynamic> receiptOverride = {};

  Future<http.Response> handle(http.Request request) async {
    requests++;
    final path = request.url.path;
    Object result = {};
    if (path.endsWith('/upload-sessions')) {
      final input = jsonDecode(request.body) as Map<String, dynamic>;
      if (input['filename'] == failFilename) {
        return http.Response('{"detail":"controlled upload failure"}', 503);
      }
      final key = input['upload_key'] as String;
      keys.add(key);
      final session = sessions.putIfAbsent(
          key, () => _UploadSession('session-${sessions.length}', input));
      expect(session.input, input);
      result = {
        ...input,
        'id': session.id,
        'chunk_size': 100,
        'received': session.hasChunk ? [0] : [],
        'state': session.result == null ? 'uploading' : 'completed',
        'result': session.result
      };
    } else if (path.contains('/chunks/') || path.endsWith('/complete')) {
      final parts = path.split('/');
      final id = parts[parts.indexOf('upload-sessions') + 1];
      final session = sessions.values.singleWhere((item) => item.id == id);
      if (path.contains('/chunks/')) {
        expect(request.bodyBytes, _bytes);
        session.hasChunk = true;
        chunks++;
      } else {
        final audio = (session.input['filename'] as String).endsWith('.wav');
        final key = 'account-a/pet/${session.id}.${audio ? 'wav' : 'webp'}';
        final thumb = audio ? null : 'account-a/pet/${session.id}.thumb.jpg';
        session.result = {
          'name': session.input['filename'],
          'url': '/uploads/$key',
          'storage_key': key,
          'type': audio ? 'audio' : 'image',
          'mime_type': audio ? 'audio/wav' : 'image/webp',
          'size_bytes': 3,
          'input_sha256': session.input['sha256'],
          'stored_sha256': sha256.convert([8, 9, 10]).toString(),
          'thumbnail_url': thumb == null ? null : '/uploads/$thumb',
          'thumbnail_storage_key': thumb,
          'original_size_bytes': _bytes.length,
          'compressed': !audio,
          'width': audio ? null : 32,
          'height': audio ? null : 24,
          ...receiptOverride,
        };
        await afterComplete?.call();
        if (loseCompletion) {
          loseCompletion = false;
          throw http.ClientException('Controlled lost completion response');
        }
        result = session.result!;
      }
    } else {
      fail('Unexpected business or parent request: $path');
    }
    return http.Response(jsonEncode(result), 200,
        headers: {'content-type': 'application/json'});
  }
}
