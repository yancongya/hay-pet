import 'dart:convert';

import 'package:drift/drift.dart';

import '../database/app_database.dart';
import '../models/pet.dart';
import 'account_settings_store.dart';
import 'account_storage_scope.dart';

const _serializer =
    ValueSerializer.defaults(serializeDateTimeValuesAsString: true);

/// Portable business-data component of a visitor backup. Transport, media and
/// cloud-account synchronization are deliberately not part of its schema.
class NativeBackupSnapshot {
  NativeBackupSnapshot._(this.pets, this.weights, this.expenses, this.events,
      this.photos, this.tags, this.settings);

  static const schema = 'haypet.native.backup.v2';
  static const maxRows = 50000;
  final List<PetRow> pets;
  final List<WeightRow> weights;
  final List<ExpenseRow> expenses;
  final List<EventRow> events;
  final List<PhotoRow> photos;
  final List<UserTagRow> tags;
  final Map<String, dynamic> settings;

  static Future<NativeBackupSnapshot> capture(
      AppDatabase db, AccountStorageScope scope,
      {required bool Function() isCurrent}) async {
    return db.transaction(() async {
      await _guard(db, scope, isCurrent);
      final settings =
          await db.select(db.accountSettingsRows).getSingleOrNull();
      final snapshot = NativeBackupSnapshot._(
        await _bounded(db, db.petRows),
        await _bounded(db, db.weightRows),
        await _bounded(db, db.expenseRows),
        await _bounded(db, db.eventRows),
        await _bounded(db, db.photoRows),
        await _bounded(db, db.userTagRows),
        settings == null
            ? {}
            : AccountSettingsStore.normalizePatch(Map<String, dynamic>.from(
                jsonDecode(settings.snapshotJson) as Map)),
      );
      snapshot._validate();
      await _guard(db, scope, isCurrent);
      return snapshot;
    });
  }

  static Future<List<D>> _bounded<T extends Table, D>(
      AppDatabase db, TableInfo<T, D> table) async {
    final rows = await (db.select(table)..limit(maxRows + 1)).get();
    if (rows.length > maxRows) throw const FormatException('备份记录超过安全上限');
    return List.unmodifiable(rows);
  }

  static Future<void> _guard(AppDatabase db, AccountStorageScope scope,
      bool Function() isCurrent) async {
    if (scope.kind != 'visitor' || !isCurrent()) {
      throw StateError('仅允许当前本地访客空间的备份');
    }
    final markers = [
      (await db.select(db.accountSettingsRows).getSingleOrNull())?.namespace,
      (await db.select(db.syncOutboxStates).getSingleOrNull())?.namespace,
      (await db.select(db.nativeMediaStates).getSingleOrNull())?.namespace,
    ];
    if (markers.any((value) => value != null && value != scope.namespace) ||
        !isCurrent()) {
      throw StateError('当前数据空间与备份不匹配');
    }
  }

  Map<String, dynamic> toJson() => {
        'schema': schema,
        'pets': pets.map((v) => v.toJson(serializer: _serializer)).toList(),
        'weights':
            weights.map((v) => v.toJson(serializer: _serializer)).toList(),
        'expenses':
            expenses.map((v) => v.toJson(serializer: _serializer)).toList(),
        'events': events.map((v) => v.toJson(serializer: _serializer)).toList(),
        'photos': photos.map((v) => v.toJson(serializer: _serializer)).toList(),
        'tags': tags.map((v) => v.toJson(serializer: _serializer)).toList(),
        'settings': settings,
      };

