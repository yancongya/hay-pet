import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';

import '../api/client.dart';
import '../database/app_database.dart';
import '../models/event_record.dart';
import '../models/expense_record.dart';
import '../models/pet.dart';
import '../models/photo.dart';
import '../models/sync_change.dart';
import '../models/weight_record.dart';
import '../repositories/api_photo_repository.dart';
import '../repositories/drift_event_repository.dart';
import '../repositories/drift_expense_repository.dart';
import '../repositories/drift_pet_repository.dart';
import '../repositories/drift_photo_repository.dart';
import '../repositories/drift_weight_repository.dart';
import '../repositories/photo_repository.dart';
import '../repositories/record_sync_coordinator.dart';
import '../utils/api_timestamp.dart';
import '../utils/uuid.dart';
import 'account_storage_scope.dart';
import 'drift_sync_change_store.dart';
import 'media_access_service.dart';
import 'media_use.dart';
import 'native_media_store.dart';
import 'native_pet_deletion_store.dart';
import 'native_pet_restoration_job.dart';
import 'native_pet_restoration_plan.dart';
import 'native_remote_pet_deletion_store.dart';
import 'pet_deletion_evidence.dart';
import 'remote_pet_deletion_recovery.dart';
import 'sync_change_builder.dart';
import 'sync_engine.dart';

/// Reuses the existing outbox and push gate; the original snapshot is read-only.
class NativePetRestorationExecutor {
  NativePetRestorationExecutor({
    required this.store,
    required this.apiClient,
    required this.checkSession,
    this.media,
    this.photos,
    this.ioTimeout = const Duration(minutes: 2),
    this.runTimeout = const Duration(minutes: 10),
  });

  final DriftSyncChangeStore store;
  final ApiClient apiClient;
  final void Function() checkSession;
  final MediaAccessService? media;
  final PhotoRepository? photos;
  final Duration ioTimeout;
  final Duration runTimeout;
  AppDatabase get database => store.database;
  _RestorationRun? _run;

  void cancel() => _run?.cancel();

  Future<T> _cache<T>(Future<T> Function() action) =>
      guardRecordCache(database, () async {
        checkSession();
        return database.transaction(() async {
          await store.listPending();
          final value = await action();
          checkSession();
          return value;
        });
      });

  Future<RemotePetDeletionRow> _row(RemotePetRecoveryItem item) async {
    final row = await NativeRemotePetDeletionStore(database).marker(item.petId);
    if (row == null || row.snapshotJson == null) {
      throw StateError('本机保留数据已处理，请刷新列表');
    }
    final proof = PetDeletionEvidence.fromJson(_object(row.proofJson));
    if (proof.changeId != item.changeId) {
      throw StateError('本机保留数据已发生变化，请重新确认');
    }
    return row;
  }

  NativePetRestorationSource _source(
          RemotePetDeletionRow row, RemotePetRecoveryItem item) =>
      NativePetRestorationSource.parse(
          sourcePetId: item.petId,
          changeId: item.changeId,
          snapshot: _object(row.snapshotJson!),
          mediaScope: store.scope);

  // A local reference identifies an account file, not its pet. The durable
  // index must prove that second ownership boundary before any target writes.
  Future<Map<String, NativeMediaRow>> _localSources(
      NativePetRestorationPlan plan) async {
    final sources = <String, NativeMediaRow>{};
    if (plan.localMediaNamespace == null) return sources;
    checkSession();
    if (!store.scope.isAccount ||
        plan.localMediaNamespace != store.scope.namespace ||
        plan.localMediaOwnerId != store.scope.userId ||
        normalizeAccountBackend(apiClient.baseUrl) != store.scope.backendUrl) {
      throw const FormatException('恢复附件不属于当前账号');
    }
    final marker =
        await database.select(database.nativeMediaStates).getSingleOrNull();
    if (marker?.namespace != store.scope.namespace) {
      throw const FormatException('本机媒体索引缺少正确的账号归属');
    }
    for (final source in plan.mediaUrls.where(isManagedLocalMedia)) {
      final filename = Uri.parse(source).pathSegments.single;
      final id = filename.split('.').first;
      final row = await (database.select(database.nativeMediaRows)
            ..where((row) => row.id.equals(id)))
          .getSingleOrNull();
      checkSession();
      if (row == null ||
          row.namespace != store.scope.namespace ||
          row.petId != plan.sourcePetId ||
          source !=
              'local-media://${row.namespace}/${row.id}.${row.extension}') {
        throw const FormatException('本机附件缺失或不属于原宠物');
      }
      sources[source] = row;
    }
    return sources;
  }

