import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/photo.dart';
import '../models/user_tag.dart';
import '../repositories/photo_repository.dart';
import '../repositories/photo_repository_provider.dart'
    if (dart.library.io) '../repositories/photo_repository_provider_io.dart';
import '../services/sync_change_builder.dart';
import '../utils/record_projection.dart';
import '../utils/media_resolver.dart';
import '../utils/taxonomy_resolver.dart';
import '../utils/user_facing_error.dart';
import 'data_mode_provider.dart';
import 'pet_providers.dart';
import 'pet_config_provider.dart';
import 'session_providers.dart';
import 'account_storage_providers.dart';
import 'unified_records_provider.dart';
import 'user_tag_providers.dart';

final photoTaxonomyProvider = Provider<TaxonomyResolver>((ref) {
  return TaxonomyResolver(ref.watch(petConfigProvider).config,
      userTags: ref.watch(userTagsProvider).valueOrNull ?? const []);
});

final photoRepositoryProvider = Provider<PhotoRepository>((ref) {
  return createPhotoRepository(ref);
});

enum PhotoViewMode { grid, timeline, waterfall }

enum PhotoSourceFilter { all, manual, record }

enum PhotoTimeScope { month, quarter, year, all }

class PhotoTagInfo {
  const PhotoTagInfo({
    required this.name,
    required this.label,
    required this.color,
    required this.count,
  });

  final String name;
  final String label;
  final int color;
  final int count;
}

class PhotoState {
  const PhotoState({
    this.petId,
    this.photos = const [],
    this.loading = false,
    this.error,
    this.searchQuery = '',
    this.sourceFilter = PhotoSourceFilter.all,
    this.activeTags = const [],
    this.timeScope = PhotoTimeScope.all,
    this.currentMonth = 1,
    this.currentYear = 2026,
    this.displayCount = 30,
    this.viewMode = PhotoViewMode.grid,
  });

  final String? petId;
  final List<PetPhoto> photos;
  final bool loading;
  final String? error;
  final String searchQuery;
  final PhotoSourceFilter sourceFilter;
  final List<String> activeTags;
  final PhotoTimeScope timeScope;
  final int currentMonth;
  final int currentYear;
  final int displayCount;
  final PhotoViewMode viewMode;

  PhotoState copyWith({
    String? petId,
    List<PetPhoto>? photos,
    bool? loading,
    String? error,
    String? searchQuery,
    PhotoSourceFilter? sourceFilter,
    List<String>? activeTags,
    PhotoTimeScope? timeScope,
    int? currentMonth,
    int? currentYear,
    int? displayCount,
    PhotoViewMode? viewMode,
  }) {
    return PhotoState(
      petId: petId ?? this.petId,
      photos: photos ?? this.photos,
      loading: loading ?? this.loading,
      error: error,
      searchQuery: searchQuery ?? this.searchQuery,
      sourceFilter: sourceFilter ?? this.sourceFilter,
      activeTags: activeTags ?? this.activeTags,
      timeScope: timeScope ?? this.timeScope,
      currentMonth: currentMonth ?? this.currentMonth,
      currentYear: currentYear ?? this.currentYear,
      displayCount: displayCount ?? this.displayCount,
      viewMode: viewMode ?? this.viewMode,
    );
  }

  List<PetPhoto> filteredPhotos(TaxonomyResolver taxonomy) {
    var result = albumPhotos;
    if (sourceFilter != PhotoSourceFilter.all) {
      final source =
          sourceFilter == PhotoSourceFilter.manual ? 'manual' : 'record';
      result = result.where((photo) => photo.source == source).toList();
    }
    if (activeTags.isNotEmpty) {
      result = result
          .where(
            (photo) => activeTags.any(
              (tag) => photo.tags.any(
                (photoTag) =>
                    taxonomy.photoTagId(photoTag) == taxonomy.photoTagId(tag),
              ),
            ),
          )
          .toList();
    }
    if (timeScope != PhotoTimeScope.all) {
      result = result.where(_isInCurrentScope).toList();
    }
    final query = searchQuery.trim().toLowerCase();
    if (query.isNotEmpty) {
      result = result.where((photo) {
        return photoDisplayName(photo, taxonomy)
                .toLowerCase()
                .contains(query) ||
            photo.tags.any((tag) =>
                tag.toLowerCase().contains(query) ||
                taxonomy.photoTagLabel(tag).toLowerCase().contains(query));
      }).toList();
    }
    return result;
  }

