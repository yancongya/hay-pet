import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/services/account_storage_scope.dart';
import 'package:haypet_mobile/services/native_media_references.dart';
import 'package:haypet_mobile/services/native_pet_tree_snapshot.dart';

final _scope = AccountStorageScope.account(
    backendUrl: 'https://media-reference.test/api/v1', userId: 'account-a');
final _now = DateTime.utc(2026, 11, 6);
const _origin = 'https://media-reference.test';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Harness h;
  setUp(() async {
    h = _Harness(await Directory.systemTemp.createTemp('haypet-media-refs-'));
    await h.open();
    await h.bind();
  });
  tearDown(() => h.dispose());

  const sources = [
    'avatar',
    'cover',
    'weight',
    'expense',
    'eventImages',
    'eventMetadata',
    'photoUrl',
    'photoStorageKey',
    'photoMetadata',
    'outboxCreate',
    'outboxUpdate',
    'outboxDelete',
    'settings',
    'settingsRecovery',
    'settingsLegacy',
    'deletionSnapshot',
    'deletionRequest',
    'remoteSnapshot',
    'remoteRestoration',
    'remoteProof',
  ];
  for (final source in sources) {
    for (final canonical in [false, true]) {
      test('$source protects ${canonical ? 'canonical alias' : 'local input'}',
          () async {
        final media = await h.media(1);
        final reference = canonical ? media.remote : media.local;
        await h.source(source, reference);
        final result = await h.read();
        expect(result.issues, isEmpty);
        expect(result.complete, isTrue);
        expect(result.mediaIds, {media.id});
      });
    }
  }

  test('index and receipts alone never count as business references', () async {
    final media = await h.media(1);
    await h.db.update(h.db.nativeMediaRows).write(NativeMediaRowsCompanion(
        receiptJson: Value(jsonEncode({'url': media.local}))));
    await h.db.update(h.db.accountSettingsRows).write(
        AccountSettingsRowsCompanion(
            fieldVersionsJson: Value(jsonEncode({'url': media.local}))));
    final result = await h.read();
    expect(result.complete, isTrue);
    expect(result.mediaIds, isEmpty);
  });

  for (final source in ['event', 'photo']) {
    for (final field in ['receipt', 'receipts', 'receiptJson', 'uploads']) {
      test('$source metadata $field is business data, not a protocol receipt',
          () async {
        final media = await h.media(1);
        final metadata = jsonEncode({
          field: field.endsWith('Json')
              ? jsonEncode({'url': media.local})
              : {
                  'arbitrary': {'url': media.remote}
                },
        });
        if (source == 'photo') {
          await h.photo('photo', 'https://public.test/image.png',
              metadata: metadata);
        } else {
          await h.source('eventMetadata', media.local);
          await h.db
              .update(h.db.eventRows)
              .write(EventRowsCompanion(metadataJson: Value(metadata)));
        }
        final result = await h.read();
        expect(result.issues, isEmpty);
        expect(result.mediaIds, {media.id});
      });
    }
  }

  for (final raw in [
    '{"url":"first","url":null}',
    r'{"url":"first","\u0075rl":null}',
    r'{"nested":[{"a\"b":"first","a\u0022b":null}]}',
    r'{"nested":[{"imagesJson":"[]","\u0069magesJson":null}]}',
  ]) {
    test('duplicate object keys fail closed: $raw', () async {
      final media = await h.media(1);
      await h.photo('photo', 'https://public.test/image.png',
          metadata: raw.replaceFirst('first', media.local));
      expect((await h.read()).issues,
          contains('photoRows.metadataJson:duplicateJsonKey'));
    });
  }

  test('duplicate keys inside serialized recovery rows also block', () async {
    final media = await h.media(1);
    await h.remote(
        snapshot: jsonEncode({
      'photo': [
        {'metadataJson': '{"url":"${media.local}","url":null}'},
      ],
    }));
    expect((await h.read()).issues,
        contains('remotePetDeletionRows.snapshotJson:duplicateJsonKey'));
  });

  test('equal keys in separate objects and key-like text are not duplicates',
      () async {
    final media = await h.media(1);
    await h.settings({
      'one': {'url': media.local},
      'two': {'url': media.remote},
      'notes': r'"url": "one", "\u0075rl": "two"',
    });
    expect((await h.read()).issues, isEmpty);
    expect((await h.read()).mediaIds, {media.id});
  });

  test('all pets, duplicate photos and unviewed rows survive reopening',
      () async {
    final first = await h.media(1, petId: 'unseen');
    final second = await h.media(2, petId: 'another');
    await h.pet('unseen', avatar: first.local);
    await h.pet('another', cover: second.local);
    await h.photo('one', first.remote, petId: 'unseen');
    await h.photo('two', first.local, petId: 'unseen');
    await h.reopen();
    expect((await h.read()).mediaIds, {first.id, second.id});
    await (h.db.delete(h.db.photoRows)..where((row) => row.id.equals('one')))
        .go();
    expect((await h.read()).mediaIds, {first.id, second.id});
    expect((await h.read()).complete, isTrue);
  });

  test('relative, same-origin absolute and storage-key aliases converge',
      () async {
    final media = await h.media(1);
    await h.photo('absolute', '$_origin${media.remote}');
    await h.photo('key', 'https://public.test/photo.png',
        storageKey: media.remote.substring('/uploads/'.length));
    expect((await h.read()).mediaIds, {media.id});
    await h.db.update(h.db.nativeMediaRows).write(
        NativeMediaRowsCompanion(remoteUrl: Value('$_origin${media.remote}')));
    expect((await h.read()).mediaIds, {media.id});
    expect((await h.read()).complete, isTrue);
  });

  test('different origins cannot alias a local index', () async {
    final media = await h.media(1);
    await h.photo('foreign', 'https://other.test${media.remote}');
    final result = await h.read();
    expect(result.complete, isTrue);
    expect(result.mediaIds, isEmpty);
  });

  for (final field in ['thumbnail_storage_key', 'thumbnailStorageKey']) {
    for (final preserved in [false, true]) {
      test('thumbnail key $field protects input in preserved=$preserved',
          () async {
        final media = await h.media(1);
        final metadata = {
          field: media.remote.substring('/uploads/'.length),
        };
        if (preserved) {
          await h.remote(
              snapshot: jsonEncode({
            'photo': [
              {'metadataJson': jsonEncode(metadata)}
            ],
          }));
        } else {
          await h.photo('photo', 'https://public.test/photo.png',
              metadata: jsonEncode(metadata));
        }
        final result = await h.read();
        expect(result.issues, isEmpty);
        expect(result.mediaIds, {media.id});
      });
    }
  }

  for (final prefix in ['%75ploads', 'up%6coads', '%2575ploads']) {
    test('encoded same-origin prefix $prefix is not safe absence', () async {
      final media = await h.media(1);
      await h.photo('photo',
          '$_origin/${media.remote.substring(1).replaceFirst('uploads', prefix)}');
      final result = await h.read();
      expect(result.complete, isFalse);
      expect(result.issues, contains('photoRows.url:ambiguousReference'));
    });
  }

  test('foreign upload owners on this origin make the graph incomplete',
      () async {
    for (final prefix in ['', _origin]) {
      await h.settings({'avatar_url': '$prefix/uploads/other/pet/image.png'});
      expect((await h.read()).issues,
          contains('accountSettingsRows.snapshotJson:remoteOwnership'));
    }
  });

  test('real raw-row snapshot protects nested JSON with no visible tree',
      () async {
    final first = await h.media(1);
    final second = await h.media(2);
    final third = await h.media(3);
    final fourth = await h.media(4);
    await h.pet('pet', avatar: first.local, cover: second.remote);
    await h.source('weight', second.local);
    await h.source('expense', third.remote);
    await h.source('eventMetadata', fourth.local);
    await h.source('photoMetadata', first.remote);
    await h.outbox('update', {
      'images': [fourth.remote]
    });
    await h.db.transaction(() async {
      final snapshot = await NativePetTreeSnapshot.capture(h.db, 'pet');
      await h.remote(snapshot: jsonEncode(snapshot.toJson()));
      await snapshot.removeLiveTree(h.db);
    });
    expect(await h.db.select(h.db.petRows).get(), isEmpty);
    expect(await h.db.select(h.db.photoRows).get(), isEmpty);
    expect(await h.db.select(h.db.syncOutboxRows).get(), isEmpty);
    final result = await h.read();
    expect(result.issues, isEmpty);
    expect(result.mediaIds, {first.id, second.id, third.id, fourth.id});
  });

  test('restoration keeps original sources, not target upload receipts',
      () async {
    final original = await h.media(1);
    final target = await h.media(2);
    await h.remote(
        restoration: jsonEncode({
      'plan': {
        'local_media_owner': {
          'namespace': _scope.namespace,
          'user_id': _scope.userId,
        },
        'media_urls': [original.local],
      },
      'local_sources': {
        original.local: {'id': original.id}
      },
      'uploads': {
        original.local: {'url': target.remote}
      },
      'requests': {},
    }));
    final result = await h.read();
    expect(result.issues, isEmpty);
    expect(result.mediaIds, {original.id});
  });

  test('pending delete and newer update protect different media', () async {
    final original = await h.media(1);
    final next = await h.media(2);
    await h.deletion(
        snapshot: jsonEncode({
      'photo': [
        {'url': original.local}
      ],
    }));
    await h.outbox(
        'update',
        {
          'images': [next.remote]
        },
        entityId: 'next');
    final result = await h.read();
    expect(result.complete, isTrue);
    expect(result.mediaIds, {original.id, next.id});
  });

  test('resolved empty markers are not refs; retained snapshots still are',
      () async {
    final media = await h.media(1);
    await h.deletion(
        confirmed: true, request: '{unreadable historical receipt');
    await h.remote(resolved: true, proof: '{unreadable historical proof');
    expect((await h.read()).complete, isTrue);
    expect((await h.read()).mediaIds, isEmpty);
    await h.db.update(h.db.remotePetDeletionRows).write(
        RemotePetDeletionRowsCompanion(
            proofJson: Value(jsonEncode(_proof())),
            snapshotJson: Value(jsonEncode({'url': media.local}))));
    expect((await h.read()).mediaIds, {media.id});
    expect((await h.read()).complete, isTrue);
  });

  test('unresolved marker without snapshot is a valid empty tombstone',
      () async {
    await h.remote();
    expect((await h.read()).complete, isTrue);
    expect((await h.read()).mediaIds, isEmpty);
  });

  test('missing pending deletion snapshot blocks all cleanup', () async {
    await h.deletion();
    expect((await h.read()).issues,
        contains('petDeletionRows.snapshotJson:missing'));
  });

  test('valid migration marker excludes even damaged historical queue backup',
      () async {
    final media = await h.media(1);
    for (final backup in [
      jsonEncode([
        {
          'images': [media.local]
        }
      ]),
      '{damaged non-live backup',
    ]) {
      await h.db.update(h.db.syncOutboxStates).write(SyncOutboxStatesCompanion(
          legacyQueueJson: Value(backup), legacyCount: const Value(99)));
      final result = await h.read();
      expect(result.complete, isTrue);
      expect(result.mediaIds, isEmpty);
    }
  });

  test('fresh store without migration markers scans but cannot certify prefs',
      () async {
    final media = await h.media(1);
    await h.photo('photo', media.local);
    await h.db.delete(h.db.syncOutboxStates).go();
    await h.db.delete(h.db.accountSettingsRows).go();
    final result = await h.read();
    expect(result.mediaIds, {media.id});
    expect(result.issues, {
      'syncOutboxStates:migrationUnverified',
      'accountSettingsRows:migrationUnverified',
    });
    expect(result.complete, isFalse);
  });

  for (final table in [
    'native_media_states',
    'sync_outbox_states',
    'account_settings_rows',
    'native_media_rows',
    'pet_deletion_rows',
    'remote_pet_deletion_rows',
  ]) {
    test('$table foreign namespace blocks the whole snapshot', () async {
      await h.media(1);
      await h.deletion(snapshot: '{}');
      await h.remote();
      await h.db
          .customStatement('UPDATE $table SET namespace = ?', ['foreign']);
      expect((await h.read()).complete, isFalse);
    });
  }

  test('duplicate/non-singleton migration markers block backup omission',
      () async {
    await h.db.into(h.db.syncOutboxStates).insert(
        SyncOutboxStatesCompanion.insert(
            id: const Value(2), namespace: _scope.namespace));
    expect((await h.read()).issues, contains('syncOutboxStates:marker'));
  });

  for (final damage in ['id', 'extension', 'owner', 'origin', 'alias']) {
    test('malformed index $damage cannot give cleanup-safe aliases', () async {
      final first = await h.media(1);
      if (damage == 'alias') {
        await h.media(2, remoteOverride: '$_origin${first.remote}');
      } else {
        final column =
            damage == 'owner' || damage == 'origin' ? 'remote_url' : damage;
        final value = switch (damage) {
          'id' => '${first.id}\n',
          'extension' => '../png',
          'owner' => '/uploads/other/pet/input-1.png',
          _ => 'https://other.test${first.remote}',
        };
        await h.db.customStatement(
            'UPDATE native_media_rows SET $column = ?', [value]);
      }
      await h.photo('photo', first.remote);
      expect((await h.read()).complete, isFalse);
    });
  }

  for (final source in [
    'local-media://foreign/id.png',
    'local-media://missing',
    'LOCAL-MEDIA://broken',
    'file:///tmp/input.png',
    r'C:\Users\someone\input.png',
    '../input.png',
    '/tmp/input.png',
    '/uploads/account-a/pet/input.png?token=secret',
    '/uploads/account-a/pet/%2e%2e/input.png',
    'text containing local-media://not-an-exact-reference',
  ]) {
    test('ambiguous media source fails closed: ${jsonEncode(source)}',
        () async {
      await h.photo('photo', source);
      final result = await h.read();
      expect(result.complete, isFalse);
      expect(result.issues.join(), isNot(contains(source)));
    });
  }

  test('valid-shaped foreign, unknown and wrong-extension local URLs block',
      () async {
    final media = await h.media(1);
    final other = AccountStorageScope.account(
        backendUrl: _scope.backendUrl, userId: 'other');
    for (final source in [
      media.local.replaceFirst(_scope.namespace, other.namespace),
      media.local.replaceFirst(media.id, _id(999)),
      media.local.replaceFirst('.png', '.jpg'),
      '${media.local}?x=1',
    ]) {
      await h.settings({'avatar_url': source});
      expect((await h.read()).complete, isFalse);
    }
  });

  test('freeform notes are not URL extraction inputs', () async {
    final media = await h.media(1);
    await h.settings({
      'notes': 'An example is ${media.local}',
      'description': media.local,
      'name': '/tmp/example.png',
      'avatar_url': '/defaults/bird-avatar-green.svg',
      'media': {'allow_video': true, 'max_video_size': 100},
    });
    final result = await h.read();
    expect(result.complete, isTrue);
    expect(result.mediaIds, isEmpty);
  });

  for (final source in [
    'weight',
    'expense',
    'eventImages',
    'eventMetadata',
    'photoMetadata',
    'outboxUpdate',
    'settings',
    'settingsLegacy',
    'deletionSnapshot',
    'deletionRequest',
    'remoteSnapshot',
    'remoteRestoration',
    'remoteProof',
  ]) {
    test('unreadable JSON in $source blocks all cleanup', () async {
      await h.source(source, 'https://public.test/image.png');
      final (table, column) = _jsonColumn(source);
      await h.db.customStatement('UPDATE $table SET $column = ?', ['{']);
      expect((await h.read()).complete, isFalse);
    });
  }

  test('nested corrupt raw-row JSON and foreign restoration ownership block',
      () async {
    await h.remote(
        snapshot: jsonEncode({
          'outbox': [
            {'snapshotJson': '{'}
          ],
          'event': [
            {'metadataJson': '{'}
          ],
          'weight': [
            {'imagesJson': '{'}
          ],
        }),
        restoration: jsonEncode({
          'plan': {
            'local_media_owner': {'namespace': 'foreign', 'user_id': 'other'}
          },
        }));
    expect((await h.read()).complete, isFalse);
  });

  for (final invalid in [
    123,
    true,
    'unresolved file',
    {'url': 123}
  ]) {
    test('invalid media-bearing values block: $invalid', () async {
      await h.settings({
        'images': [invalid]
      });
      expect((await h.read()).complete, isFalse);
    });
  }

  test('iterative traversal bounds wide decoded trees', () async {
    await h.settings({'items': List<Object?>.filled(100001, null)});
    final result = await h.read();
    expect(result.complete, isFalse);
    expect(result.issues, contains('limit:nodes'));
  });

  test('JSON depth is bounded before decoding and across nested JSON strings',
      () async {
    var raw = '{}';
    for (var i = 0; i < 70; i++) {
      raw = '{"nested":$raw}';
    }
    await h.db
        .update(h.db.accountSettingsRows)
        .write(AccountSettingsRowsCompanion(snapshotJson: Value(raw)));
    expect((await h.read()).issues, contains('limit:depth'));
    raw = '{}';
    for (var i = 0; i < 10; i++) {
      raw = jsonEncode({'snapshotJson': raw});
    }
    await h.settings({'snapshotJson': raw});
    expect((await h.read()).complete, isTrue);
    var inner = '{}';
    for (var i = 0; i < 40; i++) {
      inner = '{"nested":$inner}';
    }
    var outer = jsonEncode({'snapshotJson': inner});
    for (var i = 0; i < 30; i++) {
      outer = '{"nested":$outer}';
    }
    await h.db
        .update(h.db.accountSettingsRows)
        .write(AccountSettingsRowsCompanion(snapshotJson: Value(outer)));
    expect((await h.read()).issues, contains('limit:depth'));
  });

  test('row limit is enforced in SQL even when rows have no media fields',
      () async {
    await h.db.customStatement('''
      WITH RECURSIVE n(x) AS (
        VALUES(1) UNION ALL SELECT x + 1 FROM n WHERE x < 100001
      )
      INSERT INTO remote_pet_deletion_rows
        (pet_id, namespace, proof_json, child_ids_json, discovered_at, resolved_at)
      SELECT 'p-' || x, ?, '{}', '{}', 1, 1 FROM n
    ''', [_scope.namespace]);
    final result = await h.read();
    expect(result.complete, isFalse);
    expect(result.issues, contains('limit:rows'));
  });

  test('oversized JSON cannot exhaust unbounded decode memory', () async {
    await h.settings({'notes': 'x' * (8 * 1024 * 1024)});
    expect((await h.read()).issues, contains('limit:jsonSize'));
  });

  test('collector nests in a caller transaction and never writes', () async {
    final media = await h.media(1);
    await h.db.transaction(() async {
      await h.photo('uncommitted', media.local);
      final before =
          (await h.db.customSelect('SELECT total_changes() AS n').getSingle())
              .read<int>('n');
      final result = await h.read();
      final after =
          (await h.db.customSelect('SELECT total_changes() AS n').getSingle())
              .read<int>('n');
      expect(result.complete, isTrue);
      expect(result.mediaIds, {media.id});
      expect(after, before);
      expect(() => result.mediaIds.clear(), throwsUnsupportedError);
      expect(() => result.issues.clear(), throwsUnsupportedError);
    });
  });

  test('unreadable table and unverified scope produce incomplete snapshots',
      () async {
    await h.db.customStatement('DROP TABLE photo_rows');
    expect((await h.read()).issues, contains('database:unreadable'));
    final result = await readNativeMediaReferences(h.db,
        scope: AccountStorageScope.unverified(backendUrl: _scope.backendUrl));
    expect(result.issues, {'scope:unverified'});
  });
}