  factory NativeBackupSnapshot.fromJson(Map<String, dynamic> document) {
    if (document['schema'] != schema) throw const FormatException('不支持的备份格式');
    List<T> rows<T>(String key, T Function(Map<String, dynamic>) parse) {
      final value = document[key];
      if (value is! List || value.length > maxRows) {
        throw const FormatException('备份记录格式或数量无效');
      }
      return List.unmodifiable(
          value.map((v) => parse(Map<String, dynamic>.from(v as Map))));
    }

    final snapshot = NativeBackupSnapshot._(
      rows(
          'pets',
          (v) => PetRow.fromJson({
                'profileFieldOrderJson': '[]',
                'hiddenProfileFieldsJson': '[]',
                'customProfileFieldsJson': '[]',
                ...v,
              }, serializer: _serializer)),
      rows('weights', (v) => WeightRow.fromJson(v, serializer: _serializer)),
      rows('expenses', (v) => ExpenseRow.fromJson(v, serializer: _serializer)),
      rows('events', (v) => EventRow.fromJson(v, serializer: _serializer)),
      rows('photos', (v) => PhotoRow.fromJson(v, serializer: _serializer)),
      rows('tags', (v) => UserTagRow.fromJson(v, serializer: _serializer)),
      AccountSettingsStore.normalizePatch(
          Map<String, dynamic>.from(document['settings'] as Map)),
    );
    snapshot._validate();
    return snapshot;
  }

  void _validate() {
    final total = pets.length +
        weights.length +
        expenses.length +
        events.length +
        photos.length +
        tags.length;
    if (total > maxRows) throw const FormatException('备份记录超过安全上限');
    Set<String> ids(Iterable<String> source) {
      final result = <String>{};
      for (final id in source) {
        if (!RegExp(r'^[A-Za-z0-9_-]{1,128}$').hasMatch(id) ||
            !result.add(id)) {
          throw const FormatException('备份记录标识无效或重复');
        }
      }
      return result;
    }

    final petIds = ids(pets.map((v) => v.id));
    for (final pet in pets) {
      try {
        validatePetDraftFields(PetDraft(
          name: pet.name,
          acquisitionPrice: pet.acquisitionPrice,
          profileFieldOrder:
              List<String>.from(jsonDecode(pet.profileFieldOrderJson) as List),
          hiddenProfileFields: List<String>.from(
              jsonDecode(pet.hiddenProfileFieldsJson) as List),
          customProfileFields:
              decodeCustomFields(jsonDecode(pet.customProfileFieldsJson)),
        ));
      } catch (_) {
        throw const FormatException('Invalid pet profile fields');
      }
    }
    ids(weights.map((v) => v.id));
    ids(expenses.map((v) => v.id));
    ids(events.map((v) => v.id));
    ids(photos.map((v) => v.id));
    ids(tags.map((v) => v.id));
    if (tags.any((v) => v.userId.isNotEmpty)) {
      throw const FormatException('备份包含非访客标签');
    }
    if ([
      ...weights.map((v) => v.petId),
      ...expenses.map((v) => v.petId),
      ...events.map((v) => v.petId),
      ...photos.map((v) => v.petId)
    ].any((id) => !petIds.contains(id))) {
      throw const FormatException('备份存在缺失的宠物关联');
    }
  }

  /// Collect only business media slots, preserving free-text notes verbatim.
  Map<String, String> mediaOwners() {
    final owners = <String, String>{};
    _mapMedia(toJson(), (String source, String petId) {
      if (owners.containsKey(source) && owners[source] != petId) {
        throw const FormatException('附件跨宠物引用');
      }
      owners[source] = petId;
      return source;
    });
    return Map.unmodifiable(owners);
  }

  NativeBackupSnapshot rewriteMedia(Map<String, String> replacements) {
    final document = toJson();
    _mapMedia(document, (source, _) {
      final replacement = replacements[source];
      if (replacement == null) throw const FormatException('备份附件缺失');
      return replacement;
    });
    return NativeBackupSnapshot.fromJson(document);
  }

