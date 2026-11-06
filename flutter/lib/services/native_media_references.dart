import 'dart:convert';

import 'package:drift/drift.dart';

import '../database/app_database.dart';
import 'account_storage_scope.dart';

class NativeMediaReferenceSnapshot {
  NativeMediaReferenceSnapshot({
    required Set<String> mediaIds,
    required Set<String> issues,
  })  : mediaIds = Set.unmodifiable(mediaIds),
        issues = Set.unmodifiable(issues);

  final Set<String> mediaIds;
  final Set<String> issues;

  /// The persisted graph was fully read; this is never deletion authorization.
  bool get complete => issues.isEmpty;
}

/// Reads business references, not permission to delete files. Callers MUST gate
/// all cleanup on [NativeMediaReferenceSnapshot.complete], then apply their own
/// usage/retirement and session checks in the same owning transaction.
///
/// Uses the persisted media index. Does not migrate preferences, inspect files,
/// or treat index rows/upload receipts as business usage.
/// Missing migration markers block cleanup: this pure reader cannot prove that
/// pre-Drift preferences contain no still-live account data.
Future<NativeMediaReferenceSnapshot> readNativeMediaReferences(
  AppDatabase database, {
  required AccountStorageScope scope,
}) async {
  final reader = _ReferenceReader(database, scope);
  if (!scope.isUsable) {
    reader.issues.add('scope:unverified');
    return reader.snapshot;
  }
  try {
    // Drift supports nesting, including a caller's cleanup transaction.
    await database.transaction(reader.read);
  } on _ReferenceLimit {
    // The specific limit is already recorded. Partial IDs are diagnostic only.
  } catch (_) {
    // Never turn an unreadable table/transaction into evidence of absence, and
    // never expose raw JSON, paths, account IDs or database error text.
    reader.issues.add('database:unreadable');
  }
  return reader.snapshot;
}

enum _Slot {
  ordinary,
  media,
  storageKey,
  json,
  namespace,
  restorationJson,
  restoration,
  uploads,
}

class _Work {
  const _Work(this.value, this.slot, this.depth, [this.key = '']);

  final Object? value;
  final _Slot slot;
  final int depth;
  final String key;
}

class _ReferenceLimit implements Exception {}

class _ReferenceReader {
  _ReferenceReader(this.database, this.scope)
      : origin = Uri.parse(scope.backendUrl);

  final AppDatabase database;
  final AccountStorageScope scope;
  final Uri origin;
  final mediaIds = <String>{};
  final issues = <String>{};
  final _local = <String, String>{};
  final _remote = <String, String>{};
  static const _maxItems = 100000;
  static const _maxDepth = 64;
  static const _maxJsonChars = 8 * 1024 * 1024;
  static const _maxTotalJsonChars = 32 * 1024 * 1024;
  int _rows = 0;
  int _nodes = 0;
  int _jsonChars = 0;

  NativeMediaReferenceSnapshot get snapshot => NativeMediaReferenceSnapshot(
        mediaIds: mediaIds,
        issues: issues,
      );

  Never _limit(String kind) {
    issues.add('limit:$kind');
    throw _ReferenceLimit();
  }

  Future<void> _scan<T extends Table, D>(
      TableInfo<T, D> table, void Function(D) visit) async {
    // Bound the SQL result too, not merely the loop after an unbounded get().
    final rows =
        await (database.select(table)..limit(_maxItems - _rows + 1)).get();
    for (final row in rows) {
      if (++_rows > _maxItems) _limit('rows');
      visit(row);
    }
  }

  void _namespace(String value, String source) {
    if (value != scope.namespace) issues.add('$source:namespace');
  }

