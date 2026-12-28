import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/models/sync_change.dart';
import 'package:haypet_mobile/repositories/record_sync_coordinator.dart';
import 'package:haypet_mobile/services/account_storage_scope.dart';
import 'package:haypet_mobile/services/drift_sync_change_store.dart';
import 'package:haypet_mobile/services/native_pet_deletion_store.dart';
import 'package:haypet_mobile/services/native_remote_pet_deletion_recovery.dart';
import 'package:haypet_mobile/services/native_remote_pet_deletion_store.dart';
import 'package:haypet_mobile/services/remote_pet_deletion_recovery.dart';
import 'package:haypet_mobile/services/sync_engine.dart';
import 'package:haypet_mobile/services/sync_pull_applier_io.dart';
import 'package:haypet_mobile/utils/media_cleanup_io.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _scope = AccountStorageScope.account(
    backendUrl: 'https://remote-pet-delete.test/api/v1', userId: 'account-a');
final _time = DateTime.utc(2026, 11, 5, 1, 2, 3, 456, 789);
const _wait = Duration(seconds: 5);
const _serializer =
    ValueSerializer.defaults(serializeDateTimeValuesAsString: true);
const _childTypes = ['weight', 'expense', 'event', 'photo'];
const _tableOrder = {
  'pet_rows': 'id',
  'weight_rows': 'id',
  'expense_rows': 'id',
  'event_rows': 'id',
  'photo_rows': 'id',
  'user_tag_rows': 'id',
  'account_settings_rows': 'id',
  'sync_outbox_rows': 'sequence',
  'sync_outbox_states': 'id',
  'pet_deletion_rows': 'pet_id',
  'remote_pet_deletion_rows': 'pet_id',
  'sqlite_sequence': 'name',
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Harness h;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    h = _Harness(
        await Directory.systemTemp.createTemp('haypet-remote-pet-delete-'));
    await h.store.listPending();
    await _seedTree(h.db, 'a');
    await _seedTree(h.db, 'b');
    for (final change in [
      _change('pet', 'pet-a'),
      _change('event', 'event-b', petId: 'pet-b'),
      _change('weight', 'weight-a'),
      _change('expense', 'expense-a', petId: 'pet-a'),
      _change('event', 'event-a', petId: 'pet-a'),
      _change('event', 'checkin-a'),
      _change('photo', 'photo-a', petId: 'pet-a'),
      _change('weight', 'weight-offline', petId: 'pet-a'),
      _change('weight', 'unknown-child', action: 'delete'),
      _change('user_tag', 'tag-a'),
    ]) {
      await h.store.enqueue(change);
    }
  });

  tearDown(() => h.close());

  test('preserves the complete tree and original outbox bytes after reopen',
      () async {
    final weight = (await h.store.listPending())
        .singleWhere((row) => row.entityId == 'weight-a');
    final originalBytes = const JsonEncoder.withIndent('  ').convert({
      ...weight.toJson(),
      'legacy_extension': {'must_survive': true},
    });
    await (h.db.update(h.db.syncOutboxRows)
          ..where((row) => row.localId.equals(weight.localId)))
        .write(SyncOutboxRowsCompanion(snapshotJson: Value(originalBytes)));
    final expectedTree = await _treeJson(h.db, 'pet-a');
    final originalOutbox = await h.outbox();
    final owned = originalOutbox
        .where((row) =>
            !const {'event-b', 'unknown-child', 'tag-a'}.contains(row.entityId))
        .toList();
    final untouched = originalOutbox
        .where((row) => !owned.contains(row))
        .map((row) => row.toJson())
        .toList();
    final otherTree = await _treeJson(h.db, 'pet-b');
    final before = await h.snapshot();

    expect(await h.recovery.prepare(), 1);
    expect(h.requests, hasLength(1));
    expect(h.requests.single.url.queryParametersAll['pet_id'],
        unorderedEquals(['pet-a', 'pet-b']));
    final marker = await h.marker();
    expect(marker.namespace, _scope.namespace);
    expect(jsonDecode(marker.proofJson), _proof('pet-a'));
    expect(marker.resolvedAt, isNull);
    final saved = _object(marker.snapshotJson!);
    expect(saved, {
      ...expectedTree,
      'outbox': owned.map((row) => row.toJson()).toList(),
    });
    expect(jsonDecode(marker.childIdsJson), {
      'weight': ['weight-a', 'weight-offline'],
      'expense': ['expense-a'],
      'event': ['checkin-a', 'event-a'],
      'photo': ['photo-a'],
    });
    final task =
        _rows(saved, 'event').singleWhere((row) => row['id'] == 'event-a');
    final checkin =
        _rows(saved, 'event').singleWhere((row) => row['id'] == 'checkin-a');
    expect(checkin['parentTaskId'], task['id']);
    expect(task['totalCheckins'], 3);
    expect(task['recurrenceType'], 'daily');
    expect(task['nextDueDate'], '2026-11-06');
    expect(jsonDecode(task['metadataJson'] as String),
        {'duration': 125, 'audio': 'file:///lesson-a.mp3'});
    final photo = _rows(saved, 'photo').single;
    expect(photo['recordId'], 'weight-a');
    expect(photo['recordType'], 'weight');
    expect(photo['storageKey'], 'account-a/pet-a/photo-a.png');
    expect(photo['mimeType'], 'image/png');
    expect(photo['sizeBytes'], 12345);
    expect(jsonDecode(photo['metadataJson'] as String),
        {'width': 1920, 'height': 1080, 'original_name': 'photo-a.png'});
    final savedWeight = _rows(saved, 'outbox')
        .singleWhere((row) => row['entityId'] == 'weight-a');
    expect(savedWeight['snapshotJson'], originalBytes);
    final pending = _object(savedWeight['snapshotJson'] as String);
    expect(pending['retry_count'], 3);
    expect(pending['last_error'], 'original retry');
    expect(pending['device_id'], 'offline-device');
    expect(pending['updated_at'], _time.toIso8601String());
    expect(
        PetRow.fromJson((saved['pet'] as Map).cast<String, dynamic>(),
                serializer: _serializer)
            .updatedAt
            .microsecondsSinceEpoch,
        _time.microsecondsSinceEpoch + 1);
    expect(await _treeJson(h.db, 'pet-a'), _emptyTree);
    expect(await _treeJson(h.db, 'pet-b'), otherTree);
    expect((await h.outbox()).map((row) => row.toJson()), untouched);
    expect(await h.db.select(h.db.petDeletionRows).get(), isEmpty);
    for (final table in ['sync_outbox_states', 'sqlite_sequence']) {
      expect((await h.snapshot())[table], before[table]);
    }
    final items = await h.recovery.list();
    expect(items, hasLength(1));
    expect(items.single.petId, 'pet-a');
    expect(items.single.petName, 'Pet a');
    expect(items.single.changeId, 101);
    expect(items.single.discoveredAt, marker.discoveredAt);
    expect(items.single.pendingCount, 7);
    expect(items.single.pendingByType,
        {'pet': 1, 'weight': 2, 'expense': 1, 'event': 2, 'photo': 1});
    expect(await h.recovery.isSuppressed('pet-a'), isTrue);
    expect(await h.local.isSuppressed('pet-a'), isTrue);
    expect(await h.recovery.isSuppressed('pet-b'), isFalse);
    expect(await h.local.hasPending(), isTrue);
    final committed = await h.snapshot();
    await h.reopen();
    expect(await h.snapshot(), committed);
    expect((await h.recovery.list()).single.pendingByType,
        items.single.pendingByType);
    expect(await h.recovery.prepare(), 0);
    expect(await h.snapshot(), committed);
  });

  test('unresolved remote snapshots block media scan and cleanup after reopen',
      () async {
    expect(await h.recovery.prepare(), 1);
    await h.reopen();
    final before = await h.snapshot();
    final scan = await scanOrphanMediaFiles({}, changeStore: h.store);
    expect(scan.available, isFalse);
    expect(scan.files, isEmpty);
    expect(scan.reason, contains('恢复数据'));
    await expectLater(
        deleteOrphanMediaFiles([], changeStore: h.store), throwsStateError);
    expect(await h.snapshot(), before);
  });

  for (final duringProof in [false, true]) {
    for (final claimed in [false, true]) {
      test(
          'late sibling preserves dependency: duringProof=$duringProof, '
          'claimed=$claimed', () async {
        await h.store.replaceAll((await h.store.listPending())
            .where((row) => row.entityId != 'event-b')
            .toList());
        final before = await _treeJson(h.db, 'pet-b');
        final delayed = h.delay();
        final preparing = h.recovery.prepare();
        await delayed.started.future.timeout(_wait);
        expect(h.requests.single.url.queryParametersAll['pet_id'], ['pet-a']);
        Future<void> saveSibling() => h.store.enqueue(
            _change('event', 'checkin-b', petId: claimed ? 'pet-b' : null));
        if (duringProof) await saveSibling();
        delayed.finish(_response([_proof('pet-a')]));
        expect(await preparing.timeout(_wait), 1);
        if (!duringProof) await saveSibling();
        final result = await h.applier.applyChanges([
          {'entity_type': 'event', 'entity_id': 'event-b', 'action': 'delete'}
        ]);
        expect((result.applied, result.skipped), (0, 1));
        expect(await _treeJson(h.db, 'pet-b'), before);
        h.reply = (_) async => _response([_proof('pet-b', changeId: 102)]);
        expect(await h.recovery.prepare(), 1);
        final saved = _object((await h.marker('pet-b')).snapshotJson!);
        expect(_rows(saved, 'event').map((row) => row['id']),
            containsAll(['event-b', 'checkin-b']));
        expect(_rows(saved, 'outbox').single['entityId'], 'checkin-b');
      });
    }
  }

  test('child-first proof suppresses the tree before any new offline write',
      () async {
    await h.store.clear();
    h.reply = (_) async => _response([_proof('pet-b', changeId: 102)]);
    final page = [
      <String, dynamic>{
        'entity_type': 'event',
        'entity_id': 'event-b',
        'action': 'delete'
      }
    ];
    expect(await h.recovery.prepare(incomingChanges: page), 1);
    expect(h.requests.single.url.queryParametersAll['pet_id'], ['pet-b']);
    expect((await h.marker('pet-b')).snapshotJson, isNull);
    expect(await _treeJson(h.db, 'pet-b'), _emptyTree);
    await expectLater(
        h.store.enqueue(_change('event', 'checkin-b', petId: 'pet-b')),
        throwsStateError);
    expect((await h.applier.applyChanges(page)).skipped, 0);
  });

  test('ordinary child deletion without parent proof never suppresses a tree',
      () async {
    await h.store.clear();
    final before = await h.snapshot();
    h.reply = (_) async => _response([]);
    final page = [
      <String, dynamic>{
        'entity_type': 'event',
        'entity_id': 'event-b',
        'action': 'delete'
      }
    ];
    expect(await h.recovery.prepare(incomingChanges: page), 0);
    expect(await h.snapshot(), before);
    expect((await h.applier.applyChanges(page)).skipped, 0);
    expect(await h.local.isSuppressed('pet-b'), isFalse);
    expect(
        await (h.db.select(h.db.petRows)
              ..where((row) => row.id.equals('pet-b')))
            .getSingleOrNull(),
        isNotNull);
  });

  test('proof timeout releases push lock and ignores the eventual response',
      () async {
    final before = await h.snapshot();
    final delayed = h.delay();
    final recovery = NativeRemotePetDeletionRecovery(
        store: h.store,
        apiClient: h.api,
        isCurrentSession: () => h.active,
        evidenceTimeout: const Duration(milliseconds: 100));
    final rejected =
        expectLater(recovery.prepare(), throwsA(isA<TimeoutException>()));
    await delayed.started.future.timeout(_wait);
    var entered = false;
    final following = SyncEngine(apiClient: h.api, store: h.store)
        .withPushLock((_) async => entered = true);
    expect(entered, isFalse);
    await rejected.timeout(_wait);
    expect(await following.timeout(_wait), isTrue);
    expect(await h.snapshot(), before);
    delayed.finish(_response([_proof('pet-a')]));
    await Future<void>.delayed(Duration.zero);
    expect(await h.snapshot(), before);
    expect(h.requests, hasLength(1));
  });

  test('prepare counts each newly preserved pet and keeps list order',
      () async {
    h.reply = (_) async => _response([
          _proof('pet-b', changeId: 202),
          _proof('pet-a'),
        ]);
    expect(await h.recovery.prepare(), 2);
    final items = await h.recovery.list();
    expect(items.map((item) => item.petId), ['pet-a', 'pet-b']);
    expect(items.map((item) => item.changeId), [101, 202]);
    expect(items.map((item) => item.pendingCount), [7, 1]);
    h.reply = (_) async => _response([]);
    expect(await h.recovery.prepare(), 0);
    expect((await h.store.listPending()).map((row) => row.entityId),
        ['unknown-child', 'tag-a']);
    final committed = await h.snapshot();
    await h.reopen();
    expect(await h.snapshot(), committed);
  });

  for (final type in _childTypes) {
    test('$type cached ownership alone finds the parent for legacy tombstones',
        () async {
      await h.store.clear();
      await h.store.enqueue(_change(type, '$type-a', action: 'delete'));
      expect(await h.recovery.prepare(), 1);
      expect(h.requests.single.url.queryParametersAll['pet_id'], ['pet-a']);
      final saved = _object((await h.marker()).snapshotJson!);
      final original =
          _object(_rows(saved, 'outbox').single['snapshotJson'] as String);
      expect(original['data'], isNull);
      expect(original['action'], 'delete');
      expect(original['retry_count'], 3);
      await h.reopen();
      expect(
          await h.remote
              .pullDisposition(_pull(type, '$type-a', null, action: 'delete')),
          isTrue);
    });

    test('$type pending owner works with no cached parent or child', () async {
      await h.store.clear();
      final change = _change(type, 'uncached-$type', petId: 'uncached-pet');
      await h.store.enqueue(change);
      final before = await h.snapshot();
      final outbox = (await h.outbox()).single.toJson();
      h.reply = (_) async => _response([_proof('uncached-pet')]);
      expect(await h.recovery.prepare(), 1);
      expect(
          h.requests.single.url.queryParametersAll['pet_id'], ['uncached-pet']);
      final marker = await h.marker('uncached-pet');
      expect(_object(marker.snapshotJson!), {
        ..._emptyTree,
        'outbox': [outbox],
      });
      expect(_object(marker.childIdsJson)[type], ['uncached-$type']);
      for (final table in _tableOrder.keys.take(5)) {
        expect((await h.snapshot())[table], before[table]);
      }
      final item = (await h.recovery.list()).single;
      expect(item.petName, isNotEmpty);
      expect(item.pendingByType, {type: 1});
      final committed = await h.snapshot();
      await h.reopen();
      expect(await h.snapshot(), committed);
      expect(await h.recovery.isSuppressed('uncached-pet'), isTrue);
    });
  }

  test('unowned legacy requests never cause a lookup or data removal',
      () async {
    final unknown = (await h.store.listPending())
        .where((row) => const {'unknown-child', 'tag-a'}.contains(row.entityId))
        .toList();
    await h.store.replaceAll(unknown);
    final before = await h.snapshot();
    expect(await h.recovery.prepare(), 0);
    expect(h.requests, isEmpty);
    expect(await h.snapshot(), before);
    await h.reopen();
    expect(await h.snapshot(), before);
  });

  test('empty evidence preserves rows and outbox after reopen', () async {
    final before = await h.snapshot();
    h.reply = (_) async => _response([]);
    expect(await h.recovery.prepare(), 0);
    expect(await h.recovery.list(), isEmpty);
    expect(await h.recovery.isSuppressed('pet-a'), isFalse);
    expect(await h.snapshot(), before);
    await h.reopen();
    expect(await h.snapshot(), before);
  });

  for (final status in [404, 401, 500, 503]) {
    test('HTTP $status cannot authorize quarantine', () async {
      final before = await h.snapshot();
      h.reply = (_) async => http.Response('{"detail":"unavailable"}', status);
      await expectLater(
          h.recovery.prepare(),
          status == 404
              ? throwsStateError
              : throwsA(isA<ApiException>()
                  .having((error) => error.statusCode, 'statusCode', status)));
      expect(await h.snapshot(), before);
      await h.reopen();
      expect(await h.snapshot(), before);
    });
  }

  final invalidProofs = <String, String>{
    'invalid JSON': 'not-json',
    'missing envelope': '{}',
    'wrong list type': '{"deletions":{}}',
    'non-object entry': '{"deletions":[null]}',
    'wrong entity type': jsonEncode({
      'deletions': [
        {..._proof('pet-a'), 'entity_type': 'weight'}
      ],
    }),
    'non-delete action': jsonEncode({
      'deletions': [
        {..._proof('pet-a'), 'action': 'update'}
      ],
    }),
    'non-null data': jsonEncode({
      'deletions': [
        {..._proof('pet-a'), 'data': <String, dynamic>{}}
      ],
    }),
    'invalid change id': jsonEncode({
      'deletions': [
        {..._proof('pet-a'), 'change_id': 0}
      ],
    }),
    'invalid timestamp': jsonEncode({
      'deletions': [
        {..._proof('pet-a'), 'updated_at': '2026-02-30T00:00:00Z'}
      ],
    }),
    'unrequested owner': jsonEncode({
      'deletions': [_proof('foreign-pet')]
    }),
    'duplicate proof': jsonEncode({
      'deletions': [_proof('pet-a'), _proof('pet-a')],
    }),
    'valid then invalid proof': jsonEncode({
      'deletions': [
        _proof('pet-a'),
        {..._proof('pet-b'), 'change_id': -1}
      ],
    }),
  };
  for (final entry in invalidProofs.entries) {
    test('${entry.key} preserves every row and retry snapshot', () async {
      final before = await h.snapshot();
      h.reply = (_) async => http.Response(entry.value, 200);
      await expectLater(h.recovery.prepare(), throwsFormatException);
      expect(await h.snapshot(), before);
      await h.reopen();
      expect(await h.snapshot(), before);
    });
  }

  for (final responseStatus in [200, 401, 503]) {
    test('session change during proof rejects late HTTP $responseStatus',
        () async {
      final before = await h.snapshot();
      final delayed = h.delay();
      final rejected =
          expectLater(h.recovery.prepare().timeout(_wait), throwsStateError);
      try {
        await delayed.started.future.timeout(_wait);
        h.active = false;
      } finally {
        delayed.finish(responseStatus == 200
            ? _response([_proof('pet-a')])
            : http.Response('{}', responseStatus));
      }
      await rejected;
      expect(await h.snapshot(), before);
      await h.reopen();
      expect(await h.snapshot(), before);
    });
  }

  test('pending and cache updates during proof are captured at commit time',
      () async {
    final delayed = h.delay();
    final preparing =
        expectLater(h.recovery.prepare().timeout(_wait), completion(1));
    late List<Map<String, dynamic>> currentOutbox;
    late Map<String, dynamic> currentTree;
    try {
      await delayed.started.future.timeout(_wait);
      await guardRecordCache(
          h.db,
          () => h.db.transaction(() async {
                final old = (await h.store.listPending())
                    .singleWhere((row) => row.entityId == 'weight-a');
                await h.store.enqueue(old.copyWith(
                    action: 'update',
                    data: {'id': 'weight-a', 'pet_id': 'pet-a', 'weight': 77.5},
                    updatedAt: _time.add(const Duration(microseconds: 1)),
                    retryCount: 9,
                    lastError: 'edited during proof'));
                await (h.db.update(h.db.weightRows)
                      ..where((row) => row.id.equals('weight-a')))
                    .write(WeightRowsCompanion(
                        weight: const Value(77.5),
                        updatedAt:
                            Value(_time.add(const Duration(microseconds: 1)))));
                await h.store.enqueue(
                    _change('photo', 'photo-during-proof', petId: 'pet-a'));
                await h.db.into(h.db.photoRows).insert(
                    PhotoRowsCompanion.insert(
                        id: 'photo-during-proof',
                        petId: 'pet-a',
                        name: 'New attachment',
                        url: 'file:///new.png',
                        metadataJson: const Value('{"preserve":"new"}'),
                        createdAt: _time.add(const Duration(microseconds: 2))));
              })).timeout(_wait);
      currentTree = await _treeJson(h.db, 'pet-a');
      currentOutbox = (await h.outbox())
          .where((row) => !const {'event-b', 'unknown-child', 'tag-a'}
              .contains(row.entityId))
          .map((row) => row.toJson())
          .toList();
    } finally {
      delayed.finish(_response([_proof('pet-a')]));
    }
    await preparing;
    expect(_object((await h.marker()).snapshotJson!), {
      ...currentTree,
      'outbox': currentOutbox,
    });
    expect((await h.recovery.list()).single.pendingCount, 8);
    expect(_object((await h.marker()).childIdsJson)['photo'],
        ['photo-a', 'photo-during-proof']);
    final committed = await h.snapshot();
    await h.reopen();
    expect(await h.snapshot(), committed);
  });

  test('proof holds the shared push lock until target requests are preserved',
      () async {
    final localIds = (await h.store.listPending())
        .where((row) =>
            !const {'event-b', 'unknown-child', 'tag-a'}.contains(row.entityId))
        .map((row) => row.localId)
        .toSet();
    final delayed = h.delay();
    final preparing =
        expectLater(h.recovery.prepare().timeout(_wait), completion(1));
    late Future<void> pushing;
    try {
      await delayed.started.future.timeout(_wait);
      h.reply = (request) async {
        fail('A quarantined request reached ${request.url.path}');
      };
      pushing = expectLater(
          SyncEngine(apiClient: h.api, store: h.store)
              .pushPending(localIds: localIds)
              .timeout(_wait),
          completion(isA<SyncPushSummary>().having(
              (result) => (result.accepted, result.rejected, result.skipped),
              'empty push result',
              (0, 0, 0))));
    } finally {
      delayed.finish(_response([_proof('pet-a')]));
    }
    await preparing;
    await pushing;
    expect(h.requests, hasLength(1));
    expect((await h.recovery.list()).single.pendingCount, 7);
    final committed = await h.snapshot();
    await h.reopen();
    expect(await h.snapshot(), committed);
  });

  test('requests acknowledged during proof leave only durable suppression',
      () async {
    final submitted = (await h.store.listPending())
        .where((row) =>
            !const {'event-b', 'unknown-child', 'tag-a'}.contains(row.entityId))
        .toList();
    final delayed = h.delay();
    final preparing =
        expectLater(h.recovery.prepare().timeout(_wait), completion(1));
    try {
      await delayed.started.future.timeout(_wait);
      await h.store.reconcilePush(
          submitted: submitted,
          acknowledgedLocalIds: submitted.map((row) => row.localId).toSet());
    } finally {
      delayed.finish(_response([_proof('pet-a')]));
    }
    await preparing;
    expect((await h.marker()).snapshotJson, isNull);
    expect(await h.recovery.list(), isEmpty);
    expect(await h.local.hasPending(), isFalse);
    expect(await h.recovery.isSuppressed('pet-a'), isTrue);
    expect(await _treeJson(h.db, 'pet-a'), _emptyTree);
    final committed = await h.snapshot();
    await h.reopen();
    expect(await h.snapshot(), committed);
  });

  for (final type in _childTypes) {
    for (final duringProof in [false, true]) {
      test('$type claimed owner conflicts with cache, duringProof=$duringProof',
          () async {
        final conflict = _change(type, '$type-a', petId: 'pet-b');
        if (!duringProof) {
          await h.store.enqueue(conflict);
          final before = await h.snapshot();
          await expectLater(h.recovery.prepare(), throwsStateError);
          expect(h.requests, isEmpty);
          expect(await h.snapshot(), before);
          await h.reopen();
          expect(await h.snapshot(), before);
          return;
        }
        final delayed = h.delay();
        final rejected =
            expectLater(h.recovery.prepare().timeout(_wait), throwsStateError);
        late Map<String, List<Map<String, dynamic>>> before;
        try {
          await delayed.started.future.timeout(_wait);
          await h.store.enqueue(conflict).timeout(_wait);
          before = await h.snapshot();
        } finally {
          delayed.finish(_response([_proof('pet-a')]));
        }
        await rejected;
        expect(await h.snapshot(), before);
        await h.reopen();
        expect(await h.snapshot(), before);
      });
    }
  }

  for (final table in [
    'remote_pet_deletion_rows',
    'weight_rows',
    'expense_rows',
    'event_rows',
    'photo_rows',
    'pet_rows',
    'sync_outbox_rows',
  ]) {
    test('$table write failure rolls back the full capture after reopen',
        () async {
      final before = await h.snapshot();
      final operation =
          table == 'remote_pet_deletion_rows' ? 'INSERT' : 'DELETE';
      await h.db.customStatement(
          'CREATE TRIGGER injected BEFORE $operation ON $table '
          "BEGIN SELECT RAISE(ABORT, 'capture failure'); END");
      await expectLater(
          h.recovery.prepare(), _sqliteFailure('capture failure'));
      expect(await h.snapshot(), before);
      await h.reopen();
      expect(await h.snapshot(), before);
      await h.db.customStatement('DROP TRIGGER injected');
      expect(await h.recovery.prepare(), 1);
    });
  }

  test('a later outbox deletion failure restores previously removed entries',
      () async {
    final before = await h.snapshot();
    await h.db.customStatement(
        'CREATE TRIGGER injected BEFORE DELETE ON sync_outbox_rows '
        "WHEN OLD.entity_id = 'weight-offline' "
        "BEGIN SELECT RAISE(ABORT, 'late queue failure'); END");
    await expectLater(
        h.recovery.prepare(), _sqliteFailure('late queue failure'));
    expect(await h.snapshot(), before);
    await h.reopen();
    expect(await h.snapshot(), before);
  });

  test('second pet marker failure rolls back the first preserved tree too',
      () async {
    final before = await h.snapshot();
    h.reply = (_) async => _response([_proof('pet-a'), _proof('pet-b')]);
    await h.db.customStatement(
        'CREATE TRIGGER injected BEFORE INSERT ON remote_pet_deletion_rows '
        "WHEN NEW.pet_id = 'pet-b' "
        "BEGIN SELECT RAISE(ABORT, 'second pet failure'); END");
    await expectLater(
        h.recovery.prepare(), _sqliteFailure('second pet failure'));
    expect(await h.snapshot(), before);
    await h.reopen();
    expect(await h.snapshot(), before);
  });

  test('exact queue snapshot mismatch rolls back tree and marker writes',
      () async {
    final before = await h.snapshot();
    await h.db
        .customStatement('CREATE TRIGGER injected AFTER DELETE ON pet_rows '
            "WHEN OLD.id = 'pet-a' BEGIN "
            "UPDATE sync_outbox_rows SET snapshot_json = snapshot_json || ' ' "
            "WHERE entity_id = 'weight-a'; END");
    await expectLater(h.recovery.prepare(), throwsStateError);
    expect(await h.snapshot(), before);
    await h.reopen();
    expect(await h.snapshot(), before);
  });

  for (final outcome in ['accepted', 'skipped', 'rejected']) {
    test('intentional local deletion keeps its $outcome receipt path',
        () async {
      final original = await h.snapshot();
      final request = await h.prepareLocal('pet-a');
      final pending = await h.snapshot();
      h.reply = (httpRequest) async {
        if (httpRequest.method == 'GET') {
          expect(httpRequest.url.queryParametersAll['pet_id'], ['pet-b']);
          return _response([]);
        }
        expect(httpRequest.url.path, '/api/v1/sync/push');
        expect(jsonDecode(httpRequest.body)['changes'], [request.toPushJson()]);
        return http.Response(
            jsonEncode({
              'results': [
                {
                  'entity_type': 'pet',
                  'entity_id': 'pet-a',
                  'status': outcome,
                  if (outcome == 'skipped') 'reason': 'idempotent',
                  if (outcome == 'rejected') 'reason': 'invalid_pet_payload',
                },
              ],
            }),
            200);
      };
      expect(await h.recovery.prepare(), 0);
      expect(await h.snapshot(), pending);
      expect(await h.recovery.list(), isEmpty);
      await h.reopen();
      await SyncEngine(apiClient: h.api, store: h.store)
          .pushPending(localIds: {request.localId});
      expect(await h.db.select(h.db.remotePetDeletionRows).get(), isEmpty);
      if (outcome == 'rejected') {
        final restored = await h.snapshot();
        for (final table
            in _tableOrder.keys.where((name) => name != 'sqlite_sequence')) {
          expect(restored[table], original[table], reason: table);
        }
        expect(await h.local.isSuppressed('pet-a'), isFalse);
      } else {
        final marker = await h.db.select(h.db.petDeletionRows).getSingle();
        expect(marker.confirmed, isTrue);
        expect(marker.snapshotJson, isNull);
        expect(await _treeJson(h.db, 'pet-a'), _emptyTree);
        expect(await h.local.isSuppressed('pet-a'), isTrue);
      }
      final committed = await h.snapshot();
      await h.reopen();
      expect(await h.snapshot(), committed);
    });
  }

  test('discard rejects a wrong change id and only clears its own snapshot',
      () async {
    h.reply = (_) async => _response([_proof('pet-a'), _proof('pet-b')]);
    expect(await h.recovery.prepare(), 2);
    final item = (await h.recovery.list()).first;
    final before = await h.snapshot();
    await expectLater(
        h.recovery.discard(RemotePetRecoveryItem(
            petId: item.petId,
            petName: item.petName,
            changeId: item.changeId + 1,
            discoveredAt: item.discoveredAt,
            pendingByType: item.pendingByType)),
        throwsStateError);
    expect(await h.snapshot(), before);
    await h.reopen();
    expect(await h.snapshot(), before);
    final marker = await h.marker();
    final other = await h.marker('pet-b');
    await h.recovery.discard(item);
    final discarded = await h.marker();
    expect(discarded.snapshotJson, isNull);
    expect(discarded.resolvedAt, isNotNull);
    expect(discarded.proofJson, marker.proofJson);
    expect(discarded.childIdsJson, marker.childIdsJson);
    expect(discarded.discoveredAt, marker.discoveredAt);
    expect(discarded.namespace, marker.namespace);
    expect((await h.marker('pet-b')).toJson(), other.toJson());
    final after = await h.snapshot();
    for (final table in _tableOrder.keys
        .where((name) => name != 'remote_pet_deletion_rows')) {
      expect(after[table], before[table], reason: table);
    }
    expect((await h.recovery.list()).map((row) => row.petId), ['pet-b']);
    expect(await h.local.hasPending(), isTrue);
    expect(await h.recovery.isSuppressed('pet-a'), isTrue);
    await h.recovery.discard(item);
    expect(await h.snapshot(), after, reason: 'Discard is idempotent');
    await h.reopen();
    expect(await h.snapshot(), after);
    expect(await h.local.isSuppressed('pet-a'), isTrue);
  });

  test('discard SQL failure preserves the snapshot and suppression on reopen',
      () async {
    expect(await h.recovery.prepare(), 1);
    final item = (await h.recovery.list()).single;
    final before = await h.snapshot();
    await h.db.customStatement(
        'CREATE TRIGGER injected BEFORE UPDATE ON remote_pet_deletion_rows '
        "BEGIN SELECT RAISE(ABORT, 'discard failure'); END");
    await expectLater(
        h.recovery.discard(item), _sqliteFailure('discard failure'));
    expect(await h.snapshot(), before);
    await h.reopen();
    expect(await h.snapshot(), before);
    expect(await h.local.hasPending(), isTrue);
    expect(await h.recovery.isSuppressed('pet-a'), isTrue);
  });

  for (final discarded in [false, true]) {
    test('stale pull cannot revive tree or sparse child, discarded=$discarded',
        () async {
      expect(await h.recovery.prepare(), 1);
      if (discarded) {
        await h.recovery.discard((await h.recovery.list()).single);
      }
      await h.reopen();
      final before = await h.snapshot();
      final changes = <Map<String, dynamic>>[
        _pull('pet', 'pet-a', {'id': 'pet-a', 'name': 'Stale'}),
        _pull('pet', 'pet-a', null, action: 'delete'),
        for (final type in _childTypes) ...[
          _pull(type, 'new-$type', _childData(type, 'new-$type', 'pet-a')),
          _pull(type, '$type-a', {'notes': 'partial old update'},
              action: 'update'),
          _pull(type, '$type-a', null, action: 'delete'),
        ],
        _pull('event', 'checkin-a', null, action: 'delete'),
        _pull('weight', 'weight-offline', null, action: 'delete'),
      ];
      for (final change in changes) {
        expect(await h.remote.pullDisposition(change), isTrue);
        expect(await h.local.pullDisposition(change), isTrue);
      }
      final result = await h.applier.applyChanges(changes);
      expect((result.applied, result.skipped), (changes.length, 0));
      expect(await h.snapshot(), before);
      await h.reopen();
      expect(await h.snapshot(), before);
      final other =
          _pull('weight', 'fresh-b', _childData('weight', 'fresh-b', 'pet-b'));
      expect(await h.local.pullDisposition(other), isNull);
      final applied = await h.applier.applyChanges([other]);
      expect((applied.applied, applied.skipped), (1, 0));
      expect(
          (await h.db.select(h.db.weightRows).get())
              .any((row) => row.id == 'fresh-b' && row.petId == 'pet-b'),
          isTrue);
      expect(await _treeJson(h.db, 'pet-a'), _emptyTree);
    });

    test('new enqueue and replacement cannot revive data, discarded=$discarded',
        () async {
      expect(await h.recovery.prepare(), 1);
      if (discarded) {
        await h.recovery.discard((await h.recovery.list()).single);
      }
      await h.reopen();
      final before = await h.snapshot();
      for (final change in [
        _change('pet', 'pet-a'),
        _change('pet', 'pet-a', action: 'delete'),
        for (final type in _childTypes) ...[
          _change(type, 'new-$type', petId: 'pet-a'),
          _change(type, '$type-a', action: 'delete'),
        ],
        _change('weight', 'weight-offline', action: 'delete'),
      ]) {
        await expectLater(h.store.enqueue(change), throwsStateError);
        await expectLater(
            h.store.replaceAll([
              ...await h.store.listPending(),
              change,
            ]),
            throwsStateError);
        expect(await h.snapshot(), before);
      }
      expect(await h.local.hasPending(), !discarded);
      if (!discarded) {
        await expectLater(h.store.clear(), throwsStateError);
        await expectLater(h.store.replaceAll([]), throwsStateError);
        expect(await h.snapshot(), before);
      } else {
        await h.store.clear();
        expect(await h.store.listPending(), isEmpty);
        expect(await h.recovery.isSuppressed('pet-a'), isTrue);
      }
      final committed = await h.snapshot();
      await h.reopen();
      expect(await h.snapshot(), committed);
    });
  }

  test('a retained child id cannot be reassigned to another pet by pull',
      () async {
    expect(await h.recovery.prepare(), 1);
    final before = await h.snapshot();
    for (final type in _childTypes) {
      await expectLater(
          h.applier.applyChanges([
            _pull(type, '$type-a', _childData(type, '$type-a', 'pet-b')),
          ]),
          throwsFormatException);
    }
    expect(await h.snapshot(), before);
    await h.reopen();
    expect(await h.snapshot(), before);
  });

  for (final outcome in ['accepted', 'retry', 'definitive rejection']) {
    test('late $outcome cannot mutate quarantined original requests', () async {
      final submitted = (await h.store.listPending())
          .where((row) => !const {'event-b', 'unknown-child', 'tag-a'}
              .contains(row.entityId))
          .toList();
      expect(await h.recovery.prepare(), 1);
      await h.reopen();
      // Reused IDs on unrelated work must not make an old receipt match.
      await h.store.enqueue(submitted.first.copyWith(
          entityId: 'pet-c',
          data: {'id': 'pet-c', 'name': 'Independent'},
          updatedAt: _time.add(const Duration(microseconds: 1)),
          lastError: 'new request'));
      final before = await h.snapshot();
      await h.store.reconcilePush(
          submitted: submitted,
          acknowledgedLocalIds: outcome == 'accepted'
              ? submitted.map((row) => row.localId).toSet()
              : {},
          retryErrors: outcome == 'accepted'
              ? {}
              : {
                  for (final row in submitted)
                    row.localId: outcome == 'retry'
                        ? 'network unavailable'
                        : 'invalid_pet_payload',
                });
      expect(await h.snapshot(), before);
      expect((await h.recovery.list()).single.pendingCount, 7);
      expect(await _treeJson(h.db, 'pet-a'), _emptyTree);
      await h.reopen();
      expect(await h.snapshot(), before);
    });
  }

  test(
      'v12 to current retains local markers, raw queue and microseconds on reopen',
      () async {
    final confirmed = await h.prepareLocal('pet-b');
    await h.store.reconcilePush(
        submitted: [confirmed], acknowledgedLocalIds: {confirmed.localId});
    await _seedTree(h.db, 'c');
    await h.store.enqueue(_change('photo', 'photo-c', petId: 'pet-c'));
    await h.prepareLocal('pet-c');
    await (h.db.update(h.db.syncOutboxStates)..where((row) => row.id.equals(1)))
        .write(const SyncOutboxStatesCompanion(
            legacyQueueJson: Value('[  {"legacy":"unchanged"}  ]'),
            legacyCount: Value(41)));
    await h.db.into(h.db.accountSettingsRows).insert(
        AccountSettingsRowsCompanion.insert(
            namespace: _scope.namespace,
            snapshotJson: '{"theme":"dark"}',
            legacyJson: const Value('{ "legacy" : true }'),
            versionMicros: Value(_time.microsecondsSinceEpoch)));
    await h.db.into(h.db.userTagRows).insert(UserTagRowsCompanion.insert(
        id: 'old-tag',
        userId: 'account-a',
        scope: 'event',
        name: 'Old tag',
        normalizedName: 'old tag',
        createdAt: _time,
        updatedAt: _time.add(const Duration(microseconds: 1)),
        deletedAt: Value(_time.add(const Duration(microseconds: 2)))));
    final before = await h.snapshot();
    expect(before['pet_deletion_rows']!.map((row) => row['confirmed']), [1, 0]);
    expect(
        before['pet_rows']!.single['created_at'], _time.microsecondsSinceEpoch);
    expect(before['user_tag_rows']!.single['deleted_at'],
        _time.microsecondsSinceEpoch + 2);
    // Remove the later additive schema to reproduce an actual v12 file.
    await h.db.transaction(() async {
      await h.db.customStatement('DROP TABLE remote_pet_deletion_rows');
      await h.db.customStatement(
          'ALTER TABLE account_settings_rows DROP COLUMN field_versions_json');
      await h.db.customStatement('DROP TABLE native_media_rows');
      await h.db.customStatement('DROP TABLE native_media_states');
      await h.db.customStatement('ALTER TABLE pet_rows DROP COLUMN acquisition_price');
    await h.db.customStatement('ALTER TABLE pet_rows DROP COLUMN profile_field_order_json');
    await h.db.customStatement('ALTER TABLE pet_rows DROP COLUMN hidden_profile_fields_json');
    await h.db.customStatement('ALTER TABLE pet_rows DROP COLUMN custom_profile_fields_json');
    await h.db.customStatement('PRAGMA user_version = 12');
    });
    await h.reopen();
    expect(
        (await h.db.customSelect('PRAGMA user_version').getSingle())
            .read<int>('user_version'),
        19);
    expect(h.db.schemaVersion, 19);
    expect(await h.snapshot(), before);
    expect(await h.db.select(h.db.remotePetDeletionRows).get(), isEmpty);
    expect(await h.local.isSuppressed('pet-b'), isTrue);
    expect(await h.local.isSuppressed('pet-c'), isTrue);
    await h.reopen();
    expect(await h.snapshot(), before);
    expect(
        (await h.store.listPending())
            .singleWhere((row) => row.entityId == 'weight-a')
            .updatedAt
            .microsecondsSinceEpoch,
        _time.microsecondsSinceEpoch);
    expect(
        (await h.store.listPending())
            .singleWhere((row) => row.entityId == 'weight-a')
            .retryCount,
        3);
  });
}

