import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/models/sync_change.dart';
import 'package:haypet_mobile/services/sync_change_store.dart';
import 'package:haypet_mobile/services/sync_engine.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('selected push snapshots IDs while waiting behind background sync',
      () async {
    final store = _ReceiptStore();
    final background = _change('background');
    final selected = _change('selected');
    final unrelated = _change('unrelated');
    await store.enqueue(background);
    final started = Completer<void>();
    final release = Completer<void>();
    var requests = 0;
    final client = MockClient((request) async {
      if (++requests == 1) {
        expect(jsonDecode(request.body)['changes'], [background.toPushJson()]);
        started.complete();
        await release.future;
        return _response({
          'results': [_result('background', 'accepted')]
        });
      }
      expect(jsonDecode(request.body)['changes'], [selected.toPushJson()]);
      return _response({
        'results': [_result('selected', 'accepted')]
      });
    });
    final backgroundPush = _engine(client, store: store).pushPending();
    await started.future;
    await store.enqueue(selected);
    await store.enqueue(unrelated);
    final ids = {selected.localId};
    final formPush = _engine(client, store: store).pushPending(localIds: ids);
    ids.add(unrelated.localId);
    expect(requests, 1);
    release.complete();
    expect((await backgroundPush).accepted, 1);
    expect((await formPush).accepted, 1);
    expect(requests, 2);
    await _expectQueue(store, [unrelated]);
  });

  test(
      'selected push does not resend a creation acknowledged by background sync',
      () async {
    final store = _ReceiptStore();
    final selected = _change('selected');
    await store.enqueue(selected);
    final started = Completer<void>();
    final release = Completer<void>();
    var requests = 0;
    final client = MockClient((request) async {
      requests++;
      started.complete();
      await release.future;
      return _response({
        'results': [_result('selected', 'accepted')]
      });
    });
    final backgroundPush = _engine(client, store: store).pushPending();
    await started.future;
    final formPush =
        _engine(client, store: store).pushPending(localIds: {selected.localId});
    release.complete();
    expect((await backgroundPush).accepted, 1);
    final summary = await formPush;
    expect((summary.accepted, summary.skipped, summary.rejected), (0, 0, 0));
    expect(requests, 1);
    await _expectQueue(store, []);
  });

  test('valid mixed receipt reconciles by entity key, not response order',
      () async {
    final store = _ReceiptStore();
    final accepted = _change('shared');
    final skipped = _change('skipped');
    final rejected = _change('shared', entityType: 'weight', retryCount: 2);
    await store.replaceAll([accepted, skipped, rejected]);
    final engine = _engine(
      MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.path, '/api/v1/sync/push');
        expect(jsonDecode(request.body)['changes'], [
          accepted.toPushJson(),
          skipped.toPushJson(),
          rejected.toPushJson(),
        ]);
        return _response({
          'results': [
            _result('shared', 'rejected',
                entityType: 'weight', reason: 'older_than_existing'),
            _result('skipped', 'skipped', reason: 'idempotent'),
            _result('shared', 'accepted'),
          ],
        });
      }),
      store: store,
    );

    final summary = await engine.pushPending();

    expect((summary.accepted, summary.skipped, summary.rejected), (1, 1, 1));
    expect(summary.results.map((result) => result.status),
        ['rejected', 'skipped', 'accepted']);
    expect(summary.results.first.entityType, 'weight');
    expect(summary.results.first.reason, 'older_than_existing');
    expect(summary.results.last.reason, isNull);
    expect(store.reconciliations, 1);
    await _expectQueue(store, [
      rejected.copyWith(retryCount: 3, lastError: 'older_than_existing'),
    ]);
  });

  test(
      'server versions are parsed as UTC and reconciled by local submission ID',
      () async {
    final store = _ReceiptStore();
    final change = _change('snapshot', entityType: 'settings');
    await store.enqueue(change);
    final summary = await _engine(
            MockClient((_) async => _response({
                  'results': [
                    {
                      ..._result('snapshot', 'accepted',
                          entityType: 'settings'),
                      'effective_updated_at': '2026-11-05T00:00:00.123456',
                    }
                  ],
                })),
            store: store)
        .pushPending();
    final expected = DateTime.utc(2026, 11, 5, 0, 0, 0, 123, 456);
    expect(summary.results.single.effectiveUpdatedAt, expected);
    expect(store.versions, {change.localId: expected});
    await _expectQueue(store, []);
  });

  test('partial receipt retries omitted entries and resubmits only those',
      () async {
    final store = _ReceiptStore();
    final missing = _change('missing', retryCount: 4, lastError: 'previous');
    await store.replaceAll([_change('accepted'), _change('skipped'), missing]);
    var requests = 0;
    final engine = _engine(
      MockClient((request) async {
        requests++;
        if (requests == 1) {
          return _response({
            'results': [
              _result('skipped', 'skipped', reason: 'idempotent'),
              _result('accepted', 'accepted'),
            ],
          });
        }
        expect(jsonDecode(request.body)['changes'], [missing.toPushJson()]);
        return _response({
          'results': [_result('missing', 'accepted')],
        });
      }),
      store: store,
    );

    final first = await engine.pushPending();
    final remaining = await store.listPending();
    expect((first.accepted, first.skipped, first.rejected), (1, 1, 0));
    expect(first.results, hasLength(2));
    expect(remaining.single.lastError, isNotEmpty);
    expect(remaining.single.lastError, isNot('previous'));
    await _expectQueue(store, [
      missing.copyWith(retryCount: 5, lastError: remaining.single.lastError),
    ]);

    final second = await engine.pushPending();
    expect((second.accepted, second.skipped, second.rejected), (1, 0, 0));
    expect(second.results, hasLength(1));
    expect(requests, 2);
    await _expectQueue(store, []);
  });

  test('empty results retries every submission without inventing statuses',
      () async {
    final store = _ReceiptStore();
    final submitted = [_change('first'), _change('second', retryCount: 3)];
    await store.replaceAll(submitted);
    final summary = await _engine(
      MockClient((_) async => _response({'results': []})),
      store: store,
    ).pushPending();

    expect((summary.accepted, summary.skipped, summary.rejected), (0, 0, 0));
    expect(summary.results, isEmpty);
    final remaining = await store.listPending();
    expect(remaining.map((change) => change.retryCount), [1, 4]);
    expect(remaining.every((change) => change.lastError?.isNotEmpty == true),
        isTrue);
    expect(remaining.map((change) => change.toPushJson()),
        submitted.map((change) => change.toPushJson()));
    expect(await store.countPending(), 2);
  });

  for (final reason in <String?>[null, '', '   ']) {
    test('rejected receipt with absent or blank reason still retries ($reason)',
        () async {
      final store = _ReceiptStore();
      await store.enqueue(_change('rejected'));
      final summary = await _engine(
        MockClient((_) async => _response({
              'results': [_result('rejected', 'rejected', reason: reason)],
            })),
        store: store,
      ).pushPending();

      expect(summary.rejected, 1);
      final remaining = await store.listPending();
      expect(remaining.single.retryCount, 1);
      expect(remaining.single.lastError?.trim(), isNotEmpty);
    });
  }

  final malformedEnvelopes = <String, Object?>{
    'null body': null,
    'array body': [],
    'string body': 'results',
    'number body': 1,
    'boolean body': true,
    'missing results': {},
    'null results': {'results': null},
    'object results': {'results': {}},
    'string results': {'results': '[]'},
    'number results': {'results': 1},
    'boolean results': {'results': false},
  };
  for (final fixture in malformedEnvelopes.entries) {
    test('rejects malformed envelope: ${fixture.key}', () async {
      await _expectInvalidReceipt(fixture.value);
    });
  }

  final malformedEntries = <String, Object?>{
    'null entry': null,
    'string entry': 'accepted',
    'number entry': 1,
    'boolean entry': true,
    'array entry': [],
    'empty object': {},
    for (final field in ['entity_type', 'entity_id', 'status'])
      'missing $field': {..._result('second', 'accepted')}..remove(field),
    for (final field in [
      'entity_type',
      'entity_id',
      'status',
      'reason',
      'effective_updated_at'
    ])
      for (final value in <Object?>[null, 1, true, [], {}])
        '$field has invalid value $value': {
          ..._result('second', 'accepted'),
          field: value,
        },
    for (final field in ['entity_type', 'entity_id'])
      for (final value in ['', '   '])
        '$field is blank "$value"': {
          ..._result('second', 'accepted'),
          field: value,
        },
    for (final status in ['', 'unknown', 'Accepted', ' accepted '])
      'unknown status "$status"': _result('second', status),
    for (final stamp in ['', 'not-a-date'])
      'invalid server version "$stamp"': {
        ..._result('second', 'accepted'),
        'effective_updated_at': stamp,
      },
  };
  for (final fixture in malformedEntries.entries) {
    test('rejects entire receipt after valid prefix: ${fixture.key}', () async {
      await _expectInvalidReceipt({
        'results': [_result('first', 'accepted'), fixture.value],
      });
    });
  }

  for (final first in ['accepted', 'skipped', 'rejected']) {
    for (final duplicate in ['accepted', 'skipped', 'rejected']) {
      test('rejects duplicate acknowledgement $first then $duplicate',
          () async {
        await _expectInvalidReceipt({
          'results': [
            _result('first', first),
            _result('second', 'accepted'),
            _result('first', duplicate),
          ],
        });
      });
    }
  }

  for (final foreign in [
    _result('unsubmitted', 'accepted'),
    _result('first', 'skipped', entityType: 'weight'),
    _result('unsubmitted', 'rejected', reason: 'older_than_existing'),
  ]) {
    test('rejects foreign entity receipt $foreign', () async {
      await _expectInvalidReceipt({
        'results': [_result('first', 'accepted'), foreign],
      });
    });
  }

  test('does not coerce a numeric acknowledgement ID to a submitted string',
      () async {
    await _expectInvalidReceipt({
      'results': [
        {..._result('7', 'accepted'), 'entity_id': 7},
      ],
    }, submitted: [
      _change('7')
    ]);
  });

  test('entity key matching cannot collide through delimiter-bearing IDs',
      () async {
    await _expectInvalidReceipt({
      'results': [_result('id', 'accepted', entityType: 'event::branch')],
    }, submitted: [
      _change('branch::id')
    ]);
  });

  for (final status in ['accepted', 'skipped', 'rejected', 'missing']) {
    for (final reuseLocalId in [false, true]) {
      test('$status receipt preserves in-flight edit (reuse ID: $reuseLocalId)',
          () async {
        final store = _ReceiptStore();
        final submitted = _change('same');
        final newer =
            _change('same', version: 2, retryCount: 5, lastError: 'new')
                .copyWith(
                    localId: reuseLocalId ? submitted.localId : null,
                    lastError: 'new');
        final unrelated = _change('unrelated');
        await store.enqueue(submitted);
        final started = Completer<void>();
        final release = Completer<void>();
        final engine = _engine(
          MockClient((request) async {
            expect(
                jsonDecode(request.body)['changes'], [submitted.toPushJson()]);
            started.complete();
            await release.future;
            return _response({
              'results': [
                if (status != 'missing') _result('same', status),
              ],
            });
          }),
          store: store,
        );
        final push = engine.pushPending();
        await started.future;
        try {
          await store.enqueue(newer);
          await store.enqueue(unrelated);
        } finally {
          release.complete();
        }
        final summary = await push;

        expect(summary.accepted, status == 'accepted' ? 1 : 0);
        expect(summary.skipped, status == 'skipped' ? 1 : 0);
        expect(summary.rejected, status == 'rejected' ? 1 : 0);
        await _expectQueue(store, [newer, unrelated]);
      });
    }
  }

  test('an in-flight enqueue is foreign to the submitted batch', () async {
    final store = _ReceiptStore();
    final submitted = _change('first');
    final newer = _change('new');
    await store.enqueue(submitted);
    final engine = _engine(
      MockClient((_) async {
        await store.enqueue(newer);
        return _response({
          'results': [_result('first', 'accepted'), _result('new', 'accepted')],
        });
      }),
      store: store,
    );

    await expectLater(engine.pushPending(), throwsFormatException);
    expect(store.reconciliations, 0);
    await _expectQueue(store, [submitted, newer]);
  });

  final staleReceipts = <String, Object?>{
    for (final status in ['accepted', 'skipped', 'rejected'])
      status: {
        'results': [_result('first', status)]
      },
    'missing': {'results': []},
    'malformed envelope': {'results': null},
    'malformed entry': {
      'results': [null]
    },
    'unknown status': {
      'results': [_result('first', 'unknown')]
    },
    'foreign': {
      'results': [_result('foreign', 'accepted')]
    },
    'contradictory': {
      'results': [_result('first', 'accepted'), _result('first', 'rejected')],
    },
  };
  for (final fixture in staleReceipts.entries) {
    test('stale session wins over ${fixture.key} receipt', () async {
      final store = _ReceiptStore();
      final submitted = _change('first', retryCount: 2, lastError: 'keep');
      await store.enqueue(submitted);
      var active = true;
      final engine = _engine(
        MockClient((_) async {
          active = false;
          return _response(fixture.value);
        }),
        store: store,
        isCurrentSession: () => active,
      );

      await expectLater(engine.pushPending(), throwsStateError);
      expect(store.reconciliations, 0);
      await _expectQueue(store, [submitted]);
    });
  }

  test('invalid receipt releases serialization for the next queued push',
      () async {
    final store = _ReceiptStore();
    await store.enqueue(_change('first'));
    final started = Completer<void>();
    final release = Completer<void>();
    var requests = 0;
    final client = MockClient((request) async {
      if (++requests == 1) {
        started.complete();
        await release.future;
        return _response({
          'results': [
            _result('first', 'accepted'),
            _result('first', 'accepted')
          ],
        });
      }
      expect(jsonDecode(request.body)['changes'], [
        _change('first').toPushJson(),
        _change('new').toPushJson(),
      ]);
      return _response({
        'results': [_result('first', 'accepted'), _result('new', 'accepted')],
      });
    });
    final engine = _engine(client, store: store);
    final first = engine.pushPending();
    final failed = expectLater(first, throwsFormatException);
    await started.future;
    await store.enqueue(_change('new'));
    final second = engine.pushPending();
    expect(requests, 1);
    release.complete();
    await failed;
    final summary = await second;

    expect(requests, 2);
    expect(summary.accepted, 2);
    expect(summary.results, hasLength(2));
    expect(store.reconciliations, 1);
    await _expectQueue(store, []);
  });
}

