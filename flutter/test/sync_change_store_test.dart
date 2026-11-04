import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/models/sync_change.dart';
import 'package:haypet_mobile/services/sync_change_store.dart';
import 'package:haypet_mobile/services/sync_engine.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final entry in {
    'truncated JSON': '[{',
    'empty text': '',
    'wrong root': '{}',
    'non-object entry': '[42]',
    'missing identity':
        jsonEncode([_change('old').toJson()..remove('entity_id')]),
    'invalid timestamp': jsonEncode([
      {..._change('old').toJson(), 'updated_at': 'invalid'},
    ]),
    'invalid payload': jsonEncode([
      {
        ..._change('old').toJson(),
        'data': ['not a map']
      },
    ]),
    'mixed valid and invalid': jsonEncode([_change('old').toJson(), {}]),
  }.entries) {
    test('preserves corrupt queue bytes on ${entry.key}', () async {
      SharedPreferences.setMockInitialValues({
        'sync.pending_changes.v1': entry.value,
        'sync.pending_count': 7,
      });
      const store = SyncChangeStore();
      await expectLater(store.listPending(), throwsFormatException);
      await expectLater(store.countPending(), throwsFormatException);
      await expectLater(store.enqueue(_change('new')), throwsFormatException);
      await expectLater(
        store.reconcilePush(submitted: [_change('old')]),
        throwsFormatException,
      );
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('sync.pending_changes.v1'), entry.value);
      expect(prefs.getInt('sync.pending_count'), 7);
    });
  }

  test('simultaneous enqueues through distinct stores retain every entity',
      () async {
    final changes = List.generate(20, (index) => _change('entity-$index'));
    final stores = List.generate(changes.length, (_) => _newStore());
    expect(identical(stores.first, stores.last), isFalse);
    await Future.wait([
      for (var index = 0; index < changes.length; index++)
        stores[index].enqueue(changes[index]),
    ]);

    final pending = await const SyncChangeStore().listPending();
    expect(pending.map((change) => change.toJson()).toList(),
        changes.map((change) => change.toJson()).toList());
    expect(await const SyncChangeStore().countPending(), 20);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('sync.pending_count'), 20);
    expect(
        jsonDecode(prefs.getString('sync.pending_changes.v1')!), hasLength(20));
  });

  test(
      'concurrent same-entity enqueues keep the last call and unrelated writes',
      () async {
    final writes = <Future<void>>[];
    for (var version = 1; version <= 10; version++) {
      writes.add(_newStore().enqueue(_change('same', version: version)));
      writes.add(_newStore().enqueue(_change('other-$version')));
    }
    await Future.wait(writes);

    final pending = await const SyncChangeStore().listPending();
    expect(pending, hasLength(11));
    expect(pending.singleWhere((change) => change.entityId == 'same').toJson(),
        _change('same', version: 10).toJson());
    expect(pending.where((change) => change.entityId != 'same'), hasLength(10));
  });

  test(
      'clear and enqueue follow invocation order without resurrecting old data',
      () async {
    await const SyncChangeStore().enqueue(_change('old'));
    final beforeClear = _newStore().enqueue(_change('before-clear'));
    final clearing = _newStore().clear();
    final afterClear = _newStore().enqueue(_change('after-clear'));
    await Future.wait([beforeClear, clearing, afterClear]);

    final pending = await const SyncChangeStore().listPending();
    expect(pending.map((change) => change.entityId), ['after-clear']);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('sync.pending_count'), 1);
  });

  test('a failed enqueue does not poison subsequent store operations',
      () async {
    final bad = _change('bad').copyWith(data: {'unsupported': Object()});
    final failure = expectLater(
        _newStore().enqueue(bad), throwsA(isA<JsonUnsupportedObjectError>()));
    final good = _newStore().enqueue(_change('good'));
    await failure;
    await good;

    expect(
        (await const SyncChangeStore().listPending()).single.entityId, 'good');
  });

  test('explicit replacement and enqueues follow invocation order', () async {
    await const SyncChangeStore().enqueue(_change('old'));
    final replacement = _change('replacement');
    final changes = [replacement];
    final before = _newStore().enqueue(_change('before-replacement'));
    final replacing = _newStore().replaceAll(changes);
    changes.clear();
    final after = _newStore().enqueue(_change('after-replacement'));
    await Future.wait([before, replacing, after]);

    final pending = await const SyncChangeStore().listPending();
    expect(pending.map((change) => change.toJson()), [
      replacement.toJson(),
      _change('after-replacement').toJson(),
    ]);
  });

  test(
      'stale reconciliations cannot replace newer retry state or acknowledge it',
      () async {
    final submitted = _change('same', retryCount: 2, lastError: 'original');
    await const SyncChangeStore().enqueue(submitted);
    await Future.wait([
      _newStore().reconcilePush(
        submitted: [submitted],
        retryErrors: {submitted.localId: 'first response'},
      ),
      _newStore().reconcilePush(
        submitted: [submitted],
        retryErrors: {submitted.localId: 'stale response'},
      ),
      _newStore().reconcilePush(
        submitted: [submitted],
        acknowledgedLocalIds: {submitted.localId},
      ),
    ]);

    final pending = await const SyncChangeStore().listPending();
    expect(
        pending.single.toJson(),
        submitted
            .copyWith(retryCount: 3, lastError: 'first response')
            .toJson());
  });

  test('reconciliation only changes submitted snapshots with explicit results',
      () async {
    final acknowledged = _change('acknowledged');
    final retried = _change('retried');
    final unmentioned =
        _change('unmentioned', retryCount: 5, lastError: 'keep');
    final unrelatedAck = _change('unrelated-ack');
    final unrelatedRetry = _change('unrelated-retry');
    await Future.wait([
      for (final change in [
        acknowledged,
        retried,
        unmentioned,
        unrelatedAck,
        unrelatedRetry,
      ])
        _newStore().enqueue(change),
    ]);
    await const SyncChangeStore().reconcilePush(
      submitted: [acknowledged, retried, unmentioned],
      acknowledgedLocalIds: {acknowledged.localId, unrelatedAck.localId},
      retryErrors: {
        retried.localId: 'retry this',
        unrelatedRetry.localId: 'not submitted',
      },
    );

    final pending = await const SyncChangeStore().listPending();
    expect(pending.map((change) => change.toJson()), [
      retried.copyWith(retryCount: 1, lastError: 'retry this').toJson(),
      unmentioned.toJson(),
      unrelatedAck.toJson(),
      unrelatedRetry.toJson(),
    ]);
  });

  for (final status in ['accepted', 'skipped', 'rejected']) {
    test('$status delayed response retains unrelated enqueue', () async {
      final submitted = _change('submitted', retryCount: 2);
      final newer =
          _change('unrelated', retryCount: 7, lastError: 'newer retry');
      final pending = await _duringPush(
        submitted: submitted,
        status: status,
        during: () => _newStore().enqueue(newer),
      );

      expect(
          pending
              .singleWhere((change) => change.entityId == newer.entityId)
              .toJson(),
          newer.toJson());
      if (status == 'rejected') {
        final rejected = pending
            .singleWhere((change) => change.entityId == submitted.entityId);
        expect(rejected.retryCount, 3);
        expect(rejected.lastError, 'server-rejected');
        expect(pending, hasLength(2));
      } else {
        expect(pending, hasLength(1));
      }
    });

    test('$status delayed response preserves a newer same-entity version',
        () async {
      final newer =
          _change('same', version: 2, retryCount: 5, lastError: 'new');
      final pending = await _duringPush(
        submitted: _change('same'),
        status: status,
        during: () => _newStore().enqueue(newer),
      );

      expect(pending.single.toJson(), newer.toJson());
    });

    test(
        '$status delayed response preserves newer retry metadata for same localId',
        () async {
      final submitted = _change('same');
      final updated =
          submitted.copyWith(retryCount: 6, lastError: 'newer-error');
      final pending = await _duringPush(
        submitted: submitted,
        status: status,
        during: () => _newStore().enqueue(updated),
      );

      expect(pending.single.toJson(), updated.toJson());
    });

    test('$status delayed response does not acknowledge reused localId payload',
        () async {
      final submitted = _change('same');
      final updated = submitted.copyWith(data: {
        'description': 'replacement with reused localId',
        'metadata': {
          'nested': [2, 3]
        },
      });
      final pending = await _duringPush(
        submitted: submitted,
        status: status,
        during: () => _newStore().enqueue(updated),
      );

      expect(pending.single.toJson(), updated.toJson());
    });
  }

  test('rejected response cannot resurrect a queue cleared during HTTP',
      () async {
    final pending = await _duringPush(
      submitted: _change('cleared'),
      status: 'rejected',
      during: () => _newStore().clear(),
    );
    expect(pending, isEmpty);
  });

  test('missing response result retries only the unchanged submitted version',
      () async {
    const store = SyncChangeStore();
    await store.enqueue(_change('submitted'));
    final started = Completer<void>();
    final release = Completer<void>();
    final client = _Client((request) async {
      started.complete();
      await release.future;
      return http.Response(jsonEncode({'results': []}), 200);
    });
    final push = _engine(client).pushPending();
    await started.future;
    final newer = _change('new');
    await _newStore().enqueue(newer);
    release.complete();
    await push;

    final pending = await store.listPending();
    expect(pending, hasLength(2));
    expect(pending.singleWhere((change) => change.entityId == 'new').toJson(),
        newer.toJson());
    final retried =
        pending.singleWhere((change) => change.entityId == 'submitted');
    expect(retried.retryCount, 1);
    expect(retried.lastError, isNotEmpty);
  });

  test('concurrent engine instances submit one unchanged version only once',
      () async {
    await const SyncChangeStore().enqueue(_change('same'));
    final started = Completer<void>();
    final release = Completer<void>();
    var requests = 0;
    final client = _Client((request) async {
      final current = ++requests;
      if (current == 1) {
        started.complete();
        await release.future;
      }
      return _responseFor(request, 'accepted');
    });
    final first = _engine(client).pushPending();
    await started.future;
    final second = _engine(client).pushPending();
    release.complete();
    final summaries = await Future.wait([first, second]);

    expect(requests, 1);
    expect(summaries.map((summary) => summary.accepted), [1, 0]);
    expect(await const SyncChangeStore().listPending(), isEmpty);
  });

  test('queued rejected pushes reconcile against fresh retry state', () async {
    await const SyncChangeStore().enqueue(_change('same'));
    final started = Completer<void>();
    final release = Completer<void>();
    final retryCounts = <int>[];
    final client = _Client((request) async {
      retryCounts
          .add((await const SyncChangeStore().listPending()).single.retryCount);
      if (retryCounts.length == 1) {
        started.complete();
        await release.future;
      }
      return _responseFor(request, 'rejected');
    });
    final first = _engine(client).pushPending();
    await started.future;
    final second = _engine(client).pushPending();
    release.complete();
    final summaries = await Future.wait([first, second]);

    expect(retryCounts, [0, 1]);
    expect(summaries.map((summary) => summary.rejected), [1, 1]);
    final pending = await const SyncChangeStore().listPending();
    expect(pending.single.retryCount, 2);
    expect(pending.single.lastError, 'server-rejected');
  });

  test(
      'concurrent push after replacement cannot resurrect rejected old version',
      () async {
    await const SyncChangeStore().enqueue(_change('same'));
    final started = Completer<void>();
    final release = Completer<void>();
    final secondStarted = Completer<void>();
    final submittedDescriptions = <String>[];
    final client = _Client((request) async {
      final change =
          (jsonDecode(request.body)['changes'] as List).single as Map;
      submittedDescriptions.add(change['data']['description'] as String);
      if (submittedDescriptions.length == 1) {
        started.complete();
        await release.future;
        return _responseFor(request, 'rejected');
      }
      secondStarted.complete();
      return _responseFor(request, 'accepted');
    });
    final first = _engine(client).pushPending();
    await started.future;
    await _newStore().enqueue(_change('same', version: 2));
    final second = _engine(client).pushPending();
    // Give an incorrectly overlapping HTTP call a chance to finish before v1.
    await Future<void>.delayed(Duration.zero);
    final overlapped = secondStarted.isCompleted;
    release.complete();
    final summaries = await Future.wait([first, second]);

    expect(overlapped, isFalse);
    expect(submittedDescriptions, ['same version 1', 'same version 2']);
    expect(summaries.first.rejected, 1);
    expect(summaries.last.accepted, 1);
    expect(await const SyncChangeStore().listPending(), isEmpty);
  });

  test('HTTP failure releases push serialization without replacing the queue',
      () async {
    await const SyncChangeStore().enqueue(_change('same'));
    final started = Completer<void>();
    final release = Completer<void>();
    var requests = 0;
    final client = _Client((request) async {
      if (++requests == 1) {
        started.complete();
        await release.future;
        return http.Response('unavailable', 503);
      }
      return _responseFor(request, 'accepted');
    });
    final first = _engine(client).pushPending();
    final failed = expectLater(first, throwsA(isA<ApiException>()));
    await started.future;
    await _newStore().enqueue(_change('new'));
    final second = _engine(client).pushPending();
    release.complete();
    await failed;
    final result = await second;

    expect(requests, 2);
    expect(result.accepted, 2);
    expect(await const SyncChangeStore().listPending(), isEmpty);
  });
}