String _id(int value) => value.toRadixString(16).padLeft(32, '0');

Map<String, Object?> _proof() => {
      'entity_type': 'pet',
      'entity_id': 'pet',
      'action': 'delete',
      'data': null,
      'change_id': 1,
      'updated_at': _now.toIso8601String(),
    };

(String, String) _jsonColumn(String source) => switch (source) {
      'weight' => ('weight_rows', 'images_json'),
      'expense' => ('expense_rows', 'images_json'),
      'eventImages' => ('event_rows', 'images_json'),
      'eventMetadata' => ('event_rows', 'metadata_json'),
      'photoMetadata' => ('photo_rows', 'metadata_json'),
      'outboxUpdate' => ('sync_outbox_rows', 'snapshot_json'),
      'settings' => ('account_settings_rows', 'snapshot_json'),
      'settingsLegacy' => ('account_settings_rows', 'legacy_json'),
      'deletionSnapshot' => ('pet_deletion_rows', 'snapshot_json'),
      'deletionRequest' => ('pet_deletion_rows', 'request_json'),
      'remoteSnapshot' => ('remote_pet_deletion_rows', 'snapshot_json'),
      'remoteRestoration' => ('remote_pet_deletion_rows', 'restoration_json'),
      'remoteProof' => ('remote_pet_deletion_rows', 'proof_json'),
      _ => throw ArgumentError.value(source),
    };

