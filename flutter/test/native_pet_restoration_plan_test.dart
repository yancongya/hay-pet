import 'dart:convert';

import 'package:drift/drift.dart' show ValueSerializer;
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/models/sync_change.dart';
import 'package:haypet_mobile/services/account_storage_scope.dart';
import 'package:haypet_mobile/services/native_pet_restoration_plan.dart';

const _sourcePet = 'pet-old';
const _targetPet = 'pet-new';
const _image = '/uploads/account/$_sourcePet/image.jpg';
const _audio = '/uploads/account/$_sourcePet/lesson.wav';
const _serializer =
    ValueSerializer.defaults(serializeDateTimeValuesAsString: true);
final _old = DateTime.utc(2026, 11, 4, 1, 2, 3, 456, 789);
final _pendingAt = _old.add(const Duration(hours: 1));
final _now = DateTime.utc(2026, 11, 5, 9, 8, 7, 654, 321);

void main() {
  group('source selection', () {
    test('uses Drift snapshot and original outbox shape, not the whole tree',
        () {
      final snapshot = _snapshot(
        weights: [_weight('w'), _weight('history')],
        expenses: [_expense('deleted'), _expense('old-expense')],
        events: [_event('old-event')],
        photos: [_photo('old-photo')],
        outbox: [
          _outbox('weight', 'w', data: {'notes': 'pending'}),
          _outbox('expense', 'deleted', action: 'delete', sequence: 2),
        ],
      );
      final before = jsonEncode(snapshot);
      final source = _parse(snapshot);
      final plan = _build(source);
      expect(source.pendingCount, 2);
      expect(source.restorableCount, 1);
      expect(source.deletionCount, 1);
      expect(source.dependencyCount, 0);
      expect(source.hasPetChanges, isFalse);
      expect(plan.entries.map((entry) => entry.key), ['weight:w']);
      expect(plan.entries.single.data['notes'], 'pending');
      expect(plan.entries.single.data['weight'], 24.5);
      expect(jsonEncode(snapshot), before);
    });

    test('deletion-only source never clones cached records or pet', () {
      final source = _parse(_snapshot(
        weights: [_weight('w')],
        photos: [_photo('p')],
        outbox: [
          _outbox('pet', _sourcePet, action: 'delete'),
          _outbox('weight', 'w', action: 'delete', sequence: 2),
          _outbox('photo', 'p', action: 'delete', sequence: 3),
        ],
      ));
      expect(source.pendingCount, 3);
      expect(source.restorableCount, 0);
      expect(source.deletionCount, 3);
      expect(source.hasPetChanges, isFalse);
      expect(source.canCreatePet, isFalse);
      expect(_build(source).entries, isEmpty);
      expect(() => _build(source, createTarget: true), throwsFormatException);
    });

    test('full pending child payload works without a cached profile or row',
        () {
      final source = _parse(_snapshot(pet: null, outbox: [
        _outbox('weight', 'offline', action: 'create', data: {
          'id': 'offline',
          'pet_id': _sourcePet,
          'weight': 42,
          'unit': 'g',
          'date': '2026-11-04',
          'images': [],
        }),
      ]));
      expect(source.canCreatePet, isFalse);
      expect(_build(source).entries.single.data['weight'], 42);
      expect(() => _build(source, createTarget: true), throwsFormatException);
    });

    test(
        'sparse pending root without a cached base fails instead of disappearing',
        () {
      expect(
          () => _parse(_snapshot(pet: null, outbox: [
                _outbox('weight', 'missing',
                    data: {'pet_id': _sourcePet, 'notes': 'only'}),
              ])),
          throwsFormatException);
    });

    for (final value in [null, <String>[]]) {
      test('explicit images $value is authoritative for all record types', () {
        final source = _parse(_snapshot(
          weights: [
            _weight('w', images: [_image])
          ],
          expenses: [
            _expense('x', images: [_image])
          ],
          events: [
            _event('e', images: [_image], metadata: {'old': 'value'})
          ],
          outbox: [
            _outbox('weight', 'w', data: {'notes': null, 'images': value}),
            _outbox('expense', 'x',
                sequence: 2, data: {'notes': null, 'images': value}),
            _outbox('event', 'e', sequence: 3, data: {
              'notes': null,
              'images': value,
              'metadata': null,
              'tag_ids': [],
            }),
          ],
        ));
        final plan = _build(source);
        for (final entry in plan.entries) {
          expect(entry.data['images'], value);
          expect(entry.data['notes'], isNull);
        }
        expect(_entry(plan, 'event:e').data['metadata'], isNull);
        expect(_entry(plan, 'event:e').data['tag_ids'], isEmpty);
        expect(plan.mediaUrls, isEmpty);
      });
    }

    test('newer cached null and empty values defeat an older queued snapshot',
        () {
      final row = _weight('w', images: [])
        ..['notes'] = null
        ..['updatedAt'] =
            _pendingAt.add(const Duration(minutes: 1)).toIso8601String();
      final plan = _build(_parse(_snapshot(weights: [
        row
      ], outbox: [
        _outbox('weight', 'w', data: {
          'notes': 'stale',
          'images': [_image]
        }),
      ])));
      expect(plan.entries.single.data['notes'], isNull);
      expect(plan.entries.single.data['images'], isEmpty);
      expect(plan.mediaUrls, isEmpty);
    });

    test('unrelated historical corrupt payload is not selected or decoded', () {
      final history = _event('irrelevant')..['metadataJson'] = '{broken';
      final plan = _build(_parse(_snapshot(
        weights: [_weight('w')],
        events: [history],
        outbox: [_outbox('weight', 'w', data: {})],
      )));
      expect(plan.entries.map((entry) => entry.key), ['weight:w']);
    });
  });

  group('profile restoration', () {
    for (final action in ['create', 'update']) {
      test('profile-only $action is actionable only as a new pet', () {
        final source = _parse(_snapshot(
          weights: [_weight('historical')],
          outbox: [
            _outbox('pet', _sourcePet, action: action, data: {
              'name': 'pending name',
              'notes': null,
              'habit_tags': [],
            })
          ],
        ));
        expect(source.pendingCount, 1);
        expect(source.restorableCount, 1);
        expect(source.hasPetChanges, isTrue);
        expect(source.canCreatePet, isTrue);
        expect(() => _build(source), throwsFormatException);
        final plan =
            _build(source, createTarget: true, targetName: 'chosen name');
        expect(plan.entries.length, 1);
        final pet = plan.entries.single;
        expect(pet.type, 'pet');
        expect(pet.targetId, _targetPet);
        expect(pet.data['name'], 'chosen name');
        expect(pet.data['species'], '');
        expect(pet.data['notes'], isNull);
        expect(pet.data['habit_tags'], isEmpty);
        expect(pet.data['personality_tags'], ['gentle']);
        expect(pet.data['created_at'], _now.toIso8601String());
        expect(pet.data['updated_at'], _now.toIso8601String());
        expect(pet.isDependency, isFalse);
        expect(pet.dependencyKeys, isEmpty);
      });
    }

    test('complete pending profile can supply a missing cached pet', () {
      final source = _parse(_snapshot(pet: null, outbox: [
        _outbox('pet', _sourcePet, action: 'create', data: {
          'name': 'new name',
          'type': 'parrot',
          'gender': 'unknown',
          'personality_tags': [],
          'habit_tags': [],
        }),
      ]));
      expect(source.canCreatePet, isTrue);
      expect(_build(source, createTarget: true).entries.single.data['name'],
          'new name');
    });

    test('incomplete historical profile does not block valid child restoration',
        () {
      final source = _parse(_snapshot(
        pet: {'id': _sourcePet, 'name': 'not a complete profile'},
        weights: [_weight('w')],
        outbox: [_outbox('weight', 'w', data: {})],
      ));
      expect(source.canCreatePet, isFalse);
      expect(_build(source).entries.length, 1);
      expect(() => _build(source, createTarget: true), throwsFormatException);
    });

    test('incomplete pending profile is an explicit failure', () {
      expect(
          () => _parse(_snapshot(pet: null, outbox: [
                _outbox('pet', _sourcePet, data: {'name': 'no guessed fields'}),
              ])),
          throwsFormatException);
    });

    test('new pet has one step before all child dependencies', () {
      final plan = _build(
          _parse(_snapshot(
            weights: [_weight('w')],
            photos: [_photo('p')],
            outbox: [
              _outbox('weight', 'w', data: {}),
              _outbox('photo', 'p', sequence: 2, data: {}),
            ],
          )),
          createTarget: true);
      expect(plan.entries.map((entry) => entry.key),
          ['pet:$_sourcePet', 'photo:p', 'weight:w']);
      for (final child in plan.entries.skip(1)) {
        expect(child.dependencyKeys, ['pet:$_sourcePet']);
      }
      expect(() => _build(_parse(_snapshot()), targetName: 'overwrite'),
          throwsFormatException);
    });
  });

  group('dependency closure', () {
    test(
        'audio then parent task then lesson then canonical attachment metadata',
        () {
      final source = _parse(_snapshot(
        events: [
          _event('parent', category: 'checkin_task', images: [_image]),
          _event('lesson',
              recordType: 'online_lesson',
              parentId: 'parent',
              metadata: {
                'audio_id': 'audio',
                'audio_name': 'audio',
                'unrelated_id': 'parent',
                'nested': {'audio_id': 'audio'},
                'arbitrary_url': _audio,
                'list': ['audio', 'parent'],
              }),
          _event('unrelated'),
        ],
        photos: [
          _photo('audio', type: 'audio', source: 'course', url: _audio),
          _photo('attachment',
              source: 'record', recordId: 'parent', recordType: 'event'),
          _photo('unrelated-photo'),
        ],
        outbox: [
          _outbox('event', 'lesson', data: {'notes': 'pending'})
        ],
      ));
      final allocated = <String>[];
      final plan = _build(source, newId: (type, id) {
        allocated.add('$type:$id');
        return 'new-$type-$id';
      });
      expect(source.restorableCount, 1);
      expect(source.dependencyCount, 3);
      expect(plan.entries.map((entry) => entry.key), [
        'photo:audio',
        'event:parent',
        'event:lesson',
        'photo:attachment',
      ]);
      expect(allocated, ['photo:audio', 'event:parent', 'event:lesson']);
      final lesson = _entry(plan, 'event:lesson');
      expect(lesson.dependencyKeys, ['event:parent', 'photo:audio']);
      expect(lesson.data['parent_task_id'], 'new-event-parent');
      expect(lesson.data['metadata'], {
        'audio_id': 'new-photo-audio',
        'audio_name': 'audio',
        'unrelated_id': 'parent',
        'nested': {'audio_id': 'audio'},
        'arbitrary_url': _audio,
        'list': ['audio', 'parent'],
      });
      expect(plan.mediaUrls, {_audio, _image});
      expect(_entry(plan, 'photo:audio').isDependency, isTrue);
      expect(lesson.isDependency, isFalse);
    });

    for (final type in ['weight', 'expense', 'event']) {
      test('$type record root includes exact cached attachment metadata', () {
        final snapshot = _snapshot(photos: [
          _photo('attachment',
              source: 'record', recordId: 'r', recordType: type),
          _photo('stale',
              source: 'record',
              recordId: 'r',
              recordType: type,
              url: '/uploads/account/$_sourcePet/removed.jpg'),
        ], outbox: [
          _outbox(type, 'r', data: {})
        ]);
        snapshot[type] = [
          switch (type) {
            'weight' => _weight('r', images: [_image]),
            'expense' => _expense('r', images: [_image]),
            _ => _event('r', images: [_image]),
          }
        ];
        final source = _parse(snapshot);
        final plan = _build(source);
        expect(source.dependencyCount, 1);
        expect(plan.entries.map((entry) => entry.key),
            ['$type:r', 'photo:attachment']);
        final attachment = plan.entries.last;
        expect(attachment.targetId, isNull);
        expect(attachment.data.containsKey('id'), isFalse);
        expect(attachment.data['record_id'], 'new-$type-r');
        expect(attachment.data['tags'], ['favorite-tag']);
        expect(attachment.data['is_favorite'], isTrue);
        expect(attachment.isRecordAttachment, isTrue);
        expect(attachment.dependencyKeys, ['$type:r']);
      });
    }

    test(
        'attachment root requires its cached record and preserves pending metadata',
        () {
      final source = _parse(_snapshot(
        weights: [
          _weight('w', images: [_image])
        ],
        photos: [
          _photo('p', source: 'record', recordId: 'w', recordType: 'weight')
        ],
        outbox: [
          _outbox('photo', 'p', data: {'tags': [], 'is_favorite': false})
        ],
      ));
      var allocationCount = 0;
      final plan = _build(source, newId: (type, id) {
        allocationCount++;
        return 'new-$type-$id';
      });
      expect(allocationCount, 1);
      expect(source.restorableCount, 1);
      expect(source.dependencyCount, 1);
      expect(plan.entries.first.isDependency, isTrue);
      expect(plan.entries.last.isDependency, isFalse);
      expect(plan.entries.last.data['tags'], isEmpty);
      expect(plan.entries.last.data['is_favorite'], isFalse);
      expect(plan.entries.last.targetId, isNull);
    });

    test('a dependency which is already a root is not counted twice', () {
      final source = _parse(_snapshot(
        events: [_event('parent'), _event('child', parentId: 'parent')],
        outbox: [
          _outbox('event', 'child', data: {}),
          _outbox('event', 'parent', sequence: 2, data: {}),
        ],
      ));
      expect(source.restorableCount, 2);
      expect(source.dependencyCount, 0);
      expect(_build(source).entries.map((entry) => entry.key),
          ['event:parent', 'event:child']);
    });

    test(
        'audio_id outside online_lesson is ordinary metadata, not a dependency',
        () {
      final source = _parse(_snapshot(events: [
        _event('e',
            metadata: {'audio_id': 'not-cached', 'parent_task_id': 'literal'}),
      ], outbox: [
        _outbox('event', 'e', data: {})
      ]));
      expect(source.dependencyCount, 0);
      expect(_build(source).entries.single.data['metadata'], {
        'audio_id': 'not-cached',
        'parent_task_id': 'literal',
      });
    });

    for (final scenario in ['missing', 'deleted', 'corrupt', 'cycle', 'self']) {
      test('rejects $scenario parent task dependency', () {
        final snapshot = _snapshot(
          events: [
            _event('child', parentId: scenario == 'self' ? 'child' : 'parent'),
            if (scenario != 'missing' && scenario != 'self')
              _event('parent', parentId: scenario == 'cycle' ? 'child' : null),
          ],
          outbox: [
            _outbox('event', 'child', data: {}),
            if (scenario == 'deleted')
              _outbox('event', 'parent', action: 'delete', sequence: 2),
          ],
        );
        if (scenario == 'corrupt') {
          (snapshot['event'] as List).last['date'] = null;
        }
        expect(() => _parse(snapshot), throwsFormatException);
      });
    }

    for (final scenario in [
      'missing',
      'deleted',
      'wrong-type',
      'no-audio-id',
      'corrupt'
    ]) {
      test('rejects $scenario lesson audio dependency', () {
        final snapshot = _snapshot(
          events: [
            _event('lesson', recordType: 'online_lesson', metadata: {
              if (scenario != 'no-audio-id') 'audio_id': 'audio',
            })
          ],
          photos: [
            if (scenario != 'missing')
              _photo('audio',
                  source: 'course',
                  type: scenario == 'wrong-type' ? 'image' : 'audio',
                  url: _audio)
          ],
          outbox: [
            _outbox('event', 'lesson', data: {}),
            if (scenario == 'deleted')
              _outbox('photo', 'audio', action: 'delete', sequence: 2),
          ],
        );
        if (scenario == 'corrupt') {
          (snapshot['photo'] as List).single['url'] = null;
        }
        expect(() => _parse(snapshot), throwsFormatException);
      });
    }

    for (final scenario in [
      'missing-record',
      'deleted-record',
      'removed-url',
      'cleared-images'
    ]) {
      test('rejects attachment root with $scenario', () {
        final snapshot = _snapshot(
          weights: [
            if (scenario != 'missing-record')
              _weight('w', images: scenario == 'removed-url' ? [] : [_image])
          ],
          photos: [
            _photo('p', source: 'record', recordId: 'w', recordType: 'weight')
          ],
          outbox: [
            _outbox('photo', 'p', data: {'is_favorite': true}),
            if (scenario == 'deleted-record')
              _outbox('weight', 'w', action: 'delete', sequence: 2),
            if (scenario == 'cleared-images')
              _outbox('weight', 'w', sequence: 2, data: {'images': []}),
          ],
        );
        expect(() => _parse(snapshot), throwsFormatException);
      });
    }

    test('rejects ambiguous cached metadata for one canonical attachment', () {
      expect(
          () => _parse(_snapshot(
                weights: [
                  _weight('w', images: [_image])
                ],
                photos: [
                  _photo('p1',
                      source: 'record', recordId: 'w', recordType: 'weight'),
                  _photo('p2',
                      source: 'record', recordId: 'w', recordType: 'weight'),
                ],
                outbox: [_outbox('weight', 'w', data: {})],
              )),
          throwsFormatException);
    });
  });

  group('identity and strict decoding', () {
    final corruptions = <String, void Function(Map<String, dynamic>)>{
      'wrong cached owner': (s) =>
          (s['weight'] as List).single['petId'] = 'foreign',
      'wrong cached pet': (s) => (s['pet'] as Map)['id'] = 'foreign',
      'duplicate cached row': (s) => (s['weight'] as List).add(_weight('w')),
      'missing outbox list': (s) => s.remove('outbox'),
      'outbox not list': (s) => s['outbox'] = {},
      'unknown top-level field': (s) => s['invented'] = true,
      'broken outbox JSON': (s) =>
          (s['outbox'] as List).single['snapshotJson'] = '{',
      'mismatched outbox index': (s) =>
          (s['outbox'] as List).single['entityId'] = 'other',
      'noninteger sequence': (s) =>
          (s['outbox'] as List).single['sequence'] = 1.5,
      'duplicate outbox row': (s) =>
          (s['outbox'] as List).add((s['outbox'] as List).single),
      'missing required number': (s) =>
          (s['weight'] as List).single.remove('weight'),
      'wrong required number': (s) =>
          (s['weight'] as List).single['weight'] = '24.5',
      'bad encoded images': (s) =>
          (s['weight'] as List).single['imagesJson'] = '{broken',
      'wrong images element': (s) =>
          (s['weight'] as List).single['imagesJson'] = '[42]',
      'bad timestamp': (s) =>
          (s['weight'] as List).single['createdAt'] = 'yesterday',
      'missing cached timestamp': (s) =>
          (s['weight'] as List).single.remove('createdAt'),
      'overflowing cached timestamp': (s) =>
          (s['weight'] as List).single['createdAt'] = '2026-11-32T01:00:00Z',
      'invalid record date': (s) =>
          (s['weight'] as List).single['date'] = '2026-02-30',
    };
    for (final corruption in corruptions.entries) {
      test('rejects ${corruption.key}', () {
        final snapshot = _snapshot(
            weights: [_weight('w')],
            outbox: [_outbox('weight', 'w', data: {})]);
        corruption.value(snapshot);
        expect(() => _parse(snapshot), throwsFormatException);
      });
    }

    for (final patch in <Map<String, dynamic>>[
      {'id': 'other'},
      {'id': null},
      {'pet_id': 'foreign'},
      {'pet_id': null},
      {'weight': null},
      {'weight': '12'},
      {
        'images': [42]
      },
      {'invented': 'field'},
    ]) {
      test('rejects corrupt or foreign sparse payload $patch', () {
        expect(
            () => _parse(_snapshot(
                weights: [_weight('w')],
                outbox: [_outbox('weight', 'w', data: patch)])),
            throwsFormatException);
      });
    }

    for (final id in [_sourcePet, _targetPet, 'w', 'old-history', 'deleted']) {
      test('rejects allocated ID collision $id', () {
        final source = _parse(_snapshot(weights: [
          _weight('w'),
          _weight('old-history')
        ], outbox: [
          _outbox('weight', 'w', data: {}),
          _outbox('expense', 'deleted',
              action: 'delete', sequence: 2, data: {'pet_id': _sourcePet}),
        ]));
        expect(
            () => _build(source, newId: (_, __) => id), throwsFormatException);
      });
    }

    test('rejects duplicate allocated IDs and source destination reuse', () {
      final source = _parse(_snapshot(weights: [
        _weight('w1'),
        _weight('w2')
      ], outbox: [
        _outbox('weight', 'w1', data: {}),
        _outbox('weight', 'w2', data: {}, sequence: 2),
      ]));
      expect(() => _build(source, newId: (_, __) => 'one-id'),
          throwsFormatException);
      expect(
          () => source.build(
              targetPetId: _sourcePet, createTarget: false, now: _now),
          throwsFormatException);
    });

    for (final field in ['url', 'source', 'type', 'record_id', 'record_type']) {
      test('rejects changed immutable photo $field', () {
        expect(
            () => _parse(_snapshot(photos: [
                  _photo('p')
                ], outbox: [
                  _outbox('photo', 'p', data: {field: 'changed'})
                ])),
            throwsFormatException);
      });
    }

    test('rejects changed photo creation identity', () {
      expect(
          () => _parse(_snapshot(photos: [
                _photo('p')
              ], outbox: [
                _outbox('photo', 'p',
                    data: {'created_at': _pendingAt.toIso8601String()}),
              ])),
          throwsFormatException);
    });

    for (final badRequest in <Map<String, dynamic>>[
      {'action': 'merge'},
      {'updated_at': 'not a timestamp'},
      {'retry_count': -1},
      {'retry_count': 1.5},
      {'data': null},
      {'entity_type': 'settings'},
      {'device_id': 12},
      {'last_error': {}},
    ]) {
      test('rejects malformed original request $badRequest', () {
        final row = _outbox('weight', 'w', data: {});
        final original =
            jsonDecode(row['snapshotJson'] as String) as Map<String, dynamic>;
        row['snapshotJson'] = jsonEncode({
          ...original,
          ...badRequest,
        });
        expect(() => _parse(_snapshot(weights: [_weight('w')], outbox: [row])),
            throwsFormatException);
      });
    }
  });

  group('durable plan serialization', () {
    test(
        'allocates once and round trips identical IDs, microseconds and payloads',
        () {
      var count = 0;
      final source = _parse(_snapshot(
          weights: [_weight('w')], outbox: [_outbox('weight', 'w', data: {})]));
      final plan = _build(source, newId: (type, id) => 'allocated-${++count}');
      final encoded = jsonEncode(plan.toJson());
      final decoded = NativePetRestorationPlan.fromJson(
          jsonDecode(encoded) as Map<String, dynamic>);
      expect(jsonEncode(decoded.toJson()), encoded);
      expect(count, 1);
      expect(decoded.sourcePetId, _sourcePet);
      expect(decoded.changeId, 77);
      expect(decoded.targetPetId, _targetPet);
      expect(decoded.plannedAt.microsecondsSinceEpoch,
          _now.microsecondsSinceEpoch);
      expect(decoded.entries.single.data['created_at'], _now.toIso8601String());
    });

    test('source, nested metadata and exported JSON cannot mutate a plan', () {
      final snapshot = _snapshot(events: [
        _event('e', metadata: {
          'nested': ['retained']
        })
      ], outbox: [
        _outbox('event', 'e', data: {})
      ]);
      final source = _parse(snapshot);
      (snapshot['event'] as List).single['description'] = 'changed later';
      final plan = _build(source);
      expect(plan.entries.single.data['description'], 'event e');
      final metadata = plan.entries.single.data['metadata'] as Map;
      expect(() => (metadata['nested'] as List).add('changed'),
          throwsUnsupportedError);
      final exported = plan.toJson();
      ((exported['entries'] as List).single['data']['metadata']['nested']
              as List)
          .clear();
      expect(metadata['nested'], ['retained']);
    });

    final corruptions = <String, void Function(Map<String, dynamic>)>{
      'version': (p) => p['version'] = 2,
      'string change ID': (p) => p['change_id'] = '77',
      'unknown plan field': (p) => p['extra'] = true,
      'missing manifest': (p) => p.remove('media_urls'),
      'extra manifest item': (p) => (p['media_urls'] as List).add(_image),
      'wrong payload owner': (p) =>
          (p['entries'] as List).single['data']['pet_id'] = 'foreign',
      'wrong target identity': (p) =>
          (p['entries'] as List).single['target_id'] = 'other',
      'old target identity': (p) {
        (p['entries'] as List).single['target_id'] = 'w';
        (p['entries'] as List).single['data']['id'] = 'w';
      },
      'null ordinary target': (p) =>
          (p['entries'] as List).single['target_id'] = null,
      'forged key': (p) =>
          (p['entries'] as List).single['key'] = 'weight:other',
      'forged attachment flag': (p) =>
          (p['entries'] as List).single['is_record_attachment'] = true,
      'unknown dependency': (p) =>
          (p['entries'] as List).single['dependency_keys'] = ['event:nope'],
      'unknown entry field': (p) =>
          (p['entries'] as List).single['extra'] = true,
      'duplicate entry': (p) =>
          (p['entries'] as List).add((p['entries'] as List).single),
      'changed timestamp': (p) => (p['entries'] as List).single['data']
          ['updated_at'] = _old.toIso8601String(),
      'noncanonical timestamp': (p) =>
          p['planned_at'] = _now.toIso8601String().replaceFirst('Z', '+00:00'),
      'missing source identity': (p) => (p['source_ids'] as List).remove('w'),
      'missing pet step': (p) => p['create_target'] = true,
      'non-JSON payload': (p) =>
          (p['entries'] as List).single['data']['notes'] = Object(),
    };
    for (final corruption in corruptions.entries) {
      test('rejects serialized ${corruption.key}', () {
        final value = _build(_parse(_snapshot(
            weights: [_weight('w')],
            outbox: [_outbox('weight', 'w', data: {})]))).toJson();
        corruption.value(value);
        expect(() => NativePetRestorationPlan.fromJson(value),
            throwsFormatException);
      });
    }

    test(
        'rejects reordered dependencies and caller-chosen canonical attachment ID',
        () {
      final plan = _build(_parse(_snapshot(
        weights: [
          _weight('w', images: [_image])
        ],
        photos: [
          _photo('p', source: 'record', recordId: 'w', recordType: 'weight')
        ],
        outbox: [_outbox('weight', 'w', data: {})],
      )));
      final reversed = plan.toJson();
      reversed['entries'] = (reversed['entries'] as List).reversed.toList();
      expect(() => NativePetRestorationPlan.fromJson(reversed),
          throwsFormatException);
      final forged = plan.toJson();
      (forged['entries'] as List).last['target_id'] = 'caller-chosen';
      (forged['entries'] as List).last['data']['id'] = 'caller-chosen';
      expect(() => NativePetRestorationPlan.fromJson(forged),
          throwsFormatException);
    });

    test('rejects cyclic metadata without silently dropping it', () {
      final plan = _build(_parse(_snapshot(
          events: [_event('e')], outbox: [_outbox('event', 'e', data: {})])));
      final value = plan.toJson();
      final cycle = <String, dynamic>{};
      cycle['self'] = cycle;
      (value['entries'] as List).single['data']['metadata'] = cycle;
      expect(() => NativePetRestorationPlan.fromJson(value),
          throwsFormatException);
    });
  });

  group('managed local media', () {
    final scope = AccountStorageScope.account(
        backendUrl: 'https://restore.test/api/v1', userId: 'account');
    const imageId = '0123456789abcdef0123456789abcdef';
    const audioId = 'abcdef0123456789abcdef0123456789';
    final image = 'local-media://${scope.namespace}/$imageId.jpg';
    final audio = 'local-media://${scope.namespace}/$audioId.wav';

    NativePetRestorationSource source(Map<String, dynamic> snapshot,
            {AccountStorageScope? account}) =>
        NativePetRestorationSource.parse(
            sourcePetId: _sourcePet,
            changeId: 77,
            snapshot: snapshot,
            mediaScope: account ?? scope);

    test('reopened plan remaps local profile, attachments and lesson audio',
        () {
      final snapshot = _snapshot(
        pet: _pet()..['avatarUrl'] = image,
        weights: [
          _weight('w', images: [image])
        ],
        events: [
          _event('lesson',
              recordType: 'online_lesson', metadata: {'audio_id': 'audio'})
        ],
        photos: [
          _photo('attachment',
              url: image,
              source: 'record',
              recordId: 'w',
              recordType: 'weight',
              metadata: {'caption': 'original'}),
          _photo('audio', url: audio, type: 'audio'),
          _photo('manual', url: image),
        ],
        outbox: [
          _outbox('weight', 'w', data: {}),
          _outbox('event', 'lesson', data: {}, sequence: 2),
          _outbox('photo', 'manual', data: {}, sequence: 3),
        ],
      );
      final original = jsonEncode(snapshot);
      final plan = _build(source(snapshot), createTarget: true);
      expect(plan.mediaUrls, {image, audio});
      expect(plan.toJson()['version'], 2);
      final restored = NativePetRestorationPlan.fromJson(
          jsonDecode(jsonEncode(plan.toJson())) as Map<String, dynamic>);
      expect(restored.toJson(), plan.toJson());
      expect(restored.localMediaNamespace, scope.namespace);
      expect(restored.localMediaOwnerId, scope.userId);
      final applied = restored.withUploads({
        image: _upload('restored.webp'),
        audio: _upload('restored.wav')..['mime_type'] = 'audio/wav',
      });
      expect(_entry(applied, 'pet:$_sourcePet').data['avatar_url'],
          '/uploads/account/$_targetPet/restored.webp');
      expect(_entry(applied, 'weight:w').data['images'],
          ['/uploads/account/$_targetPet/restored.webp']);
      expect(_entry(applied, 'photo:attachment').data['record_id'],
          'new-weight-w');
      expect(_entry(applied, 'photo:attachment').targetId, isNull);
      expect(_entry(applied, 'photo:attachment').data['metadata'],
          {'caption': 'original'});
      expect(_entry(applied, 'event:lesson').data['metadata'],
          {'audio_id': 'new-photo-audio'});
      expect(_entry(applied, 'photo:audio').data['duration_seconds'], 37);
      expect(applied.mediaUrls, isEmpty);
      expect(NativePetRestorationPlan.fromJson(applied.toJson()).toJson(),
          applied.toJson());
      expect(jsonEncode(applied.entries.map((e) => e.toJson()).toList()),
          isNot(contains('local-media:')));
      expect(jsonEncode(snapshot), original);
      expect(plan.mediaUrls, {image, audio});
    });

    test('local inputs need an explicit verified account binding', () {
      final snapshot = _snapshot(weights: [
        _weight('w', images: [image])
      ], outbox: [
        _outbox('weight', 'w', data: {})
      ]);
      expect(() => _build(_parse(snapshot)), throwsFormatException);
      for (final account in [
        AccountStorageScope.visitor(backendUrl: scope.backendUrl),
        AccountStorageScope.unverified(backendUrl: scope.backendUrl),
        AccountStorageScope.account(
            backendUrl: scope.backendUrl, userId: 'other'),
        AccountStorageScope.account(
            backendUrl: 'https://other.test/api/v1', userId: 'account'),
      ]) {
        expect(() => _build(source(snapshot, account: account)),
            throwsFormatException);
      }
    });

    for (final url in [
      'LOCAL-MEDIA://${scope.namespace}/$imageId.jpg',
      ' local-media://${scope.namespace}/$imageId.jpg',
      '$image?access=grant',
      '$image#fragment',
      '$image/extra',
      'local-media://${scope.namespace}:80/$imageId.jpg',
      'local-media://user@${scope.namespace}/$imageId.jpg',
      'local-media://${scope.namespace}/../$imageId.jpg',
      'local-media://${scope.namespace}/%30${imageId.substring(1)}.jpg',
      'local-media://${scope.namespace}/$imageId.JPG',
      'local-media://${scope.namespace}/not-generated.jpg',
      'file:///tmp/image.jpg',
      'local:///tmp/image.jpg',
      '/uploads/account/foreign/image.jpg',
    ]) {
      test('rejects non-exact or foreign source $url', () {
        final snapshot = _snapshot(weights: [
          _weight('w', images: [url])
        ], outbox: [
          _outbox('weight', 'w', data: {})
        ]);
        expect(() => _build(source(snapshot)), throwsFormatException);
      });
    }

    test('local references cannot be used as upload receipts or change owner',
        () {
      final plan = _build(source(_snapshot(
          photos: [_photo('p', url: image)],
          outbox: [_outbox('photo', 'p', data: {})])));
      for (final receipt in [
        _upload('new.jpg')..['url'] = image,
        _upload('new.jpg')
          ..['url'] = '/uploads/foreign/$_targetPet/new.jpg'
          ..['storage_key'] = 'foreign/$_targetPet/new.jpg',
        _upload('new.jpg')
          ..['url'] = '/uploads/account/$_sourcePet/new.jpg'
          ..['storage_key'] = 'account/$_sourcePet/new.jpg',
      ]) {
        expect(() => plan.withUploads({image: receipt}), throwsFormatException);
      }
      final missing = plan.toJson()..remove('local_media_owner');
      expect(() => NativePetRestorationPlan.fromJson(missing),
          throwsFormatException);
      final downgraded = plan.toJson()
        ..['version'] = 1
        ..remove('local_media_owner');
      expect(() => NativePetRestorationPlan.fromJson(downgraded),
          throwsFormatException);
      final foreign = plan.toJson();
      (foreign['local_media_owner'] as Map)['namespace'] = '0' * 64;
      expect(() => NativePetRestorationPlan.fromJson(foreign),
          throwsFormatException);
    });

    test('canonical-only plans keep the existing durable v1 representation',
        () {
      final snapshot = _snapshot(weights: [
        _weight('w', images: [_image])
      ], outbox: [
        _outbox('weight', 'w', data: {})
      ]);
      expect(
          _build(source(snapshot)).toJson(), _build(_parse(snapshot)).toJson());
    });
  });

  group('canonical uploads', () {
    test(
        'replaces all record images and photo fields, retaining unrelated metadata',
        () {
      final metadata = {
        'thumbnail_url': '/uploads/account/$_sourcePet/old.thumb.jpg',
        'thumbnail_storage_key': 'account/$_sourcePet/old.thumb.jpg',
        'custom': _image,
        'nested': {'url': _image},
        'width': 123,
        'record_attachment_active': true,
      };
      final plan = _build(_parse(_snapshot(
        weights: [
          _weight('w', images: [_image])
        ],
        expenses: [
          _expense('x', images: [_image])
        ],
        events: [
          _event('e', images: [_image], metadata: {'url': _image})
        ],
        photos: [
          _photo('p',
              source: 'record',
              recordId: 'w',
              recordType: 'weight',
              metadata: metadata)
        ],
        outbox: [
          _outbox('weight', 'w', data: {}),
          _outbox('expense', 'x', sequence: 2, data: {}),
          _outbox('event', 'e', sequence: 3, data: {}),
        ],
      )));
      final original = jsonEncode(plan.toJson());
      final upload = _upload('canonical.webp', thumbnail: 'canonical.thumb.jpg')
        ..['width'] = 999
        ..['name'] = 'server name is not user metadata';
      final transformed = plan.withUploads({_image: upload});
      for (final entry
          in transformed.entries.where((entry) => entry.type != 'photo')) {
        expect(entry.data['images'], [upload['url']]);
      }
      final attachment = _entry(transformed, 'photo:p');
      expect(attachment.targetId, isNull);
      expect(attachment.data['url'], upload['url']);
      expect(attachment.data['storage_key'], upload['storage_key']);
      expect(attachment.data['mime_type'], upload['mime_type']);
      expect(attachment.data['size_bytes'], upload['size_bytes']);
      expect(attachment.data['name'], 'photo p');
      expect(attachment.data['metadata'], {
        ...metadata,
        'thumbnail_url': upload['thumbnail_url'],
        'thumbnail_storage_key': upload['thumbnail_storage_key'],
      });
      expect(_entry(transformed, 'event:e').data['metadata'], {'url': _image});
      expect(transformed.mediaUrls, isEmpty);
      expect(transformed.uploadsApplied, isTrue);
      expect(jsonEncode(plan.toJson()), original);
      expect(NativePetRestorationPlan.fromJson(transformed.toJson()).toJson(),
          transformed.toJson());
      expect(transformed.withUploads({}), same(transformed));
    });

    test('canonical upload without thumbnail clears only old thumbnail fields',
        () {
      final plan = _build(_parse(_snapshot(photos: [
        _photo('p', metadata: {
          'thumbnail_url': _image,
          'thumbnail_storage_key': 'old-key',
          'caption': _image,
        })
      ], outbox: [
        _outbox('photo', 'p', data: {})
      ])));
      final photo =
          plan.withUploads({_image: _upload('new.jpg')}).entries.single;
      expect(photo.data['metadata'], {
        'thumbnail_url': null,
        'thumbnail_storage_key': null,
        'caption': _image,
      });
    });

    test('independent audio retains duration, tags and allocated identity', () {
      final plan = _build(_parse(_snapshot(photos: [
        _photo('audio', source: 'course', type: 'audio', url: _audio),
      ], outbox: [
        _outbox('photo', 'audio', data: {})
      ])));
      final upload = _upload('new.wav')..['mime_type'] = 'audio/wav';
      final photo = plan.withUploads({_audio: upload}).entries.single;
      expect(photo.targetId, 'new-photo-audio');
      expect(photo.data['duration_seconds'], 37);
      expect(photo.data['tags'], ['favorite-tag']);
      expect(photo.data['source'], 'course');
    });

    test('pet avatar and cover use uploads while public presets stay unchanged',
        () {
      final pet = _pet()
        ..['avatarUrl'] = _image
        ..['coverUrl'] = _image;
      final plan = _build(
          _parse(_snapshot(pet: pet, outbox: [
            _outbox('pet', _sourcePet, data: {'notes': _image}),
          ])),
          createTarget: true);
      expect(plan.mediaUrls, {_image});
      final transformed = plan.withUploads({_image: _upload('pet.webp')});
      expect(transformed.entries.single.data['avatar_url'],
          '/uploads/account/$_targetPet/pet.webp');
      expect(transformed.entries.single.data['cover_url'],
          '/uploads/account/$_targetPet/pet.webp');
      expect(transformed.entries.single.data['notes'], _image);
      final preset = _build(
          _parse(
              _snapshot(pet: _pet()..['avatarUrl'] = '/avatars/default.svg')),
          createTarget: true);
      expect(preset.mediaUrls, isEmpty);
      expect(preset.withUploads({}).entries.single.data['avatar_url'],
          '/avatars/default.svg');
    });

    const legacyFilename = '0123456789abcdef0123456789abcdef';
    const legacyPaths = [
      '/uploads/defaults/accounts/account/$legacyFilename.svg',
      '/uploads/defaults/global/$legacyFilename.png',
      '/uploads/accounts/account/$legacyFilename.jpg',
    ];
    for (final path in legacyPaths) {
      for (final origin in ['', 'https://haypet.example']) {
        final url = '$origin$path';
        test('authorized reupload remains required for legacy media $url', () {
          final source = _parse(_snapshot(
            pet: _pet()
              ..['avatarUrl'] = url
              ..['coverUrl'] = url,
            weights: [
              _weight('w', images: [url])
            ],
            expenses: [
              _expense('x', images: [url])
            ],
            events: [
              _event('e', images: [url])
            ],
            photos: [
              _photo('p', url: url, metadata: {'original': url}),
              _photo('attachment',
                  url: url,
                  source: 'record',
                  recordId: 'w',
                  recordType: 'weight'),
            ],
            outbox: [
              _outbox('pet', _sourcePet, data: {}),
              _outbox('weight', 'w', sequence: 2, data: {}),
              _outbox('expense', 'x', sequence: 3, data: {}),
              _outbox('event', 'e', sequence: 4, data: {}),
              _outbox('photo', 'p', sequence: 5, data: {}),
            ],
          ));
          final plan = _build(source, createTarget: true);
          final saved = jsonEncode(plan.toJson());
          final resumed = NativePetRestorationPlan.fromJson(jsonDecode(saved));
          expect(jsonEncode(resumed.toJson()), saved);
          expect(resumed.mediaUrls, {url});
          expect(() => resumed.withUploads({}), throwsFormatException);
          final upload = _upload('legacy.webp', thumbnail: 'legacy.thumb.jpg');
          final transformed = resumed.withUploads({url: upload});
          final profile = transformed.entries.first;
          expect(profile.data['avatar_url'], upload['url']);
          expect(profile.data['cover_url'], upload['url']);
          for (final type in ['weight', 'expense', 'event']) {
            expect(
                transformed.entries
                    .singleWhere((entry) => entry.type == type)
                    .data['images'],
                [upload['url']]);
          }
          for (final entry
              in transformed.entries.where((entry) => entry.type == 'photo')) {
            expect(entry.data['url'], upload['url']);
            expect(entry.data['storage_key'], upload['storage_key']);
          }
          expect(_entry(transformed, 'photo:p').data['metadata'], {
            'original': url,
            'thumbnail_url': upload['thumbnail_url'],
            'thumbnail_storage_key': upload['thumbnail_storage_key'],
          });
          final attachment = _entry(transformed, 'photo:attachment');
          expect(attachment.targetId, isNull);
          expect(attachment.data['record_id'], 'new-weight-w');
          expect(transformed.mediaUrls, isEmpty);
          expect(
              NativePetRestorationPlan.fromJson(transformed.toJson()).toJson(),
              transformed.toJson());
          expect(jsonEncode(plan.toJson()), saved);
        });
      }
    }

    for (final url in [legacyPaths.first, legacyPaths.last]) {
      test('legacy account owner is preserved through upload for $url', () {
        final plan = _build(_parse(_snapshot(
          photos: [_photo('p', url: url)],
          outbox: [_outbox('photo', 'p', data: {})],
        )));
        final upload = _upload('new.jpg')
          ..['url'] = '/uploads/foreign/$_targetPet/new.jpg'
          ..['storage_key'] = 'foreign/$_targetPet/new.jpg';
        expect(() => plan.withUploads({url: upload}), throwsFormatException);
      });
    }

    test('imported audio dependency uses a new ID and authorized reupload', () {
      const url = '/uploads/accounts/account/$legacyFilename.wav';
      final plan = _build(_parse(_snapshot(
        events: [
          _event('lesson',
              recordType: 'online_lesson',
              metadata: {'audio_id': 'audio', 'caption': url})
        ],
        photos: [_photo('audio', url: url, type: 'audio', source: 'course')],
        outbox: [_outbox('event', 'lesson', data: {})],
      )));
      expect(plan.mediaUrls, {url});
      expect(plan.entries.first.key, 'photo:audio');
      final transformed = plan.withUploads({
        url: _upload('restored.wav')..['mime_type'] = 'audio/wav',
      });
      expect(_entry(transformed, 'event:lesson').data['metadata'], {
        'audio_id': 'new-photo-audio',
        'caption': url,
      });
    });

    for (final url in [
      for (final path in legacyPaths) ...[
        '$path?access=temporary',
        '$path#fragment'
      ],
      '/uploads/defaults/accounts/account/not-generated.png',
      '/uploads/defaults/accounts/account/$legacyFilename.html',
      '/uploads/defaults/global/$legacyFilename.html',
      '/uploads/defaults/unknown/$legacyFilename.png',
      '/uploads/defaults/accounts/account/extra/$legacyFilename.png',
      '/uploads/accounts/account/not-generated.jpg',
      '/uploads/accounts/account/extra/$legacyFilename.jpg',
      '/uploads/accounts/account/../account/$legacyFilename.jpg',
      '/uploads/accounts/%61ccount/$legacyFilename.jpg',
      '/uploads/../avatars/default.svg',
    ]) {
      test('rejects malformed or transient legacy media $url', () {
        final source = _parse(_snapshot(
          pet: _pet()..['avatarUrl'] = url,
          outbox: [_outbox('pet', _sourcePet, data: {})],
        ));
        expect(() => _build(source, createTarget: true), throwsFormatException);
      });
    }

    for (final corruption in <String, void Function(Map<String, dynamic>)>{
      'URL': (u) => u['url'] = '/uploads/account/foreign/new.jpg',
      'storage key': (u) => u['storage_key'] = 'wrong',
      'missing MIME': (u) => u.remove('mime_type'),
      'missing size': (u) => u.remove('size_bytes'),
      'string size': (u) => u['size_bytes'] = '10',
      'transient grant': (u) => u['url'] = '${u['url']}?token=temporary',
      'thumbnail key': (u) => u['thumbnail_storage_key'] = 'orphan',
      'non-pet destination namespace': (u) {
        u['url'] = legacyPaths.last;
        u['storage_key'] = 'accounts/account/$legacyFilename.jpg';
      },
      'nested destination path': (u) {
        u['url'] = '/uploads/account/$_targetPet/nested/new.jpg';
        u['storage_key'] = 'account/$_targetPet/nested/new.jpg';
      },
      'account': (u) {
        u['url'] = '/uploads/foreign/$_targetPet/new.jpg';
        u['storage_key'] = 'foreign/$_targetPet/new.jpg';
      },
    }.entries) {
      test('rejects bad canonical ${corruption.key}', () {
        final plan = _build(_parse(_snapshot(weights: [
          _weight('w', images: [_image])
        ], outbox: [
          _outbox('weight', 'w', data: {})
        ])));
        final upload = _upload('new.jpg');
        corruption.value(upload);
        expect(() => plan.withUploads({_image: upload}), throwsFormatException);
      });
    }

    test(
        'rejects missing or unrelated upload results without changing the plan',
        () {
      final plan = _build(_parse(_snapshot(
          photos: [_photo('p')], outbox: [_outbox('photo', 'p', data: {})])));
      final before = plan.toJson();
      expect(() => plan.withUploads({}), throwsFormatException);
      expect(
          () => plan.withUploads(
              {_image: _upload('new.jpg'), _audio: _upload('extra.wav')}),
          throwsFormatException);
      expect(plan.toJson(), before);
    });

    for (final url in [
      'local://unsaved.jpg',
      'blob:missing',
      '/uploads/account/foreign/image.jpg',
      '/uploads/account/$_sourcePet/../image.jpg'
    ]) {
      test('rejects unreadable or foreign source media $url', () {
        final source = _parse(_snapshot(weights: [
          _weight('w', images: [url])
        ], outbox: [
          _outbox('weight', 'w', data: {})
        ]));
        expect(() => _build(source), throwsFormatException);
      });
    }
  });
}

