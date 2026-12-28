import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../services/account_storage_scope.dart';

part 'app_database.g.dart';

class MicrosecondDateTimeConverter extends TypeConverter<DateTime, int> {
  const MicrosecondDateTimeConverter();

  @override
  int toSql(DateTime value) => value.microsecondsSinceEpoch;

  // Keep the previous local-time decode used by photo grouping and UI dates.
  @override
  DateTime fromSql(int fromDb) => DateTime.fromMicrosecondsSinceEpoch(fromDb);
}

class PetRows extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get type => text().withDefault(const Constant('parrot'))();
  TextColumn get species => text().nullable()();
  TextColumn get color => text().nullable()();
  TextColumn get gender => text().withDefault(const Constant('unknown'))();
  TextColumn get birthDate => text().nullable()();
  TextColumn get contractDate => text().nullable()();
  RealColumn get acquisitionPrice => real().nullable()();
  TextColumn get profileFieldOrderJson =>
      text().withDefault(const Constant('[]'))();
  TextColumn get hiddenProfileFieldsJson =>
      text().withDefault(const Constant('[]'))();
  TextColumn get customProfileFieldsJson =>
      text().withDefault(const Constant('[]'))();
  TextColumn get bandNumber => text().nullable()();
  TextColumn get birthplace => text().nullable()();
  TextColumn get breeder => text().nullable()();
  TextColumn get avatarUrl => text().nullable()();
  TextColumn get coverUrl => text().nullable()();
  TextColumn get notes => text().nullable()();
  TextColumn get personalityTagsJson =>
      text().withDefault(const Constant('[]'))();
  TextColumn get habitTagsJson => text().withDefault(const Constant('[]'))();
  BoolColumn get neutered => boolean().nullable()();
  TextColumn get allergies => text().nullable()();
  TextColumn get medicalHistory => text().nullable()();
  IntColumn get createdAt =>
      integer().map(const MicrosecondDateTimeConverter())();
  IntColumn get updatedAt =>
      integer().map(const MicrosecondDateTimeConverter())();

  @override
  Set<Column> get primaryKey => {id};
}

class WeightRows extends Table {
  TextColumn get id => text()();
  TextColumn get petId => text()();
  RealColumn get weight => real()();
  TextColumn get unit => text().withDefault(const Constant('g'))();
  TextColumn get date => text()();
  TextColumn get notes => text().nullable()();
  TextColumn get imagesJson => text().nullable()();
  IntColumn get createdAt =>
      integer().map(const MicrosecondDateTimeConverter())();
  IntColumn get updatedAt =>
      integer().map(const MicrosecondDateTimeConverter())();

  @override
  Set<Column> get primaryKey => {id};
}

class ExpenseRows extends Table {
  TextColumn get id => text()();
  TextColumn get petId => text()();
  RealColumn get amount => real()();
  TextColumn get category => text()();
  TextColumn get date => text()();
  TextColumn get notes => text().nullable()();
  TextColumn get imagesJson => text().nullable()();
  IntColumn get createdAt =>
      integer().map(const MicrosecondDateTimeConverter())();
  IntColumn get updatedAt =>
      integer().map(const MicrosecondDateTimeConverter())();

  @override
  Set<Column> get primaryKey => {id};
}

class EventRows extends Table {
  TextColumn get id => text()();
  TextColumn get petId => text()();
  TextColumn get recordType => text()();
  TextColumn get description => text()();
  TextColumn get date => text()();
  TextColumn get notes => text().nullable()();
  TextColumn get imagesJson => text().nullable()();
  TextColumn get metadataJson => text().nullable()();
  TextColumn get tagIdsJson => text().nullable()();
  TextColumn get eventCategory =>
      text().withDefault(const Constant('normal'))();
  TextColumn get recurrenceType => text().withDefault(const Constant('none'))();
  IntColumn get recurrenceInterval =>
      integer().withDefault(const Constant(1))();
  TextColumn get reminderTime => text().nullable()();
  IntColumn get totalCheckins => integer().withDefault(const Constant(0))();
  IntColumn get missedCount => integer().withDefault(const Constant(0))();
  IntColumn get streak => integer().withDefault(const Constant(0))();
  TextColumn get lastCheckinDate => text().nullable()();
  TextColumn get parentTaskId => text().nullable()();
  TextColumn get checkinDate => text().nullable()();
  TextColumn get nextDueDate => text().nullable()();
  IntColumn get createdAt =>
      integer().map(const MicrosecondDateTimeConverter())();
  IntColumn get updatedAt =>
      integer().map(const MicrosecondDateTimeConverter())();