const _emptyTree = <String, dynamic>{
  'pet': null,
  'weight': <dynamic>[],
  'expense': <dynamic>[],
  'event': <dynamic>[],
  'photo': <dynamic>[],
};

Map<String, dynamic> _object(String value) =>
    (jsonDecode(value) as Map).cast<String, dynamic>();

List<Map<String, dynamic>> _rows(Map<String, dynamic> snapshot, String key) =>
    (snapshot[key] as List)
        .map((row) => (row as Map).cast<String, dynamic>())
        .toList();

Map<String, dynamic> _proof(String petId, {int changeId = 101}) => {
      'entity_type': 'pet',
      'entity_id': petId,
      'action': 'delete',
      'data': null,
      'change_id': changeId,
      'updated_at': _time.toIso8601String(),
    };

http.Response _response(List<Map<String, dynamic>> proofs) =>
    http.Response(jsonEncode({'deletions': proofs}), 200);

PendingSyncChange _change(String type, String id,
        {String? petId, String action = 'create'}) =>
    PendingSyncChange(
        localId: '$type:$id:$action',
        entityType: type,
        entityId: id,
        action: action,
        data: action == 'delete' && petId == null
            ? null
            : {'id': id, if (petId != null) 'pet_id': petId},
        deviceId: 'offline-device',
        updatedAt: _time,
        retryCount: 3,
        lastError: 'original retry');