  NativePetRestorationJob? _job(
      RemotePetDeletionRow row, RemotePetRecoveryItem item) {
    if (row.restorationJson == null) return null;
    final job = NativePetRestorationJob.fromJson(_object(row.restorationJson!));
    if (job.plan.sourcePetId != item.petId ||
        job.plan.changeId != item.changeId) {
      throw const FormatException('本机恢复进度与原始数据不一致');
    }
    _validateJob(row, item, job);
    return job;
  }

  void _validateJob(RemotePetDeletionRow row, RemotePetRecoveryItem item,
      NativePetRestorationJob job) {
    final ids = {
      for (final entry in job.plan.entries) entry.key: entry.targetId
    };
    final expected = _source(row, item).build(
        targetPetId: job.plan.targetPetId,
        createTarget: job.plan.createTarget,
        targetName: job.plan.createTarget ? job.targetName : null,
        now: job.plan.plannedAt,
        newId: (type, id) =>
            ids['$type:$id'] ??
            (throw const FormatException('恢复进度缺少原始记录的对应编号')));
    if (!_same(expected.toJson(), job.plan.toJson())) {
      throw const FormatException('恢复计划与原始快照不一致，已停止执行');
    }
    for (final upload in job.uploads.values) {
      if (!(upload['storage_key'] as String)
          .startsWith('${store.scope.userId}/')) {
        throw const FormatException('恢复附件不属于当前账号');
      }
    }
    NativePetRestorationPlan? uploaded;
    for (final request in job.requests.entries) {
      final firstPet =
          request.value.entityType == 'pet' && !request.key.endsWith(':media');
      final entries = firstPet
          ? expected.entries
          : (uploaded ??= expected.withUploads(job.uploads)).entries;
      final key = request.key.endsWith(':media')
          ? request.key.substring(0, request.key.length - ':media'.length)
          : request.key;
      final entry = entries.singleWhere((entry) => entry.key == key);
      if (entry.isRecordAttachment) {
        final intended = _change('photo',
                {...entry.data, 'id': request.value.entityId}, 'update')
            .data!;
        for (final field in [
          'pet_id',
          'url',
          'source',
          'record_id',
          'record_type',
          'name',
          'tags',
          'is_favorite'
        ]) {
          if (!_same(intended[field], request.value.data?[field])) {
            throw const FormatException('恢复附件请求与原始记录不一致');
          }
        }
        for (final field in _map(intended['metadata']).entries) {
          if (!_same(
              field.value, _map(request.value.data?['metadata'])[field.key])) {
            throw const FormatException('恢复附件说明与原始记录不一致');
          }
        }
      } else {
        final data = firstPet
            ? {...entry.data, 'avatar_url': null, 'cover_url': null}
            : entry.data;
        final normalized = _change(entry.type, data, request.value.action);
        final actual = {...request.value.data!}
          ..remove('updated_at')
          ..remove('expected_updated_at');
        final intended = {...normalized.data!}
          ..remove('updated_at')
          ..remove('expected_updated_at');
        if (!_same(actual, intended)) {
          throw const FormatException('恢复请求与原始记录不一致，已停止执行');
        }
      }
    }
  }

