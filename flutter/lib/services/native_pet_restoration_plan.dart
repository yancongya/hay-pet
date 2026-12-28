import '../models/pet.dart' show validAcquisitionPrice;
import 'dart:convert';

import '../models/sync_change.dart';
import '../utils/uuid.dart';
import 'account_storage_scope.dart';

/// A read-only interpretation of NativePetTreeSnapshot.toJson().
/// Only original non-delete outbox items and their cached closure are selected.
class NativePetRestorationSource {
  NativePetRestorationSource._({
    required this.sourcePetId,
    required this.changeId,
    required this.pendingCount,
    required this.restorableCount,
    required this.deletionCount,
    required this.hasPetChanges,
    required List<_Node> nodes,
    required Set<String> sourceIds,
    required Map<String, dynamic>? profile,
    required String? profileError,
    required AccountStorageScope? mediaScope,
  })  : _nodes = nodes,
        _sourceIds = sourceIds,
        _profile = profile,
        _profileError = profileError,
        _mediaScope = mediaScope;

  final String sourcePetId;
  final int changeId;
  final int pendingCount;
  final int restorableCount;
  final int deletionCount;
  final bool hasPetChanges;
  final List<_Node> _nodes;
  final Set<String> _sourceIds;
  final Map<String, dynamic>? _profile;
  final String? _profileError;
  final AccountStorageScope? _mediaScope;

  int get dependencyCount => _nodes.where((node) => !node.isRoot).length;
  bool get canCreatePet => _profile != null;

  factory NativePetRestorationSource.parse({
    required String sourcePetId,
    required int changeId,
    required Map<String, dynamic> snapshot,
    AccountStorageScope? mediaScope,
  }) {
    _id(sourcePetId, 'sourcePetId');
    _positive(changeId, 'changeId');
    final decoder = _SourceDecoder(sourcePetId, snapshot);
    final petChange = decoder.pending['pet:$sourcePetId'];
    final hasPetChanges = petChange != null && petChange.action != 'delete';
    Map<String, dynamic>? profile;
    String? profileError;
    try {
      if (petChange?.action == 'delete') {
        _fail('pet:$sourcePetId', 'a deleted profile cannot be cloned');
      }
      profile = decoder.resolve('pet', sourcePetId);
    } on FormatException catch (error) {
      if (hasPetChanges) rethrow;
      profileError = error.message;
    }
    final nodes = decoder.closure();
    return NativePetRestorationSource._(
      sourcePetId: sourcePetId,
      changeId: changeId,
      pendingCount: decoder.pending.length,
      restorableCount: decoder.pending.values
          .where((change) => change.action != 'delete')
          .length,
      deletionCount: decoder.pending.values
          .where((change) => change.action == 'delete')
          .length,
      hasPetChanges: hasPetChanges,
      nodes: nodes,
      sourceIds: Set.unmodifiable(decoder.sourceIds),
      profile: profile == null ? null : _freezeMap(profile),
      profileError: profileError,
      mediaScope: mediaScope,
    );
  }

  /// Allocate exactly once, then persist toJson() before executing any step.
  NativePetRestorationPlan build({
    required String targetPetId,
    required bool createTarget,
    String? targetName,
    required DateTime now,
    String Function(String type, String sourceId)? newId,
  }) {
    _id(targetPetId, 'targetPetId');
    if (_sourceIds.contains(targetPetId)) {
      _fail('targetPetId', 'must not reuse any source identity');
    }
    if (hasPetChanges && !createTarget) {
      _fail('createTarget', 'pending profile changes require a new pet');
    }
    if (createTarget && !canCreatePet) {
      _fail('profile', _profileError ?? 'no complete profile is available');
    }
    if (targetName != null) {
      _text(targetName, 'targetName');
      if (!createTarget) _fail('targetName', 'cannot rename an existing pet');
    }
    final stamp = now.toUtc().toIso8601String();
    final allocated = <String>{targetPetId};
    final identities = <String, String>{'pet:$sourcePetId': targetPetId};
    for (final node in _nodes) {
      if (node.isAttachment) continue;
      final id = newId == null ? uuidV4() : newId(node.type, node.id);
      _id(id, 'newId(${node.key})');
      if (_sourceIds.contains(id) || !allocated.add(id)) {
        _fail(node.key, 'allocated ID collides with a source or target ID');
      }
      identities[node.key] = id;
    }
    final entries = <PetRestorationEntry>[];
    final petKey = 'pet:$sourcePetId';
    if (createTarget) {
      entries.add(PetRestorationEntry._(
        type: 'pet',
        sourceId: sourcePetId,
        targetId: targetPetId,
        data: {
          ..._profile!,
          'id': targetPetId,
          if (targetName != null) 'name': targetName,
          'created_at': stamp,
          'updated_at': stamp,
        },
        isDependency: !hasPetChanges,
        dependencyKeys: const [],
      ));
    }
    for (final node in _nodes) {
      final data = _copyMap(node.data);
      data['pet_id'] = targetPetId;
      data['created_at'] = stamp;
      data['updated_at'] = stamp;
      if (node.isAttachment) {
        data.remove('id');
        data['record_id'] =
            identities['${data['record_type']}:${data['record_id']}']!;
      } else {
        data['id'] = identities[node.key]!;
      }
      if (node.type == 'event') {
        if (data['parent_task_id'] != null) {
          data['parent_task_id'] =
              identities['event:${data['parent_task_id']}']!;
        }
        if (data['record_type'] == 'online_lesson') {
          final metadata = _copyMap(_map(data['metadata'], node.key));
          metadata['audio_id'] = identities['photo:${metadata['audio_id']}']!;
          data['metadata'] = metadata;
        }
      }
      entries.add(PetRestorationEntry._(
        type: node.type,
        sourceId: node.id,
        targetId: identities[node.key],
        data: data,
        isDependency: !node.isRoot,
        dependencyKeys: [if (createTarget) petKey, ...node.dependencies],
      ));
    }
    final namespace =
        _mediaScope?.isAccount == true ? _mediaScope!.namespace : null;
    final mediaUrls =
        _mediaUrls(entries, sourcePetId, localNamespace: namespace);
    final hasLocalMedia =
        mediaUrls.any((url) => url.startsWith('local-media:'));
    return NativePetRestorationPlan._(
      sourcePetId: sourcePetId,
      changeId: changeId,
      targetPetId: targetPetId,
      createTarget: createTarget,
      plannedAt: now.toUtc(),
      entries: entries,
      sourceIds: _sourceIds,
      mediaUrls: mediaUrls,
      localMediaNamespace: hasLocalMedia ? namespace : null,
      localMediaOwnerId: hasLocalMedia ? _mediaScope!.userId : null,
      uploadsApplied: false,
    ).._validate();
  }
}