  @override
  Set<Column> get primaryKey => {id};
}

class UserTagRows extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  TextColumn get scope => text()();
  TextColumn get name => text()();
  TextColumn get normalizedName => text()();
  TextColumn get icon => text().nullable()();
  TextColumn get color => text().nullable()();
  IntColumn get sort => integer().withDefault(const Constant(0))();
  BoolColumn get enabled => boolean().withDefault(const Constant(true))();
  IntColumn get version => integer().withDefault(const Constant(1))();
  IntColumn get createdAt =>
      integer().map(const MicrosecondDateTimeConverter())();
  IntColumn get updatedAt =>
      integer().map(const MicrosecondDateTimeConverter())();
  IntColumn get deletedAt =>
      integer().nullable().map(const MicrosecondDateTimeConverter())();

  @override
  Set<Column> get primaryKey => {id};
}

class PhotoRows extends Table {
  TextColumn get id => text()();
  TextColumn get petId => text()();
  TextColumn get name => text()();
  TextColumn get url => text()();
  TextColumn get type => text().withDefault(const Constant('image'))();
  TextColumn get source => text().withDefault(const Constant('manual'))();
  TextColumn get recordId => text().nullable()();
  TextColumn get recordType => text().nullable()();
  TextColumn get category => text().nullable()();
  TextColumn get tagsJson => text().nullable()();
  TextColumn get mimeType => text().nullable()();
  IntColumn get sizeBytes => integer().nullable()();
  IntColumn get durationSeconds => integer().nullable()();
  TextColumn get storageKey => text().nullable()();
  TextColumn get metadataJson => text().nullable()();
  BoolColumn get isFavorite => boolean().withDefault(const Constant(false))();
  TextColumn get takenAt => text().nullable()();
  IntColumn get createdAt =>
      integer().map(const MicrosecondDateTimeConverter())();

  @override
  Set<Column> get primaryKey => {id};
}

class SyncOutboxRows extends Table {
  IntColumn get sequence => integer().autoIncrement()();
  TextColumn get localId => text().unique()();
  TextColumn get entityType => text()();
  TextColumn get entityId => text()();
  // Keep the full snapshot, including subsecond versions and retry metadata.
  TextColumn get snapshotJson => text()();

  @override
  List<Set<Column>> get uniqueKeys => [
        {entityType, entityId},
      ];
}

class SyncOutboxStates extends Table {
  IntColumn get id => integer().withDefault(const Constant(1))();
  TextColumn get namespace => text()();
  TextColumn get legacyQueueJson => text().nullable()();
  IntColumn get legacyCount => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

class AccountSettingsRows extends Table {
  IntColumn get id => integer().withDefault(const Constant(1))();
  TextColumn get namespace => text()();
  TextColumn get snapshotJson => text()();
  TextColumn get legacyJson => text().nullable()();
  IntColumn get versionMicros => integer().nullable()();
  TextColumn get fieldVersionsJson => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

class PetDeletionRows extends Table {
  TextColumn get petId => text()();
  TextColumn get namespace => text()();
  TextColumn get requestJson => text()();
  TextColumn get snapshotJson => text().nullable()();
  TextColumn get childIdsJson => text()();
  BoolColumn get confirmed => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {petId};
}

class RemotePetDeletionRows extends Table {
  TextColumn get petId => text()();
  TextColumn get namespace => text()();
  TextColumn get proofJson => text()();
  TextColumn get snapshotJson => text().nullable()();
  TextColumn get restorationJson => text().nullable()();
  TextColumn get childIdsJson => text()();
  IntColumn get discoveredAt =>
      integer().map(const MicrosecondDateTimeConverter())();
  IntColumn get resolvedAt =>
      integer().nullable().map(const MicrosecondDateTimeConverter())();