class _Harness {
  _Harness(this.directory);
  final Directory directory;
  late AppDatabase db;

  Future<void> open() async {
    db = AppDatabase(NativeDatabase(File('${directory.path}/account.sqlite')));
  }

  Future<void> reopen() async {
    await db.close();
    await open();
  }

  Future<void> dispose() async {
    await db.close();
    await directory.delete(recursive: true);
  }

  Future<void> bind() async {
    await db
        .into(db.nativeMediaStates)
        .insert(NativeMediaStatesCompanion.insert(namespace: _scope.namespace));
    await db
        .into(db.syncOutboxStates)
        .insert(SyncOutboxStatesCompanion.insert(namespace: _scope.namespace));
    await db.into(db.accountSettingsRows).insert(
        AccountSettingsRowsCompanion.insert(
            namespace: _scope.namespace, snapshotJson: '{}'));
  }

  Future<NativeMediaReferenceSnapshot> read() =>
      readNativeMediaReferences(db, scope: _scope);

  Future<({String id, String local, String remote})> media(int number,
      {String petId = 'pet', String? remoteOverride}) async {
    final id = _id(number);
    final remote =
        remoteOverride ?? '/uploads/account-a/$petId/input-$number.png';
    await db.into(db.nativeMediaRows).insert(NativeMediaRowsCompanion.insert(
          id: id,
          namespace: _scope.namespace,
          petId: petId,
          originalName: 'input.png',
          extension: 'png',
          mediaType: 'image',
          mimeType: 'image/png',
          sizeBytes: 3,
          inputSha256: 'a' * 64,
          uploadKey: number.toRadixString(16).padLeft(64, '0'),
          receiptJson: Value(jsonEncode({'url': remote})),
          remoteUrl: Value(remote),
          createdAt: _now,
        ));
    return (
      id: id,
      local: 'local-media://${_scope.namespace}/$id.png',
      remote: remote
    );
  }

