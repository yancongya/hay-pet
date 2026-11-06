part of 'native_media_store.dart';

final _mediaUseZone = Object();
const _mediaSerializer =
    ValueSerializer.defaults(serializeDateTimeValuesAsString: true);

class _NativeMediaUse {
  const _NativeMediaUse(this.database, this.namespace, this.id, this.kind);
  final AppDatabase database;
  final String namespace;
  final String id;
  final MediaUseKind kind;
}

extension NativeMediaLifecycle on NativeMediaStore {
  _NativeMediaUse? get _currentUse {
    final use = Zone.current[_mediaUseZone] as _NativeMediaUse?;
    if (use != null &&
        (!identical(use.database, database) ||
            use.namespace != scope.namespace)) {
      throw MediaAccessException(MediaAccessFailure.forbidden);
    }
    return use;
  }

  _NativeMediaUse? get _draftUse =>
      _currentUse?.kind == MediaUseKind.draft ? _currentUse : null;

  Future<NativeMediaUseRow?> _useById(String id) =>
      (database.select(database.nativeMediaUseRows)
            ..where((row) => row.id.equals(id)))
          .getSingleOrNull();

  bool _validUse(NativeMediaUseRow row) =>
      row.namespace == scope.namespace &&
      NativeMediaStore._id.hasMatch(row.id) &&
      MediaUseKind.values.any((kind) => kind.name == row.kind);

  Future<void> _assertUse(_NativeMediaUse use) async {
    final row = await _useById(use.id);
    if (!identical(use.database, database) ||
        use.namespace != scope.namespace ||
        row == null ||
        !_validUse(row) ||
        row.closed ||
        row.kind != use.kind.name) {
      throw StateError('媒体使用保护已失效，请重新选择附件');
    }
  }

  Future<NativeMediaRetirementRow?> _retirement(String id) =>
      (database.select(database.nativeMediaRetirementRows)
            ..where((row) => row.mediaId.equals(id)))
          .getSingleOrNull();

  Future<void> _protectCurrentUse(NativeMediaRow row) async {
    if (await _retirement(row.id) != null) {
      throw StateError('媒体正在回收或已被清理，请刷新后重试');
    }
    final use = _currentUse;
    if (use == null) return;
    await _assertUse(use);
    await database.into(database.nativeMediaUseReferences).insert(
        NativeMediaUseReferencesCompanion.insert(
            useId: use.id, mediaId: row.id),
        mode: InsertMode.insertOrIgnore);
  }

  /// Claims are per input, so a crashed reader cannot block unrelated cleanup.
  Future<MediaUse> beginUse(MediaUseKind kind,
      {Iterable<String> sources = const []}) async {
    final captured = List<String>.of(sources);
    await recoverRetirements();
    final use = _NativeMediaUse(
        database, scope.namespace, uuidV4().replaceAll('-', ''), kind);
    await _transaction(() => database.into(database.nativeMediaUseRows).insert(
        NativeMediaUseRowsCompanion.insert(
            id: use.id,
            namespace: scope.namespace,
            kind: kind.name,
            createdAt: DateTime.now().toUtc())));
    final handle = MediaUse(
      zoneValues: {_mediaUseZone: use},
      beforeRun: () => _transaction(() => _assertUse(use)),
      release: () => _releaseUse(use),
    );
    try {
      await handle.run(() async {
        for (final source in captured) {
          await _lookup(source);
        }
      });
      _checkSession();
      return handle;
    } catch (_) {
      await handle.close();
      rethrow;
    }
  }

  Future<T> _withMediaUse<T>(
      MediaUseKind kind, Future<T> Function() action) async {
    final use = await beginUse(kind);
    try {
      return await use.run(action);
    } finally {
      await use.close();
    }
  }

