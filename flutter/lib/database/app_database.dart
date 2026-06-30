import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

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

@DriftDatabase(tables: [PetRows, WeightRows])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  AppDatabase.memory() : super(NativeDatabase.memory());

  factory AppDatabase.open() {
    return AppDatabase(
      LazyDatabase(() async {
        final dir = await getApplicationDocumentsDirectory();
        final file = File(p.join(dir.path, 'haypet_mobile.sqlite'));
        return NativeDatabase.createInBackground(file);
      }),
    );
  }

  @override
  int get schemaVersion => 2;
}