  Future<void> pet(String id, {String? avatar, String? cover}) async {
    await db.into(db.petRows).insert(PetRowsCompanion.insert(
        id: id,
        name: id,
        avatarUrl: Value(avatar),
        coverUrl: Value(cover),
        createdAt: _now,
        updatedAt: _now));
  }

  Future<void> photo(String id, String url,
      {String petId = 'pet', String? storageKey, String? metadata}) async {
    await db.into(db.photoRows).insert(PhotoRowsCompanion.insert(
        id: id,
        petId: petId,
        name: id,
        url: url,
        storageKey: Value(storageKey),
        metadataJson: Value(metadata),
        createdAt: _now));
  }

  Future<void> settings(Map<String, Object?> value) async {
    await db.update(db.accountSettingsRows).write(
        AccountSettingsRowsCompanion(snapshotJson: Value(jsonEncode(value))));
  }

  Future<void> outbox(String action, Map<String, Object?> data,
      {String entityId = 'record'}) async {
    final localId = 'weight:$entityId:$action:${_now.microsecondsSinceEpoch}';
    await db.into(db.syncOutboxRows).insert(SyncOutboxRowsCompanion.insert(
        localId: localId,
        entityType: 'weight',
        entityId: entityId,
        snapshotJson: jsonEncode({
          'local_id': localId,
          'entity_type': 'weight',
          'entity_id': entityId,
          'action': action,
          'updated_at': _now.toIso8601String(),
          'data': {'id': entityId, 'pet_id': 'pet', ...data},
        })));
  }

