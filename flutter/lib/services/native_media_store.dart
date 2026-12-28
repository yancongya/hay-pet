import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart' show mapEquals;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../database/app_database.dart';
import '../models/local_storage_stats.dart';
import '../models/sync_change.dart';
import '../repositories/api_photo_repository.dart';
import '../utils/uuid.dart';
import '../utils/media_cleanup_types.dart';
import 'account_storage_scope.dart';
import 'media_access_service.dart';
import 'media_use.dart';
import 'native_media_references.dart';
import 'native_pet_deletion_store.dart';
import 'sync_media_references.dart';

part 'native_media_lifecycle.dart';
part 'native_media_backup.dart';

/// Owns immutable input files and receipts, not business records or an outbox.
class NativeMediaStore {
  NativeMediaStore(this.database,
      {required this.scope,
      Directory? directory,
      bool Function()? isCurrentSession})
      : _directory = directory,
        _isCurrentSession = isCurrentSession;

  final AppDatabase database;
  final AccountStorageScope scope;
  final Directory? _directory;
  final bool Function()? _isCurrentSession;
  static const maxBytes = 100 * 1024 * 1024;
  static final _hex = RegExp(r'^[a-f0-9]{64}$');
  static final _id = RegExp(r'^[a-f0-9]{32}$');
  static final _reference =
      RegExp(r'^local-media://([a-f0-9]{64})/([a-f0-9]{32})\.([a-z0-9]+)$');

  void _checkSession() {
    scope.requireUsable();
    if (_isCurrentSession?.call() == false) {
      throw MediaAccessException(MediaAccessFailure.staleSession);
    }
  }

  Future<T> _transaction<T>(Future<T> Function() operation) async {
    _checkSession();
    final result = await database.transaction(() async {
      await _bindNamespace();
      _checkSession();
      final value = await operation();
      _checkSession();
      return value;
    });
    _checkSession();
    return result;
  }

  Future<void> _bindNamespace() async {
    final marker =
        await database.select(database.nativeMediaStates).getSingleOrNull();
    final outbox =
        await database.select(database.syncOutboxStates).getSingleOrNull();
    final settings =
        await database.select(database.accountSettingsRows).getSingleOrNull();
    if ([marker?.namespace, outbox?.namespace, settings?.namespace]
        .any((value) => value != null && value != scope.namespace)) {
      throw MediaAccessException(MediaAccessFailure.forbidden);
    }
    if (marker == null) {
      final foreign = await (database.select(database.nativeMediaRows)
            ..where((row) => row.namespace.equals(scope.namespace).not())
            ..limit(1))
          .get();
      if (foreign.isNotEmpty) {
        throw MediaAccessException(MediaAccessFailure.forbidden);
      }
      await database.into(database.nativeMediaStates).insert(
          NativeMediaStatesCompanion.insert(namespace: scope.namespace));
    }
  }

  Future<void> _assertWritable(String petId) async {
    await NativePetDeletionStore(database).assertWritable(petId);
    final pet = await (database.select(database.petRows)
          ..where((row) => row.id.equals(petId)))
        .getSingleOrNull();
    if (pet == null) throw StateError('宠物尚未缓存，请刷新后重试');
  }

  /// Call outside a business transaction. Bytes must precede their index commit.
  Future<Map<String, dynamic>> stage(String petId,
          {required String filename, required List<int> bytes}) =>
      _stage(petId, filename: filename, bytes: bytes);

  /// Stores downloaded target bytes, never an upload acknowledgement. The
  /// caller owns a draft through its metadata/recovery commit.
  Future<void> cacheRemoteMedia(String petId, String source,
      {required List<int> bytes}) async {
    _checkSession();
    final content = Uint8List.fromList(bytes);
    final path = _canonicalPath(source);
    if (_draftUse == null ||
        !scope.isAccount ||
        path == null ||
        source != path ||
        path.split('/')[2] != scope.userId ||
        path.split('/')[3] != petId) {
      throw MediaAccessException(MediaAccessFailure.invalidSource);
    }
    await _transaction(() => _assertWritable(petId));
    final existing = await _lookup(path);
    if (existing != null) {
      if (existing.petId != petId ||
          existing.sizeBytes != content.length ||
          existing.inputSha256 != sha256.convert(content).toString()) {
        throw MediaAccessException(MediaAccessFailure.invalidSource);
      }
      await _verifiedBytes(existing);
      return;
    }
    await _stage(petId,
        filename: Uri.parse(path).pathSegments.last,
        bytes: content,
        cachedSource: path);
    await _lookup(path);
  }