NativePetRestorationSource _parse(Map<String, dynamic> snapshot) =>
    NativePetRestorationSource.parse(
        sourcePetId: _sourcePet, changeId: 77, snapshot: snapshot);

NativePetRestorationPlan _build(
  NativePetRestorationSource source, {
  bool createTarget = false,
  String? targetName,
  String Function(String, String)? newId,
}) =>
    source.build(
        targetPetId: _targetPet,
        createTarget: createTarget,
        targetName: targetName,
        now: _now,
        newId: newId ?? _allocate);

String _allocate(String type, String id) => 'new-$type-$id';

PetRestorationEntry _entry(NativePetRestorationPlan plan, String key) =>
    plan.entries.singleWhere((entry) => entry.key == key);

const _defaultPet = Object();
Map<String, dynamic> _snapshot({
  Object? pet = _defaultPet,
  List<Map<String, dynamic>> weights = const [],
  List<Map<String, dynamic>> expenses = const [],
  List<Map<String, dynamic>> events = const [],
  List<Map<String, dynamic>> photos = const [],
  List<Map<String, dynamic>> outbox = const [],
}) =>
    {
      'pet': identical(pet, _defaultPet) ? _pet() : pet,
      'weight': weights.toList(),
      'expense': expenses.toList(),
      'event': events.toList(),
      'photo': photos.toList(),
      'outbox': outbox.toList(),
    };