  Future<RemotePetRecoveryPreview> preview(RemotePetRecoveryItem item) =>
      _cache(() async {
        final row = await _row(item);
        final source = _source(row, item);
        final job = _job(row, item);
        if (job != null) await _localSources(job.plan);
        return RemotePetRecoveryPreview(
          pendingCount: source.pendingCount,
          restorableCount: source.restorableCount,
          dependencyCount: source.dependencyCount,
          deletionCount: source.deletionCount,
          hasPetChanges: source.hasPetChanges,
          canCreatePet: source.canCreatePet,
          destination: job == null
              ? null
              : job.plan.createTarget
                  ? RemotePetRecoveryDestination.newPet(name: job.targetName)
                  : RemotePetRecoveryDestination.existing(
                      petId: job.plan.targetPetId, name: job.targetName),
          completedSteps: job?.completed.length ?? 0,
          lastError: job?.lastError,
        );
      });

  Future<void> _save(RemotePetRecoveryItem item, NativePetRestorationJob job,
      _RestorationRun run) async {
    run.check();
    final row = await _row(item);
    // Validate the durable form before it becomes a future execution input.
    NativePetRestorationJob.fromJson(job.toJson());
    _validateJob(row, item, job);
    await _localSources(job.plan);
    await (database.update(database.remotePetDeletionRows)
          ..where((row) => row.petId.equals(item.petId)))
        .write(RemotePetDeletionRowsCompanion(
            restorationJson: Value(jsonEncode(job.toJson()))));
    run.check();
  }