  Future<void> read() async {
    var mediaMarkers = 0;
    await _scan(database.nativeMediaStates, (row) {
      mediaMarkers++;
      if (row.id != 1) issues.add('nativeMediaStates:marker');
      _namespace(row.namespace, 'nativeMediaStates');
    });
    if (mediaMarkers > 1) issues.add('nativeMediaStates:marker');

    var outboxMarkers = 0;
    await _scan(database.syncOutboxStates, (row) {
      outboxMarkers++;
      if (row.id != 1) issues.add('syncOutboxStates:marker');
      _namespace(row.namespace, 'syncOutboxStates');
      // DriftSyncChangeStore commits migration and the id=1 namespace marker
      // atomically. legacyQueueJson is an immutable backup, NOT the current
      // queue; scanning it would resurrect acknowledged/replaced references.
      // Only a unique, owned marker permits that omission. An invalid/missing
      // marker makes the whole result incomplete, never cleanup-safe.
    });
    if (outboxMarkers == 0) {
      issues.add('syncOutboxStates:migrationUnverified');
    } else if (outboxMarkers > 1) {
      issues.add('syncOutboxStates:marker');
    }

    await _scan(database.nativeMediaRows, (row) {
      if (mediaMarkers == 0) issues.add('nativeMediaStates:marker');
      _namespace(row.namespace, 'nativeMediaRows');
      if (row.namespace != scope.namespace ||
          !_exact(_idPattern, row.id) ||
          !_extensions.contains(row.extension) ||
          !_exact(_ownerPattern, row.petId)) {
        issues.add('nativeMediaRows:identity');
        return;
      }
      _local['local-media://${scope.namespace}/${row.id}.${row.extension}'] =
          row.id;
      if (row.cachedSource != null &&
          (row.remoteUrl != null || row.receiptJson != null)) {
        issues.add('nativeMediaRows:ambiguousAlias');
      }
      final remote = row.cachedSource ?? row.remoteUrl;
      if (remote == null) return;
      final path = _canonical(remote);
      if (path == null ||
          !scope.isAccount ||
          path.split('/')[2] != scope.userId ||
          path.split('/')[3] != row.petId) {
        issues.add('nativeMediaRows:remoteOwnership');
        return;
      }
      final previous = _remote[path];
      if (previous != null && previous != row.id) {
        issues.add('nativeMediaRows:ambiguousAlias');
      } else {
        _remote[path] = row.id;
      }
      // receiptJson is not traversed. Canonical source columns supply aliases;
      // neither the index nor an upload acknowledgement constitutes usage.
    });

    await _scan(database.petRows, (row) {
      _walk(row.avatarUrl, 'petRows.avatarUrl', _Slot.media);
      _walk(row.coverUrl, 'petRows.coverUrl', _Slot.media);
    });
    await _scan(database.weightRows, (row) {
      _json(row.imagesJson, 'weightRows.imagesJson', key: 'imagesjson');
    });
    await _scan(database.expenseRows, (row) {
      _json(row.imagesJson, 'expenseRows.imagesJson', key: 'imagesjson');
    });
    await _scan(database.eventRows, (row) {
      _json(row.imagesJson, 'eventRows.imagesJson', key: 'imagesjson');
      _json(row.metadataJson, 'eventRows.metadataJson');
    });
    await _scan(database.photoRows, (row) {
      _walk(row.url, 'photoRows.url', _Slot.media);
      _walk(row.storageKey, 'photoRows.storageKey', _Slot.storageKey);
      _json(row.metadataJson, 'photoRows.metadataJson');
    });
    await _scan(database.syncOutboxRows, (row) {
      // Includes update AND delete payloads even when visible rows are absent.
      _json(row.snapshotJson, 'syncOutboxRows.snapshotJson', required: true);
    });

    var settingsMarkers = 0;
    await _scan(database.accountSettingsRows, (row) {
      settingsMarkers++;
      if (row.id != 1) issues.add('accountSettingsRows:marker');
      _namespace(row.namespace, 'accountSettingsRows');
      _json(row.snapshotJson, 'accountSettingsRows.snapshotJson',
          required: true);
      // Unlike the queue backup, unknown legacy settings may still be the
      // only recovery copy. Keep them protected until an explicit retirement
      // contract exists; do not use the settings allowlist that drops them.
      _json(row.legacyJson, 'accountSettingsRows.legacyJson');
      // fieldVersionsJson contains protocol clocks/receipts, not media usage.
    });
    if (settingsMarkers == 0) {
      issues.add('accountSettingsRows:migrationUnverified');
    } else if (settingsMarkers > 1) {
      issues.add('accountSettingsRows:marker');
    }

    await _scan(database.petDeletionRows, (row) {
      _namespace(row.namespace, 'petDeletionRows');
      if (!row.confirmed || row.snapshotJson != null) {
        _json(row.snapshotJson, 'petDeletionRows.snapshotJson',
            required: !row.confirmed);
        _json(row.requestJson, 'petDeletionRows.requestJson', required: true);
      }
    });
    await _scan(database.remotePetDeletionRows, (row) {
      _namespace(row.namespace, 'remotePetDeletionRows');
      // Retained content wins over an inconsistent resolved timestamp. A
      // resolved marker with no content is only a tombstone, not a reference.
      if (row.resolvedAt == null ||
          row.snapshotJson != null ||
          row.restorationJson != null) {
        _json(row.snapshotJson, 'remotePetDeletionRows.snapshotJson');
        _json(row.restorationJson, 'remotePetDeletionRows.restorationJson',
            restoration: true);
        _json(row.proofJson, 'remotePetDeletionRows.proofJson', required: true);
      }
    });
  }