class PetRestorationEntry {
  PetRestorationEntry._({
    required this.type,
    required this.sourceId,
    required this.targetId,
    required Map<String, dynamic> data,
    required this.isDependency,
    required List<String> dependencyKeys,
  })  : data = _freezeMap(data),
        dependencyKeys = List.unmodifiable(dependencyKeys);

  String get key => '$type:$sourceId';
  final String type;
  final String sourceId;

  /// Null only for metadata updates to backend-created record attachments.
  final String? targetId;
  final Map<String, dynamic> data;
  final bool isDependency;
  bool get isRecordAttachment => type == 'photo' && data['source'] == 'record';
  final List<String> dependencyKeys;

  Map<String, dynamic> toJson() => {
        'key': key,
        'type': type,
        'source_id': sourceId,
        'target_id': targetId,
        'data': _copyMap(data),
        'is_dependency': isDependency,
        'is_record_attachment': isRecordAttachment,
        'dependency_keys': dependencyKeys.toList(),
      };

  factory PetRestorationEntry.fromJson(Map<String, dynamic> json) {
    _keys(
        json,
        const {
          'key',
          'type',
          'source_id',
          'target_id',
          'data',
          'is_dependency',
          'is_record_attachment',
          'dependency_keys',
        },
        'entry',
        exact: true);
    final type = _entityType(json['type'], 'entry.type');
    final sourceId = _id(json['source_id'], 'entry.source_id');
    final targetId = json['target_id'] == null
        ? null
        : _id(json['target_id'], 'entry.target_id');
    final entry = PetRestorationEntry._(
      type: type,
      sourceId: sourceId,
      targetId: targetId,
      data: _map(json['data'], 'entry.data'),
      isDependency: _boolean(json['is_dependency'], 'entry.is_dependency'),
      dependencyKeys:
          _strings(json['dependency_keys'], 'entry.dependency_keys'),
    );
    if (json['key'] != entry.key ||
        _boolean(json['is_record_attachment'], 'entry.is_record_attachment') !=
            entry.isRecordAttachment ||
        (targetId == null) != entry.isRecordAttachment) {
      _fail(entry.key, 'inconsistent entry identity');
    }
    if (entry.isRecordAttachment
        ? entry.data.containsKey('id')
        : entry.data['id'] != targetId) {
      _fail(entry.key, 'payload ID does not match entry identity');
    }
    _validatePayload(type, entry.data, entry.key,
        attachment: entry.isRecordAttachment);
    if (entry.dependencyKeys.toSet().length != entry.dependencyKeys.length ||
        entry.dependencyKeys.contains(entry.key)) {
      _fail(entry.key, 'duplicate or self dependency');
    }
    return entry;
  }
}

class NativePetRestorationPlan {
  NativePetRestorationPlan._({
    required this.sourcePetId,
    required this.changeId,
    required this.targetPetId,
    required this.createTarget,
    required this.plannedAt,
    required List<PetRestorationEntry> entries,
    required Set<String> sourceIds,
    required Set<String> mediaUrls,
    required this.uploadsApplied,
    this.localMediaNamespace,
    this.localMediaOwnerId,
  })  : entries = List.unmodifiable(entries),
        _sourceIds = Set.unmodifiable(sourceIds),
        mediaUrls = Set.unmodifiable(mediaUrls);

  final String sourcePetId;
  final int changeId;
  final String targetPetId;
  final bool createTarget;
  final DateTime plannedAt;
  final List<PetRestorationEntry> entries;
  final Set<String> _sourceIds;

  /// Original URLs still requiring upload; empty after [withUploads].
  final Set<String> mediaUrls;
  final bool uploadsApplied;
  // v2 binds device-only inputs to an account; the executor additionally proves
  // source-pet ownership against that account's durable media index.
  final String? localMediaNamespace;
  final String? localMediaOwnerId;

  Map<String, dynamic> toJson() => {
        'version': localMediaNamespace == null ? 1 : 2,
        if (localMediaNamespace != null)
          'local_media_owner': {
            'namespace': localMediaNamespace,
            'user_id': localMediaOwnerId,
          },
        'source_pet_id': sourcePetId,
        'change_id': changeId,
        'target_pet_id': targetPetId,
        'create_target': createTarget,
        'planned_at': plannedAt.toUtc().toIso8601String(),
        'entries': entries.map((entry) => entry.toJson()).toList(),
        'source_ids': _sourceIds.toList()..sort(),
        'media_urls': mediaUrls.toList()..sort(),
        'uploads_applied': uploadsApplied,
      };

  factory NativePetRestorationPlan.fromJson(Map<String, dynamic> json) {
    final localVersion = json['version'] == 2;
    _keys(
        json,
        {
          'version',
          'source_pet_id',
          'change_id',
          'target_pet_id',
          'create_target',
          'planned_at',
          'entries',
          'source_ids',
          'media_urls',
          'uploads_applied',
          if (localVersion) 'local_media_owner',
        },
        'plan',
        exact: true);
    if (json['version'] is! int || !const {1, 2}.contains(json['version'])) {
      _fail('plan.version', 'unsupported restoration plan version');
    }
    final owner = localVersion
        ? _map(json['local_media_owner'], 'plan.local_media_owner')
        : null;
    if (owner != null) {
      _keys(owner, const {'namespace', 'user_id'}, 'plan.local_media_owner',
          exact: true);
    }
    final sourceIds = _uniqueStrings(json['source_ids'], 'plan.source_ids');
    final media = _uniqueStrings(json['media_urls'], 'plan.media_urls');
    final plan = NativePetRestorationPlan._(
      sourcePetId: _id(json['source_pet_id'], 'plan.source_pet_id'),
      changeId: _positive(json['change_id'], 'plan.change_id'),
      targetPetId: _id(json['target_pet_id'], 'plan.target_pet_id'),
      createTarget: _boolean(json['create_target'], 'plan.create_target'),
      plannedAt: _timestamp(json['planned_at'], 'plan.planned_at'),
      entries: [
        for (final entry in _list(json['entries'], 'plan.entries'))
          PetRestorationEntry.fromJson(_map(entry, 'plan.entries')),
      ],
      sourceIds: sourceIds,
      mediaUrls: media,
      uploadsApplied: _boolean(json['uploads_applied'], 'plan.uploads_applied'),
      localMediaNamespace: owner == null
          ? null
          : _text(owner['namespace'], 'plan.local_media_owner.namespace'),
      localMediaOwnerId: owner == null
          ? null
          : _id(owner['user_id'], 'plan.local_media_owner.user_id'),
    );
    if (json['planned_at'] != plan.plannedAt.toIso8601String()) {
      _fail('plan.planned_at', 'expected the original canonical UTC timestamp');
    }
    plan._validate();
    return plan;
  }

