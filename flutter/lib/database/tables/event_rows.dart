import 'package:drift/drift.dart';

class EventRows extends Table {
  TextColumn get id => text()();
  TextColumn get petId => text()();
  TextColumn get recordType => text()();
  TextColumn get description => text()();
  TextColumn get date => text()();
  TextColumn get notes => text().nullable()();
  TextColumn get imagesJson => text().nullable()();
  TextColumn get eventCategory => text().withDefault(const Constant('normal'))();
  TextColumn get recurrenceType => text().withDefault(const Constant('none'))();
  IntColumn get recurrenceInterval => integer().withDefault(const Constant(1))();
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