  void _json(String? raw, String source,
      {bool required = false, String key = '', bool restoration = false}) {
    if (raw == null) {
      if (required) issues.add('$source:missing');
      return;
    }
    _walk(raw, source, restoration ? _Slot.restorationJson : _Slot.json,
        key: key);
  }

  Object? _decode(String raw, String source, int depth) {
    _jsonChars += raw.length;
    if (raw.length > _maxJsonChars || _jsonChars > _maxTotalJsonChars) {
      _limit('jsonSize');
    }
    // A lexical guard BEFORE jsonDecode prevents deeply nested or very wide
    // documents from allocating an unbounded tree. JSON decoding remains the
    // authority for syntax and strings; this never extracts media URLs.
    var nesting = depth;
    var tokens = 0;
    var quoted = false;
    var escaped = false;
    var stringStart = 0;
    final objectKeys = <Set<String>?>[];
    for (var offset = 0; offset < raw.length; offset++) {
      final code = raw.codeUnitAt(offset);
      if (quoted) {
        if (escaped) {
          escaped = false;
        } else if (code == 92) {
          escaped = true;
        } else if (code == 34) {
          quoted = false;
          var next = offset + 1;
          while (next < raw.length &&
              const {9, 10, 13, 32}.contains(raw.codeUnitAt(next))) {
            next++;
          }
          if (next < raw.length &&
              raw.codeUnitAt(next) == 58 &&
              objectKeys.isNotEmpty &&
              objectKeys.last != null) {
            // Decode the KEY, not its raw spelling: "url" and "\\u0075rl"
            // are the same key. Each object owns a separate key set.
            try {
              final key =
                  jsonDecode(raw.substring(stringStart, offset + 1)) as String;
              if (!objectKeys.last!.add(key)) {
                issues.add('$source:duplicateJsonKey');
              }
            } on FormatException {
              issues.add('$source:json');
              return null;
            }
          }
        }
      } else if (code == 34) {
        quoted = true;
        stringStart = offset;
      } else if (code == 123 || code == 91) {
        if (++nesting > _maxDepth) _limit('depth');
        if (++tokens > _maxItems) _limit('nodes');
        objectKeys.add(code == 123 ? <String>{} : null);
      } else if (code == 125 || code == 93) {
        nesting--;
        if (objectKeys.isNotEmpty) objectKeys.removeLast();
      } else if (code == 44 || code == 58) {
        if (++tokens > _maxItems) _limit('nodes');
      }
    }
    try {
      return jsonDecode(raw);
    } on FormatException {
      issues.add('$source:json');
      return null;
    }
  }