  Future<RemotePetRecoveryResult> restore(
    RemotePetRecoveryItem item,
    RemotePetRecoveryDestination destination, {
    bool restart = false,
    void Function(RemotePetRecoveryProgress)? onProgress,
  }) async {
    if (_run != null) throw StateError('恢复正在进行，请等待或取消');
    final run = _RestorationRun(checkSession, runTimeout, ioTimeout);
    _run = run;
    NativePetRestorationJob? current;
    try {
      return await run.waitForCompletion(SyncEngine(
        apiClient: apiClient,
        store: store,
        isCurrentSession: run.isCurrent,
      ).withPushLock((push) async {
        run.check();
        final source = await _cache(() async {
          final row = await _row(item);
          final source = _source(row, item);
          if (source.restorableCount == 0) {
            throw StateError('保留项只有删除操作，没有可复制的记录，可确认丢弃');
          }
          final previous = _job(row, item);
          if (previous != null && !restart) {
            if (previous.plan.createTarget != destination.createPet ||
                previous.targetName != destination.name ||
                (!destination.createPet &&
                    previous.plan.targetPetId != destination.petId)) {
              throw StateError('恢复目标已固定，请继续恢复或确认更换目标');
            }
            current = previous;
            await _localSources(current!.plan);
          } else {
            final name = destination.name.trim();
            if (name.isEmpty || name.length > 100) {
              throw StateError('请输入不超过 100 个字符的宠物名称');
            }
            final targetId =
                destination.createPet ? uuidV4() : destination.petId;
            if (targetId == null || targetId.isEmpty) {
              throw StateError('请选择恢复到的宠物');
            }
            current = NativePetRestorationJob(
              plan: source.build(
                  targetPetId: targetId,
                  createTarget: destination.createPet,
                  targetName: destination.createPet ? name : null,
                  now: DateTime.now()),
              targetName: name,
              previousAttempts: [
                if (previous != null) ...previous.previousAttempts,
                if (previous != null)
                  {
                    'target_pet_id': previous.plan.targetPetId,
                    'target_name': previous.targetName,
                    'requests': {
                      for (final entry in previous.requests.entries)
                        entry.key: entry.value.toJson(),
                    },
                  },
              ],
            );
            await _save(item, current!, run);
          }
          return source;
        });

        void progress(String message) {
          run.check();
          final job = current!;
          onProgress?.call(RemotePetRecoveryProgress(
              message: message,
              completed: job.completed.length + job.uploads.length,
              total: job.plan.entries.length +
                  job.plan.mediaUrls.length +
                  (job.plan.createTarget &&
                          (job.plan.entries.first.data['avatar_url'] != null ||
                              job.plan.entries.first.data['cover_url'] != null)
                      ? 1
                      : 0)));
        }

        Future<void> submit(String key, String type,
            Future<Map<String, dynamic>> Function() payload,
            {String action = 'create'}) async {
          run.check();
          if (current!.completed.contains(key)) return;
          var request = current!.requests[key];
          final first = request == null;
          if (first) request = _change(type, await payload(), action);
          run.check();
          final exact = request;
          Map<String, dynamic>? localBefore;
          await _cache(() async {
            run.check();
            await NativePetDeletionStore(database)
                .assertWritable(current!.plan.targetPetId);
            final queued = (await store.listPending())
                .where((entry) =>
                    entry.entityType == exact.entityType &&
                    entry.entityId == exact.entityId)
                .toList();
            if (queued.isNotEmpty &&
                !_same(queued.single.toPushJson(), exact.toPushJson())) {
              throw StateError('恢复目标已有新的本机修改，已保留原数据，请先完成同步');
            }
            if (first) {
              if (action == 'create' && await _localExists(type, exact)) {
                throw StateError('恢复记录的编号已被使用，已停止以避免覆盖');
              }
              if (action == 'create') await _upsert(exact);
              current = current!
                  .copyWith(requests: {...current!.requests, key: exact});
            }
            if (action == 'update') {
              localBefore = await _localData(type, exact.entityId);
            }
            // On retry, never overwrite a row that the user may have edited.
            if (queued.isEmpty) {
              await store.enqueue(exact, isCurrentSession: run.isCurrent);
            }
            await _save(item, current!, run);
          });
          final summary = await run.io(push(localIds: {exact.localId}));
          final result = summary.results
              .where((result) =>
                  result.entityType == type &&
                  result.entityId == exact.entityId)
              .firstOrNull;
          if (action == 'update' && result?.isRejected == true) {
            await _cache(() async {
              run.check();
              // An explicit refusal ends this queued attempt, not the durable
              // recovery job. Leave newer edits and unknown HTTP outcomes alone.
              for (final queued in await store.listPending()) {
                if (queued.localId == exact.localId &&
                    _same(queued.toPushJson(), exact.toPushJson())) {
                  await (database.delete(database.syncOutboxRows)
                        ..where((row) => row.localId.equals(exact.localId)))
                      .go();
                }
              }
              run.check();
            });
          }
          if (!summary.results.any((result) =>
              result.entityType == type &&
              result.entityId == exact.entityId &&
              (result.isAccepted || result.isSkipped))) {
            throw StateError('服务器尚未确认恢复记录，原始数据和恢复进度已保留');
          }
          await _verify(exact, run);
          await _cache(() async {
            run.check();
            if (action == 'update' &&
                !(await store.listPending()).any((row) =>
                    row.entityType == type && row.entityId == exact.entityId) &&
                _same(localBefore, await _localData(type, exact.entityId))) {
              await _upsert(exact);
            }
            current =
                current!.copyWith(completed: {...current!.completed, key});
            await _save(item, current!, run);
          });
        }

        final targetId = current!.plan.targetPetId;
        if (current!.plan.createTarget) {
          final petEntry = current!.plan.entries.first;
          progress('正在创建新的宠物档案');
          await submit(
              petEntry.key,
              'pet',
              () async => {
                    ...petEntry.data,
                    'avatar_url': null,
                    'cover_url': null,
                  });
        }
        final target = await _remotePet(targetId, run);
        await _cache(() async {
          run.check();
          await NativePetDeletionStore(database).assertWritable(targetId);
          if (await DriftPetRepository(database).getPet(targetId) == null) {
            await DriftPetRepository(database).upsertPet(target);
          }
          run.check();
        });

        for (final original in current!.plan.mediaUrls) {
          final local = isManagedLocalMedia(original);
          if (!local && current!.uploads.containsKey(original)) continue;
          progress('正在读取并复制附件');
          if (media == null || (!local && photos == null)) {
            throw StateError('媒体恢复服务不可用，原始数据仍保留');
          }
          final uri = Uri.tryParse(original);
          if (uri == null ||
              uri.pathSegments.isEmpty ||
              uri.scheme == 'local') {
            throw StateError('原始附件不可读取，请保留数据并检查文件');
          }
          final indexed = local
              ? (await _cache(() => _localSources(current!.plan)))[original]!
              : null;
          final bytes = await run.io(media!.readBytes(original));
          run.check();
          if (indexed != null &&
              (bytes.length != indexed.sizeBytes ||
                  sha256.convert(bytes).toString() != indexed.inputSha256)) {
            throw const FormatException('本机附件原始字节与索引不一致');
          }
          final Map<String, dynamic> uploaded;
          if (indexed == null) {
            uploaded = await run.io(photos!.uploadMedia(targetId,
                filename: uri.pathSegments.last, bytes: bytes));
          } else {
            // Derive the key from the already persisted plan, not a new staging
            // operation or the deleted pet's original upload task.
            final key = sha256
                .convert(utf8.encode(jsonEncode([
                  'pet-restoration-media-v1',
                  store.scope.namespace,
                  current!.plan.sourcePetId,
                  current!.plan.changeId,
                  targetId,
                  current!.plan.plannedAt.toIso8601String(),
                  original,
                ])))
                .toString();
            uploaded = await run
                .io(ApiPhotoRepository(apiClient).uploadInChunks(targetId,
                    filename: indexed.originalName,
                    bytes: bytes,
                    uploadKey: key,
                    beforeSend: () => _cache(() async {
                          run.check();
                          await NativePetDeletionStore(database)
                              .assertWritable(targetId);
                          final live =
                              (await _localSources(current!.plan))[original];
                          if (live == null ||
                              !_same(live.toJson(), indexed.toJson())) {
                            throw const FormatException('本机附件索引已改变，已停止恢复');
                          }
                          run.check();
                        })));
            final previous = current!.uploads[original];
            if (previous != null && !_same(previous, uploaded)) {
              throw const FormatException('恢复附件回执已改变，原始数据仍保留');
            }
          }
          await _cache(() async {
            current = current!
                .copyWith(uploads: {...current!.uploads, original: uploaded});
            await _save(item, current!, run);
          });
        }
        final plan = current!.plan.withUploads(current!.uploads);
        if (plan.createTarget) {
          final petEntry = plan.entries.first;
          if (petEntry.data['avatar_url'] != null ||
              petEntry.data['cover_url'] != null) {
            progress('正在恢复头像和封面');
            await submit('${petEntry.key}:media', 'pet', () async {
              final verified =
                  await _verify(current!.requests[petEntry.key]!, run);
              final live = Pet.fromJson(verified);
              return {
                ...petEntry.data,
                'expected_updated_at': live.updatedAt.toUtc().toIso8601String(),
                'updated_at': live.updatedAt
                    .add(const Duration(microseconds: 1))
                    .toUtc()
                    .toIso8601String(),
              };
            }, action: 'update');
          }
        }
        for (final entry in plan.entries) {
          if (entry.type == 'pet') continue;
          progress(entry.isRecordAttachment ? '正在关联记录附件' : '正在恢复记录');
          await submit(
              entry.key,
              entry.type,
              () => entry.isRecordAttachment
                  ? _canonicalAttachment(entry.data, run)
                  : Future.value(entry.data),
              action: entry.isRecordAttachment ? 'update' : 'create');
        }
        progress('正在保存附件的离线副本');
        await _cacheTargetMedia(current!, run);
        progress('正在核对恢复结果');
        await _remotePet(targetId, run);
        for (final entry in current!.requests.entries) {
          if (entry.value.entityType == 'pet' &&
              current!.requests.containsKey('${entry.key}:media')) {
            continue;
          }
          await _verify(entry.value, run);
        }
        await _cache(() async {
          run.check();
          await _row(item);
          await NativeRemotePetDeletionStore(database)
              .discard(item.petId, expectedChangeId: item.changeId);
          run.check();
        });
        return RemotePetRecoveryResult(
            targetPetId: targetId,
            recordCount: source.restorableCount,
            deletionCount: source.deletionCount);
      }));
    } catch (_) {
      // Do not persist server URLs, grants or arbitrary HTTP error bodies.
      if (current != null) {
        try {
          await _cache(() async {
            final row = await _row(item);
            final durable = _job(row, item);
            if (durable?.plan.targetPetId == current!.plan.targetPetId) {
              await (database.update(database.remotePetDeletionRows)
                    ..where((row) => row.petId.equals(item.petId)))
                  .write(RemotePetDeletionRowsCompanion(
                      restorationJson: Value(jsonEncode(durable!
                          .copyWith(lastError: '上次恢复未完成，原始数据仍保留，可继续恢复。')
                          .toJson()))));
            }
          });
        } catch (_) {
          // A closed/account-switched database must not be reopened for errors.
        }
      }
      rethrow;
    } finally {
      run.cancel();
      if (identical(_run, run)) _run = null;
    }
  }