  List<PetPhoto> displayedPhotos(TaxonomyResolver taxonomy) =>
      filteredPhotos(taxonomy).take(displayCount).toList();
  bool hasMore(TaxonomyResolver taxonomy) =>
      displayCount < filteredPhotos(taxonomy).length;
  List<PetPhoto> get albumPhotos => photos
      .where((photo) => photo.type == 'image' || photo.type == 'video')
      .toList();
  int get totalCount => albumPhotos.length;
  int get videoCount => albumPhotos.where((photo) => photo.isVideo).length;
  int get favoriteCount =>
      albumPhotos.where((photo) => photo.isFavorite).length;
  int get thisMonthCount {
    final now = DateTime.now();
    return albumPhotos
        .where((photo) =>
            photo.createdAt.year == now.year &&
            photo.createdAt.month == now.month)
        .length;
  }

  List<PhotoTagInfo> tagsWithInfo(TaxonomyResolver taxonomy) {
    final counts = <String, int>{};
    final labels = <String, String>{};
    final colors = <String, int>{};
    for (final tag in taxonomy.fixedPhotoTags) {
      counts[tag.id] = 0;
      labels[tag.id] = tag.label;
      colors[tag.id] = taxonomy.colorOf('photo_tags', tag.id).toARGB32();
    }
    for (final photo in albumPhotos) {
      for (final id in photo.tags.map(taxonomy.photoTagId).toSet()) {
        counts[id] = (counts[id] ?? 0) + 1;
        labels[id] = taxonomy.photoTagLabel(id);
        colors[id] = taxonomy
            .photoTagColor(
              id,
              fallback: Color(tagColor(id)),
            )
            .toARGB32();
      }
    }
    for (final tag in taxonomy.userTags.where((tag) =>
        tag.scope == UserTagScope.photo && tag.enabled && !tag.isDeleted)) {
      counts.putIfAbsent(tag.id, () => 0);
      labels.putIfAbsent(tag.id, () => tag.name);
      colors.putIfAbsent(
          tag.id,
          () => taxonomy
              .photoTagColor(tag.id, fallback: Color(tagColor(tag.id)))
              .toARGB32());
    }
    final tags = counts.entries
        .map(
          (entry) => PhotoTagInfo(
            name: entry.key,
            label: labels[entry.key] ?? entry.key,
            count: entry.value,
            color: colors[entry.key] ?? tagColor(entry.key),
          ),
        )
        .toList();
    tags.sort((a, b) => b.count.compareTo(a.count));
    return tags;
  }

  Map<String, List<PetPhoto>> byMonth(TaxonomyResolver taxonomy) {
    final grouped = <String, List<PetPhoto>>{};
    for (final photo in filteredPhotos(taxonomy)) {
      final key =
          '${photo.createdAt.year}-${photo.createdAt.month.toString().padLeft(2, '0')}';
      grouped.putIfAbsent(key, () => []).add(photo);
    }
    return grouped;
  }

  bool _isInCurrentScope(PetPhoto photo) {
    final date = photo.createdAt;
    if (timeScope == PhotoTimeScope.month) {
      return date.year == currentYear && date.month == currentMonth;
    }
    if (timeScope == PhotoTimeScope.quarter) {
      final q = ((currentMonth - 1) ~/ 3) + 1;
      final photoQ = ((date.month - 1) ~/ 3) + 1;
      return date.year == currentYear && photoQ == q;
    }
    if (timeScope == PhotoTimeScope.year) {
      return date.year == currentYear;
    }
    return true;
  }
}