  /// Requires one canonical result per mediaUrls item. No partial replacement.
  /// Persist partial upload receipts outside this plan and retry this pure step.
  NativePetRestorationPlan withUploads(
      Map<String, Map<String, dynamic>> canonicalUploads) {
    if (uploadsApplied) {
      if (canonicalUploads.isNotEmpty) {
        _fail('uploads', 'this plan has already applied its uploads');
      }
      return this;
    }
    if (!_sameSet(canonicalUploads.keys.toSet(), mediaUrls)) {
      _fail(
          'uploads', 'expected exactly one result for every source media URL');
    }
    for (final upload in canonicalUploads.entries) {
      final result = upload.value;
      _json(result, 'uploads.${upload.key}', immutable: false);
      _canonicalUpload(result, targetPetId, 'uploads.${upload.key}');
      final originalParts = _uploadParts(upload.key);
      final originalOwner = originalParts == null
          ? (upload.key.startsWith('local-media:') ? localMediaOwnerId : null)
          : _sourceUploadOwner(
              originalParts, sourcePetId, 'uploads.${upload.key}');
      if (originalOwner != null &&
          _uploadParts(result['url'] as String)!.first != originalOwner) {
        _fail('uploads.${upload.key}', 'upload changed account ownership');
      }
    }
    final transformed = <PetRestorationEntry>[];
    for (final entry in entries) {
      final data = _copyMap(entry.data);
      if (entry.type == 'pet') {
        for (final field in ['avatar_url', 'cover_url']) {
          final result = canonicalUploads[data[field]];
          if (result != null) data[field] = result['url'];
        }
      } else if (entry.type == 'photo') {
        final result = canonicalUploads[data['url']]!;
        for (final field in ['url', 'storage_key', 'mime_type', 'size_bytes']) {
          data[field] = result[field];
        }
        final originalMetadata = data['metadata'];
        final metadata = originalMetadata == null
            ? <String, dynamic>{}
            : _copyMap(_map(originalMetadata, '${entry.key}.metadata'));
        // Thumbnail fields belong to the uploaded binary, not user metadata.
        for (final field in ['thumbnail_url', 'thumbnail_storage_key']) {
          if (metadata.containsKey(field) || result[field] != null) {
            metadata[field] = result[field];
          }
        }
        if (originalMetadata != null || metadata.isNotEmpty) {
          data['metadata'] = metadata;
        }
      } else if (data['images'] != null) {
        data['images'] = [
          for (final url in data['images'] as List)
            canonicalUploads[url]!['url'],
        ];
      }
      transformed.add(PetRestorationEntry._(
        type: entry.type,
        sourceId: entry.sourceId,
        targetId: entry.targetId,
        data: data,
        isDependency: entry.isDependency,
        dependencyKeys: entry.dependencyKeys,
      ));
    }
    return NativePetRestorationPlan._(
      sourcePetId: sourcePetId,
      changeId: changeId,
      targetPetId: targetPetId,
      createTarget: createTarget,
      plannedAt: plannedAt,
      entries: transformed,
      sourceIds: _sourceIds,
      mediaUrls: const {},
      uploadsApplied: true,
      localMediaNamespace: localMediaNamespace,
      localMediaOwnerId: localMediaOwnerId,
    ).._validate();
  }