  Future<void> _cacheTargetMedia(
      NativePetRestorationJob job, _RestorationRun run) async {
    if (job.uploads.isEmpty) return;
    final reader = media;
    if (reader == null) throw StateError('媒体恢复服务不可用，原始数据仍保留');
    final files = store.nativeMedia;
    run.check();
    final sources = [
      for (final upload in job.uploads.values)
        for (final key in ['url', 'thumbnail_url'])
          if (upload[key] != null) upload[key] as String,
    ];
    final use = await files.beginUse(MediaUseKind.draft, sources: sources);
    try {
      await use.run(() async {
        for (final upload in job.uploads.values) {
          run.check();
          final url = upload['url'] as String;
          final bytes = await run.io(reader.readBytes(url));
          if (bytes.length != upload['size_bytes'] ||
              (upload['stored_sha256'] != null &&
                  sha256.convert(bytes).toString() !=
                      upload['stored_sha256'])) {
            throw const FormatException('恢复附件的下载字节与服务器回执不一致，原始数据仍保留');
          }
          await files.cacheRemoteMedia(job.plan.targetPetId, url, bytes: bytes);
          run.check();
          final thumbnail = upload['thumbnail_url'] as String?;
          if (thumbnail != null && thumbnail != url) {
            final thumbnailBytes = await run.io(reader.readBytes(thumbnail));
            await files.cacheRemoteMedia(job.plan.targetPetId, thumbnail,
                bytes: thumbnailBytes);
            run.check();
          }
        }
      });
    } finally {
      await use.close();
    }
  }