  Future<Map<String, dynamic>> _stage(String petId,
      {required String filename,
      required List<int> bytes,
      String? cachedSource}) async {
    _checkSession();
    if (!RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(petId) ||
        filename.trim().isEmpty ||
        filename.length > 255 ||
        filename != p.basename(filename) ||
        filename.contains('\\') ||
        filename.contains(RegExp(r'[\x00-\x1f]')) ||
        bytes.isEmpty ||
        bytes.length > maxBytes) {
      throw const FormatException('媒体文件名或大小无效');
    }
    final suffix = p.extension(filename);
    final extension = suffix.isEmpty ? '' : suffix.substring(1).toLowerCase();
    final format = _formats[extension];
    if (format == null) throw const FormatException('不支持此媒体格式');
    final content = Uint8List.fromList(bytes);
    final producer = _draftUse;
    final id = uuidV4().replaceAll('-', '');
    final row = NativeMediaRowsCompanion.insert(
      id: id,
      namespace: scope.namespace,
      petId: petId,
      originalName: filename,
      extension: extension,
      mediaType: format.$1,
      mimeType: format.$2,
      sizeBytes: content.length,
      inputSha256: sha256.convert(content).toString(),
      uploadKey: sha256.convert(utf8.encode(uuidV4())).toString(),
      createdAt: DateTime.now().toUtc(),
      producerUseId: Value(producer?.id),
      cachedSource: Value(cachedSource),
    );
    return _withMediaUse(MediaUseKind.transfer, () async {
      await _transaction(() async {
        await _assertWritable(petId);
        if (producer != null) await _assertUse(producer);
      });
      final directory = await _files(create: true);
      final target = File(p.join(directory.path, '$id.$extension'));
      final temporary = File('${target.path}.part');
      var attemptedCommit = false;
      var wroteTemporary = false;
      var renamed = false;
      try {
        if (await target.exists() || await temporary.exists()) {
          throw StateError('媒体文件标识冲突，请重新选择');
        }
        wroteTemporary = true;
        await temporary.writeAsBytes(content, flush: true);
        _checkSession();
        await temporary.rename(target.path);
        renamed = true;
        _checkSession();
        attemptedCommit = true;
        final saved = await _transaction(() async {
          await _assertWritable(petId);
          if (producer != null) await _assertUse(producer);
          if (cachedSource != null) {
            final existing = await _lookup(cachedSource);
            if (existing != null) {
              if (existing.petId != petId ||
                  existing.sizeBytes != content.length ||
                  existing.inputSha256 != row.inputSha256.value) {
                throw MediaAccessException(MediaAccessFailure.invalidSource);
              }
              await _verifiedBytes(existing);
              return existing;
            }
          }
          await database.into(database.nativeMediaRows).insert(row);
          return (await _byId(id))!;
        });
        if (saved.id != id) await _removeOwnedFile(target);
        return _localResult(saved);
      } catch (_) {
        // A driver may report failure after COMMIT. Delete only on proven absence;
        // unreadable DBs retain bytes for later, reference-aware reconciliation.
        var remove = !attemptedCommit;
        if (attemptedCommit) {
          try {
            remove = await _byId(id) == null;
          } catch (_) {
            remove = false;
          }
        }
        if (remove) {
          if (wroteTemporary) await _removeOwnedFile(temporary);
          if (renamed) await _removeOwnedFile(target);
        }
        rethrow;
      }
    });
  }

  Future<NativeMediaRow?> _byId(String id) =>
      (database.select(database.nativeMediaRows)
            ..where((row) => row.id.equals(id)))
          .getSingleOrNull();

  Future<NativeMediaRow?> _lookup(String source) => _transaction(() async {
        NativeMediaRow? row;
        if (isManagedLocalMedia(source)) {
          final match = _reference.firstMatch(source);
          if (match == null) {
            throw MediaAccessException(MediaAccessFailure.invalidSource);
          }
          if (match[1] != scope.namespace) {
            throw MediaAccessException(MediaAccessFailure.forbidden);
          }
          row = await _byId(match[2]!);
          if (row == null) {
            throw MediaAccessException(MediaAccessFailure.notFound,
                statusCode: 404);
          }
          if (row.extension != match[3]) {
            throw MediaAccessException(MediaAccessFailure.invalidSource);
          }
        } else {
          final path = _canonicalPath(source);
          if (path == null) return null;
          row = await (database.select(database.nativeMediaRows)
                ..where((row) =>
                    row.remoteUrl.equals(path) | row.cachedSource.equals(path)))
              .getSingleOrNull();
          if (row == null) return null;
        }
        _validateRow(row);
        await _protectCurrentUse(row);
        return row;
      });