  void _validate() {
    if ((localMediaNamespace == null) != (localMediaOwnerId == null) ||
        (localMediaNamespace != null &&
            (!RegExp(r'^[a-f0-9]{64}$').hasMatch(localMediaNamespace!) ||
                !RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(localMediaOwnerId!)))) {
      _fail('plan.local_media_owner', 'invalid local media account binding');
    }
    if (!_sourceIds.contains(sourcePetId) || _sourceIds.contains(targetPetId)) {
      _fail('plan', 'source and destination identities overlap');
    }
    for (final id in _sourceIds) {
      _id(id, 'plan.source_ids');
    }
    final seen = <String, PetRestorationEntry>{};
    final targets = <String>{targetPetId};
    final attachmentOrigins = <String>{};
    final stamp = plannedAt.toUtc().toIso8601String();
    final petKey = 'pet:$sourcePetId';
    var petCount = 0;
    for (final entry in entries) {
      // Apply the same strict entry checks to built and deserialized plans.
      PetRestorationEntry.fromJson(entry.toJson());
      if (!_sourceIds.contains(entry.sourceId) || seen.containsKey(entry.key)) {
        _fail(entry.key, 'missing source identity or duplicate entry');
      }
      if (entry.data['created_at'] != stamp ||
          entry.data['updated_at'] != stamp) {
        _fail(entry.key, 'timestamps differ from the allocated plan timestamp');
      }
      final expected = <String>[];
      if (entry.type == 'pet') {
        petCount++;
        if (!createTarget ||
            seen.isNotEmpty ||
            entry.key != petKey ||
            entry.targetId != targetPetId) {
          _fail(entry.key, 'unexpected destination profile');
        }
      } else {
        if (entry.data['pet_id'] != targetPetId) {
          _fail(entry.key, 'payload has a different destination pet');
        }
        if (createTarget) expected.add(petKey);
        if (entry.targetId != null &&
            (_sourceIds.contains(entry.targetId) ||
                !targets.add(entry.targetId!))) {
          _fail(entry.key, 'duplicate or reused target identity');
        }
        PetRestorationEntry requireTarget(String type, Object? id) {
          final matches = seen.values.where(
              (item) => item.type == type && item.targetId == id && id != null);
          if (matches.length != 1) {
            _fail(
                entry.key, 'missing, unordered or ambiguous $type dependency');
          }
          final dependency = matches.single;
          expected.add(dependency.key);
          return dependency;
        }

        if (entry.type == 'event') {
          if (entry.data['parent_task_id'] != null) {
            requireTarget('event', entry.data['parent_task_id']);
          }
          if (entry.data['record_type'] == 'online_lesson') {
            final metadata = _map(entry.data['metadata'], entry.key);
            final audio = requireTarget('photo', metadata['audio_id']);
            if (audio.data['type'] != 'audio' || audio.isRecordAttachment) {
              _fail(entry.key, 'lesson dependency is not an independent audio');
            }
          }
        }
        if (entry.isRecordAttachment) {
          final origin = jsonEncode([
            entry.data['record_type'],
            entry.data['record_id'],
            entry.data['url'],
          ]);
          if (!attachmentOrigins.add(origin)) {
            _fail(
                entry.key, 'ambiguous duplicate canonical attachment metadata');
          }
          final record = requireTarget(
              entry.data['record_type'] as String, entry.data['record_id']);
          if (!(record.data['images'] as List? ?? const [])
              .contains(entry.data['url'])) {
            _fail(entry.key, 'attachment URL is absent from its owning record');
          }
        }
      }
      if (!_sameList(entry.dependencyKeys, expected) ||
          expected.any((key) => !seen.containsKey(key))) {
        _fail(entry.key, 'dependency keys do not match the payload graph');
      }
      seen[entry.key] = entry;
    }
    if (petCount != (createTarget ? 1 : 0)) {
      _fail('plan', 'destination profile step is missing');
    }
    final media = _mediaUrls(
        entries, uploadsApplied ? targetPetId : sourcePetId,
        localNamespace: uploadsApplied ? null : localMediaNamespace);
    if (uploadsApplied) {
      if (mediaUrls.isNotEmpty) {
        _fail('plan.media_urls', 'uploads already applied');
      }
      for (final url in media) {
        _canonicalPath(url, targetPetId, 'plan media');
        if (localMediaOwnerId != null &&
            _uploadParts(url)!.first != localMediaOwnerId) {
          _fail('plan media', 'upload changed account ownership');
        }
      }
      for (final entry in entries.where((item) => item.type == 'photo')) {
        _canonicalUpload({
          ...entry.data,
          ...{
            for (final field in ['thumbnail_url', 'thumbnail_storage_key'])
              field: (entry.data['metadata'] as Map?)?[field],
          },
        }, targetPetId, entry.key);
      }
    } else if (!_sameSet(media, mediaUrls)) {
      _fail('plan.media_urls',
          'media manifest differs from the planned payloads');
    } else if (localMediaNamespace != null &&
        !media.any((url) => url.startsWith('local-media:'))) {
      _fail(
          'plan.local_media_owner', 'account binding has no local media input');
    }
  }
}

class _Node {
  _Node(this.type, this.id, this.data, this.isRoot);
  final String type;
  final String id;
  final Map<String, dynamic> data;
  final bool isRoot;
  final List<String> dependencies = [];
  String get key => '$type:$id';
  bool get isAttachment => type == 'photo' && data['source'] == 'record';
}

class _SourceDecoder {
  _SourceDecoder(this.petId, Map<String, dynamic> snapshot) {
    _keys(
        snapshot,
        const {'pet', 'weight', 'expense', 'event', 'photo', 'outbox'},
        'snapshot',
        exact: true);
    for (final type in _fields.keys) {
      final rows = type == 'pet'
          ? [if (snapshot['pet'] != null) snapshot['pet']]
          : _list(snapshot[type], 'snapshot.$type');
      for (final raw in rows) {
        final row = _map(raw, 'snapshot.$type');
        final id = _id(row['id'], 'snapshot.$type.id');
        final key = '$type:$id';
        if (cached.containsKey(key)) _fail(key, 'duplicate cached identity');
        if ((type == 'pet' ? id : row['petId']) != petId) {
          _fail(key, 'cached row belongs to a different pet');
        }
        cached[key] = row;
        sourceIds.add(id);
      }
    }
    sourceIds.add(petId);
    final sequences = <int>{};
    final localIds = <String>{};
    for (final raw in _list(snapshot['outbox'], 'snapshot.outbox')) {
      final row = _map(raw, 'snapshot.outbox');
      _keys(
          row,
          const {
            'sequence',
            'localId',
            'entityType',
            'entityId',
            'snapshotJson',
          },
          'outbox row',
          exact: true);
      if (!sequences.add(_positive(row['sequence'], 'outbox.sequence')) ||
          !localIds.add(_id(row['localId'], 'outbox.localId'))) {
        _fail('outbox', 'duplicate sequence or local ID');
      }
      final rawChange = _map(
          jsonDecode(_text(row['snapshotJson'], 'outbox.snapshotJson')),
          'outbox.snapshotJson');
      _keys(
          rawChange,
          const {
            'local_id',
            'entity_type',
            'entity_id',
            'action',
            'data',
            'device_id',
            'updated_at',
            'retry_count',
            'last_error',
          },
          'pending');
      final type = _entityType(rawChange['entity_type'], 'pending.entity_type');
      final id = _id(rawChange['entity_id'], 'pending.entity_id');
      _id(rawChange['local_id'], 'pending.local_id');
      _timestamp(rawChange['updated_at'], 'pending.updated_at');
      if (!const {'create', 'update', 'delete'}.contains(rawChange['action'])) {
        _fail('pending.action', 'unsupported action');
      }
      for (final field in ['device_id', 'last_error']) {
        _nullableText(rawChange[field], 'pending.$field');
      }
      if (rawChange['retry_count'] != null) {
        _nonNegative(rawChange['retry_count'], 'pending.retry_count');
      }
      if (row['entityType'] != type ||
          row['entityId'] != id ||
          row['localId'] != rawChange['local_id']) {
        _fail('outbox', 'index does not match the original request');
      }
      final key = '$type:$id';
      if (pending.containsKey(key)) _fail(key, 'duplicate pending entity');
      final data = rawChange['data'] == null
          ? null
          : _map(rawChange['data'], '$key.data');
      if (rawChange['action'] != 'delete' && data == null) {
        _fail(key, 'create/update has no payload');
      }
      if (data != null) {
        _keys(data, _fields[type]!, '$key.data');
        if (data.containsKey('id') && data['id'] != id) {
          _fail(key, 'payload identity mismatch');
        }
        if (data.containsKey('pet_id') && data['pet_id'] != petId) {
          _fail(key, 'payload ownership mismatch');
        }
      }
      if (type == 'pet'
          ? id != petId
          : (!cached.containsKey(key) && data?['pet_id'] != petId)) {
        _fail(key, 'source pet ownership cannot be proven');
      }
      pending[key] = PendingSyncChange.fromJson({
        ...rawChange,
        'updated_at': _timestamp(rawChange['updated_at'], 'pending.updated_at')
            .toIso8601String(),
      });
      sourceIds.add(id);
    }
  }