  Future<Pet> _remotePet(String id, _RestorationRun run) async {
    final value =
        await run.io(apiClient.get('/pets/${Uri.encodeComponent(id)}'));
    final pet = Pet.fromJson(_map(value));
    if (pet.id != id) throw const FormatException('恢复目标的宠物身份不一致');
    return pet;
  }

  Future<List<Map<String, dynamic>>> _remotePhotos(
      String petId, _RestorationRun run) async {
    final value = await run
        .io(apiClient.get('/pets/${Uri.encodeComponent(petId)}/photos'));
    if (value is! List) throw const FormatException('附件列表格式无效');
    return value.map(_map).toList();
  }

  Future<Map<String, dynamic>> _canonicalAttachment(
      Map<String, dynamic> data, _RestorationRun run) async {
    final matches = (await _remotePhotos(data['pet_id'] as String, run))
        .where((photo) =>
            photo['pet_id'] == data['pet_id'] &&
            photo['source'] == 'record' &&
            photo['record_id'] == data['record_id'] &&
            photo['record_type'] == data['record_type'] &&
            photo['url'] == data['url'])
        .toList();
    if (matches.length != 1) {
      throw StateError('原记录附件关联不存在或不唯一，原始数据仍保留');
    }
    final canonical = matches.single;
    final version = canonical['updated_at'];
    if (version is! String || DateTime.tryParse(version) == null) {
      throw StateError('服务器未返回附件版本，请升级服务后继续恢复，原始数据仍保留');
    }
    final metadata = {
      ...PetPhoto.fromJson(canonical).metadata,
      ..._map(data['metadata'] ?? <String, dynamic>{}),
    };
    return {
      ...canonical,
      'name': data['name'],
      'tags': data['tags'],
      'is_favorite': data['is_favorite'],
      'metadata': metadata,
      'expected_updated_at':
          parseApiTimestamp(version).toUtc().toIso8601String(),
      'require_unmodified_record_attachment': true,
      'updated_at': parseApiTimestamp(version)
          .add(const Duration(microseconds: 1))
          .toUtc()
          .toIso8601String(),
    };
  }