Future<List<PendingSyncChange>> _duringPush({
  required PendingSyncChange submitted,
  required String status,
  required Future<void> Function() during,
}) async {
  await const SyncChangeStore().enqueue(submitted);
  final started = Completer<void>();
  final release = Completer<void>();
  final client = _Client((request) async {
    started.complete();
    await release.future;
    return _responseFor(request, status);
  });
  final push = _engine(client).pushPending();
  await started.future;
  try {
    await during();
  } finally {
    release.complete();
  }
  final summary = await push;
  expect(summary.accepted, status == 'accepted' ? 1 : 0);
  expect(summary.skipped, status == 'skipped' ? 1 : 0);
  expect(summary.rejected, status == 'rejected' ? 1 : 0);
  final pending = await const SyncChangeStore().listPending();
  final prefs = await SharedPreferences.getInstance();
  expect(prefs.getInt('sync.pending_count'), pending.length);
  return pending;
}

SyncChangeStore _newStore() {
  // Exercise separate instances rather than const-canonicalized stores.
  // ignore: prefer_const_constructors
  return SyncChangeStore();
}

SyncEngine _engine(http.Client client) => SyncEngine(
      apiClient: ApiClient(
        baseUrl: 'http://test.local/api/v1',
        httpClient: client,
        tokenProvider: () async => 'test-token',
      ),
      store: _newStore(),
    );