  @override
  Set<Column> get primaryKey => {petId};
}

class NativeMediaStates extends Table {
  IntColumn get id => integer().withDefault(const Constant(1))();
  TextColumn get namespace => text()();

  @override
  Set<Column> get primaryKey => {id};
}

class NativeMediaRows extends Table {
  TextColumn get id => text()();
  TextColumn get namespace => text()();
  TextColumn get petId => text()();
  TextColumn get originalName => text()();
  TextColumn get extension => text()();
  TextColumn get mediaType => text()();
  TextColumn get mimeType => text()();
  IntColumn get sizeBytes => integer()();
  TextColumn get inputSha256 => text()();
  TextColumn get uploadKey => text().unique()();
  TextColumn get receiptJson => text().nullable()();
  TextColumn get remoteUrl => text().nullable().unique()();
  TextColumn get cachedSource => text().nullable()();
  TextColumn get producerUseId => text().nullable()();
  IntColumn get createdAt =>
      integer().map(const MicrosecondDateTimeConverter())();

  @override
  Set<Column> get primaryKey => {id};
}

class NativeMediaUseRows extends Table {
  TextColumn get id => text()();
  TextColumn get namespace => text()();
  TextColumn get kind => text()();
  BoolColumn get closed => boolean().withDefault(const Constant(false))();
  IntColumn get createdAt =>
      integer().map(const MicrosecondDateTimeConverter())();

  @override
  Set<Column> get primaryKey => {id};
}

class NativeMediaUseReferences extends Table {
  TextColumn get useId => text()();
  TextColumn get mediaId => text()();

  @override
  Set<Column> get primaryKey => {useId, mediaId};
}

class NativeMediaRetirementRows extends Table {
  TextColumn get mediaId => text()();
  TextColumn get namespace => text()();
  TextColumn get snapshotJson => text()();
  TextColumn get phase => text()();