  void _walk(Object? value, String source, _Slot slot, {String key = ''}) {
    final stack = <_Work>[_Work(value, slot, 0, key)];
    void push(Object? next, _Slot nextSlot, int depth, [String key = '']) {
      if (_nodes + stack.length >= _maxItems) _limit('nodes');
      if (depth > _maxDepth) _limit('depth');
      stack.add(_Work(next, nextSlot, depth, key));
    }

    while (stack.isNotEmpty) {
      if (++_nodes > _maxItems) _limit('nodes');
      final work = stack.removeLast();
      final current = work.value;
      if (current == null) continue;
      if (work.slot == _Slot.json || work.slot == _Slot.restorationJson) {
        if (current is! String) {
          issues.add('$source:jsonType');
          continue;
        }
        final decoded = _decode(current, source, work.depth);
        final images = work.key == 'imagesjson';
        final object = _objectJsonFields.contains(work.key);
        if ((images && decoded is! List) ||
            (object && decoded is! Map) ||
            (!images && !object && decoded is! Map && decoded is! List)) {
          issues.add('$source:jsonShape');
          continue;
        }
        final slot = images
            ? _Slot.media
            : work.slot == _Slot.restorationJson
                ? _Slot.restoration
                : _Slot.ordinary;
        push(decoded, slot, work.depth + 1);
        continue;
      }
      if (work.slot == _Slot.namespace) {
        if (current != scope.namespace) issues.add('$source:namespace');
        continue;
      }
      if (current is Map) {
        if (_nodes + stack.length + current.length > _maxItems) {
          _limit('nodes');
        }
        if (work.slot == _Slot.uploads) {
          // Restoration uploads are keyed by ORIGINAL source. Values are
          // receipts for target copies, not independent business references.
          for (final original in current.keys) {
            push(original, _Slot.media, work.depth + 1);
          }
          continue;
        }
        for (final entry in current.entries) {
          if (entry.key is! String) {
            issues.add('$source:keyType');
            continue;
          }
          final field = (entry.key as String).replaceAll('_', '').toLowerCase();
          if (_textFields.contains(field) && entry.value is String) continue;
          if (field == 'localmediaowner' && entry.value is Map) {
            final owner = entry.value as Map;
            if (owner['namespace'] != scope.namespace ||
                owner['user_id'] != scope.userId) {
              issues.add('$source:localMediaOwner');
            }
          }
          // Source-keyed maps are also used by preserved local_sources data.
          if (work.key == 'localsources' ||
              _looksManaged(entry.key as String) ||
              _canonical(entry.key as String) != null) {
            _reference(entry.key as String, source, _Slot.media);
          }
          // Only this table's restoration-job root has a protocol uploads map.
          // Identically named event/photo/settings metadata is ordinary data.
          final slot = work.slot == _Slot.restoration && field == 'uploads'
              ? _Slot.uploads
              : _fieldSlot(field);
          push(entry.value, slot, work.depth + 1, field);
        }
      } else if (current is List) {
        if (work.slot == _Slot.uploads) issues.add('$source:receiptMap');
        if (_nodes + stack.length + current.length > _maxItems) {
          _limit('nodes');
        }
        for (final item in current) {
          push(item, work.slot, work.depth + 1);
        }
      } else if (current is String) {
        if (work.slot == _Slot.uploads) {
          issues.add('$source:receiptMap');
        } else {
          _reference(current, source, work.slot);
        }
      } else if (work.slot != _Slot.ordinary) {
        issues.add('$source:mediaType');
      }
    }
  }

  _Slot _fieldSlot(String field) {
    if (field == 'namespace' || field == 'localmedianamespace') {
      return _Slot.namespace;
    }
    if (field.endsWith('json')) return _Slot.json;
    if (field.endsWith('storagekey') || field.endsWith('storagekeys')) {
      return _Slot.storageKey;
    }
    if (_mediaFields.contains(field) ||
        field.endsWith('url') ||
        field.endsWith('urls') ||
        field.endsWith('uri') ||
        field.endsWith('path')) {
      return _Slot.media;
    }
    return _Slot.ordinary;
  }