Map<String, dynamic> _pull(String type, String id, Map<String, dynamic>? data,
        {String action = 'create'}) =>
    {
      'entity_type': type,
      'entity_id': id,
      'action': action,
      'data': data,
      'updated_at': _time.toIso8601String(),
    };

Map<String, dynamic> _childData(String type, String id, String petId) => {
      'id': id,
      'pet_id': petId,
      'date': '2026-11-05',
      'created_at': _time.toIso8601String(),
      'updated_at': _time.toIso8601String(),
      if (type == 'weight') 'weight': 12.5,
      if (type == 'expense') ...{'amount': 25.5, 'category': 'food'},
      if (type == 'event') ...{'record_type': 'note', 'description': 'Stale'},
      if (type == 'photo') ...{'name': 'Stale', 'url': 'file:///stale.png'},
    };

Matcher _sqliteFailure(String message) => throwsA(predicate<Object>(
    (error) =>
        error.toString().contains('SqliteException(1811)') &&
        error.toString().contains(message),
    'SQLite trigger failure, including its isolate wrapper'));

Future<Map<String, dynamic>> _treeJson(AppDatabase db, String petId) async {
  final pet = await (db.select(db.petRows)
        ..where((row) => row.id.equals(petId)))
      .getSingleOrNull();
  return {
    'pet': pet?.toJson(serializer: _serializer),
    'weight': [
      for (final row in await (db.select(db.weightRows)
            ..where((row) => row.petId.equals(petId)))
          .get())
        row.toJson(serializer: _serializer),
    ],
    'expense': [
      for (final row in await (db.select(db.expenseRows)
            ..where((row) => row.petId.equals(petId)))
          .get())
        row.toJson(serializer: _serializer),
    ],
    'event': [
      for (final row in await (db.select(db.eventRows)
            ..where((row) => row.petId.equals(petId)))
          .get())
        row.toJson(serializer: _serializer),
    ],
    'photo': [
      for (final row in await (db.select(db.photoRows)
            ..where((row) => row.petId.equals(petId)))
          .get())
        row.toJson(serializer: _serializer),
    ],
  };
}