  void _validateRow(NativeMediaRow row) {
    if (row.namespace != scope.namespace) {
      throw MediaAccessException(MediaAccessFailure.forbidden);
    }
    final format = _formats[row.extension];
    if (!_id.hasMatch(row.id) ||
        format == null ||
        row.mediaType != format.$1 ||
        row.mimeType != format.$2 ||
        row.sizeBytes <= 0 ||
        row.sizeBytes > maxBytes ||
        !_hex.hasMatch(row.inputSha256) ||
        !_hex.hasMatch(row.uploadKey) ||
        ((row.remoteUrl == null) != (row.receiptJson == null))) {
      throw MediaAccessException(MediaAccessFailure.invalidSource);
    }
    if (row.cachedSource != null) {
      final path = _canonicalPath(row.cachedSource!);
      if (!scope.isAccount ||
          path == null ||
          path != row.cachedSource ||
          path.split('/')[2] != scope.userId ||
          path.split('/')[3] != row.petId ||
          row.remoteUrl != null ||
          row.receiptJson != null) {
        throw MediaAccessException(MediaAccessFailure.invalidSource);
      }
    }
    if (row.receiptJson != null) _receipt(row);
  }

  Map<String, dynamic> _receipt(NativeMediaRow row) {
    final receipt = ApiPhotoRepository.validateUploadResult(
        jsonDecode(row.receiptJson!), row.petId, row.inputSha256);
    if (receipt['url'] != row.remoteUrl ||
        (receipt['storage_key'] as String).split('/').first != scope.userId) {
      throw MediaAccessException(MediaAccessFailure.forbidden);
    }
    return receipt;
  }

  Map<String, dynamic> _localResult(NativeMediaRow row) => {
        'name': row.originalName,
        'url': 'local-media://${scope.namespace}/${row.id}.${row.extension}',
        'type': row.mediaType,
        'mime_type': row.mimeType,
        'size_bytes': row.sizeBytes,
        'storage_key': null,
      };

  /// Reuses the persisted task key across process/repository recreation.
  /// Callers must separately commit the canonical URL into business/outbox rows.
  Future<Map<String, dynamic>> upload(
          String source, ApiPhotoRepository remote) =>
      _withMediaUse(MediaUseKind.transfer, () => _upload(source, remote));

  Future<Map<String, dynamic>> _upload(
      String source, ApiPhotoRepository remote) async {
    _checkSession();
    if (!scope.isAccount) {
      throw MediaAccessException(MediaAccessFailure.unauthenticated);
    }
    if (normalizeAccountBackend(remote.backendUrl) != scope.backendUrl) {
      throw MediaAccessException(MediaAccessFailure.forbidden);
    }
    if (!isManagedLocalMedia(source)) {
      throw MediaAccessException(MediaAccessFailure.invalidSource);
    }
    final row = (await _lookup(source))!;
    if (row.cachedSource != null) {
      throw const FormatException('下载缓存不是待上传附件，请重新选择文件');
    }
    await _transaction(() => _assertWritable(row.petId));
    final content = await _verifiedBytes(row);
    // Revalidate the keyed session even with a local receipt: server cleanup or
    // a remote pet deletion must not become a stale successful upload result.
    final receipt = await remote.uploadInChunks(row.petId,
        filename: row.originalName,
        bytes: content,
        uploadKey: row.uploadKey,
        beforeSend: () => _transaction(() => _assertWritable(row.petId)));
    _checkSession();
    ApiPhotoRepository.validateUploadResult(
        receipt, row.petId, row.inputSha256);
    if ((receipt['storage_key'] as String).split('/').first != scope.userId) {
      throw MediaAccessException(MediaAccessFailure.forbidden);
    }
    final saved = await _transaction(() async {
      // A pet may be deleted while HTTP is in flight. Retain the immutable
      // receipt for recovery, but do not publish success for a stale session.
      final current = await _byId(row.id);
      if (current == null ||
          current.namespace != scope.namespace ||
          current.petId != row.petId ||
          current.originalName != row.originalName ||
          current.extension != row.extension ||
          current.mediaType != row.mediaType ||
          current.mimeType != row.mimeType ||
          current.sizeBytes != row.sizeBytes ||
          current.uploadKey != row.uploadKey ||
          current.producerUseId != row.producerUseId ||
          current.inputSha256 != row.inputSha256) {
        throw MediaAccessException(MediaAccessFailure.invalidSource);
      }
      if (current.receiptJson != null) {
        final saved = _receipt(current);
        if (!mapEquals(saved, receipt)) {
          throw MediaAccessException(MediaAccessFailure.invalidSource);
        }
        return saved;
      }
      await (database.update(database.nativeMediaRows)
            ..where((item) => item.id.equals(row.id)))
          .write(NativeMediaRowsCompanion(
              receiptJson: Value(jsonEncode(receipt)),
              remoteUrl: Value(receipt['url'] as String)));
      return Map<String, dynamic>.of(receipt);
    });
    await _transaction(() => _assertWritable(row.petId));
    return saved;
  }