Map<String, dynamic> _pet() => PetRow(
      id: _sourcePet,
      name: 'cached name',
      type: 'parrot',
      gender: 'unknown',
      notes: 'cached profile notes',
      profileFieldOrderJson: '[]',
      hiddenProfileFieldsJson: '[]',
      customProfileFieldsJson: '[]',
      personalityTagsJson: '["gentle"]',
      habitTagsJson: '["old-habit"]',
      createdAt: _old,
      updatedAt: _old,
    ).toJson(serializer: _serializer);

Map<String, dynamic> _weight(String id, {List<String>? images}) => WeightRow(
      id: id,
      petId: _sourcePet,
      weight: 24.5,
      unit: 'g',
      date: '2026-11-04',
      notes: 'cached notes',
      imagesJson: images == null ? null : jsonEncode(images),
      createdAt: _old,
      updatedAt: _old,
    ).toJson(serializer: _serializer);

Map<String, dynamic> _expense(String id, {List<String>? images}) => ExpenseRow(
      id: id,
      petId: _sourcePet,
      amount: 12.5,
      category: 'food',
      date: '2026-11-04',
      notes: 'cached notes',
      imagesJson: images == null ? null : jsonEncode(images),
      createdAt: _old,
      updatedAt: _old,
    ).toJson(serializer: _serializer);