  final String petId;
  final Map<String, Map<String, dynamic>> cached = {};
  final Map<String, PendingSyncChange> pending = {};
  final Set<String> sourceIds = {};
  final Map<String, Map<String, dynamic>> _resolved = {};

  Map<String, dynamic> resolve(String type, String id,
      {bool requireCache = false}) {
    final key = '$type:$id';
    if (requireCache && !cached.containsKey(key)) {
      _fail(key, 'required dependency is not cached');
    }
    final change = pending[key];
    if (change?.action == 'delete') {
      _fail(key, 'required node is pending deletion');
    }
    if (_resolved.containsKey(key)) return _resolved[key]!;
    final row = cached[key];
    if (row == null && change == null) _fail(key, 'source data is missing');
    final base = row == null ? <String, dynamic>{} : _cachedPayload(type, row);
    final patch = change?.data ?? const <String, dynamic>{};
    if (type == 'photo' && row != null) {
      for (final field in [
        'source',
        'type',
        'url',
        'record_id',
        'record_type'
      ]) {
        if (patch.containsKey(field) && patch[field] != base[field]) {
          _fail(key, 'pending photo changes immutable $field');
        }
      }
      if (patch.containsKey('created_at') &&
          _timestamp(patch['created_at'], '$key.created_at') !=
              _timestamp(base['created_at'], '$key.created_at')) {
        _fail(key, 'pending photo changes immutable created_at');
      }
    }
    // A newer cached full row wins over an older queued request, including
    // explicit null and []. Otherwise a sparse patch overlays the cached row.
    final newerCache = change != null &&
        base['updated_at'] != null &&
        _timestamp(base['updated_at'], '$key.updated_at')
            .isAfter(change.updatedAt);
    final data = <String, dynamic>{
      if (newerCache) ...patch,
      ...base,
      if (!newerCache) ...patch,
      'id': id,
      if (type != 'pet') 'pet_id': petId,
    };
    _validatePayload(type, data, key);
    // Pet.toJson uses the API's empty species representation for nullable cache.
    if (type == 'pet' && data['species'] == null) data['species'] = '';
    return _resolved[key] = _freezeMap(data);
  }

  List<_Node> closure() {
    final roots = pending.entries
        .where((item) =>
            item.value.action != 'delete' && item.value.entityType != 'pet')
        .map((item) => item.key)
        .toSet();
    final selected = <String, _Node>{};
    final work = <_Node>[];
    _Node include(String type, String id, {bool dependency = false}) {
      final data = resolve(type, id, requireCache: dependency);
      final key = '$type:$id';
      if (selected.containsKey(key)) return selected[key]!;
      final node = _Node(type, id, data, roots.contains(key));
      selected[key] = node;
      work.add(node);
      return node;
    }

    for (final key in roots.toList()..sort()) {
      final change = pending[key]!;
      include(change.entityType, change.entityId);
    }
    for (var index = 0; index < work.length; index++) {
      final node = work[index];
      final data = node.data;
      if (node.type == 'event') {
        final parent = data['parent_task_id'];
        if (parent != null) {
          node.dependencies
              .add(include('event', parent as String, dependency: true).key);
        }
        if (data['record_type'] == 'online_lesson') {
          final audioId = _id(_map(data['metadata'], node.key)['audio_id'],
              '${node.key}.metadata.audio_id');
          final audio = include('photo', audioId, dependency: true);
          if (audio.data['type'] != 'audio' || audio.isAttachment) {
            _fail(node.key,
                'lesson dependency is not an independent audio photo');
          }
          node.dependencies.add(audio.key);
        }
      }
      if (node.isAttachment) {
        final record = include(
            data['record_type'] as String, data['record_id'] as String,
            dependency: true);
        if (!(record.data['images'] as List? ?? const [])
            .contains(data['url'])) {
          _fail(node.key, 'attachment URL is no longer in its owning record');
        }
        node.dependencies.add(record.key);
      } else if (_recordTypes.contains(node.type)) {
        final images = data['images'] as List? ?? const [];
        for (final item in cached.entries) {
          final row = item.value;
          if (!item.key.startsWith('photo:') ||
              row['source'] != 'record' ||
              row['recordType'] != node.type ||
              row['recordId'] != node.id ||
              pending[item.key]?.action == 'delete') {
            continue;
          }
          final url = _text(row['url'], '${item.key}.url');
          if (images.contains(url)) {
            include('photo', row['id'] as String, dependency: true);
          }
        }
      }
    }
    final origins = <String>{};
    for (final node in selected.values.where((node) => node.isAttachment)) {
      if (!origins.add(jsonEncode([
        node.data['record_type'],
        node.data['record_id'],
        node.data['url'],
      ]))) {
        _fail(node.key, 'ambiguous duplicate canonical attachment metadata');
      }
    }
    final result = <_Node>[];
    final remaining = Map<String, _Node>.of(selected);
    final emitted = <String>{};
    int priority(_Node node) => node.type == 'photo' && !node.isAttachment
        ? 0
        : node.isAttachment
            ? 3
            : node.type == 'event' &&
                    (node.data['event_category'] == 'checkin_task' ||
                        selected.values.any(
                            (other) => other.dependencies.contains(node.key)))
                ? 1
                : 2;
    while (remaining.isNotEmpty) {
      final ready = remaining.values
          .where((node) => node.dependencies.every(emitted.contains))
          .toList()
        ..sort((a, b) {
          final order = priority(a).compareTo(priority(b));
          return order == 0 ? a.key.compareTo(b.key) : order;
        });
      if (ready.isEmpty) {
        _fail('dependencies', 'cycle in ${remaining.keys.join(', ')}');
      }
      final node = ready.first;
      result.add(node);
      emitted.add(node.key);
      remaining.remove(node.key);
    }
    return List.unmodifiable(result);
  }
}