  Future<void> _releaseUse(_NativeMediaUse use) =>
      database.transaction(() async {
        // This only closes the exact old-account claim. It is deliberately allowed
        // after session invalidation, but never opens another database on failure.
        await _bindNamespace();
        final row = await _useById(use.id);
        if (row == null) return;
        if (!_validUse(row) || use.namespace != scope.namespace) {
          throw MediaAccessException(MediaAccessFailure.forbidden);
        }
        await (database.delete(database.nativeMediaUseReferences)
              ..where((row) => row.useId.equals(use.id)))
            .go();
        final owned = await (database.select(database.nativeMediaRows)
              ..where((row) => row.producerUseId.equals(use.id))
              ..limit(1))
            .get();
        if (owned.isEmpty) {
          await (database.delete(database.nativeMediaUseRows)
                ..where((row) => row.id.equals(use.id)))
              .go();
        } else {
          await (database.update(database.nativeMediaUseRows)
                ..where((row) => row.id.equals(use.id)))
              .write(const NativeMediaUseRowsCompanion(closed: Value(true)));
        }
      });

  Future<bool> _hasClosedProducerAndNoReaders(NativeMediaRow row) async {
    final producerId = row.producerUseId;
    if (producerId == null) return false;
    final producer = await _useById(producerId);
    if (producer == null ||
        !_validUse(producer) ||
        producer.kind != MediaUseKind.draft.name ||
        !producer.closed) {
      return false;
    }
    final references = await (database.select(database.nativeMediaUseReferences)
          ..where((ref) => ref.mediaId.equals(row.id)))
        .get();
    for (final ref in references) {
      final use = await _useById(ref.useId);
      if (use == null || !_validUse(use) || !use.closed) return false;
    }
    return true;
  }

  String _rowSnapshot(NativeMediaRow row) =>
      jsonEncode(row.toJson(serializer: _mediaSerializer));

  bool _matchesSnapshot(NativeMediaRow row, String encoded) {
    final snapshot = (jsonDecode(encoded) as Map).cast<String, dynamic>();
    // v17 journals predate this nullable column. All other fields, including
    // unexpected keys, must still match before a file can be recovered/deleted.
    snapshot.putIfAbsent('cachedSource', () => null);
    return mapEquals(row.toJson(serializer: _mediaSerializer), snapshot);
  }

  String _fingerprint(NativeMediaRow row) =>
      sha256.convert(utf8.encode(_rowSnapshot(row))).toString();

  Future<File> _quarantine(NativeMediaRow row) async => File(p.join(
      (await _files(create: false)).path,
      '.retiring-${row.id}.${row.extension}'));

  Future<bool> _plainFileExists(File file) async {
    final kind = await FileSystemEntity.type(file.path, followLinks: false);
    if (kind == FileSystemEntityType.notFound) return false;
    if (kind != FileSystemEntityType.file ||
        p.normalize(await file.resolveSymbolicLinks()) !=
            p.normalize(file.path)) {
      throw StateError('媒体文件路径已变化，已停止回收');
    }
    return true;
  }

  Future<void> _finishRetirement(NativeMediaRow row) async {
    await (database.delete(database.nativeMediaUseReferences)
          ..where((ref) => ref.mediaId.equals(row.id)))
        .go();
    await (database.delete(database.nativeMediaRows)
          ..where((item) => item.id.equals(row.id)))
        .go();
    // The small tombstone rejects stale forms/imports using a retired local ID.
    await (database.update(database.nativeMediaRetirementRows)
          ..where((item) => item.mediaId.equals(row.id)))
        .write(const NativeMediaRetirementRowsCompanion(
            phase: Value('done'), snapshotJson: Value('{}')));
    final producer = row.producerUseId;
    if (producer != null &&
        (await (database.select(database.nativeMediaRows)
                  ..where((item) => item.producerUseId.equals(producer))
                  ..limit(1))
                .get())
            .isEmpty) {
      await (database.delete(database.nativeMediaUseRows)
            ..where((use) => use.id.equals(producer) & use.closed.equals(true)))
          .go();
    }
  }

