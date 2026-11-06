import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/models/local_storage_stats.dart';
import 'package:haypet_mobile/models/storage_stats.dart';

void main() {
  test('v2 parses additive measurements and per-pet category identities', () {
    final stats = AccountStorageStats.fromJson({
      'schema_version': 2,
      'user_id': 'account-a',
      'pet_count': 1,
      'record_count': 2,
      'media_bytes': 300,
      'total_bytes': 460,
      'structured_bytes': 100,
      'account_structured_bytes': 10,
      'media_file_count': 3,
      'unassigned_media_bytes': 25,
      'pending_upload_bytes': 60,
      'measurement_complete': true,
      'warnings': <String>[],
      'latest_sync_at': '2026-11-06T01:02:03Z',
      'categories': {
        'settings': {'count': 1, 'bytes': 10},
      },
      'pets': [
        {
          'pet_id': 'pet-a',
          'pet_name': 'Pet A',
          'record_count': 2,
          'media_bytes': 275,
          'total_bytes': 365,
          'structured_bytes': 90,
          'media_file_count': 2,
          'categories': {
            'weights': {'count': 2, 'bytes': 30},
            'media': {
              'count': 4,
              'bytes': 315,
              'file_bytes': 275,
              'metadata_bytes': 40,
            },
          },
        },
      ],
    });

    expect(stats.schemaVersion, 2);
    expect(stats.userId, 'account-a');
    expect(stats.petCount, 1);
    expect(stats.recordCount, 2);
    expect(stats.mediaBytes, 300);
    expect(stats.structuredBytes, 100);
    expect(stats.accountStructuredBytes, 10);
    expect(stats.mediaFileCount, 3);
    expect(stats.unassignedMediaBytes, 25);
    expect(stats.pendingUploadBytes, 60);
    expect(stats.totalBytes, 460);
    expect(stats.hasDetailedMeasurement, isTrue);
    expect(stats.measurementComplete, isTrue);
    expect(stats.latestSyncAt, DateTime.utc(2026, 11, 6, 1, 2, 3));
    expect(stats.categories['settings']!.bytes, 10);
    final pet = stats.pets.single;
    expect(pet.petId, 'pet-a');
    expect(pet.name, 'Pet A');
    expect(pet.structuredBytes, 90);
    expect(pet.mediaFileCount, 2);
    expect(pet.categories['weights']!.count, 2);
    expect(pet.categories['media']!.bytes, 315);
    expect(pet.categories['media']!.fileBytes, 275);
    expect(pet.categories['media']!.metadataBytes, 40);
  });

  test('legacy fields survive without claiming missing measurements are zero',
      () {
    final stats = AccountStorageStats.fromJson({
      'user_id': 'legacy',
      'pet_count': 2,
      'record_count': 5,
      'media_bytes': 99,
      'total_bytes': 151,
      'pets': [
        {'pet_name': 'Legacy', 'total_bytes': 51},
      ],
    });
    expect(stats.totalBytes, 151);
    expect(stats.mediaBytes, 99);
    expect(stats.structuredBytes, isNull);
    expect(stats.mediaFileCount, isNull);
    expect(stats.unassignedMediaBytes, isNull);
    expect(stats.pendingUploadBytes, isNull);
    expect(stats.hasDetailedMeasurement, isFalse);
    expect(stats.measurementComplete, isFalse);
    expect(stats.schemaVersion, 1);
    expect(stats.pets.single.totalBytes, 51);
    expect(stats.pets.single.categories, isEmpty);
  });

  test('partial measurements preserve known bytes and warning codes', () {
    final stats = AccountStorageStats.fromJson({
      'schema_version': 2,
      'structured_bytes': 15,
      'media_bytes': 20,
      'total_bytes': 35,
      'media_file_count': 2,
      'unassigned_media_bytes': 5,
      'pending_upload_bytes': 0,
      'measurement_complete': false,
      'warnings': ['unsafe_or_unreadable_file', 'inventory_changed'],
    });
    expect(stats.totalBytes, 35);
    expect(stats.hasDetailedMeasurement, isTrue);
    expect(stats.measurementComplete, isFalse);
    expect(stats.warnings, ['unsafe_or_unreadable_file', 'inventory_changed']);
  });

  test('invalid additive measurements remain unavailable', () {
    final stats = AccountStorageStats.fromJson({
      'structured_bytes': -1,
      'media_file_count': 1.5,
      'unassigned_media_bytes': '20',
      'pending_upload_bytes': null,
    });
    expect(stats.structuredBytes, isNull);
    expect(stats.mediaFileCount, isNull);
    expect(stats.unassignedMediaBytes, isNull);
    expect(stats.hasDetailedMeasurement, isFalse);
  });

  for (final field in ['media_bytes', 'total_bytes']) {
    for (final value in [null, -1, 0.5, '20', double.infinity]) {
      test('v2 rejects malformed $field=$value rather than showing exact zero',
          () {
        expect(
          () => AccountStorageStats.fromJson({
            'schema_version': 2,
            'media_bytes': 0,
            'total_bytes': 0,
            field: value,
          }),
          throwsFormatException,
        );
      });
    }
    test('v2 rejects missing $field', () {
      final json = <String, dynamic>{
        'schema_version': 2,
        'media_bytes': 0,
        'total_bytes': 0,
      }..remove(field);
      expect(() => AccountStorageStats.fromJson(json), throwsFormatException);
    });
  }

  test('additive fields without v2 schema cannot claim detailed measurement',
      () {
    final stats = AccountStorageStats.fromJson({
      'media_bytes': 0,
      'total_bytes': 0,
      'structured_bytes': 0,
      'media_file_count': 0,
      'unassigned_media_bytes': 0,
      'pending_upload_bytes': 0,
      'measurement_complete': true,
    });
    expect(stats.hasDetailedMeasurement, isFalse);
    expect(stats.totalBytes, 0);
  });

  test('native totals count pending media only once and report partial files',
      () {
    final local = LocalStorageStats(
      namespace: 'native-only',
      structuredBytes: 20,
      indexedMediaBytes: 60,
      unindexedMediaBytes: 10,
      pendingMediaBytes: 40,
      fileCount: 3,
      unindexedFileCount: 1,
      missingFileCount: 1,
      unsafeEntryCount: 2,
      changedFileCount: 1,
      petMediaBytes: const {'pet-a': 60},
      measuredAt: DateTime.utc(2026, 11, 6),
    );
    expect(local.mediaBytes, 70);
    expect(local.totalBytes, 90);
    expect(local.measurementComplete, isFalse);
  });
}