const _recordTypes = {'weight', 'expense', 'event'};
const _common = {'id', 'created_at', 'updated_at'};
const _record = {'pet_id', 'date', 'notes', 'images'};
const _fields = <String, Set<String>>{
  'pet': {
    ..._common,
    'name',
    'type',
    'species',
    'color',
    'gender',
    'birth_date',
    'contract_date',
    'acquisition_price',
    'profile_field_order',
    'hidden_profile_fields',
    'custom_profile_fields',
    'band_number',
    'birthplace',
    'breeder',
    'avatar_url',
    'cover_url',
    'notes',
    'personality_tags',
    'habit_tags',
    'neutered',
    'allergies',
    'medical_history',
  },
  'weight': {..._common, ..._record, 'weight', 'unit'},
  'expense': {..._common, ..._record, 'amount', 'category'},
  'event': {
    ..._common,
    ..._record,
    'record_type',
    'description',
    'metadata',
    'tag_ids',
    'event_category',
    'recurrence_type',
    'recurrence_interval',
    'reminder_time',
    'total_checkins',
    'missed_count',
    'streak',
    'last_checkin_date',
    'parent_task_id',
    'checkin_date',
    'next_due_date',
  },
  'photo': {
    ..._common,
    'pet_id',
    'name',
    'url',
    'type',
    'source',
    'record_id',
    'record_type',
    'category',
    'tags',
    'mime_type',
    'size_bytes',
    'duration_seconds',
    'storage_key',
    'metadata',
    'is_favorite',
    'taken_at',
  },
};
const _jsonColumns = {
  'images': 'imagesJson',
  'metadata': 'metadataJson',
  'tag_ids': 'tagIdsJson',
  'tags': 'tagsJson',
  'personality_tags': 'personalityTagsJson',
  'habit_tags': 'habitTagsJson',
  'profile_field_order': 'profileFieldOrderJson',
  'hidden_profile_fields': 'hiddenProfileFieldsJson',
  'custom_profile_fields': 'customProfileFieldsJson',
};

Map<String, dynamic> _cachedPayload(String type, Map<String, dynamic> row) {
  final result = <String, dynamic>{};
  final allowed = <String>{};
  for (final column in ['createdAt', if (type != 'photo') 'updatedAt']) {
    if (!row.containsKey(column)) {
      _fail(
          '$type:${row['id']}.$column', 'required cached timestamp is missing');
    }
  }
  for (final field in _fields[type]!) {
    final segments = field.split('_');
    final column = _jsonColumns[field] ??
        segments.first +
            segments
                .skip(1)
                .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
                .join();
    allowed.add(column);
    if (!row.containsKey(column)) continue;
    final value = row[column];
    if (field == 'created_at' || field == 'updated_at') {
      // Drift's ISO serializer retains local wall time for offset-less values.
      final text = _text(value, '$type.${row['id']}.$column');
      _timestamp(text, '$type.${row['id']}.$column');
      result[field] = DateTime.parse(text).toUtc().toIso8601String();
    } else {
      result[field] = _jsonColumns.containsKey(field) && value != null
          ? jsonDecode(_text(value, '$type.${row['id']}.$column'))
          : value;
    }
  }
  _keys(row, allowed, '$type:${row['id']} cached row');
  return result;
}

void _validatePayload(String type, Map<String, dynamic> data, String path,
    {bool attachment = false}) {
  _keys(data, _fields[type]!, path);
  _json(data, path, immutable: false);
  if (!attachment) _id(data['id'], '$path.id');
  if (type != 'pet') _id(data['pet_id'], '$path.pet_id');
  for (final field in ['created_at', 'updated_at']) {
    if (data.containsKey(field)) _timestamp(data[field], '$path.$field');
  }
  void requiredText(String field, {bool empty = false}) {
    if (empty) {
      if (data[field] is! String) _fail('$path.$field', 'expected string');
    } else {
      _text(data[field], '$path.$field');
    }
  }

  for (final field in [
    'notes',
    'color',
    'species',
    'birth_date',
    'contract_date',
    'band_number',
    'birthplace',
    'breeder',
    'avatar_url',
    'cover_url',
    'allergies',
    'medical_history',
    'reminder_time',
    'last_checkin_date',
    'parent_task_id',
    'checkin_date',
    'next_due_date',
    'record_id',
    'mime_type',
    'storage_key',
    'taken_at'
  ]) {
    if (data.containsKey(field)) _nullableText(data[field], '$path.$field');
  }
  for (final field in [
    'images',
    'tags',
    'tag_ids',
    'personality_tags',
    'habit_tags'
  ]) {
    if (data[field] != null) _strings(data[field], '$path.$field');
  }
  if (data['metadata'] != null) _map(data['metadata'], '$path.metadata');
  if (type == 'pet') {
    for (final field in ['name', 'type', 'gender']) {
      requiredText(field);
    }
    for (final field in ['personality_tags', 'habit_tags']) {
      _strings(data[field], '$path.$field');
    }
    final acquisition = data['acquisition_price'];
    if (acquisition != null &&
        (acquisition is! num || !validAcquisitionPrice(acquisition))) {
      _fail('$path.acquisition_price', 'expected finite nonnegative number');
    }
    for (final field in ['profile_field_order', 'hidden_profile_fields']) {
      if (data.containsKey(field)) _strings(data[field], '$path.$field');
    }
    if (data.containsKey('custom_profile_fields')) {
      final fields = data['custom_profile_fields'];
      if (fields is! List || fields.length > 128) {
        _fail('$path.custom_profile_fields', 'expected list');
      }
      final seen = <String>{};
      for (final item in fields) {
        final custom = _map(item, '$path.custom_profile_fields');
        _keys(
            custom, {'id', 'title', 'content'}, '$path.custom_profile_fields');
        final id = _text(custom['id'], '$path.custom_profile_fields.id');
        if (id.length > 128 || !seen.add(id)) {
          _fail('$path.custom_profile_fields.id', 'duplicate or invalid ID');
        }
        final title =
            _text(custom['title'], '$path.custom_profile_fields.title');
        if (title.runes.length > 80 ||
            custom['content'] is! String ||
            (custom['content'] as String).runes.length > 2000) {
          _fail('$path.custom_profile_fields.content', 'expected text');
        }
      }
    }
    if (data['neutered'] != null) _boolean(data['neutered'], '$path.neutered');
  } else if (_recordTypes.contains(type)) {
    requiredText('date');
    _date(data['date'], '$path.date');
    if (type == 'weight' || type == 'expense') {
      final field = type == 'weight' ? 'weight' : 'amount';
      final value = data[field];
      if (value is! num || !value.isFinite) {
        _fail('$path.$field', 'expected finite number');
      }
      requiredText(type == 'weight' ? 'unit' : 'category');
    } else {
      requiredText('record_type');
      requiredText('description', empty: true);
      for (final field in ['event_category', 'recurrence_type']) {
        requiredText(field);
      }
      _positive(data['recurrence_interval'], '$path.recurrence_interval');
      for (final field in ['total_checkins', 'missed_count', 'streak']) {
        _nonNegative(data[field], '$path.$field');
      }
      if (data['parent_task_id'] != null) {
        _id(data['parent_task_id'], '$path.parent_task_id');
      }
      if (data['record_type'] == 'online_lesson') {
        _id(_map(data['metadata'], '$path.metadata')['audio_id'],
            '$path.metadata.audio_id');
      }
    }
  } else if (type == 'photo') {
    requiredText('name', empty: true);
    requiredText('url');
    if (!const {'image', 'video', 'audio'}.contains(data['type']) ||
        !const {'manual', 'course', 'record'}.contains(data['source'])) {
      _fail(path, 'invalid photo type or source');
    }
    _boolean(data['is_favorite'], '$path.is_favorite');
    for (final field in ['size_bytes', 'duration_seconds']) {
      if (data[field] != null) _nonNegative(data[field], '$path.$field');
    }
    if (data['category'] != null) {
      _nullableText(data['category'], '$path.category');
    }
    if (data['metadata'] is Map) {
      for (final field in ['thumbnail_url', 'thumbnail_storage_key']) {
        _nullableText(
            (data['metadata'] as Map)[field], '$path.metadata.$field');
      }
    }
    if (data['source'] == 'record') {
      _id(data['record_id'], '$path.record_id');
      if (!_recordTypes.contains(data['record_type']) ||
          data['type'] == 'audio') {
        _fail(path, 'invalid record attachment origin');
      }
    } else if (data['record_id'] != null || data['record_type'] != null) {
      _fail(path, 'independent photo cannot claim a record');
    }
  }
}