Future<void> _expectInvalidReceipt(
  Object? receipt, {
  List<PendingSyncChange>? submitted,
}) async {
  final store = _ReceiptStore();
  final changes = submitted ??
      [
        _change('first', retryCount: 2, lastError: 'keep first'),
        _change('second', retryCount: 3, lastError: 'keep second'),
      ];
  await store.replaceAll(changes);
  final engine = _engine(
    MockClient((_) async => _response(receipt)),
    store: store,
  );

  await expectLater(engine.pushPending(), throwsFormatException);
  expect(store.reconciliations, 0);
  await _expectQueue(store, changes);
}

Future<void> _expectQueue(
  SyncChangeStore store,
  List<PendingSyncChange> expected,
) async {
  expect((await store.listPending()).map((change) => change.toJson()),
      expected.map((change) => change.toJson()));
  expect(await store.countPending(), expected.length);
  final prefs = await SharedPreferences.getInstance();
  expect(prefs.getInt('sync.pending_count'), expected.length);
}

SyncEngine _engine(
  http.Client client, {
  required SyncChangeStore store,
  bool Function()? isCurrentSession,
}) {
  addTearDown(client.close);
  return SyncEngine(
    apiClient: ApiClient(
      baseUrl: 'http://test.local/api/v1',
      httpClient: client,
      tokenProvider: () async => 'test-token',
    ),
    store: store,
    isCurrentSession: isCurrentSession,
  );
}

