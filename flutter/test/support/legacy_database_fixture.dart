import 'dart:io';

import 'package:sqlite3/sqlite3.dart';

// Frozen schema history, independent of today's generated Drift tables:
// f8f2f99 (v2), 0b15a6a (v3), fa70afb (v4), e5c2fc8 (v5),
// b088b1d (v6/v7), bb75da7 (v8), 932689a (v9), abd20e2 (v10).
void createLegacyDatabase(File file, int version) {
  assert(version >= 2 && version <= 10);
  final database = sqlite3.open(file.path);
  try {
    for (final entry in _schemas(version).entries) {
      database.execute('CREATE TABLE ${entry.key} (${entry.value.join(', ')})');
    }
    for (final entry in legacyRows(version).entries) {
      final values = entry.value;
      database.execute(
        'INSERT INTO ${entry.key} (${values.keys.join(', ')}) '
        'VALUES (${List.filled(values.length, '?').join(', ')})',
        values.values.toList(),
      );
    }
    database.execute('PRAGMA user_version = $version');
  } finally {
    database.close();
  }
}

const legacyTimestampColumns = {
  'pet_rows': ['created_at', 'updated_at'],
  'weight_rows': ['created_at', 'updated_at'],
  'expense_rows': ['created_at', 'updated_at'],
  'event_rows': ['created_at', 'updated_at'],
  'photo_rows': ['created_at'],
  'user_tag_rows': ['created_at', 'updated_at', 'deleted_at'],
};

Map<String, Map<String, Object?>> legacyRows(int version) {
  const dates = {'created_at': -1, 'updated_at': 1793865600};
  const record = {
    'pet_id': 'legacy-pet',
    'date': '2026-11-05T00:15:23.123456+08:00',
    'notes': 'Keep this text',
    'images_json': '["/storage/original.png"]',
    ...dates,
  };
  final rows = <String, Map<String, Object?>>{
    'pet_rows': {
      'id': 'legacy-pet',
      'name': 'Before upgrade',
      'birth_date': '2020-03-02',
      'avatar_url': '/defaults/parrot.png',
      ...dates,
      if (version >= 7) 'personality_tags_json': '["curious"]',
      if (version >= 7) 'habit_tags_json': '["singing"]',
      if (version >= 8) 'neutered': 0,
      if (version >= 8) 'allergies': 'none',
    },
    'weight_rows': {'id': 'legacy-weight', 'weight': 48.125, ...record},
    if (version >= 3)
      'expense_rows': {
        'id': 'legacy-expense',
        'amount': 123.45,
        'category': 'food',
        ...record,
      },
    if (version >= 3)
      'event_rows': {
        'id': 'legacy-event',
        'record_type': 'online_lesson',
        'description': 'A recorded lesson',
        'total_checkins': 7,
        ...record,
        if (version >= 5) 'metadata_json': '{"played_seconds":125}',
        if (version >= 6) 'tag_ids_json': '["tag-a"]',
      },
    if (version >= 4)
      'photo_rows': {
        'id': 'legacy-photo',
        'pet_id': 'legacy-pet',
        'name': 'Original',
        'url': '/storage/original.png',
        'created_at': 0,
        'taken_at': '2026-10-31T23:59:59.987654+08:00',
        if (version >= 5) 'size_bytes': 9876,
        if (version >= 5) 'metadata_json': '{"source":"original"}',
      },
    if (version >= 6)
      'user_tag_rows': {
        'id': 'tag-a',
        'user_id': 'account-a',
        'scope': 'event',
        'name': 'Training',
        'normalized_name': 'training',
        ...dates,
        'deleted_at': 1793865601,
      },
    if (version >= 9)
      'sync_outbox_rows': {
        'sequence': 3,
        'local_id': 'event:pending:update',
        'entity_type': 'event',
        'entity_id': 'pending',
        'snapshot_json': ' {"updated_at":"2026-11-05T08:00:00.123456Z"} ',
      },
    if (version >= 9)
      'sync_outbox_states': {
        'id': 1,
        'namespace': 'original-account',
        'legacy_queue_json': ' [] ',
        'legacy_count': 0,
      },
  };
  if (version == 10) {
    for (final table in legacyTimestampColumns.entries) {
      for (final column in table.value) {
        final value = rows[table.key]?[column];
        if (value is int) rows[table.key]![column] = value * 1000000 + 123456;
      }
    }
  }
  return rows;
}