class PhotoNotifier extends StateNotifier<PhotoState> {
  PhotoNotifier(this._ref, this._repository)
      : super(PhotoState(
            currentMonth: DateTime.now().month,
            currentYear: DateTime.now().year));

  final Ref _ref;
  final PhotoRepository _repository;
  List<PetPhoto> _persisted = const [];
  List<PetPhoto> _projected = const [];
  int _loadRevision = 0;
  int _contextRevision = 0;
  final _mutating = <String>{};

  bool _isCurrent(String petId, int revision) =>
      mounted && state.petId == petId && revision == _contextRevision;

  Future<void> load(String? petId, {bool forceRefresh = false}) async {
    if (petId == null) {
      _loadRevision++;
      _contextRevision++;
      _persisted = const [];
      _projected = const [];
      state = PhotoState(
          currentMonth: state.currentMonth, currentYear: state.currentYear);
      return;
    }
    if (!forceRefresh &&
        state.petId == petId &&
        (state.loading || _persisted.isNotEmpty)) {
      return;
    }
    if (state.petId != petId) {
      _contextRevision++;
      _persisted = const [];
      _projected = const [];
      state = PhotoState(
          petId: petId,
          currentMonth: state.currentMonth,
          currentYear: state.currentYear);
    }
    final revision = ++_loadRevision;
    state = state.copyWith(loading: true, error: null);
    try {
      final photos = await _repository.listPhotos(petId);
      if (!mounted || revision != _loadRevision) return;
      _persisted = photos.where((photo) => photo.petId == petId).toList();
      state = state.copyWith(
        photos: _combinedPhotos(),
        loading: false,
      );
    } catch (error) {
      if (!mounted || revision != _loadRevision) return;
      state = state.copyWith(
        loading: false,
        error: userFacingError(error, fallback: '相册加载失败，请稍后重试'),
      );
    }
  }

  Future<PetPhoto?> addPhoto(PetPhoto photo) async {
    final petId = state.petId;
    if (petId == null || photo.petId != petId) return null;
    final revision = _contextRevision;
    final created = await _repository.createPhoto(petId, photo);
    if (!_isCurrent(petId, revision)) return null;
    await _enqueuePhotoChange(created, 'create');
    if (!_isCurrent(petId, revision)) return null;
    _replacePhoto(created);
    return created;
  }

  Future<void> deletePhoto(PetPhoto photo) async {
    final petId = state.petId;
    if (petId == null ||
        photo.petId != petId ||
        photo.isRecordAttachment ||
        !_mutating.add(photo.id)) {
      return;
    }
    final revision = _contextRevision;
    try {
      await _repository.deletePhoto(petId, photo.id);
      if (!_isCurrent(petId, revision)) return;
      await _enqueuePhotoChange(photo, 'delete');
      if (!_isCurrent(petId, revision)) return;
      _loadRevision++;
      _persisted = _persisted.where((item) => item.id != photo.id).toList();
      state = state.copyWith(photos: _combinedPhotos(), loading: false);
    } finally {
      _mutating.remove(photo.id);
    }
  }

  Future<void> toggleFavorite(PetPhoto photo) async {
    final current =
        state.photos.where((item) => item.id == photo.id).firstOrNull;
    if (current == null) return;
    await _savePhoto(current.copyWith(isFavorite: !current.isFavorite));
  }

  Future<void> addTag(String id, String tag) async {
    final photo = state.photos.where((item) => item.id == id).firstOrNull;
    final taxonomy = _ref.read(photoTaxonomyProvider);
    final idTag = taxonomy.photoTagId(tag);
    if (photo == null || photo.tags.map(taxonomy.photoTagId).contains(idTag)) {
      return;
    }
    await _updatePhotoTags(photo, [...photo.tags, idTag]);
  }

  Future<void> removeTag(String id, String tag) async {
    final photo = state.photos.where((item) => item.id == id).firstOrNull;
    if (photo == null) return;
    final taxonomy = _ref.read(photoTaxonomyProvider);
    if (taxonomy.isFixedPhotoTag(tag)) return;
    await _updatePhotoTags(
        photo,
        photo.tags
            .where(
                (item) => taxonomy.photoTagId(item) != taxonomy.photoTagId(tag))
            .toList());
  }