Set<String> _mediaUrls(List<PetRestorationEntry> entries, String petId,
    {String? localNamespace}) {
  final result = <String>{};
  void include(Object? value, String path, {bool profile = false}) {
    if (profile && (value == null || value == '')) return;
    final url = _text(value, path);
    if (url.trimLeft().toLowerCase().startsWith('local-media:')) {
      final match =
          RegExp(r'^local-media://([a-f0-9]{64})/([a-f0-9]{32})\.([a-z0-9]+)$')
              .firstMatch(url);
      if (match == null ||
          localNamespace == null ||
          match[1] != localNamespace) {
        _fail(path, 'local media requires an exact account-bound reference');
      }
      result.add(url);
      return;
    }
    final uri = Uri.tryParse(url);
    if (uri == null ||
        url.trim() != url ||
        url.contains('\\') ||
        (!url.startsWith('/') &&
            !const {'http', 'https'}.contains(uri.scheme)) ||
        (url.startsWith('/') && url.startsWith('//')) ||
        (uri.hasScheme && (uri.host.isEmpty || uri.userInfo.isNotEmpty))) {
      _fail(path, 'media URL is not a persisted readable reference');
    }
    final parts = _uploadParts(url);
    if (parts != null) {
      if (uri.hasQuery || uri.hasFragment) {
        _fail(path, 'private media has a transient read grant');
      }
      _sourceUploadOwner(parts, petId, path);
      result.add(url);
    } else if (!profile) {
      result.add(url);
    }
  }

  for (final entry in entries) {
    if (entry.type == 'pet') {
      include(entry.data['avatar_url'], '${entry.key}.avatar_url',
          profile: true);
      include(entry.data['cover_url'], '${entry.key}.cover_url', profile: true);
    } else if (entry.type == 'photo') {
      include(entry.data['url'], '${entry.key}.url');
    } else {
      for (final url in entry.data['images'] as List? ?? const []) {
        include(url, '${entry.key}.images');
      }
    }
  }
  return result;
}

List<String>? _uploadParts(String url) {
  final uri = Uri.tryParse(url);
  if (uri == null) return null;
  if (!uri.path.startsWith('/uploads/')) {
    if (url.contains('/uploads/')) {
      _fail('media', 'ambiguous private upload path');
    }
    return null;
  }
  final parts = uri.pathSegments.skip(1).toList();
  final component = RegExp(r'^[A-Za-z0-9][A-Za-z0-9._-]{0,254}$');
  if (uri.path.length > 1024 ||
      url.contains('%') ||
      url.contains('\\') ||
      RegExp(r'(?:^|/)\.{1,2}(?:/|[?#]|$)').hasMatch(url) ||
      parts.length < 3 ||
      parts.any((part) =>
          !component.hasMatch(part) ||
          part.contains('..') ||
          part.endsWith('.'))) {
    _fail('media', 'malformed private upload path');
  }
  return parts;
}

// Namespace validation is not authorization. Every accepted upload, including
// a global preset, must still be read with the current account's media grant.
String? _sourceUploadOwner(List<String> parts, String petId, String path) {
  if (parts.first == 'accounts') {
    if (parts.length != 3 ||
        !RegExp(r'^[0-9a-f]{32}(?:\.[A-Za-z0-9]{1,16}|\.thumb\.jpg)?$')
            .hasMatch(parts.last)) {
      _fail(path, 'malformed imported account media path');
    }
    return parts[1];
  }
  if (parts.first == 'defaults') {
    final accountPreset = parts.length == 4 && parts[1] == 'accounts';
    final globalPreset = parts.length == 3 && parts[1] == 'global';
    final filename = parts.last.split('.');
    if ((!accountPreset && !globalPreset) ||
        filename.length != 2 ||
        !RegExp(r'^[0-9a-f]{32}$').hasMatch(filename.first) ||
        !const {'png', 'jpg', 'jpeg', 'webp', 'gif', 'svg'}
            .contains(filename.last.toLowerCase())) {
      _fail(path, 'malformed preset media path');
    }
    return accountPreset ? parts[2] : null;
  }
  if (parts.length != 3 || parts[1] != petId) {
    _fail(path, 'private media has the wrong pet or an unknown namespace');
  }
  return parts.first;
}