  Future<void> deletion(
      {String? snapshot, String? request, bool confirmed = false}) async {
    await db.into(db.petDeletionRows).insert(PetDeletionRowsCompanion.insert(
        petId: 'pet',
        namespace: _scope.namespace,
        requestJson: request ?? jsonEncode(_proof()),
        snapshotJson: Value(snapshot),
        childIdsJson: '{}',
        confirmed: Value(confirmed)));
  }

  Future<void> remote(
      {String? snapshot,
      String? restoration,
      String? proof,
      bool resolved = false}) async {
    await db.into(db.remotePetDeletionRows).insert(
        RemotePetDeletionRowsCompanion.insert(
            petId: 'pet',
            namespace: _scope.namespace,
            proofJson: proof ?? jsonEncode(_proof()),
            snapshotJson: Value(snapshot),
            restorationJson: Value(restoration),
            childIdsJson: '{}',
            discoveredAt: _now,
            resolvedAt: Value(resolved ? _now : null)));
  }

  Future<void> source(String source, String reference) async {
    switch (source) {
      case 'avatar':
        await pet('pet', avatar: reference);
      case 'cover':
        await pet('pet', cover: reference);
      case 'weight':
        await db.into(db.weightRows).insert(WeightRowsCompanion.insert(
            id: 'weight',
            petId: 'pet',
            weight: 12,
            date: '2026-11-06',
            imagesJson: Value(jsonEncode([reference])),
            createdAt: _now,
            updatedAt: _now));
      case 'expense':
        await db.into(db.expenseRows).insert(ExpenseRowsCompanion.insert(
            id: 'expense',
            petId: 'pet',
            amount: 12,
            category: 'food',
            date: '2026-11-06',
            imagesJson: Value(jsonEncode([reference])),
            createdAt: _now,
            updatedAt: _now));
      case 'eventImages':
      case 'eventMetadata':
        await db.into(db.eventRows).insert(EventRowsCompanion.insert(
            id: 'event',
            petId: 'pet',
            recordType: 'normal',
            description: '',
            date: '2026-11-06',
            imagesJson:
                Value(source == 'eventImages' ? jsonEncode([reference]) : null),
            metadataJson: Value(source == 'eventMetadata'
                ? jsonEncode({
                    'nested': {'audio_url': reference}
                  })
                : null),
            createdAt: _now,
            updatedAt: _now));
      case 'photoUrl':
        await photo('photo', reference);
      case 'photoStorageKey':
        await photo('photo', 'https://public.test/photo.png',
            storageKey: reference);
      case 'photoMetadata':
        await photo('photo', 'https://public.test/photo.png',
            metadata: jsonEncode({'thumbnail_url': reference}));
      case 'outboxCreate':
      case 'outboxUpdate':
      case 'outboxDelete':
        await outbox(source.substring(6).toLowerCase(), {
          'images': [reference]
        });
      case 'settings':
        await settings({'avatar_url': reference});
      case 'settingsRecovery':
        await settings({
          'recovery': {
            'photo': [
              {
                'metadataJson': jsonEncode({'url': reference})
              }
            ]
          }
        });
      case 'settingsLegacy':
        await db
            .update(db.accountSettingsRows)
            .write(AccountSettingsRowsCompanion(
                legacyJson: Value(jsonEncode({
              'recovery': {
                'images': [reference]
              }
            }))));
      case 'deletionSnapshot':
        await deletion(
            snapshot: jsonEncode({
          'photo': [
            {'url': reference}
          ]
        }));
      case 'deletionRequest':
        await deletion(
            snapshot: '{}',
            request: jsonEncode({
              'data': {
                'images': [reference]
              }
            }));
      case 'remoteSnapshot':
        await remote(
            snapshot: jsonEncode({
          'event': [
            {
              'imagesJson': jsonEncode([reference])
            }
          ]
        }));
      case 'remoteRestoration':
        await remote(
            restoration: jsonEncode({
          'plan': {
            'media_urls': [reference]
          }
        }));
      case 'remoteProof':
        await remote(
            proof: jsonEncode({
          ..._proof(),
          'preserved': {'url': reference}
        }));
      default:
        throw ArgumentError.value(source);
    }
  }
}