PendingSyncChange _change(String id,
        {int version = 1, int retryCount = 0, String? lastError}) =>
    PendingSyncChange(
      localId: 'event:$id:update:$version',
      entityType: 'event',
      entityId: id,
      action: 'update',
      data: {'description': '$id version $version'},
      updatedAt: DateTime.utc(2026, 11, 3, 0, 0, version),
      retryCount: retryCount,
      lastError: lastError,
    );

http.Response _responseFor(http.Request request, String status) {
  final changes = jsonDecode(request.body)['changes'] as List;
  return http.Response(
      jsonEncode({
        'results': [
          for (final change in changes)
            {
              'entity_type': change['entity_type'],
              'entity_id': change['entity_id'],
              'status': status,
              if (status == 'rejected') 'reason': 'server-rejected',
              if (status == 'skipped') 'reason': 'idempotent',
            },
        ],
      }),
      200);
}

class _Client extends http.BaseClient {
  _Client(this.handle);

  final Future<http.Response> Function(http.Request request) handle;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final copied = http.Request(request.method, request.url)
      ..headers.addAll(request.headers)
      ..body = await request.finalize().bytesToString();
    final response = await handle(copied);
    return http.StreamedResponse(
      Stream.value(response.bodyBytes),
      response.statusCode,
      headers: response.headers,
    );
  }
}