  Future<Map<String, dynamic>> _verify(
      PendingSyncChange request, _RestorationRun run) async {
    final Map<String, dynamic> actual;
    final id = Uri.encodeComponent(request.entityId);
    if (request.entityType == 'pet') {
      final pet = await _remotePet(request.entityId, run);
      actual = {
        ...pet.toJson(),
        'created_at': pet.createdAt.toUtc().toIso8601String(),
        'updated_at': pet.updatedAt.toUtc().toIso8601String(),
      };
    } else if (request.entityType == 'photo') {
      final matches =
          (await _remotePhotos(request.data!['pet_id'] as String, run))
              .where((photo) => photo['id'] == request.entityId)
              .toList();
      if (matches.length != 1) throw StateError('恢复的附件已不存在，原始数据仍保留');
      actual = matches.single;
    } else {
      final petId = Uri.encodeComponent(request.data!['pet_id'] as String);
      actual = _map(await run
          .io(apiClient.get('/pets/$petId/${request.entityType}s/$id')));
    }
    final normalized = _change(request.entityType, actual, request.action);
    Map<String, dynamic> comparable(Map<String, dynamic>? data) => {
          for (final field in data!.entries)
            if (field.key != 'created_at' &&
                field.key != 'updated_at' &&
                field.key != 'expected_updated_at' &&
                field.key != 'require_unmodified_record_attachment')
              field.key: field.value,
        };
    if (!_same(comparable(normalized.data), comparable(request.data))) {
      throw StateError('恢复结果已变更或核对不一致，原始数据仍保留');
    }
    return actual;
  }

  Future<bool> _localExists(String type, PendingSyncChange request) async {
    final id = request.entityId;
    return switch (type) {
      'pet' => await DriftPetRepository(database).getPet(id) != null,
      'weight' => await (database.select(database.weightRows)
                ..where((row) => row.id.equals(id)))
              .getSingleOrNull() !=
          null,
      'expense' => await (database.select(database.expenseRows)
                ..where((row) => row.id.equals(id)))
              .getSingleOrNull() !=
          null,
      'event' => await (database.select(database.eventRows)
                ..where((row) => row.id.equals(id)))
              .getSingleOrNull() !=
          null,
      'photo' => await (database.select(database.photoRows)
                ..where((row) => row.id.equals(id)))
              .getSingleOrNull() !=
          null,
      _ => throw const FormatException('不支持的恢复记录类型'),
    };
  }

  Future<Map<String, dynamic>?> _localData(String type, String id) async =>
      switch (type) {
        'pet' => (await (database.select(database.petRows)
                  ..where((row) => row.id.equals(id)))
                .getSingleOrNull())
            ?.toJson(),
        'photo' => (await (database.select(database.photoRows)
                  ..where((row) => row.id.equals(id)))
                .getSingleOrNull())
            ?.toJson(),
        _ => throw const FormatException('不支持的恢复更新类型'),
      };

  Future<void> _upsert(PendingSyncChange request) async {
    final data = request.data!;
    switch (request.entityType) {
      case 'pet':
        await DriftPetRepository(database).upsertPet(Pet.fromJson(data));
      case 'weight':
        await DriftWeightRepository(database)
            .upsertWeight(WeightRecord.fromJson(data));
      case 'expense':
        await DriftExpenseRepository(database)
            .upsertExpense(ExpenseRecord.fromJson(data));
      case 'event':
        await DriftEventRepository(database)
            .upsertEvent(EventRecord.fromJson(data));
      case 'photo':
        await DriftPhotoRepository(database)
            .upsertPhoto(PetPhoto.fromJson(data));
      default:
        throw const FormatException('不支持的恢复记录类型');
    }
  }