class _DelayedReply {
  final started = Completer<http.Request>();
  final response = Completer<http.Response>();

  Future<http.Response> call(http.Request request) {
    started.complete(request);
    return response.future.timeout(_wait);
  }

  void finish(http.Response value) {
    if (!response.isCompleted) response.complete(value);
  }
}

class _Harness {
  _Harness(this.directory) {
    db = AppDatabase.open(scope: _scope, directory: directory);
    client = MockClient((request) async {
      requests.add(request);
      if (reply != null) return reply!(request);
      expect(request.method, 'GET');
      expect(request.url.path, '/api/v1/sync/pet-deletions');
      final ids = request.url.queryParametersAll['pet_id']!;
      return _response([if (ids.contains('pet-a')) _proof('pet-a')]);
    });
    api = ApiClient(
        baseUrl: _scope.backendUrl,
        httpClient: client,
        tokenProvider: () async => 'controlled-account-a-token');
  }

  final Directory directory;
  late AppDatabase db;
  late final MockClient client;
  late final ApiClient api;
  final requests = <http.Request>[];
  Future<http.Response> Function(http.Request)? reply;
  bool active = true;

  DriftSyncChangeStore get store => DriftSyncChangeStore(db, scope: _scope);
  NativePetDeletionStore get local => NativePetDeletionStore(db);
  NativeRemotePetDeletionStore get remote => NativeRemotePetDeletionStore(db);
  NativeRemotePetDeletionRecovery get recovery =>
      NativeRemotePetDeletionRecovery(
          store: store, apiClient: api, isCurrentSession: () => active);
  SyncPullApplier get applier => SyncPullApplier(
      database: db, changeStore: store, isCurrentSession: () => active);

