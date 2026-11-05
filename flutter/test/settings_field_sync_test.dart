import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/models/sync_change.dart';
import 'package:haypet_mobile/services/account_settings_store.dart';
import 'package:haypet_mobile/services/account_storage_scope.dart';
import 'package:haypet_mobile/services/drift_account_settings_store.dart';
import 'package:haypet_mobile/services/drift_sync_change_store.dart';
import 'package:haypet_mobile/services/settings_field_protocol.dart';
import 'package:haypet_mobile/services/settings_sync_client.dart';
import 'package:haypet_mobile/services/sync_change_builder.dart';
import 'package:haypet_mobile/services/sync_change_store.dart';
import 'package:haypet_mobile/services/sync_engine.dart';
import 'package:haypet_mobile/services/sync_pull_applier_stub.dart' as web;
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _stamp = DateTime.utc(2026, 11, 5, 8);
final _scope = AccountStorageScope.account(
    backendUrl: 'https://field-settings.test/api/v1', userId: 'a');

Map<String, dynamic> snapshot(
        Map<String, dynamic> leaves, Map<String, int> revisions,
        {DateTime? stamp}) =>
    {
      'protocol_version': 2,
      'settings': settingsPatch({...settingsDefaults, ...leaves}),
      'field_versions': {
        for (final entry in revisions.entries)
          entry.key: {
            'revision': entry.value,
            'updated_at': (stamp ?? _stamp).toIso8601String(),
          }
      },
    };

Map<String, dynamic> pulled(String leaf, dynamic value, int revision,
        {String action = 'update'}) =>
    {
      'entity_type': 'settings',
      'entity_id': leaf,
      'action': action,
      'change_id': revision,
      'updated_at': _stamp.toIso8601String(),
      'data': {
        'protocol_version': 2,
        'settings': settingsPatch({leaf: value})
      },
    };

