part of 'native_media_store.dart';

class NativeBackupMedia {
  const NativeBackupMedia(
      {required this.id,
      required this.petId,
      required this.originalName,
      required this.extension,
      required this.bytes,
      required this.sha});
  final String id, petId, originalName, extension, sha;
  final Uint8List bytes;
  String reference(AccountStorageScope scope) =>
      'local-media://${scope.namespace}/$id.$extension';
}

/// Only the backup adapter can restore a portable immutable local-media ID.
/// Never import cloud receipts, upload keys, deletion state or account namespaces.
extension NativeMediaBackup on NativeMediaStore {
  Future<T> restoreBackupMedia<T>(List<NativeBackupMedia> media,
      Future<T> Function(Set<String> verifiedReferences) mergeBusiness) async {
    _checkSession();
    if (scope.kind != 'visitor') throw StateError('仅允许恢复本地访客附件');
    final created = <String, File>{};
    final pending = <NativeBackupMedia>[];
    final ids = <String>{};
    try {
      await _transaction(() async {});
      for (final item in media) {
        _checkSession();
        if (!ids.add(item.id) ||
            !NativeMediaStore._id.hasMatch(item.id) ||
            !RegExp(r'^[A-Za-z0-9_-]{1,128}$').hasMatch(item.petId) ||
            !_formats.containsKey(item.extension) ||
            item.originalName.trim().isEmpty ||
            item.originalName.length > 255 ||
            item.originalName != p.basename(item.originalName) ||
            item.originalName.contains('\\') ||
            item.originalName.contains(RegExp(r'[\x00-\x1f]')) ||
            p.extension(item.originalName).toLowerCase() !=
                '.${item.extension}' ||
            item.bytes.isEmpty ||
            item.bytes.length > NativeMediaStore.maxBytes ||
            sha256.convert(item.bytes).toString() != item.sha) {
          throw const FormatException('附件标识、名称或校验和无效');
        }
        final existing = await _byId(item.id);
        if (existing != null) {
          _validateRow(existing);
          if (existing.petId != item.petId ||
              existing.extension != item.extension ||
              existing.inputSha256 != item.sha ||
              existing.sizeBytes != item.bytes.length) {
            throw const FormatException('本机附件标识冲突');
          }
          await _verifiedBytes(existing);
          continue;
        }
        final directory = await _files(create: true);
        final target =
            File(p.join(directory.path, '${item.id}.${item.extension}'));
        // Exclusive create: never overwrite an unindexed file or symlink.
        await target.create(exclusive: true);
        created[item.id] = target;
        await target.writeAsBytes(item.bytes, flush: true);
        if (sha256.convert(await target.readAsBytes()).toString() != item.sha) {
          throw const FormatException('写入附件校验失败');
        }
        pending.add(item);
      }
      return await _transaction(() async {
        final result = await mergeBusiness(
            {for (final item in media) item.reference(scope)});
        for (final item in pending) {
          await _assertWritable(item.petId);
          final format = _formats[item.extension]!;
          await database.into(database.nativeMediaRows).insert(
              NativeMediaRowsCompanion.insert(
                  id: item.id,
                  namespace: scope.namespace,
                  petId: item.petId,
                  originalName: item.originalName,
                  extension: item.extension,
                  mediaType: format.$1,
                  mimeType: format.$2,
                  sizeBytes: item.bytes.length,
                  inputSha256: item.sha,
                  uploadKey: sha256.convert(utf8.encode(uuidV4())).toString(),
                  createdAt: DateTime.now().toUtc()));
          await _verifiedBytes((await _byId(item.id))!);
        }
        return result;
      });
    } catch (_) {
      // A failed outer transaction rolls back business rows and indices. Retain
      // bytes if index absence cannot be proven (or a commit already happened).
      for (final entry in created.entries) {
        try {
          if (await _byId(entry.key) == null) {
            await NativeMediaStore._removeOwnedFile(entry.value);
          }
        } catch (_) {/* retain on ambiguous database/file state */}
      }
      rethrow;
    }
  }
}