  static PendingSyncChange _change(
      String type, Map<String, dynamic> data, String action) {
    final change = switch (type) {
      'pet' => petSyncChange(pet: Pet.fromJson(data), action: action),
      'weight' =>
        weightSyncChange(record: WeightRecord.fromJson(data), action: action),
      'expense' =>
        expenseSyncChange(record: ExpenseRecord.fromJson(data), action: action),
      'event' =>
        eventSyncChange(record: EventRecord.fromJson(data), action: action),
      'photo' =>
        photoSyncChange(photo: PetPhoto.fromJson(data), action: action),
      _ => throw const FormatException('不支持的恢复记录类型'),
    };
    if (action != 'update' || !data.containsKey('expected_updated_at')) {
      return change;
    }
    final expected = parseApiTimestamp(data['expected_updated_at'] as String);
    final version = expected.add(const Duration(microseconds: 1));
    // The request envelope, not a model field, controls the sync version.
    return change.copyWith(
      localId:
          '$type:${change.entityId}:$action:${version.microsecondsSinceEpoch}',
      updatedAt: version,
      data: {
        ...change.data!,
        'expected_updated_at': expected.toUtc().toIso8601String(),
        if (type == 'photo') 'require_unmodified_record_attachment': true,
      },
    );
  }

  static bool _same(Object? a, Object? b) {
    if (a is Map && b is Map) {
      return a.length == b.length &&
          a.keys.every((key) => b.containsKey(key) && _same(a[key], b[key]));
    }
    if (a is List && b is List) {
      return a.length == b.length &&
          Iterable<int>.generate(a.length)
              .every((index) => _same(a[index], b[index]));
    }
    return a == b;
  }

  static Map<String, dynamic> _map(Object? value) {
    if (value is! Map<String, dynamic>) throw const FormatException('恢复数据格式无效');
    return value;
  }

  static Map<String, dynamic> _object(String value) => _map(jsonDecode(value));
}

class _RestorationRun {
  _RestorationRun(this.checkSession, this.runTimeout, this.ioTimeout)
      : started = DateTime.now();
  final void Function() checkSession;
  final Duration runTimeout, ioTimeout;
  final DateTime started;
  final _cancelled = Completer<void>();
  (Object, StackTrace)? _failure;
  void cancel() {
    if (!_cancelled.isCompleted) _cancelled.complete();
  }

  void check() {
    checkSession();
    if (_cancelled.isCompleted) _throwStopped();
    if (DateTime.now().difference(started) >= runTimeout) {
      cancel();
      throw TimeoutException('恢复耗时过长，进度已保留，请稍后继续');
    }
  }

  bool isCurrent() {
    try {
      check();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<T> io<T>(Future<T> request) => _wait(request, ioTimeout);

  Future<T> waitForCompletion<T>(Future<T> request) =>
      _wait(request, runTimeout);

  Never _throwStopped() {
    final failure = _failure;
    if (failure != null) Error.throwWithStackTrace(failure.$1, failure.$2);
    throw StateError('恢复已取消，原始数据和进度仍保留');
  }

  Future<T> _wait<T>(Future<T> request, Duration limit) async {
    check();
    final remaining = runTimeout - DateTime.now().difference(started);
    try {
      final value = await Future.any<T>([
        request,
        _cancelled.future.then<T>((_) => _throwStopped()),
      ]).timeout(remaining < limit ? remaining : limit,
          onTimeout: () => throw TimeoutException('恢复请求超时，进度已保留，请重试'));
      check();
      return value;
    } catch (error, stack) {
      _failure ??= (error, stack);
      cancel();
      rethrow;
    }
  }
}