Map<String, List<String>> _schemas(int version) {
  const id = 'id TEXT NOT NULL PRIMARY KEY';
  const dates = ['created_at INTEGER NOT NULL', 'updated_at INTEGER NOT NULL'];
  const record = [
    'pet_id TEXT NOT NULL',
    'date TEXT NOT NULL',
    'notes TEXT',
    'images_json TEXT',
    ...dates,
  ];
  return {
    'pet_rows': [
      id,
      'name TEXT NOT NULL',
      "type TEXT NOT NULL DEFAULT 'parrot'",
      'species TEXT',
      'color TEXT',
      "gender TEXT NOT NULL DEFAULT 'unknown'",
      'birth_date TEXT',
      'contract_date TEXT',
      'band_number TEXT',
      'birthplace TEXT',
      'breeder TEXT',
      'avatar_url TEXT',
      'cover_url TEXT',
      'notes TEXT',
      ...dates,
      if (version >= 7) "personality_tags_json TEXT NOT NULL DEFAULT '[]'",
      if (version >= 7) "habit_tags_json TEXT NOT NULL DEFAULT '[]'",
      if (version >= 8) 'neutered INTEGER CHECK (neutered IN (0, 1))',
      if (version >= 8) 'allergies TEXT',
      if (version >= 8) 'medical_history TEXT',
    ],
    'weight_rows': [
      id,
      'weight REAL NOT NULL',
      "unit TEXT NOT NULL DEFAULT 'g'",
      ...record,
    ],
    if (version >= 3)
      'expense_rows': [
        id,
        'amount REAL NOT NULL',
        'category TEXT NOT NULL',
        ...record
      ],
    if (version >= 3)
      'event_rows': [
        id,
        'record_type TEXT NOT NULL',
        'description TEXT NOT NULL',
        ...record,
        "event_category TEXT NOT NULL DEFAULT 'normal'",
        "recurrence_type TEXT NOT NULL DEFAULT 'none'",
        'recurrence_interval INTEGER NOT NULL DEFAULT 1',
        'reminder_time TEXT',
        'total_checkins INTEGER NOT NULL DEFAULT 0',
        'missed_count INTEGER NOT NULL DEFAULT 0',
        'streak INTEGER NOT NULL DEFAULT 0',
        'last_checkin_date TEXT',
        'parent_task_id TEXT',
        'checkin_date TEXT',
        'next_due_date TEXT',
        if (version >= 5) 'metadata_json TEXT',
        if (version >= 6) 'tag_ids_json TEXT',
      ],
    if (version >= 4)
      'photo_rows': [
        id,
        'pet_id TEXT NOT NULL',
        'name TEXT NOT NULL',
        'url TEXT NOT NULL',
        "type TEXT NOT NULL DEFAULT 'image'",
        "source TEXT NOT NULL DEFAULT 'manual'",
        'record_id TEXT',
        'record_type TEXT',
        'category TEXT',
        'tags_json TEXT',
        'is_favorite INTEGER NOT NULL DEFAULT 0 CHECK (is_favorite IN (0, 1))',
        'taken_at TEXT',
        'created_at INTEGER NOT NULL',
        if (version >= 5) ...[
          'mime_type TEXT',
          'size_bytes INTEGER',
          'duration_seconds INTEGER',
          'storage_key TEXT',
          'metadata_json TEXT',
        ],
      ],
    if (version >= 6)
      'user_tag_rows': [
        id,
        'user_id TEXT NOT NULL',
        'scope TEXT NOT NULL',
        'name TEXT NOT NULL',
        'normalized_name TEXT NOT NULL',
        'icon TEXT',
        'color TEXT',
        'sort INTEGER NOT NULL DEFAULT 0',
        'enabled INTEGER NOT NULL DEFAULT 1 CHECK (enabled IN (0, 1))',
        'version INTEGER NOT NULL DEFAULT 1',
        ...dates,
        'deleted_at INTEGER',
      ],
    if (version >= 9)
      'sync_outbox_rows': [
        'sequence INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT',
        'local_id TEXT NOT NULL UNIQUE',
        'entity_type TEXT NOT NULL',
        'entity_id TEXT NOT NULL',
        'snapshot_json TEXT NOT NULL',
        'UNIQUE (entity_type, entity_id)',
      ],
    if (version >= 9)
      'sync_outbox_states': [
        'id INTEGER NOT NULL DEFAULT 1 PRIMARY KEY',
        'namespace TEXT NOT NULL',
        'legacy_queue_json TEXT',
        'legacy_count INTEGER',
      ],
  };
}