  @override
  Set<Column> get primaryKey => {mediaId};
}

@DriftDatabase(
  tables: [
    PetRows,
    WeightRows,
    ExpenseRows,
    EventRows,
    PhotoRows,
    UserTagRows,
    SyncOutboxRows,
    SyncOutboxStates,
    AccountSettingsRows,
    PetDeletionRows,
    RemotePetDeletionRows,
    NativeMediaStates,
    NativeMediaRows,
    NativeMediaUseRows,
    NativeMediaUseReferences,
    NativeMediaRetirementRows,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  AppDatabase.memory() : super(NativeDatabase.memory());

  factory AppDatabase.open({
    required AccountStorageScope scope,
    Directory? directory,
  }) {
    return AppDatabase(
      LazyDatabase(() async {
        final dir = directory ?? await getApplicationDocumentsDirectory();
        final file = File(p.join(dir.path, scope.databaseFileName));
        return NativeDatabase.createInBackground(file);
      }).interceptWith(_AccountScopeInterceptor(scope)),
    );
  }

  @override
  int get schemaVersion => 19;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          await _createMediaCacheIndex();
        },
        onUpgrade: (m, from, to) => transaction(() async {
          if (from < 2 || from > to) {
            throw UnsupportedError(
                'Unsupported database upgrade: $from -> $to');
          }
          // Another connection may have migrated after Drift read `from`.
          // NativeDatabase holds BEGIN IMMEDIATE before this version recheck.
          final storedVersion =
              (await customSelect('PRAGMA user_version').getSingle())
                  .read<int>('user_version');
          if (storedVersion == to) return;
          if (storedVersion != from) {
            throw StateError('Database version changed during migration');
          }
          if (from < 3) {
            await m.createTable(expenseRows);
            await m.createTable(eventRows);
          }
          if (from < 4) {
            await m.createTable(photoRows);
          }
          // Newly created tables already include the latest columns.
          if (from >= 3 && from < 5) {
            await m.addColumn(eventRows, eventRows.metadataJson);
          }
          if (from >= 4 && from < 5) {
            await m.addColumn(photoRows, photoRows.mimeType);
            await m.addColumn(photoRows, photoRows.sizeBytes);
            await m.addColumn(photoRows, photoRows.durationSeconds);
            await m.addColumn(photoRows, photoRows.storageKey);
            await m.addColumn(photoRows, photoRows.metadataJson);
          }
          if (from >= 3 && from < 6) {
            await m.addColumn(eventRows, eventRows.tagIdsJson);
          }
          if (from < 6) {
            await m.createTable(userTagRows);
          }
          if (from < 7) {
            await m.addColumn(petRows, petRows.personalityTagsJson);
            await m.addColumn(petRows, petRows.habitTagsJson);
          }
          if (from < 8) {
            await m.addColumn(petRows, petRows.neutered);
            await m.addColumn(petRows, petRows.allergies);
            await m.addColumn(petRows, petRows.medicalHistory);
          }
          if (from < 9) {
            await m.createTable(syncOutboxRows);
            await m.createTable(syncOutboxStates);
          }
          if (from < 10) {
            await _migrateTimestampPrecision();
          }
          if (from < 11) {
            await m.createTable(accountSettingsRows);
          }
          if (from < 12) {
            await m.createTable(petDeletionRows);
          }
          if (from < 13) {
            await m.createTable(remotePetDeletionRows);
          }
          if (from >= 13 && from < 14) {
            await m.addColumn(
                remotePetDeletionRows, remotePetDeletionRows.restorationJson);
          }
          if (from >= 11 && from < 15) {
            await m.addColumn(
                accountSettingsRows, accountSettingsRows.fieldVersionsJson);
          }
          if (from < 16) {
            await m.createTable(nativeMediaStates);
            await m.createTable(nativeMediaRows);
          }
          if (from == 16) {
            await m.addColumn(nativeMediaRows, nativeMediaRows.producerUseId);
          }
          if (from < 17) {
            await m.createTable(nativeMediaUseRows);
            await m.createTable(nativeMediaUseReferences);
            await m.createTable(nativeMediaRetirementRows);
          }
          if (from >= 16 && from < 18) {
            await m.addColumn(nativeMediaRows, nativeMediaRows.cachedSource);
          }
          if (from < 18) await _createMediaCacheIndex();
          if (from < 19) {
            await m.addColumn(petRows, petRows.acquisitionPrice);
            await m.addColumn(petRows, petRows.profileFieldOrderJson);
            await m.addColumn(petRows, petRows.hiddenProfileFieldsJson);
            await m.addColumn(petRows, petRows.customProfileFieldsJson);
          }
          // Drift sets this again after onUpgrade. Commit it with the data so a
          // crash between those steps cannot multiply timestamps a second time.
          await customStatement('PRAGMA user_version = $to');
        }),
      );

  Future<void> _createMediaCacheIndex() =>
      customStatement('CREATE UNIQUE INDEX native_media_cache_source '
          'ON native_media_rows (cached_source)');

  Future<void> _migrateTimestampPrecision() async {
    const columns = {
      'pet_rows': ['created_at', 'updated_at'],
      'weight_rows': ['created_at', 'updated_at'],
      'expense_rows': ['created_at', 'updated_at'],
      'event_rows': ['created_at', 'updated_at'],
      'photo_rows': ['created_at'],
      'user_tag_rows': ['created_at', 'updated_at', 'deleted_at'],
    };
    for (final table in columns.entries) {
      for (final column in table.value) {
        final invalid = await customSelect(
          'SELECT 1 FROM ${table.key} WHERE $column IS NOT NULL AND '
          "(typeof($column) != 'integer' OR "
          '$column NOT BETWEEN -8640000000000 AND 8640000000000) LIMIT 1',
        ).get();
        if (invalid.isNotEmpty) {
          throw StateError('Invalid legacy timestamp: ${table.key}.$column');
        }
      }
      await customStatement('UPDATE ${table.key} SET '
          '${table.value.map((column) => '$column = $column * 1000000').join(', ')}');
    }
  }
}

class _AccountScopeInterceptor extends QueryInterceptor {
  _AccountScopeInterceptor(this.scope);

  final AccountStorageScope scope;

  @override
  Future<bool> ensureOpen(
      QueryExecutor executor, QueryExecutorUser user) async {
    // Reject before LazyDatabase starts opening so disposal is still safe.
    scope.requireUsable();
    return executor.ensureOpen(user);
  }
}
