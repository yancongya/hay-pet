import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/services/media_use.dart';

void main() {
  group('MediaUse.run', () {
    test('works without hooks and preserves generic results', () async {
      final use = MediaUse();
      final value = Object();

      expect(await use.run(() async => value), same(value));
      expect(await use.run<int>(() async => 42), 42);
      expect(await use.run<String?>(() async => null), isNull);
      await use.run<void>(() async {});
      await use.close();
      await expectLater(use.run(() async => value), throwsStateError);
    });

    test('scopes async work without leaking into the caller or hooks',
        () async {
      final key = Object();
      final inheritedKey = Object();
      final callerValue = Object();
      final mediaValue = Object();
      final inheritedValue = Object();
      final hookScopes = <Object?>[];
      final use = MediaUse(
        zoneValues: {key: mediaValue},
        beforeRun: () async => hookScopes.add(Zone.current[key]),
        release: () async => hookScopes.add(Zone.current[key]),
      );

      await runZoned(() async {
        expect(Zone.current[key], same(callerValue));
        final result = await use.run(() async {
          expect(Zone.current[key], same(mediaValue));
          expect(Zone.current[inheritedKey], same(inheritedValue));
          await Future<void>.value();
          expect(Zone.current[key], same(mediaValue));
          return Future<Object?>.microtask(() => Zone.current[key]);
        });
        expect(result, same(mediaValue));
        expect(Zone.current[key], same(callerValue));
        expect(hookScopes, [callerValue]);
        await use.close();
        expect(hookScopes, [callerValue, callerValue]);
      }, zoneValues: {key: callerValue, inheritedKey: inheritedValue});

      expect(Zone.current[key], isNull);
      expect(Zone.current[inheritedKey], isNull);
    });

    test('snapshots the supplied zone map', () async {
      final key = Object();
      final addedKey = Object();
      final original = Object();
      final values = <Object, Object>{key: original};
      final use = MediaUse(zoneValues: values);
      values[key] = Object();
      values[addedKey] = Object();

      await use.run(() async {
        expect(Zone.current[key], same(original));
        expect(Zone.current[addedKey], isNull);
      });
      await use.close();
    });

    test('awaits beforeRun on every call and does not auto-release', () async {
      final ready = Completer<void>();
      var checks = 0;
      var actions = 0;
      var releases = 0;
      final use = MediaUse(
        beforeRun: () {
          checks++;
          return ready.future;
        },
        release: () async => releases++,
      );

      final first = use.run(() async => ++actions);
      expect(checks, 1);
      expect(actions, 0);
      ready.complete();
      expect(await first, 1);
      expect(await use.run(() async => ++actions), 2);
      expect(checks, 2);
      expect(releases, 0);
      await use.close();
      expect(releases, 1);
    });

    for (final asynchronous in [false, true]) {
      test(
          'beforeRun failure skips action and permits retry (async: '
          '$asynchronous)', () async {
        final failure = StateError('beforeRun failed');
        var fail = true;
        var actions = 0;
        var checks = 0;
        var releases = 0;
        final use = MediaUse(
          beforeRun: () {
            checks++;
            if (fail) {
              if (asynchronous) return Future<void>.error(failure);
              throw failure;
            }
            return Future<void>.value();
          },
          release: () async => releases++,
        );

        await expectLater(
            use.run(() async => ++actions), throwsA(same(failure)));
        expect(actions, 0);
        expect(releases, 0);
        fail = false;
        expect(await use.run(() async => ++actions), 1);
        expect(checks, 2);
        await use.close();
        expect(releases, 1);
      });

      test(
          'action failure preserves error and permits retry (async: '
          '$asynchronous)', () async {
        final failure = StateError('action failed');
        final key = Object();
        final scope = Object();
        var releases = 0;
        final use = MediaUse(
          zoneValues: {key: scope},
          release: () async => releases++,
        );

        await expectLater(use.run<int>(() {
          expect(Zone.current[key], same(scope));
          if (asynchronous) return Future<int>.error(failure);
          throw failure;
        }), throwsA(same(failure)));
        expect(Zone.current[key], isNull);
        expect(releases, 0);
        expect(await use.run(() async => 7), 7);
        await use.close();
        expect(releases, 1);
      });
    }
  });

  group('MediaUse.close', () {
    test('is idempotent and rejects runs while releasing and after close',
        () async {
      final releaseReady = Completer<void>();
      var releases = 0;
      var checks = 0;
      var actions = 0;
      var closed = false;
      final use = MediaUse(
        beforeRun: () async => checks++,
        release: () {
          releases++;
          return releaseReady.future;
        },
      );

      final closing = use.close();
      final observedClose = closing.then((_) => closed = true);
      expect(use.close(), same(closing));
      expect(releases, 1);
      await expectLater(use.run(() async => ++actions), throwsStateError);
      expect(checks, 0);
      expect(actions, 0);
      expect(closed, isFalse);

      releaseReady.complete();
      await observedClose;
      expect(closed, isTrue);
      expect(use.close(), same(closing));
      await expectLater(use.run(() async => ++actions), throwsStateError);
      expect(checks, 0);
      expect(actions, 0);
      expect(releases, 1);
    });

    for (final failCheck in [false, true]) {
      test('waits for an admitted run still in beforeRun (failure: $failCheck)',
          () async {
        final ready = Completer<void>();
        final failure = StateError('pending check failed');
        var checks = 0;
        var actions = 0;
        var releases = 0;
        final use = MediaUse(
          beforeRun: () {
            checks++;
            return ready.future;
          },
          release: () async => releases++,
        );

        final running = use.run(() async => ++actions);
        final outcome = expectLater(
            running, failCheck ? throwsA(same(failure)) : completion(1));
        final closing = use.close();
        await expectLater(use.run(() async => ++actions), throwsStateError);
        expect(checks, 1);
        expect(actions, 0);
        expect(releases, 0);

        if (failCheck) {
          ready.completeError(failure);
        } else {
          ready.complete();
        }
        await outcome;
        await closing;
        expect(actions, failCheck ? 0 : 1);
        expect(releases, 1);
      });
    }

    test('drains every concurrent run, including failures, before release',
        () async {
      final entered = List.generate(3, (_) => Completer<void>());
      final results = List.generate(3, (_) => Completer<int>());
      final releaseEntered = Completer<void>();
      final releaseReady = Completer<void>();
      final failure = StateError('second run failed');
      var releases = 0;
      var closed = false;
      final use = MediaUse(release: () {
        releases++;
        releaseEntered.complete();
        return releaseReady.future;
      });
      final running = List.generate(
          3,
          (index) => use.run(() {
                entered[index].complete();
                return results[index].future;
              }));
      final outcomes = [
        expectLater(running[0], completion(10)),
        expectLater(running[1], throwsA(same(failure))),
        expectLater(running[2], completion(30)),
      ];
      await Future.wait(entered.map((item) => item.future));

      final closing = use.close();
      final observedClose = closing.then((_) => closed = true);
      expect(use.close(), same(closing));
      results[2].complete(30);
      await outcomes[2];
      expect(releases, 0);
      results[1].completeError(failure);
      await outcomes[1];
      expect(releases, 0);
      expect(closed, isFalse);

      results[0].complete(10);
      await outcomes[0];
      await releaseEntered.future;
      expect(releases, 1);
      expect(closed, isFalse);
      releaseReady.complete();
      await observedClose;
      expect(closed, isTrue);
      expect(use.close(), same(closing));
      expect(releases, 1);
    });

    for (final failAction in [false, true]) {
      for (final failRelease in [false, true]) {
        for (final asynchronous in failRelease ? [false, true] : [false]) {
          test(
              'caller finally preserves its outcome (action failure: '
              '$failAction, release failure: $failRelease, '
              'async release: $asynchronous)', () async {
            final actionFailure = StateError('operation failed');
            final releaseFailure = StateError('release failed');
            var releases = 0;
            final use = MediaUse(release: () {
              releases++;
              if (failRelease) {
                if (asynchronous) return Future<void>.error(releaseFailure);
                throw releaseFailure;
              }
              return Future<void>.value();
            });

            Future<String> operation() async {
              try {
                return await use.run(() async {
                  if (failAction) throw actionFailure;
                  return 'saved';
                });
              } finally {
                await use.close();
              }
            }

            await expectLater(
                operation(),
                failAction
                    ? throwsA(same(actionFailure))
                    : completion('saved'));
            final closing = use.close();
            await expectLater(closing, completes);
            expect(use.close(), same(closing));
            expect(releases, 1);
            await expectLater(use.run(() async {}), throwsStateError);
          });
        }
      }
    }
  });

  group('nested MediaUse.run', () {
    test('the same use supports awaited nested runs without early release',
        () async {
      final key = Object();
      final scope = Object();
      var checks = 0;
      var releases = 0;
      final use = MediaUse(
        zoneValues: {key: scope},
        beforeRun: () async => checks++,
        release: () async => releases++,
      );

      expect(
          await use.run(() async {
            expect(Zone.current[key], same(scope));
            final inner = await use.run(() async {
              await Future<void>.value();
              expect(Zone.current[key], same(scope));
              return 5;
            });
            expect(Zone.current[key], same(scope));
            expect(releases, 0);
            return inner + 1;
          }),
          6);
      expect(checks, 2);
      expect(Zone.current[key], isNull);
      expect(releases, 0);
      await use.close();
      expect(releases, 1);
    });

    test('different uses restore the outer scope after an inner failure',
        () async {
      final key = Object();
      final failure = StateError('inner failed');
      final releases = <String>[];
      final outer = MediaUse(
        zoneValues: {key: 'outer'},
        release: () async => releases.add('outer'),
      );
      final inner = MediaUse(
        zoneValues: {key: 'inner'},
        release: () async => releases.add('inner'),
      );

      await outer.run(() async {
        expect(Zone.current[key], 'outer');
        await expectLater(inner.run<void>(() async {
          expect(Zone.current[key], 'inner');
          await Future<void>.value();
          expect(Zone.current[key], 'inner');
          throw failure;
        }), throwsA(same(failure)));
        expect(Zone.current[key], 'outer');
        expect(releases, isEmpty);
        await inner.close();
        expect(releases, ['inner']);
        expect(Zone.current[key], 'outer');
      });
      expect(Zone.current[key], isNull);
      await outer.close();
      expect(releases, ['inner', 'outer']);
    });

    test('an inner run can outlive the outer run and still delays close',
        () async {
      final innerEntered = Completer<void>();
      final innerReady = Completer<int>();
      var releases = 0;
      final use = MediaUse(release: () async => releases++);
      late Future<int> inner;

      expect(
          await use.run(() async {
            inner = use.run(() {
              innerEntered.complete();
              return innerReady.future;
            });
            await innerEntered.future;
            return 'outer finished';
          }),
          'outer finished');
      final closing = use.close();
      expect(releases, 0);
      innerReady.complete(9);
      expect(await inner, 9);
      await closing;
      expect(releases, 1);
    });

    test(
        'a handled inner failure does not release a still-running outer action',
        () async {
      final innerFinished = Completer<void>();
      final outerReady = Completer<void>();
      final failure = StateError('nested action failed');
      var releases = 0;
      final use = MediaUse(release: () async => releases++);

      final running = use.run(() async {
        await expectLater(
            use.run<void>(() async => throw failure), throwsA(same(failure)));
        innerFinished.complete();
        await outerReady.future;
        return 'recovered';
      });
      await innerFinished.future;
      final closing = use.close();
      expect(releases, 0);
      outerReady.complete();
      expect(await running, 'recovered');
      await closing;
      expect(releases, 1);
    });

    test('closing rejects new nested runs but lets the outer action finish',
        () async {
      final outerEntered = Completer<void>();
      final attemptNested = Completer<void>();
      var checks = 0;
      var innerActions = 0;
      var releases = 0;
      final use = MediaUse(
        beforeRun: () async => checks++,
        release: () async => releases++,
      );

      final running = use.run(() async {
        outerEntered.complete();
        await attemptNested.future;
        await expectLater(
            use.run(() async => ++innerActions), throwsStateError);
        return 'outer finished';
      });
      await outerEntered.future;
      final closing = use.close();
      attemptNested.complete();
      expect(await running, 'outer finished');
      await closing;
      expect(checks, 1);
      expect(innerActions, 0);
      expect(releases, 1);
    });

    test('close requested inside an action settles after that action returns',
        () async {
      var releases = 0;
      var closed = false;
      late Future<void> closing;
      final use = MediaUse(release: () async => releases++);

      expect(
          await use.run(() async {
            // Await close outside this action; close is waiting for this run itself.
            closing = use.close().then((_) {
              closed = true;
            });
            await Future<void>.value();
            expect(closed, isFalse);
            expect(releases, 0);
            return 11;
          }),
          11);
      await closing;
      expect(closed, isTrue);
      expect(releases, 1);
    });
  });
}
