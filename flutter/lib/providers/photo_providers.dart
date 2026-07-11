import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/photo.dart';
import '../repositories/photo_repository.dart';
import '../repositories/photo_repository_provider.dart'
    if (dart.library.io) '../repositories/photo_repository_provider_io.dart';
import '../services/sync_change_builder.dart';
import '../services/sync_change_store.dart';
import '../utils/record_projection.dart';
import '../utils/taxonomy_resolver.dart';
import 'data_mode_provider.dart';
import 'pet_providers.dart';
import 'unified_records_provider.dart';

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
    this.customTags = const [],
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
  final List<String> customTags;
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
    List<String>? customTags,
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
      customTags: customTags ?? this.customTags,
      timeScope: timeScope ?? this.timeScope,
      currentMonth: currentMonth ?? this.currentMonth,
      currentYear: currentYear ?? this.currentYear,
      displayCount: displayCount ?? this.displayCount,
      viewMode: viewMode ?? this.viewMode,
    );
  }

  List<PetPhoto> filteredPhotos(TaxonomyResolver taxonomy) {
    var result = photos;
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
                    photoTag == tag || taxonomy.photoTagId(photoTag) == tag,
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
        return photo.name.toLowerCase().contains(query) ||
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
  int get totalCount => photos.length;
  int get videoCount => photos.where((photo) => photo.isVideo).length;
  int get favoriteCount => photos.where((photo) => photo.isFavorite).length;
  int get thisMonthCount {
    final now = DateTime.now();
    return photos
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
    for (final photo in photos) {
      for (final tag in photo.tags) {
        final id = taxonomy.photoTagId(tag);
        counts[id] = (counts[id] ?? 0) + 1;
        labels[id] = taxonomy.photoTagLabel(tag);
        colors[id] = taxonomy
            .colorOf(
              'photo_tags',
              id,
              fallback: Color(tagColor(id)),
            )
            .toARGB32();
      }
    }
    for (final tag in customTags) {
      counts.putIfAbsent(tag, () => 0);
      labels.putIfAbsent(tag, () => tag);
      colors.putIfAbsent(tag, () => tagColor(tag));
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
  PhotoNotifier(this._ref)
      : super(PhotoState(
            currentMonth: DateTime.now().month,
            currentYear: DateTime.now().year));

  final Ref _ref;

  Future<void> load(String? petId) async {
    if (petId == null) {
      state = state.copyWith(petId: null, photos: const [], loading: false);
      return;
    }
    if (state.petId == petId && state.photos.isNotEmpty) return;
    state = state.copyWith(petId: petId, loading: true, error: null);
    try {
      final photos = await _ref.read(photoRepositoryProvider).listPhotos(petId);
      state = state.copyWith(
        petId: petId,
        photos: photos,
        loading: false,
        displayCount: 30,
      );
    } catch (error) {
      state = state.copyWith(loading: false, error: error.toString());
    }
  }

  Future<PetPhoto?> addPhoto(PetPhoto photo) async {
    final petId = state.petId;
    if (petId == null) return null;
    final created =
        await _ref.read(photoRepositoryProvider).createPhoto(petId, photo);
    await _enqueuePhotoChange(created, 'create');
    state = state.copyWith(photos: [created, ...state.photos]);
    return created;
  }

  Future<void> deletePhoto(PetPhoto photo) async {
    final petId = state.petId;
    if (petId == null || photo.isRecordAttachment) return;
    await _ref.read(photoRepositoryProvider).deletePhoto(petId, photo.id);
    await _enqueuePhotoChange(photo, 'delete');
    state = state.copyWith(
      photos: state.photos.where((item) => item.id != photo.id).toList(),
    );
  }

  Future<void> toggleFavorite(PetPhoto photo) async {
    final petId = state.petId;
    if (petId == null) return;
    final updated = photo.copyWith(isFavorite: !photo.isFavorite);
    if (!photo.isRecordAttachment) {
      await _ref.read(photoRepositoryProvider).updatePhoto(petId, updated);
      await _enqueuePhotoChange(updated, 'update');
    }
    _replacePhoto(updated);
  }

  Future<void> addTag(String id, String tag) async {
    final photo = state.photos.where((item) => item.id == id).firstOrNull;
    if (photo == null || photo.tags.contains(tag)) return;
    await _updatePhotoTags(photo, [...photo.tags, tag]);
  }

  Future<void> removeTag(String id, String tag) async {
    final photo = state.photos.where((item) => item.id == id).firstOrNull;
    if (photo == null) return;
    await _updatePhotoTags(
        photo, photo.tags.where((item) => item != tag).toList());
  }

  Future<void> _updatePhotoTags(PetPhoto photo, List<String> tags) async {
    final petId = state.petId;
    if (petId == null) return;
    final updated = photo.copyWith(tags: tags);
    if (!photo.isRecordAttachment) {
      await _ref.read(photoRepositoryProvider).updatePhoto(petId, updated);
      await _enqueuePhotoChange(updated, 'update');
    }
    _replacePhoto(updated);
  }

  void _replacePhoto(PetPhoto updated) {
    state = state.copyWith(
      photos: [
        for (final photo in state.photos)
          photo.id == updated.id ? updated : photo,
      ],
    );
  }

  Future<void> _enqueuePhotoChange(PetPhoto photo, String action) async {
    if (!_ref.read(dataModeProvider).isReal || photo.isRecordAttachment) {
      return;
    }
    await const SyncChangeStore().enqueue(
      photoSyncChange(photo: photo, action: action),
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

  void addCustomTag(String tag) {
    if (tag.trim().isEmpty || state.customTags.contains(tag.trim())) return;
    state = state.copyWith(customTags: [...state.customTags, tag.trim()]);
  }

  void removeCustomTag(String tag) {
    state = state.copyWith(
      customTags: state.customTags.where((item) => item != tag).toList(),
    );
  }

  Future<void> renameTag(String oldName, String newName) async {
    final trimmed = newName.trim();
    if (oldName == trimmed || trimmed.isEmpty) return;
    final updated = <PetPhoto>[];
    for (final photo in state.photos) {
      if (!photo.tags.contains(oldName)) {
        updated.add(photo);
        continue;
      }
      final nextTags =
          photo.tags.map((tag) => tag == oldName ? trimmed : tag).toList();
      final next = photo.copyWith(tags: nextTags);
      updated.add(next);
      if (!photo.isRecordAttachment && state.petId != null) {
        await _ref
            .read(photoRepositoryProvider)
            .updatePhoto(state.petId!, next);
        await _enqueuePhotoChange(next, 'update');
      }
    }
    state = state.copyWith(
      photos: updated,
      customTags: [
        for (final tag in state.customTags) tag == oldName ? trimmed : tag,
      ],
    );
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
    final existing = {for (final photo in state.photos) photo.id: photo};
    var changed = false;
    for (final photo in recordPhotos) {
      if (!existing.containsKey(photo.id)) {
        existing[photo.id] = photo;
        changed = true;
      }
    }
    if (!changed) return;
    final merged = existing.values.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    state = state.copyWith(photos: merged);
  }
}

final photoStateProvider =
    StateNotifierProvider<PhotoNotifier, PhotoState>((ref) {
  return PhotoNotifier(ref);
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
  if (record.title.trim().isNotEmpty) tags.add(record.title.trim());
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