  Future<List<SyncOutboxRow>> outbox() => (db.select(db.syncOutboxRows)
        ..orderBy([(row) => OrderingTerm.asc(row.sequence)]))
      .get();

  Future<RemotePetDeletionRow> marker([String petId = 'pet-a']) =>
      (db.select(db.remotePetDeletionRows)
            ..where((row) => row.petId.equals(petId)))
          .getSingle();

  Future<Map<String, List<Map<String, dynamic>>>> snapshot() async => {
        for (final table in _tableOrder.entries)
          table.key: (await db
                  .customSelect(
                      'SELECT * FROM ${table.key} ORDER BY ${table.value}')
                  .get())
              .map((row) => row.data)
              .toList(),
      };

  Future<PendingSyncChange> prepareLocal(String petId) => guardRecordCache(
      db,
      () => db.transaction(() async {
            await store.listPending();
            final request =
                (await local.prepare(petId, namespace: _scope.namespace))!;
            await store.enqueue(request);
            return request;
          }));

  _DelayedReply delay() {
    final delayed = _DelayedReply();
    reply = delayed.call;
    return delayed;
  }

  Future<void> reopen() async {
    await db.close();
    db = AppDatabase.open(scope: _scope, directory: directory);
  }

  Future<void> close() async {
    client.close();
    await db.close();
    await directory.delete(recursive: true);
  }
}