PendingSyncChange _change(
  String id, {
  String entityType = 'event',
  int version = 1,
  int retryCount = 0,
  String? lastError,
}) =>
    PendingSyncChange(
      localId: '$entityType:$id:update:$version',
      entityType: entityType,
      entityId: id,
      action: 'update',
      data: {'description': '$id version $version'},
      updatedAt: DateTime.utc(2026, 11, 5, 0, 0, version),
      retryCount: retryCount,
      lastError: lastError,
    );

Map<String, Object?> _result(
  String id,
  String status, {
  String entityType = 'event',
  String? reason,
}) =>
    {
      'entity_type': entityType,
      'entity_id': id,
      'status': status,
      if (reason != null) 'reason': reason,
    };

http.Response _response(Object? receipt) =>
    http.Response(jsonEncode(receipt), 200);

class _ReceiptStore extends SyncChangeStore {
  int reconciliations = 0;
  Map<String, DateTime> versions = {};

  @override
  Future<void> reconcilePush({
    required List<PendingSyncChange> submitted,
    Set<String> acknowledgedLocalIds = const {},
    Map<String, DateTime> acknowledgedVersions = const {},
    Map<String, String> retryErrors = const {},
    bool Function()? isCurrentSession,
  }) {
    reconciliations++;
    versions = Map.of(acknowledgedVersions);
    return super.reconcilePush(
      submitted: submitted,
      acknowledgedLocalIds: acknowledgedLocalIds,
      acknowledgedVersions: acknowledgedVersions,
      retryErrors: retryErrors,
      isCurrentSession: isCurrentSession,
    );
  }
}