  static void _mapMedia(
      Map<String, dynamic> document, String Function(String, String) map) {
    Object? visit(Object? value, String petId) {
      if (value is String) {
        final trimmed = value.trimLeft().toLowerCase();
        if (trimmed.startsWith('local-media:')) {
          if (!RegExp(r'^local-media://[a-f0-9]{64}/[a-f0-9]{32}\.[a-z0-9]+$')
              .hasMatch(value)) {
            throw const FormatException('无效本机附件标识');
          }
          return map(value, petId);
        }
        if (trimmed.startsWith('file:') || trimmed.startsWith('local:')) {
          throw const FormatException('存在无法转移的旧版附件');
        }
        return value;
      }
      if (value is List) return value.map((v) => visit(v, petId)).toList();
      if (value is Map) {
        return {for (final key in value.keys) key: visit(value[key], petId)};
      }
      return value;
    }

    for (final table in ['pets', 'weights', 'expenses', 'events', 'photos']) {
      for (final item in document[table] as List) {
        final row = item as Map<String, dynamic>;
        final petId = (table == 'pets' ? row['id'] : row['petId']) as String;
        final fields = switch (table) {
          'pets' => ['avatarUrl', 'coverUrl'],
          'weights' || 'expenses' => ['imagesJson'],
          'events' => ['imagesJson', 'metadataJson'],
          'photos' => ['url', 'storageKey', 'metadataJson'],
          _ => <String>[],
        };
        for (final field in fields) {
          final value = row[field];
          if (value == null) continue;
          row[field] = field.endsWith('Json')
              ? jsonEncode(visit(jsonDecode(value as String), petId))
              : visit(value, petId);
        }
      }
    }
  }

  Future<NativeBackupMergeResult> mergeStructured(
      AppDatabase db, AccountStorageScope scope,
      {required bool Function() isCurrent,
      Set<String> verifiedMedia = const {}}) async {
    _validate();
    if (mediaOwners().keys.any((source) => !verifiedMedia.contains(source))) {
      throw const FormatException('备份需要附件恢复，禁止仅合并记录');
    }
    return db.transaction(() async {
      await _guard(db, scope, isCurrent);
      var added = 0, duplicates = 0;
      Future<void> merge<T extends Table, D extends DataClass>(
          TableInfo<T, D> table,
          List<D> incoming,
          String Function(D) id) async {
        final existing = {
          for (final row in await _bounded(db, table)) id(row): row
        };
        for (final row in incoming) {
          if (!isCurrent()) throw StateError('数据空间已变化');
          final old = existing[id(row)];
          if (old != null) {
            if (jsonEncode(old.toJson(serializer: _serializer)) !=
                jsonEncode(row.toJson(serializer: _serializer))) {
              throw const FormatException('同一记录标识存在不同内容，未修改本机数据');
            }
            duplicates++;
          } else {
            await db.into(table).insert(row as Insertable<D>);
            added++;
          }
        }
      }

      // Keep all stable identifiers; pets precede dependent records. Any
      // conflict/constraint failure rolls back the whole transaction.
      await merge(db.petRows, pets, (v) => v.id);
      await merge(db.weightRows, weights, (v) => v.id);
      await merge(db.expenseRows, expenses, (v) => v.id);
      await merge(db.eventRows, events, (v) => v.id);
      await merge(db.photoRows, photos, (v) => v.id);
      await merge(db.userTagRows, tags, (v) => v.id);
      final prior = await db.select(db.accountSettingsRows).getSingleOrNull();
      final preservedSettings = prior != null;
      if (prior == null && settings.isNotEmpty) {
        await db.into(db.accountSettingsRows).insert(
            AccountSettingsRowsCompanion.insert(
                namespace: scope.namespace,
                snapshotJson: jsonEncode(settings)));
      }
      await _guard(db, scope, isCurrent);
      return NativeBackupMergeResult(
          added: added,
          duplicates: duplicates,
          preservedLocalSettings: preservedSettings);
    });
  }
}

class NativeBackupMergeResult {
  const NativeBackupMergeResult(
      {required this.added,
      required this.duplicates,
      required this.preservedLocalSettings});
  final int added;
  final int duplicates;
  final bool preservedLocalSettings;
}