  Future<void> _updatePhotoTags(PetPhoto photo, List<String> tags) async {
    final taxonomy = _ref.read(photoTaxonomyProvider);
    await _savePhoto(
        photo.copyWith(tags: tags.map(taxonomy.photoTagId).toSet().toList()));
  }

  Future<void> _savePhoto(PetPhoto photo) async {
    final petId = state.petId;
    if (petId == null || photo.petId != petId || !_mutating.add(photo.id)) {
      return;
    }
    final revision = _contextRevision;
    try {
      final persisted = _persisted.any((item) => item.id == photo.id);
      var updated = persisted
          ? await _repository.updatePhoto(petId, photo)
          : await _repository.createPhoto(petId, photo);
      if (!_isCurrent(petId, revision)) return;
      // Registering an attachment returns its canonical ID without editing it.
      if (!persisted && photo.isRecordAttachment) {
        updated = await _repository.updatePhoto(
          petId,
          updated.copyWith(isFavorite: photo.isFavorite, tags: photo.tags),
        );
        if (!_isCurrent(petId, revision)) return;
      }
      await _enqueuePhotoChange(updated, persisted ? 'update' : 'create');
      if (!_isCurrent(petId, revision)) return;
      _replacePhoto(updated);
    } finally {
      _mutating.remove(photo.id);
    }
  }

  void _replacePhoto(PetPhoto updated) {
    _loadRevision++;
    _persisted = [
      updated,
      ..._persisted.where((photo) => photo.id != updated.id)
    ];
    state = state.copyWith(photos: _combinedPhotos(), loading: false);
  }

  Future<void> _enqueuePhotoChange(PetPhoto photo, String action) async {
    if (!mounted) throw StateError('登录账号已变更，请重试');
    final session = _ref.read(sessionProvider);
    if (kIsWeb || !_ref.read(dataModeProvider).isReal) {
      return;
    }
    await _ref.read(syncChangeStoreProvider).enqueue(
          photoSyncChange(photo: photo, action: action),
          isCurrentSession: () =>
              mounted && identical(_ref.read(sessionProvider), session),
        );
  }

  void setSearchQuery(String value) {
    state = state.copyWith(searchQuery: value, displayCount: 30);
  }

  void setSourceFilter(PhotoSourceFilter filter) {
    state = state.copyWith(sourceFilter: filter, displayCount: 30);
  }

  void toggleTag(String tag) {
    final tags = [...state.activeTags];
    tags.contains(tag) ? tags.remove(tag) : tags.add(tag);
    state = state.copyWith(activeTags: tags, displayCount: 30);
  }

  void clearTagFilter() {
    state = state.copyWith(activeTags: const [], displayCount: 30);
  }

  void setTimeScope(PhotoTimeScope scope) {
    state = state.copyWith(timeScope: scope, displayCount: 30);
  }

  void setViewMode(PhotoViewMode mode) {
    state = state.copyWith(viewMode: mode);
  }

  void previousPeriod() {
    if (state.timeScope == PhotoTimeScope.year) {
      state = state.copyWith(currentYear: state.currentYear - 1);
      return;
    }
    final next = DateTime(state.currentYear, state.currentMonth - 1);
    state = state.copyWith(currentYear: next.year, currentMonth: next.month);
  }

  void nextPeriod() {
    if (state.timeScope == PhotoTimeScope.year) {
      state = state.copyWith(currentYear: state.currentYear + 1);
      return;
    }
    final next = DateTime(state.currentYear, state.currentMonth + 1);
    state = state.copyWith(currentYear: next.year, currentMonth: next.month);
  }

  void goToLatest() {
    if (state.photos.isEmpty) return;
    final latest = [...state.photos]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final date = latest.first.createdAt;
    state = state.copyWith(
      currentYear: date.year,
      currentMonth: date.month,
      timeScope: PhotoTimeScope.month,
      displayCount: 30,
    );
  }

  void loadMore() {
    state = state.copyWith(displayCount: state.displayCount + 30);
  }