  Future<String?> readLocalUrl(String source) async {
    final row = await _lookup(source);
    if (row == null) return null;
    if (row.producerUseId != null &&
        _currentUse?.kind != MediaUseKind.playback) {
      throw StateError('请在播放器使用保护中读取本机媒体地址');
    }
    await _verifiedBytes(row);
    final file = await _file(row);
    _checkSession();
    return file.uri.toString();
  }

  Future<Uint8List?> readLocalBytes(String source) =>
      _withMediaUse(MediaUseKind.read, () async {
        final row = await _lookup(source);
        return row == null ? null : _verifiedBytes(row);
      });

  /// Counts actual input file lengths. Unindexed files are protected, not orphans:
  /// staging may have written bytes before committing its index or business row.
  Future<LocalStorageStats> measureStorage() async {
    final (rows, structuredBytes) = await _transaction(() async {
      final rows = await database.select(database.nativeMediaRows).get();
      for (final row in rows) {
        _validateRow(row);
      }
      var bytes = 0;
      for (final table in database.allTables) {
        final values = await database
            .customSelect('SELECT * FROM "${table.actualTableName}"')
            .get();
        for (final value in values) {
          bytes += utf8.encode(jsonEncode(value.data)).length;
        }
      }
      return (rows, bytes);
    });
    final directory = await _files(create: false);
    final indexed = {
      for (final row in rows) '${row.id}.${row.extension}': row,
    };
    final found = <String>{};
    final petBytes = <String, int>{};
    var indexedBytes = 0;
    var unindexedBytes = 0;
    var pendingBytes = 0;
    var fileCount = 0;
    var unindexedCount = 0;
    var unsafeCount = 0;
    var changedCount = 0;
    if (await directory.exists()) {
      await for (final entity in directory.list(followLinks: false)) {
        _checkSession();
        if (entity is! File ||
            await FileSystemEntity.type(entity.path, followLinks: false) !=
                FileSystemEntityType.file ||
            p.normalize(await entity.resolveSymbolicLinks()) !=
                p.normalize(entity.path)) {
          unsafeCount++;
          continue;
        }
        final stat = await entity.stat();
        if (stat.type != FileSystemEntityType.file ||
            await FileSystemEntity.type(entity.path, followLinks: false) !=
                FileSystemEntityType.file ||
            p.normalize(await entity.resolveSymbolicLinks()) !=
                p.normalize(entity.path)) {
          unsafeCount++;
          continue;
        }
        _checkSession();
        fileCount++;
        final name = p.basename(entity.path);
        final row = indexed[name];
        if (row == null) {
          unindexedCount++;
          unindexedBytes += stat.size;
        } else {
          found.add(name);
          indexedBytes += stat.size;
          if (stat.size != row.sizeBytes) changedCount++;
          if (row.receiptJson == null && row.cachedSource == null) {
            pendingBytes += stat.size;
          }
          petBytes.update(row.petId, (value) => value + stat.size,
              ifAbsent: () => stat.size);
        }
      }
    }
    _checkSession();
    return LocalStorageStats(
      namespace: scope.namespace,
      structuredBytes: structuredBytes,
      indexedMediaBytes: indexedBytes,
      unindexedMediaBytes: unindexedBytes,
      pendingMediaBytes: pendingBytes,
      fileCount: fileCount,
      unindexedFileCount: unindexedCount,
      missingFileCount: rows.length - found.length,
      unsafeEntryCount: unsafeCount,
      changedFileCount: changedCount,
      petMediaBytes: Map.unmodifiable(petBytes),
      measuredAt: DateTime.now().toUtc(),
    );
  }

