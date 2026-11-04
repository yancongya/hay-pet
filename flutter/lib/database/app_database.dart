import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../services/account_storage_scope.dart';

part 'app_database.g.dart';

class PetRows extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get type => text().withDefault(const Constant('parrot'))();
  TextColumn get species => text().nullable()();
  TextColumn get color => text().nullable()();
  TextColumn get gender => text().withDefault(const Constant('unknown'))();
  TextColumn get birthDate => text().nullable()();
  TextColumn get contractDate => text().nullable()();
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
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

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
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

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
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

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
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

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
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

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
  DateTimeColumn get createdAt => dateTime()();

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
  int get schemaVersion => 9;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) => m.createAll(),
        onUpgrade: (m, from, to) async {
          if (from < 3) {
            await m.createTable(expenseRows);
            await m.createTable(eventRows);
          }
          if (from < 4) {
            await m.createTable(photoRows);
          }
          if (from < 5) {
            await m.addColumn(eventRows, eventRows.metadataJson);
            await m.addColumn(photoRows, photoRows.mimeType);
            await m.addColumn(photoRows, photoRows.sizeBytes);
            await m.addColumn(photoRows, photoRows.durationSeconds);
            await m.addColumn(photoRows, photoRows.storageKey);
            await m.addColumn(photoRows, photoRows.metadataJson);
          }
          if (from < 6) {
            await m.addColumn(eventRows, eventRows.tagIdsJson);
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
        },
      );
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
