import 'package:drift/drift.dart';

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