Future<void> _seedTree(AppDatabase db, String suffix) async {
  final petId = 'pet-$suffix';
  await db.into(db.petRows).insert(PetRowsCompanion.insert(
      id: petId,
      name: 'Pet $suffix',
      avatarUrl: Value('file:///avatar-$suffix.png'),
      notes: const Value('Preserve profile'),
      personalityTagsJson: const Value('["talkative"]'),
      habitTagsJson: const Value('["early"]'),
      medicalHistory: const Value('Original history'),
      createdAt: _time,
      updatedAt: _time.add(const Duration(microseconds: 1))));
  await db.into(db.weightRows).insert(WeightRowsCompanion.insert(
      id: 'weight-$suffix',
      petId: petId,
      weight: 48.5,
      date: '2026-11-05',
      notes: const Value('Original weight'),
      imagesJson: Value('["file:///photo-$suffix.png"]'),
      createdAt: _time,
      updatedAt: _time));
  await db.into(db.expenseRows).insert(ExpenseRowsCompanion.insert(
      id: 'expense-$suffix',
      petId: petId,
      amount: 21.5,
      category: 'food',
      date: '2026-11-05',
      notes: const Value('Original receipt'),
      imagesJson: Value('["file:///receipt-$suffix.png"]'),
      createdAt: _time,
      updatedAt: _time));
  await db.into(db.eventRows).insert(EventRowsCompanion.insert(
      id: 'event-$suffix',
      petId: petId,
      recordType: 'course',
      description: 'Learning',
      date: '2026-11-05',
      metadataJson:
          Value('{"duration":125,"audio":"file:///lesson-$suffix.mp3"}'),
      tagIdsJson: const Value('["tag-a"]'),
      eventCategory: const Value('checkin_task'),
      recurrenceType: const Value('daily'),
      recurrenceInterval: const Value(2),
      reminderTime: const Value('08:30'),
      totalCheckins: const Value(3),
      missedCount: const Value(1),
      streak: const Value(2),
      lastCheckinDate: const Value('2026-11-05'),
      nextDueDate: const Value('2026-11-06'),
      createdAt: _time,
      updatedAt: _time));
  await db.into(db.eventRows).insert(EventRowsCompanion.insert(
      id: 'checkin-$suffix',
      petId: petId,
      recordType: 'checkin',
      description: 'Check in',
      date: '2026-11-05',
      parentTaskId: Value('event-$suffix'),
      checkinDate: const Value('2026-11-05'),
      createdAt: _time,
      updatedAt: _time));
  await db.into(db.photoRows).insert(PhotoRowsCompanion.insert(
      id: 'photo-$suffix',
      petId: petId,
      name: 'Attachment $suffix',
      url: 'file:///photo-$suffix.png',
      source: const Value('record'),
      recordId: Value('weight-$suffix'),
      recordType: const Value('weight'),
      category: const Value('record'),
      tagsJson: const Value('["original"]'),
      mimeType: const Value('image/png'),
      sizeBytes: const Value(12345),
      durationSeconds: const Value(0),
      storageKey: Value('account-a/$petId/photo-$suffix.png'),
      metadataJson: Value(
          '{"width":1920,"height":1080,"original_name":"photo-$suffix.png"}'),
      isFavorite: const Value(true),
      takenAt: Value(_time.toIso8601String()),
      createdAt: _time));
}