Map<String, dynamic> _event(
  String id, {
  String recordType = 'normal',
  String category = 'normal',
  String? parentId,
  List<String>? images,
  Map<String, dynamic>? metadata,
}) =>
    EventRow(
      id: id,
      petId: _sourcePet,
      recordType: recordType,
      description: 'event $id',
      date: '2026-11-04',
      notes: 'cached notes',
      imagesJson: images == null ? null : jsonEncode(images),
      metadataJson: metadata == null ? null : jsonEncode(metadata),
      tagIdsJson: '[]',
      eventCategory: category,
      recurrenceType: 'none',
      recurrenceInterval: 1,
      totalCheckins: 0,
      missedCount: 0,
      streak: 0,
      parentTaskId: parentId,
      createdAt: _old,
      updatedAt: _old,
    ).toJson(serializer: _serializer);

Map<String, dynamic> _photo(
  String id, {
  String url = _image,
  String type = 'image',
  String source = 'manual',
  String? recordId,
  String? recordType,
  Map<String, dynamic>? metadata,
}) =>
    PhotoRow(
      id: id,
      petId: _sourcePet,
      name: 'photo $id',
      url: url,
      type: type,
      source: source,
      recordId: recordId,
      recordType: recordType,
      tagsJson: '["favorite-tag"]',
      mimeType: type == 'audio' ? 'audio/wav' : 'image/jpeg',
      sizeBytes: 123,
      durationSeconds: type == 'audio' ? 37 : null,
      storageKey: url.startsWith('/uploads/')
          ? url.substring('/uploads/'.length)
          : null,
      metadataJson: metadata == null ? null : jsonEncode(metadata),
      isFavorite: true,
      createdAt: _old,
    ).toJson(serializer: _serializer);

Map<String, dynamic> _outbox(
  String type,
  String id, {
  String action = 'update',
  Map<String, dynamic>? data,
  int sequence = 1,
}) {
  final pending = PendingSyncChange(
    localId: '$type:$id:$action',
    entityType: type,
    entityId: id,
    action: action,
    data: data,
    updatedAt: _pendingAt,
    retryCount: 3,
    lastError: 'original transport failure',
  );
  return SyncOutboxRow(
          sequence: sequence,
          localId: pending.localId,
          entityType: type,
          entityId: id,
          snapshotJson: jsonEncode(pending.toJson()))
      .toJson();
}

Map<String, dynamic> _upload(String filename, {String? thumbnail}) => {
      'url': '/uploads/account/$_targetPet/$filename',
      'storage_key': 'account/$_targetPet/$filename',
      'mime_type': 'image/webp',
      'size_bytes': 456,
      if (thumbnail != null)
        'thumbnail_url': '/uploads/account/$_targetPet/$thumbnail',
      if (thumbnail != null)
        'thumbnail_storage_key': 'account/$_targetPet/$thumbnail',
    };