  void _reference(String source, String location, _Slot slot) {
    if (source.isEmpty) return;
    if (_looksManaged(source)) {
      final id = _local[source];
      if (id == null) {
        issues.add('$location:localReference');
      } else {
        mediaIds.add(id);
      }
      return;
    }
    final path = _canonical(source);
    if (path != null) {
      if (!scope.isAccount || path.split('/')[2] != scope.userId) {
        issues.add('$location:remoteOwnership');
        return;
      }
      final id = _remote[path];
      if (id != null) mediaIds.add(id);
      return;
    }
    if (slot == _Slot.storageKey) {
      final path = _canonical('/uploads/$source');
      if (path != null && path.split('/')[2] == scope.userId) {
        final id = _remote[path];
        if (id != null) mediaIds.add(id);
        return;
      }
    }
    final uri = Uri.tryParse(source);
    final lower = source.trimLeft().toLowerCase();
    if (lower.contains('local-media:') ||
        lower.startsWith('file:') ||
        lower.startsWith('local:') ||
        lower.startsWith('content:') ||
        source.contains('haypet_media') ||
        (uri != null && _sameOrigin(uri) && source.contains('%')) ||
        (source.contains('/uploads/') &&
            (uri == null || !uri.hasAuthority || _sameOrigin(uri)))) {
      issues.add('$location:ambiguousReference');
      return;
    }
    if (slot == _Slot.ordinary) return;
    // Public URLs and shipped defaults are not native aliases. Unknown bare
    // or device-relative paths in a media slot cannot prove safe absence.
    if (uri != null &&
        const {'http', 'https'}.contains(uri.scheme) &&
        uri.hasAuthority &&
        uri.userInfo.isEmpty &&
        source.trim() == source) {
      return;
    }
    if (source.startsWith('/defaults/') &&
        !source.contains('%') &&
        !source.contains('\\') &&
        !source.split('/').any((part) => part == '.' || part == '..')) {
      return;
    }
    issues.add('$location:ambiguousReference');
  }

  bool _sameOrigin(Uri uri) =>
      uri.scheme == origin.scheme &&
      uri.host == origin.host &&
      uri.port == origin.port;

  String? _canonical(String source) {
    if (source.trim() != source ||
        source.contains('%') ||
        source.contains('\\') ||
        source.contains(RegExp(r'[\x00-\x20\x7f]')) ||
        source.split('/').any((part) => part == '.' || part == '..')) {
      return null;
    }
    final uri = Uri.tryParse(source);
    if (uri == null || uri.hasQuery || uri.hasFragment) return null;
    if (uri.hasScheme || uri.hasAuthority) {
      if (!_sameOrigin(uri) || uri.userInfo.isNotEmpty) return null;
    }
    return _exact(_uploadPattern, uri.path) ? uri.path : null;
  }
}

bool _looksManaged(String value) =>
    value.trimLeft().toLowerCase().startsWith('local-media:');

bool _exact(RegExp pattern, String value) =>
    pattern.firstMatch(value)?.group(0) == value;

final _idPattern = RegExp(r'^[a-f0-9]{32}$');
final _ownerPattern = RegExp(r'^[A-Za-z0-9_-]+$');
final _uploadPattern =
    RegExp(r'^/uploads/[A-Za-z0-9_-]+/[A-Za-z0-9_-]+/[A-Za-z0-9_.-]+$');
const _extensions = {
  'jpg',
  'jpeg',
  'png',
  'webp',
  'gif',
  'svg',
  'heic',
  'mp4',
  'm4v',
  'mov',
  'webm',
  'avi',
  'mkv',
  'mp3',
  'm4a',
  'aac',
  'wav',
  'ogg',
  'flac',
};
const _textFields = {
  'note',
  'notes',
  'description',
  'title',
  'name',
  'originalname',
  'targetname',
  'lasterror',
};
const _objectJsonFields = {
  '',
  'metadatajson',
  'snapshotjson',
  'requestjson',
  'restorationjson',
  'proofjson',
  'legacyjson',
};
const _mediaFields = {
  'url',
  'urls',
  'uri',
  'uris',
  'path',
  'paths',
  'image',
  'images',
  'avatar',
  'cover',
  'thumbnail',
  'thumbnails',
  'attachment',
  'attachments',
  'media',
  'audio',
  'video',
  'file',
  'files',
  'uploads',
  'mediaurls',
  'localsource',
  'localsources',
};