String _canonicalPath(Object? value, String petId, String path) {
  final url = _text(value, path);
  final uri = Uri.tryParse(url);
  final parts = _uploadParts(url);
  if (!url.startsWith('/uploads/') ||
      uri == null ||
      uri.hasQuery ||
      uri.hasFragment ||
      parts == null ||
      parts.length != 3 ||
      const {'accounts', 'defaults'}.contains(parts.first) ||
      parts[1] != petId) {
    _fail(path, 'expected a canonical upload for the destination pet');
  }
  return url.substring('/uploads/'.length);
}

void _canonicalUpload(Map<String, dynamic> data, String petId, String path) {
  final key = _canonicalPath(data['url'], petId, '$path.url');
  if (data['storage_key'] != key) _fail(path, 'canonical storage key mismatch');
  _text(data['mime_type'], '$path.mime_type');
  _positive(data['size_bytes'], '$path.size_bytes');
  final thumbnail = data['thumbnail_url'];
  final thumbnailKey = data['thumbnail_storage_key'];
  if (thumbnail == null) {
    if (thumbnailKey != null) _fail(path, 'thumbnail key has no URL');
  } else {
    if (_canonicalPath(thumbnail, petId, '$path.thumbnail_url') !=
            thumbnailKey ||
        _uploadParts(thumbnail as String)!.first !=
            _uploadParts(data['url'] as String)!.first) {
      _fail(path, 'thumbnail identity or ownership mismatch');
    }
  }
}

Never _fail(String path, String message) =>
    throw FormatException('$path: $message');
String _text(Object? value, String path) {
  if (value is! String || value.trim().isEmpty) {
    _fail(path, 'expected nonempty string');
  }
  return value;
}

String _id(Object? value, String path) {
  final id = _text(value, path);
  if (id.trim() != id || id.contains(RegExp(r'[\x00-\x1f\x7f]'))) {
    _fail(path, 'invalid identity');
  }
  return id;
}

String _entityType(Object? value, String path) {
  final type = _text(value, path);
  if (!_fields.containsKey(type)) _fail(path, 'unsupported entity type');
  return type;
}

void _nullableText(Object? value, String path) {
  if (value != null && value is! String) _fail(path, 'expected string or null');
}

bool _boolean(Object? value, String path) {
  if (value is! bool) _fail(path, 'expected boolean');
  return value;
}

int _nonNegative(Object? value, String path) {
  if (value is! int || value < 0) _fail(path, 'expected nonnegative integer');
  return value;
}

int _positive(Object? value, String path) {
  final number = _nonNegative(value, path);
  if (number == 0) _fail(path, 'expected positive integer');
  return number;
}

DateTime _timestamp(Object? value, String path) {
  final text = _text(value, path);
  _date(text, path);
  if (!RegExp(
          r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d{1,6})?(?:Z|[+-]\d{2}:?\d{2})?$')
      .hasMatch(text)) {
    _fail(path, 'expected an ISO timestamp with seconds');
  }
  // Offset-less API timestamps are UTC, never the retry device's local zone.
  return DateTime.parse(
          RegExp(r'(Z|[+-]\d{2}:?\d{2})$').hasMatch(text) ? text : '${text}Z')
      .toUtc();
}

void _date(Object? value, String path) {
  final text = _text(value, path);
  final match =
      RegExp(r'^(\d{4})-(\d{2})-(\d{2})(?:[T ](\d{2}):(\d{2})(?::(\d{2}))?)?')
          .firstMatch(text);
  if (match == null || DateTime.tryParse(text) == null) {
    _fail(path, 'invalid ISO date');
  }
  final year = int.parse(match[1]!);
  final month = int.parse(match[2]!);
  final day = int.parse(match[3]!);
  final normalized = DateTime.utc(year, month, day);
  if (normalized.year != year ||
      normalized.month != month ||
      normalized.day != day ||
      int.parse(match[4] ?? '0') > 23 ||
      int.parse(match[5] ?? '0') > 59 ||
      int.parse(match[6] ?? '0') > 59) {
    _fail(path, 'date contains overflowing components');
  }
}

List<dynamic> _list(Object? value, String path) {
  if (value is! List) _fail(path, 'expected array');
  return value;
}

List<String> _strings(Object? value, String path) => [
      for (final item in _list(value, path)) _id(item, path),
    ];
Set<String> _uniqueStrings(Object? value, String path) {
  final values = _strings(value, path);
  if (values.toSet().length != values.length) _fail(path, 'duplicate values');
  return values.toSet();
}

Map<String, dynamic> _map(Object? value, String path) {
  if (value is! Map || value.keys.any((key) => key is! String)) {
    _fail(path, 'expected object with string keys');
  }
  return Map<String, dynamic>.from(value);
}

void _keys(Map<String, dynamic> value, Set<String> allowed, String path,
    {bool exact = false}) {
  if (value.keys.any((key) => !allowed.contains(key)) ||
      (exact && !allowed.every(value.containsKey))) {
    _fail(path, 'unexpected or missing fields');
  }
}

bool _sameSet(Set<String> a, Set<String> b) =>
    a.length == b.length && a.containsAll(b);
bool _sameList(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

dynamic _json(Object? value, String path,
    {required bool immutable, int depth = 0}) {
  if (depth > 100) _fail(path, 'cyclic or excessively nested JSON');
  if (value == null || value is String || value is bool || value is int) {
    return value;
  }
  if (value is double && value.isFinite) return value;
  if (value is List) {
    final list = [
      for (final item in value)
        _json(item, path, immutable: immutable, depth: depth + 1)
    ];
    return immutable ? List<dynamic>.unmodifiable(list) : list;
  }
  if (value is Map) {
    final map = _map(value, path).map((key, item) => MapEntry(key,
        _json(item, '$path.$key', immutable: immutable, depth: depth + 1)));
    return immutable ? Map<String, dynamic>.unmodifiable(map) : map;
  }
  _fail(path, 'value is not losslessly JSON serializable');
}

Map<String, dynamic> _freezeMap(Map<String, dynamic> value) =>
    _json(value, 'data', immutable: true) as Map<String, dynamic>;
Map<String, dynamic> _copyMap(Map<String, dynamic> value) =>
    _json(value, 'data', immutable: false) as Map<String, dynamic>;