  Future<Uint8List> _verifiedBytes(NativeMediaRow row, {File? at}) async {
    final file = at ?? await _file(row);
    if (await FileSystemEntity.type(file.path, followLinks: false) !=
        FileSystemEntityType.file) {
      throw MediaAccessException(MediaAccessFailure.notFound, statusCode: 404);
    }
    if (p.normalize(await file.resolveSymbolicLinks()) !=
        p.normalize(file.path)) {
      throw MediaAccessException(MediaAccessFailure.invalidSource);
    }
    _checkSession();
    final handle = await file.open(mode: FileMode.read);
    try {
      if (await handle.length() != row.sizeBytes) {
        throw MediaAccessException(MediaAccessFailure.invalidSource);
      }
      final bytes = await handle.read(row.sizeBytes + 1);
      _checkSession();
      if (bytes.length != row.sizeBytes ||
          sha256.convert(bytes).toString() != row.inputSha256) {
        throw MediaAccessException(MediaAccessFailure.invalidSource);
      }
      return bytes;
    } finally {
      await handle.close();
      _checkSession();
    }
  }

  Future<File> _file(NativeMediaRow row) async {
    _validateRow(row);
    return File(p.join(
        (await _files(create: false)).path, '${row.id}.${row.extension}'));
  }

  Future<Directory> _files({required bool create}) async {
    _checkSession();
    final base = _directory ?? await getApplicationDocumentsDirectory();
    var directory = Directory(await base.resolveSymbolicLinks());
    for (final component in ['haypet_media', scope.namespace]) {
      directory = Directory(p.join(directory.path, component));
      final kind =
          await FileSystemEntity.type(directory.path, followLinks: false);
      if (kind == FileSystemEntityType.notFound) {
        if (create) await directory.create();
      } else if (kind != FileSystemEntityType.directory) {
        throw MediaAccessException(MediaAccessFailure.invalidSource);
      }
      _checkSession();
    }
    return directory;
  }

  String? _canonicalPath(String source) {
    final uri = Uri.tryParse(source);
    if (uri == null) return null;
    if (uri.hasScheme || uri.hasAuthority) {
      final backend = Uri.parse(scope.backendUrl);
      if (uri.scheme != backend.scheme ||
          uri.host != backend.host ||
          uri.port != backend.port ||
          uri.userInfo.isNotEmpty) {
        return null;
      }
    }
    if (source != source.trim() ||
        uri.hasQuery ||
        uri.hasFragment ||
        source.contains('%') ||
        source.contains('\\') ||
        !RegExp(r'^/uploads/[A-Za-z0-9_-]+/[A-Za-z0-9_-]+/[A-Za-z0-9_.-]+$')
            .hasMatch(uri.path) ||
        source.contains(RegExp(r'(^|/)\.{1,2}(/|$)'))) {
      return null;
    }
    return uri.path;
  }

  static Future<void> _removeOwnedFile(File file) async {
    try {
      if (await FileSystemEntity.type(file.path, followLinks: false) ==
          FileSystemEntityType.file) {
        await file.delete();
      }
    } catch (_) {
      /* Retain leftovers rather than hiding the original failure. */
    }
  }
}

const _formats = <String, (String, String)>{
  'jpg': ('image', 'image/jpeg'),
  'jpeg': ('image', 'image/jpeg'),
  'png': ('image', 'image/png'),
  'webp': ('image', 'image/webp'),
  'gif': ('image', 'image/gif'),
  'svg': ('image', 'image/svg+xml'),
  'heic': ('image', 'image/heic'),
  'mp4': ('video', 'video/mp4'),
  'm4v': ('video', 'video/x-m4v'),
  'mov': ('video', 'video/quicktime'),
  'webm': ('video', 'video/webm'),
  'avi': ('video', 'video/x-msvideo'),
  'mkv': ('video', 'video/x-matroska'),
  'mp3': ('audio', 'audio/mpeg'),
  'm4a': ('audio', 'audio/mp4'),
  'aac': ('audio', 'audio/aac'),
  'wav': ('audio', 'audio/wav'),
  'ogg': ('audio', 'audio/ogg'),
  'flac': ('audio', 'audio/flac'),
};