  /// Replays only a previously authorized journal, never guesses orphan files.
  /// Filesystem steps hold the database writer transaction, including across
  /// other connections/isolates. No network requests occur under this lock.
  Future<void> recoverRetirements() => _transaction(() async {
        final jobs = await (database.select(database.nativeMediaRetirementRows)
              ..where((row) => row.phase.equals('done').not())
              ..limit(501))
            .get();
        if (jobs.length > 500) throw StateError('待恢复媒体过多，已保留文件');
        for (final job in jobs) {
          if (job.namespace != scope.namespace ||
              !const {'prepared', 'committed'}.contains(job.phase)) {
            throw StateError('媒体回收记录异常，已保留文件');
          }
          final row = NativeMediaRow.fromJson(
              (jsonDecode(job.snapshotJson) as Map).cast<String, dynamic>(),
              serializer: _mediaSerializer);
          _validateRow(row);
          final current = await _byId(job.mediaId);
          if (row.id != job.mediaId ||
              current == null ||
              !_matchesSnapshot(current, job.snapshotJson)) {
            throw StateError('媒体索引与恢复记录不一致，已停止回收');
          }
          final original = await _file(row);
          final quarantine = await _quarantine(row);
          final hasOriginal = await _plainFileExists(original);
          final hasQuarantine = await _plainFileExists(quarantine);
          if (hasOriginal && hasQuarantine) {
            throw StateError('媒体存在重复恢复文件，已全部保留');
          }
          if (job.phase == 'prepared' || hasOriginal) {
            if (!hasOriginal && !hasQuarantine) {
              throw StateError('待恢复的媒体文件缺失，已保留恢复记录');
            }
            await _verifiedBytes(row, at: hasOriginal ? original : quarantine);
            _checkSession();
            if (!hasOriginal) await quarantine.rename(original.path);
            await (database.delete(database.nativeMediaRetirementRows)
                  ..where((item) => item.mediaId.equals(row.id)))
                .go();
            continue;
          }
          if (hasQuarantine) {
            final references =
                await readNativeMediaReferences(database, scope: scope);
            final safe = references.complete &&
                !references.mediaIds.contains(row.id) &&
                await _hasClosedProducerAndNoReaders(row);
            await _verifiedBytes(row, at: quarantine);
            _checkSession();
            if (!safe) {
              await quarantine.rename(original.path);
              await (database.delete(database.nativeMediaRetirementRows)
                    ..where((item) => item.mediaId.equals(row.id)))
                  .go();
              continue;
            }
            await quarantine.delete();
          }
          // A crash after unlink but before COMMIT leaves this same journal. The
          // durable tombstone must complete even though the bytes are already gone.
          await _finishRetirement(row);
        }
      });

  Future<OrphanMediaScanResult> scanForCleanup() async {
    await recoverRetirements();
    return _transaction(() async {
      final references =
          await readNativeMediaReferences(database, scope: scope);
      if (!references.complete) {
        return const OrphanMediaScanResult(
            available: false,
            files: [],
            reason: '本机媒体引用核对未完成，已保留全部文件，请先检查同步队列和恢复数据');
      }
      if (await NativePetDeletionStore(database).hasPending()) {
        return const OrphanMediaScanResult(
            available: false, files: [], reason: '仍有宠物删除恢复数据，暂不能清理快照中的媒体');
      }
      final files = <OrphanMediaFile>[];
      var protected = 0;
      for (final row in await database.select(database.nativeMediaRows).get()) {
        _validateRow(row);
        if (references.mediaIds.contains(row.id) ||
            !await _hasClosedProducerAndNoReaders(row)) {
          protected++;
          continue;
        }
        // Never offer altered or missing inputs based on metadata sizes alone.
        try {
          await _verifiedBytes(row);
        } catch (_) {
          _checkSession();
          protected++;
          continue;
        }
        files.add(OrphanMediaFile(
            path: (await _file(row)).path,
            sizeBytes: row.sizeBytes,
            mediaId: row.id,
            namespace: scope.namespace,
            fingerprint: _fingerprint(row)));
      }
      return OrphanMediaScanResult(
          available: true,
          files: List.unmodifiable(files),
          protectedCount: protected,
          reason: protected == 0 ? null : '$protected 项媒体仍被引用、使用中或缺少结束证明，已保留');
    });
  }

