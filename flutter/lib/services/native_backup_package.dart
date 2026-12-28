import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import '../database/app_database.dart';
import '../utils/backup_export_package.dart';
import 'account_storage_scope.dart';
import 'cloud_backup_service.dart';
import 'native_backup_snapshot.dart';
import 'native_media_store.dart';

class PortableNativeBackup {
  PortableNativeBackup._(this.snapshot, this.media, this._sourceIds);
  static const schema = 'haypet.backup.package.v2';
  final NativeBackupSnapshot snapshot;
  final List<NativeBackupMedia> media;
  final Map<String, String> _sourceIds;

  static Future<HayPetBackupPackage> capture(
      AppDatabase db, AccountStorageScope scope, NativeMediaStore store,
      {required bool Function() isCurrent}) async {
    final snapshot =
        await NativeBackupSnapshot.capture(db, scope, isCurrent: isCurrent);
    final owners = snapshot.mediaOwners();
    final rows = await db.select(db.nativeMediaRows).get();
    final byId = {for (final row in rows) row.id: row};
    final attachments = <Map<String, dynamic>>[];
    var rawBytes = 0;
    for (final entry in owners.entries) {
      if (!isCurrent() ||
          !entry.key.startsWith('local-media://${scope.namespace}/')) {
        throw StateError('附件空间已变化');
      }
      final id = Uri.parse(entry.key).pathSegments.single.split('.').first;
      final row = byId[id];
      if (row == null ||
          row.namespace != scope.namespace ||
          row.petId != entry.value) {
        throw const FormatException('备份附件缺失或归属错误');
      }
      final bytes = await store.readLocalBytes(entry.key);
      if (bytes == null ||
          bytes.length != row.sizeBytes ||
          sha256.convert(bytes).toString() != row.inputSha256) {
        throw const FormatException('备份附件校验失败');
      }
      rawBytes += bytes.length;
      if (rawBytes > CloudBackupService.maxBackupBytes * 3 ~/ 4) {
        throw const FormatException('备份附件超过当前安全大小上限');
      }
      attachments.add({
        'source': entry.key,
        'id': id,
        'petId': entry.value,
        'originalName': row.originalName,
        'extension': row.extension,
        'size': bytes.length,
        'sha256': row.inputSha256,
        'base64': base64Encode(bytes)
      });
    }
    if (!isCurrent()) throw StateError('数据空间已变化');
    final bytes = Uint8List.fromList(utf8.encode(jsonEncode({
      'schema': schema,
      'createdAt': DateTime.now().toUtc().toIso8601String(),
      'snapshot': snapshot.toJson(),
      'media': attachments,
    })));
    if (bytes.length > CloudBackupService.maxBackupBytes) {
      throw const FormatException('备份超过当前安全大小上限');
    }
    final stamp = DateTime.now().toUtc().microsecondsSinceEpoch;
    return HayPetBackupPackage(
        fileName: 'haypet-backup-$stamp.json',
        bytes: bytes,
        mimeType: 'application/json',
        recordCount: snapshot.weights.length +
            snapshot.expenses.length +
            snapshot.events.length,
        attachmentCount: attachments.length);
  }

  /// Whole package is bounded by transport; rejects wrong schema and every
  /// missing, extra, cross-owner, duplicate or corrupted attachment before writes.
  factory PortableNativeBackup.parse(Uint8List bytes) {
    if (bytes.isEmpty || bytes.length > CloudBackupService.maxBackupBytes) {
      throw const FormatException('备份大小无效');
    }
    final doc = jsonDecode(utf8.decode(bytes));
    if (doc is! Map<String, dynamic> || doc['schema'] != schema) {
      throw const FormatException('此文件不是完整的 HeyPet v2 备份');
    }
    final snapshot = NativeBackupSnapshot.fromJson(
        Map<String, dynamic>.from(doc['snapshot'] as Map));
    final owners = snapshot.mediaOwners();
    final list = doc['media'];
    if (list is! List || list.length != owners.length || list.length > 4096) {
      throw const FormatException('备份附件清单不完整');
    }
    final media = <NativeBackupMedia>[];
    final sourceIds = <String, String>{};
    final ids = <String>{};
    for (final value in list) {
      final item = Map<String, dynamic>.from(value as Map);
      final source = item['source'] as String,
          id = item['id'] as String,
          petId = item['petId'] as String,
          ext = item['extension'] as String;
      final size = item['size'] as int, sha = item['sha256'] as String;
      final encoded = item['base64'] as String;
      if (!RegExp(r'^[a-f0-9]{32}$').hasMatch(id) ||
          !RegExp(r'^[a-z0-9]{1,8}$').hasMatch(ext) ||
          !source.endsWith('/$id.$ext') ||
          owners[source] != petId ||
          sourceIds.containsKey(source) ||
          !ids.add(id) ||
          size <= 0 ||
          size > NativeMediaStore.maxBytes ||
          encoded.length != ((size + 2) ~/ 3) * 4) {
        throw const FormatException('备份附件身份或大小无效');
      }
      final content = base64Decode(encoded);
      if (content.length != size || sha256.convert(content).toString() != sha) {
        throw const FormatException('备份附件校验失败');
      }
      final m = NativeBackupMedia(
          id: id,
          petId: petId,
          originalName: item['originalName'] as String,
          extension: ext,
          bytes: content,
          sha: sha);
      media.add(m);
      sourceIds[source] = id;
    }
    return PortableNativeBackup._(
        snapshot, List.unmodifiable(media), Map.unmodifiable(sourceIds));
  }

  Future<NativeBackupMergeResult> restore(
      AppDatabase db, AccountStorageScope scope, NativeMediaStore store,
      {required bool Function() isCurrent}) async {
    if (scope.kind != 'visitor' || !isCurrent()) throw StateError('仅恢复到本机访客空间');
    final byId = {for (final item in media) item.id: item};
    final rewritten = snapshot.rewriteMedia({
      for (final entry in _sourceIds.entries)
        entry.key: byId[entry.value]!.reference(scope),
    });
    return store.restoreBackupMedia(
        media,
        (verified) => rewritten.mergeStructured(db, scope,
            isCurrent: isCurrent, verifiedMedia: verified));
  }
}