Map<String, dynamic> receipt(PendingSyncChange change, int revision,
        {DateTime? stamp, String status = 'accepted', List<String>? fields}) =>
    {
      'entity_type': 'settings',
      'entity_id': change.entityId,
      'status': status,
      'effective_updated_at': (stamp ?? _stamp).toIso8601String(),
      'settings_revision': revision,
      'settings_fields': fields ?? [change.entityId],
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final native in [false, true]) {
    group(native ? 'Drift fields' : 'Web fields', () {
      late AppDatabase db;
      late SyncChangeStore queue;
      late AccountSettingsStore store;
      setUp(() {
        SharedPreferences.setMockInitialValues({});
        db = AppDatabase.memory();
        queue = native
            ? DriftSyncChangeStore(db, scope: _scope)
            : SyncChangeStore.scoped(_scope);
        store = native
            ? DriftAccountSettingsStore(db,
                scope: _scope, changeStore: queue as DriftSyncChangeStore)
            : AccountSettingsStore(_scope);
      });
      tearDown(() => db.close());

      Future<void> save(Map<String, dynamic> patch) async {
        await store.saveFields(patch, changeStore: queue);
      }

      Future<void> push(int revision,
          {DateTime? stamp, String status = 'accepted'}) async {
        final pending = await queue.listPending();
        final client = ApiClient(
            tokenProvider: () async => 'test-token',
            httpClient: MockClient((request) async => http.Response(
                jsonEncode({
                  'results': [
                    for (final item in pending)
                      receipt(item, revision, stamp: stamp, status: status)
                  ],
                }),
                200)));
        await SyncEngine(apiClient: client, store: queue).pushPending();
      }

      test('only changed canonical leaves are queued without default snapshot',
          () async {
        await store.update({
          'language': 'en',
          'media': {'max_avatar_size': 3}
        });
        await save({'theme': 'dark'});
        await save({
          'media': {'max_video_size': 80, 'allow_video': false}
        });
        await save({
          'media': {'max_video_size': 80, 'allow_video': false}
        });
        final pending = await queue.listPending();
        expect(pending.map((e) => e.entityId),
            ['theme', 'media.max_video_size', 'media.allow_video']);
        expect(pending.first.data, {
          'protocol_version': 2,
          'settings': {'theme': 'dark'}
        });
        expect(pending.last.data, {
          'protocol_version': 2,
          'settings': {
            'media': {'allow_video': false}
          }
        });
        expect((await store.read())['language'], 'en');
      });

      test('independent fields use independent revisions, not global version',
          () async {
        await store.applyFieldSnapshot(
            snapshot({'theme': 'dark'}, {'theme': 90}),
            changeStore: queue);
        await store.applySettingsChange(pulled('language', 'en', 4),
            changeStore: queue);
        await store.applySettingsChange(pulled('theme', 'light', 89),
            changeStore: queue);
        expect(await store.read(), {'theme': 'dark', 'language': 'en'});
      });

      test('pending leaf protects itself while another field can pull',
          () async {
        await save({'theme': 'dark'});
        await store.applyFieldSnapshot(
            snapshot({'theme': 'light', 'language': 'en'},
                {'theme': 4, 'language': 5}),
            changeStore: queue);
        expect(await store.read(), {'theme': 'dark', 'language': 'en'});
        expect((await queue.listPending()).single.entityId, 'theme');
      });

      test('GET without field version is not a delete or a default overwrite',
          () async {
        await store.update({
          'theme': 'dark',
          'media': {'allow_video': false}
        });
        await store.applyFieldSnapshot(snapshot({}, {}), changeStore: queue);
        expect(await store.read(), {
          'theme': 'dark',
          'media': {'allow_video': false}
        });
        expect(await store.readFieldVersions(), isEmpty);
      });

      test('complete GET fills history even with no settings cursor page',
          () async {
        final client = ApiClient(
            baseUrl: _scope.backendUrl,
            tokenProvider: () async => 'a',
            httpClient: MockClient((request) async {
              expect(request.url.path, '/api/v1/settings');
              expect(request.headers['authorization'], 'Bearer a');
              return http.Response(
                  jsonEncode(snapshot({'language': 'en'}, {'language': 3})),
                  200);
            }));
        await SettingsSyncClient(
            client: client,
            store: store,
            queue: queue,
            isCurrentSession: () => true).refresh();
        expect((await store.read())['language'], 'en');
      });

      test('delayed GET after same-field edit and ack cannot restore old value',
          () async {
        final started = Completer<void>();
        final response = Completer<http.Response>();
        final client = ApiClient(
            tokenProvider: () async => 'a',
            httpClient: MockClient((_) {
              started.complete();
              return response.future;
            }));
        final loading = SettingsSyncClient(
            client: client,
            store: store,
            queue: queue,
            isCurrentSession: () => true).refresh();
        await started.future;
        await save({'theme': 'dark'});
        await push(12);
        response.complete(http.Response(
            jsonEncode(snapshot({'theme': 'light'}, {'theme': 11})), 200));
        await loading;
        expect((await store.read())['theme'], 'dark');
        expect((await store.readFieldVersions())['theme']!.revision, 12);
        expect(await queue.listPending(), isEmpty);
      });

      test('old receipt cannot remove or stamp a newer same-field edit',
          () async {
        await save({'theme': 'dark'});
        final old = (await queue.listPending()).single;
        final started = Completer<void>();
        final response = Completer<http.Response>();
        final client = ApiClient(
            tokenProvider: () async => 'a',
            httpClient: MockClient((_) {
              started.complete();
              return response.future;
            }));
        final pushing =
            SyncEngine(apiClient: client, store: queue).pushPending();
        await started.future;
        await save({'theme': 'light'});
        final edited = (await queue.listPending()).single;
        response.complete(http.Response(
            jsonEncode({
              'results': [receipt(old, 15)]
            }),
            200));
        await pushing;
        expect((await queue.listPending()).single.toJson(), edited.toJson());
        expect((await store.read())['theme'], 'light');
        expect((await store.readFieldVersions())['theme'], isNull);
      });

      for (final missing in [
        'effective_updated_at',
        'settings_revision',
        'settings_fields'
      ]) {
        test('missing $missing keeps v2 request exactly pending', () async {
          await save({'theme': 'dark'});
          final item = (await queue.listPending()).single;
          final raw = receipt(item, 10)..remove(missing);
          final client = ApiClient(
              tokenProvider: () async => 'a',
              httpClient: MockClient((_) async => http.Response(
                  jsonEncode({
                    'results': [raw]
                  }),
                  200)));
          await expectLater(
              SyncEngine(apiClient: client, store: queue).pushPending(),
              throwsFormatException);
          expect((await queue.listPending()).single.toJson(), item.toJson());
          expect(await store.readFieldVersions(), isEmpty);
        });
      }

      test('wrong receipt field is rejected without dequeue', () async {
        await save({'theme': 'dark'});
        final item = (await queue.listPending()).single;
        final client = ApiClient(
            tokenProvider: () async => 'a',
            httpClient: MockClient((_) async => http.Response(
                jsonEncode({
                  'results': [
                    receipt(item, 10, fields: ['language'])
                  ]
                }),
                200)));
        await expectLater(
            SyncEngine(apiClient: client, store: queue).pushPending(),
            throwsFormatException);
        expect((await queue.listPending()).single.toJson(), item.toJson());
      });

      test('direct legacy ack API cannot dequeue a v2 request without metadata',
          () async {
        await save({'theme': 'dark'});
        final item = (await queue.listPending()).single;
        await expectLater(
            queue.reconcilePush(
                submitted: [item],
                acknowledgedLocalIds: {item.localId},
                acknowledgedVersions: {item.localId: _stamp}),
            throwsFormatException);
        expect((await queue.listPending()).single.toJson(), item.toJson());
      });

      for (final alias in ['themeMode', 'weightUnit', 'mediaSettings']) {
        test('legacy alias $alias restricts old full snapshot scope', () async {
          final data = <String, dynamic>{
            'theme': 'dark',
            'weight_unit': 'kg',
            'language': 'en',
            'media': {'allow_video': false}
          };
          await store.applySettingsChange(
              {...pulled('theme', 'dark', 1), 'entity_id': alias, 'data': data},
              changeStore: queue);
          expect(
              await store.read(),
              switch (alias) {
                'themeMode' => {'theme': 'dark'},
                'weightUnit' => {'weight_unit': 'kg'},
                _ => {
                    'media': {'allow_video': false}
                  },
              });
        });
      }

      for (final marker in [
        (id: 'old-marker', action: 'update', data: null),
        (id: 'old-empty', action: 'update', data: <String, dynamic>{}),
        (id: 'first-delete', action: 'delete', data: null),
      ]) {
        test('legacy no-op ${marker.id} accepts exact empty receipt', () async {
          final item = PendingSyncChange(
              localId: marker.id,
              entityType: 'settings',
              entityId: marker.id,
              action: marker.action,
              data: marker.data,
              updatedAt: _stamp);
          await queue.enqueue(item);
          final client = ApiClient(
              tokenProvider: () async => 'a',
              httpClient: MockClient((request) async {
                expect((jsonDecode(request.body) as Map)['changes'],
                    [item.toPushJson()]);
                return http.Response(
                    jsonEncode({
                      'results': [receipt(item, 7, fields: [])]
                    }),
                    200);
              }));
          await SyncEngine(apiClient: client, store: queue).pushPending();
          expect(await queue.listPending(), isEmpty);
          expect(await store.read(), isEmpty);
          expect(
              await store.applySettingsChange({
                ...pulled('theme', null, 7),
                'entity_id': marker.id,
                'action': marker.action,
                'data': marker.data
              }, changeStore: queue),
              isFalse);
        });
      }

      test(
          'same leaf stamp exceeds server time without borrowing other field clock',
          () async {
        final future = DateTime.now().toUtc().add(const Duration(days: 10));
        await store.applyFieldSnapshot(
            snapshot({'theme': 'light'}, {'theme': 8}, stamp: future),
            changeStore: queue);
        await save({'theme': 'dark', 'language': 'en'});
        final pending = await queue.listPending();
        expect(pending.first.updatedAt,
            future.add(const Duration(microseconds: 1)));
        expect(pending.last.updatedAt.isBefore(future), isTrue);
        await push(9, stamp: _stamp);
        await store.applySettingsChange(pulled('theme', 'system', 10),
            changeStore: queue);
        expect((await store.read())['theme'], 'system');
      });

      test('null and delete reset only one leaf and retain new revision',
          () async {
        await store.applyFieldSnapshot(
            snapshot(
                {'theme': 'dark', 'language': 'en', 'media.allow_video': false},
                {'theme': 1, 'language': 1, 'media.allow_video': 1}),
            changeStore: queue);
        await store.applySettingsChange(pulled('theme', null, 2),
            changeStore: queue);
        await store.applySettingsChange(
            pulled('media.allow_video', null, 3, action: 'delete'),
            changeStore: queue);
        expect(await store.read(), {
          'theme': 'system',
          'language': 'en',
          'media': {'allow_video': true}
        });
        expect((await store.readFieldVersions())['media.allow_video']!.revision,
            3);
        await save({'theme': 'dark'});
        await save({'theme': null});
        expect((await queue.listPending()).single.data, {
          'protocol_version': 2,
          'settings': {'theme': 'system'}
        });
      });

      for (final viaPull in [false, true]) {
        test(
            'legacy save after fast-clock ${viaPull ? 'pull' : 'GET'} exceeds known field stamp',
            () async {
          final clamped =
              DateTime.now().toUtc().add(const Duration(seconds: 5));
          if (viaPull) {
            await store.applySettingsChange({
              ...pulled('theme', 'dark', 12),
              'updated_at': clamped.toIso8601String(),
              'data': {'theme': 'dark', 'language': 'en'},
              'entity_id': 'settings',
            }, changeStore: queue);
          } else {
            await store.applyFieldSnapshot(
                snapshot({
                  'theme': 'dark',
                  'language': 'en'
                }, {
                  'theme': 12,
                  'language': 12
                }, stamp: clamped),
                changeStore: queue);
          }
          await store.update({'theme': 'light'}, afterPersist: (current) async {
            final change =
                await store.createSyncChange(key: 'settings', data: current);
            expect(change.updatedAt.isAfter(clamped), isTrue);
            expect(change.data, current);
            expect(change.data!.containsKey('protocol_version'), isFalse);
            await queue.enqueue(change);
          });
          final pending = (await queue.listPending()).single;
          final client = ApiClient(
              tokenProvider: () async => 'a',
              httpClient: MockClient((request) async {
                final sent =
                    (jsonDecode(request.body) as Map)['changes'][0] as Map;
                expect(
                    DateTime.parse(sent['updated_at'] as String)
                        .isAfter(clamped),
                    isTrue);
                return http.Response(
                    jsonEncode({
                      'results': [
                        receipt(pending, 13,
                            stamp: clamped.add(const Duration(microseconds: 1)),
                            fields: ['theme', 'language'])
                      ]
                    }),
                    200);
              }));
          expect(
              (await SyncEngine(apiClient: client, store: queue).pushPending())
                  .accepted,
              1);
          expect(await queue.listPending(), isEmpty);
          expect((await store.read())['theme'], 'light');
          expect((await store.readFieldVersions())['theme']!.revision, 13);
        });
      }

      test('pending protection retains observed server clock for the next edit',
          () async {
        await save({'theme': 'dark'});
        final observed = DateTime.now().toUtc().add(const Duration(seconds: 5));
        await store.applyFieldSnapshot(
            snapshot({'theme': 'light'}, {'theme': 20}, stamp: observed),
            changeStore: queue);
        expect((await store.read())['theme'], 'dark');
        expect(await store.readFieldVersions(), isEmpty);
        await save({'theme': 'system'});
        expect((await queue.listPending()).single.updatedAt.isAfter(observed),
            isTrue);
        await push(21, stamp: observed.add(const Duration(microseconds: 1)));
        await store.applyFieldSnapshot(
            snapshot({'theme': 'dark'}, {'theme': 22},
                stamp: observed.add(const Duration(microseconds: 2))),
            changeStore: queue);
        expect((await store.read())['theme'], 'dark');
      });

      test(
          'old exact receipt retains clock without stamping or removing a newer edit',
          () async {
        await save({'theme': 'dark'});
        final old = (await queue.listPending()).single;
        await save({'theme': 'light'});
        final newer = (await queue.listPending()).single;
        final observed = DateTime.now().toUtc().add(const Duration(seconds: 5));
        await queue.reconcileSettingsPush(submitted: [
          old
        ], receipts: {
          old.localId: SettingsFieldReceipt(
              SettingsFieldVersion(20, observed), {'theme'})
        }, acknowledgedLocalIds: {
          old.localId
        }, acknowledgedVersions: {
          old.localId: observed
        }, retryErrors: {});
        expect((await queue.listPending()).single.toJson(), newer.toJson());
        expect((await store.read())['theme'], 'light');
        expect(await store.readFieldVersions(), isEmpty);
        await save({'theme': 'system'});
        expect((await queue.listPending()).single.updatedAt.isAfter(observed),
            isTrue);
      });

      test(
          'legacy leaf full snapshot has narrow scope and preserves formats raw',
          () async {
        const raw = {
          'theme': 'dark',
          'language': 'en',
          'media': {
            'max_video_size': 80,
            'allowed_image_formats': ['png', 'jpg'],
            'allowed_video_formats': ['mp4'],
          }
        };
        await store.update(raw);
        final old = settingsSyncChange(key: 'theme', data: raw);
        await queue.enqueue(old);
        await store.applyFieldSnapshot(
            snapshot({'language': 'zh-CN'}, {'language': 2}),
            changeStore: queue);
        expect((await store.read())['language'], 'zh-CN');
        var requests = 0;
        final client = ApiClient(
            tokenProvider: () async => 'a',
            httpClient: MockClient((request) async {
              expect((jsonDecode(request.body) as Map)['changes'],
                  [old.toPushJson()]);
              requests++;
              if (requests == 1) throw http.ClientException('lost response');
              return http.Response(
                  jsonEncode({
                    'results': [receipt(old, 3, status: 'skipped')]
                  }),
                  200);
            }));
        final engine = SyncEngine(apiClient: client, store: queue);
        await expectLater(
            engine.pushPending(), throwsA(isA<http.ClientException>()));
        expect((await queue.listPending()).single.toJson(), old.toJson());
        await engine.pushPending();
        expect(await queue.listPending(), isEmpty);
        expect((await store.read())['language'], 'zh-CN');
      });

      test('legacy opaque deletion resets only fields established by its ID',
          () async {
        await store.update({'language': 'en'});
        await store.applySettingsChange({
          ...pulled('theme', 'dark', 1),
          'entity_id': 'old-device',
          'data': {'theme': 'dark'}
        }, changeStore: queue);
        await store.applySettingsChange({
          ...pulled('theme', null, 2),
          'entity_id': 'old-device',
          'action': 'delete',
          'data': null
        }, changeStore: queue);
        expect(await store.read(), {'theme': 'system', 'language': 'en'});
      });

      test('replaying an old opaque delete cannot expand its field scope',
          () async {
        final changes = [
          {
            ...pulled('theme', 'dark', 1),
            'entity_id': 'old-device',
            'data': {'theme': 'dark'},
          },
          {
            ...pulled('theme', null, 2),
            'entity_id': 'old-device',
            'action': 'delete',
            'data': null,
            'updated_at':
                _stamp.add(const Duration(seconds: 1)).toIso8601String(),
          },
          {
            ...pulled('language', 'en', 3),
            'entity_id': 'old-device',
            'data': {'language': 'en'},
            'updated_at':
                _stamp.subtract(const Duration(seconds: 1)).toIso8601String(),
          },
        ];
        for (final change in changes) {
          await store.applySettingsChange(change, changeStore: queue);
        }
        final before = await store.read();
        for (final change in changes) {
          await store.applySettingsChange(change, changeStore: queue);
        }
        expect(await store.read(), before);
      });

      for (final payload in <Object?>[
        {'theme': 'invalid-old-value', 'language': 123, 'media': 'old'},
        ['old-snapshot'],
        'old-snapshot',
      ]) {
        for (final id in [
          'themeMode',
          'mediaSettings',
          'old-device',
          'unknown'
        ]) {
          test('historical $id deletion ignores retained payload $payload',
              () async {
            await store.applySettingsChange({
              ...pulled('theme', 'dark', 1),
              'entity_id': 'old-device',
              'data': {
                'theme': 'dark',
                'media': {'allow_video': false}
              }
            }, changeStore: queue);
            await store.update({'language': 'en'});
            await store.applySettingsChange({
              ...pulled('theme', null, 2),
              'entity_id': id,
              'action': 'delete',
              'data': payload,
            }, changeStore: queue);
            final values = settingsLeaves(await store.read());
            expect(values['language'], 'en');
            expect(values['theme'],
                id == 'themeMode' || id == 'old-device' ? 'system' : 'dark');
            expect(values['media.allow_video'],
                id == 'mediaSettings' || id == 'old-device');
            final versions = await store.readFieldVersions();
            if (id == 'themeMode' || id == 'old-device') {
              expect(versions['theme']!.revision, 2);
            }
          });
        }
      }

      test('legacy alias delete receipt cannot acknowledge an unrelated field',
          () async {
        final item = PendingSyncChange(
            localId: 'delete-theme-alias',
            entityType: 'settings',
            entityId: 'themeMode',
            action: 'delete',
            updatedAt: _stamp,
            data: {'theme': 'invalid historical snapshot'});
        expect(
            () => SettingsFieldReceipt.fromJson(
                receipt(item, 3, fields: ['language']), item),
            throwsFormatException);
        expect(
            SettingsFieldReceipt.fromJson(
                    receipt(item, 3, fields: ['theme']), item)
                .fields,
            {'theme'});
      });

      test(
          'account switch while GET is delayed never writes either new account or old cache',
          () async {
        var current = true;
        final started = Completer<void>();
        final response = Completer<http.Response>();
        final client = ApiClient(
            tokenProvider: () async => 'a',
            httpClient: MockClient((_) {
              started.complete();
              return response.future;
            }));
        final loading = SettingsSyncClient(
            client: client,
            store: store,
            queue: queue,
            isCurrentSession: () => current).refresh();
        final rejected = expectLater(loading, throwsStateError);
        await started.future;
        current = false;
        response.complete(http.Response(
            jsonEncode(snapshot({'theme': 'dark'}, {'theme': 1})), 200));
        await rejected;
        expect(await store.read(), isEmpty);
        expect(await queue.listPending(), isEmpty);
      });

      test('malformed complete GET fails without replacing any local value',
          () async {
        await store.update({'theme': 'dark'});
        final invalid = snapshot({}, {})..['settings'] = {'theme': 'light'};
        await expectLater(
            () => store.applyFieldSnapshot(invalid, changeStore: queue),
            throwsFormatException);
        expect(await store.read(), {'theme': 'dark'});
      });

      if (!native) {
        test('Web pull adapter consumes leaf revisions and handles reset',
            () async {
          final applier =
              web.SyncPullApplier(settingsStore: store, changeStore: queue);
          await applier.applyChanges(
              [pulled('theme', 'dark', 8), pulled('language', 'en', 2)]);
          await applier.applyChanges(
              [pulled('theme', 'light', 7), pulled('language', null, 3)]);
          expect(await store.read(), {'theme': 'dark', 'language': 'zh-CN'});
        });
      }
    });
  }
}