  void mergeRecordAttachments(List<PetPhoto> recordPhotos) {
    final current =
        recordPhotos.where((photo) => photo.petId == state.petId).toList();
    if (current.length == _projected.length &&
        Iterable<int>.generate(current.length).every((index) {
          final old = _projected[index];
          final next = current[index];
          return old.id == next.id &&
              old.url == next.url &&
              old.type == next.type &&
              old.name == next.name &&
              old.createdAt == next.createdAt &&
              listEquals(old.tags, next.tags);
        })) {
      return;
    }
    _projected = current;
    state = state.copyWith(photos: _combinedPhotos());
    if (_ref.read(dataModeProvider).isReal &&
        !state.loading &&
        state.petId != null) {
      unawaited(load(state.petId, forceRefresh: true));
    }
  }

  List<PetPhoto> _combinedPhotos() {
    final recordKeys = _persisted
        .where((photo) => photo.isRecordAttachment)
        .map(recordAttachmentKey)
        .toSet();
    return [
      ..._persisted,
      ..._projected
          .where((photo) => !recordKeys.contains(recordAttachmentKey(photo)))
    ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }
}

String recordAttachmentKey(PetPhoto photo) {
  final uri = Uri.tryParse(photo.url);
  final url =
      uri != null && uri.path.startsWith('/uploads/') ? uri.path : photo.url;
  return '${photo.petId}:${photo.recordType}:${photo.recordId}:$url';
}

String photoDisplayName(PetPhoto photo, TaxonomyResolver taxonomy) {
  if (photo.isRecordAttachment &&
      photo.recordType != null &&
      photo.name == '${photo.recordType} record') {
    return taxonomy.photoTagLabel(photo.recordType!);
  }
  return photo.name;
}

final photoStateProvider =
    StateNotifierProvider<PhotoNotifier, PhotoState>((ref) {
  ref.watch(sessionProvider.select((session) => session.token));
  return PhotoNotifier(ref, ref.watch(photoRepositoryProvider));
});

final recordAttachmentPhotosProvider = Provider<List<PetPhoto>>((ref) {
  final pet = ref.watch(petStateProvider).activePet;
  if (pet == null) return const [];
  return recordsToPhotos(pet.id, ref.watch(unifiedRecordsProvider));
});

List<PetPhoto> recordsToPhotos(String petId, List<UnifiedRecord> records) {
  final result = <PetPhoto>[];
  for (final record in records) {
    for (var index = 0; index < record.images.length; index++) {
      final url = record.images[index].trim();
      if (url.isEmpty) continue;
      result.add(
        PetPhoto(
          id: 'record-${record.id}-$index',
          petId: petId,
          name: '${_recordTypeLabel(record.type)}附件',
          url: url,
          type: isVideoMedia(url) ? 'video' : 'image',
          source: 'record',
          recordId: record.id,
          recordType: record.type,
          category: record.title,
          tags: _recordTags(record),
          isFavorite: false,
          createdAt: record.date,
        ),
      );
    }
  }
  return result;
}

List<String> _recordTags(UnifiedRecord record) {
  final tags = <String>[record.type];
  if (record.type != 'weight' && record.title.trim().isNotEmpty) {
    tags.add(record.title.trim());
  }
  if (record.type == 'event' &&
      (record.title.contains('体检') ||
          record.title.contains('疫苗') ||
          record.title.contains('医疗'))) {
    tags.add('医疗');
  }
  return tags.toSet().toList();
}

String _recordTypeLabel(String type) {
  return switch (type) {
    'weight' => '体重记录',
    'expense' => '花费记录',
    'event' => '事件记录',
    _ => '记录附件',
  };
}

int tagColor(String tag) {
  const palette = [
    0xFFFF8C42,
    0xFF10B981,
    0xFF3B82F6,
    0xFF8B5CF6,
    0xFFF59E0B,
    0xFFEC4899,
  ];
  final hash = tag.codeUnits.fold<int>(0, (sum, unit) => sum + unit);
  return palette[hash % palette.length];
}