  Future<NativeMediaRow> _candidate(OrphanMediaFile file) async {
    if (file.namespace != scope.namespace ||
        file.mediaId == null ||
        file.fingerprint == null) {
      throw StateError('清理凭证无效，请重新扫描');
    }
    final row = await _byId(file.mediaId!);
    if (row == null ||
        _fingerprint(row) != file.fingerprint ||
        row.sizeBytes != file.sizeBytes ||
        (await _file(row)).path != file.path ||
        await _retirement(row.id) != null ||
        !await _hasClosedProducerAndNoReaders(row)) {
      throw StateError('媒体状态已变化，请重新扫描后清理');
    }
    _validateRow(row);
    return row;
  }

  Future<int> collectMedia(List<OrphanMediaFile> selection) async {
    final files = List<OrphanMediaFile>.of(selection);
    if (files.isEmpty ||
        files.length > 500 ||
        files.map((file) => file.mediaId).toSet().length != files.length) {
      throw StateError('请选择有效的媒体清理项目');
    }
    await recoverRetirements();
    await _transaction(() async {
      final references =
          await readNativeMediaReferences(database, scope: scope);
      if (!references.complete ||
          await NativePetDeletionStore(database).hasPending()) {
        throw StateError('媒体引用或恢复数据已变化，请重新扫描');
      }
      for (final file in files) {
        final row = await _candidate(file);
        if (references.mediaIds.contains(row.id)) {
          throw StateError('媒体仍被记录引用，已停止清理');
        }
        await _verifiedBytes(row);
      }
    });
    var deleted = 0;
    try {
      for (final file in files) {
        await _transaction(() async {
          final row = await _candidate(file);
          final references =
              await readNativeMediaReferences(database, scope: scope);
          if (!references.complete || references.mediaIds.contains(row.id)) {
            throw StateError('媒体引用已变化');
          }
          await database.into(database.nativeMediaRetirementRows).insert(
              NativeMediaRetirementRowsCompanion.insert(
                  mediaId: row.id,
                  namespace: scope.namespace,
                  snapshotJson: _rowSnapshot(row),
                  phase: 'prepared'));
        });
        await _transaction(() async {
          final job = await _retirement(file.mediaId!);
          final row = await _byId(file.mediaId!);
          if (job == null ||
              job.phase != 'prepared' ||
              row == null ||
              !_matchesSnapshot(row, job.snapshotJson) ||
              !await _hasClosedProducerAndNoReaders(row)) {
            throw StateError('媒体回收状态已变化');
          }
          final references =
              await readNativeMediaReferences(database, scope: scope);
          if (!references.complete || references.mediaIds.contains(row.id)) {
            throw StateError('媒体引用已变化');
          }
          final original = await _file(row);
          final quarantine = await _quarantine(row);
          if (await _plainFileExists(quarantine)) throw StateError('恢复文件已存在');
          await _verifiedBytes(row);
          _checkSession();
          await original.rename(quarantine.path);
          await (database.update(database.nativeMediaRetirementRows)
                ..where((item) => item.mediaId.equals(row.id)))
              .write(const NativeMediaRetirementRowsCompanion(
                  phase: Value('committed')));
        });
        await recoverRetirements();
        final done = await _transaction(() => _retirement(file.mediaId!));
        if (done?.phase != 'done') throw StateError('媒体已恢复保留');
        deleted++;
      }
    } catch (_) {
      throw StateError('清理中断，已确认完成 $deleted 项；请重新扫描核对其余结果');
    }
    return deleted;
  }

  Future<void> assertReferencesCanBeSaved(PendingSyncChange change) async {
    for (final source in pendingMediaReferences(change)) {
      final match = NativeMediaStore._reference.firstMatch(source);
      if (match != null &&
          match[1] == scope.namespace &&
          await _retirement(match[2]!) != null) {
        throw StateError('附件正在回收或已被清理，请重新选择附件');
      }
    }
  }
}
