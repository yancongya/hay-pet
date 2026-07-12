import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../models/photo.dart';
import '../../models/user_tag.dart';
import '../../providers/pet_config_provider.dart';
import '../../providers/pet_providers.dart';
import '../../providers/photo_providers.dart';
import '../../providers/user_tag_providers.dart';
import '../../theme/tokens.dart';
import '../../utils/taxonomy_resolver.dart';
import '../../utils/media_resolver.dart';
import '../../widgets/common/app_empty.dart';

class PhotosScreen extends ConsumerStatefulWidget {
  const PhotosScreen({super.key});

  @override
  ConsumerState<PhotosScreen> createState() => _PhotosScreenState();
}

class _PhotosScreenState extends ConsumerState<PhotosScreen> {
  bool _loadedForPet = false;
  String? _loadedPetId;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncPhotoState();
  }

  @override
  Widget build(BuildContext context) {
    final pet = ref.watch(petStateProvider).activePet;
    final state = ref.watch(photoStateProvider);
    final taxonomy = TaxonomyResolver(ref.watch(petConfigProvider).config);
    final recordPhotos = ref.watch(recordAttachmentPhotosProvider);
    final displayedPhotos = state.displayedPhotos(taxonomy);
    final filteredPhotos = state.filteredPhotos(taxonomy);
    final userTags = ref.watch(userTagsByScopeProvider(UserTagScope.photo));
    final tagInfos = state.tagsWithInfo(taxonomy, userTags);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncPhotoState();
      ref
          .read(photoStateProvider.notifier)
          .mergeRecordAttachments(recordPhotos);
    });

    if (pet == null) {
      return const AppEmpty(
        icon: Icons.photo_library_outlined,
        title: '先选择一只宠物，再查看相册。',
      );
    }

    return ListView(
      padding: HayPetTabLayout.scrollPadding,
      children: [
        _PhotoHero(
          petName: pet.name,
          state: state,
          onUpload: _showUploadSheet,
          onManageTags: _showTagManager,
          onViewModeChanged: (mode) =>
              ref.read(photoStateProvider.notifier).setViewMode(mode),
        ),
        const SizedBox(height: HayPetSpacing.md),
        _PhotoSearchAndFilters(
          state: state,
          tagInfos: tagInfos,
          onSearch: (value) =>
              ref.read(photoStateProvider.notifier).setSearchQuery(value),
          onSourceChanged: (source) =>
              ref.read(photoStateProvider.notifier).setSourceFilter(source),
          onTagToggle: (tag) =>
              ref.read(photoStateProvider.notifier).toggleTag(tag),
          onClearTags: () =>
              ref.read(photoStateProvider.notifier).clearTagFilter(),
        ),
        const SizedBox(height: HayPetSpacing.md),
        _TimeScopeBar(state: state),
        const SizedBox(height: HayPetSpacing.lg),
        if (state.loading)
          const Padding(
            padding: EdgeInsets.all(48),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (displayedPhotos.isEmpty)
          _AlbumEmpty(onUpload: _showUploadSheet)
        else ...[
          if (state.viewMode == PhotoViewMode.timeline)
            _PhotoTimeline(
              photos: displayedPhotos,
              onOpen: _openLightbox,
              onFavorite: _toggleFavorite,
            )
          else
            _PhotoGrid(
              photos: displayedPhotos,
              waterfall: state.viewMode == PhotoViewMode.waterfall,
              onOpen: _openLightbox,
              onFavorite: _toggleFavorite,
            ),
          if (state.hasMore(taxonomy)) ...[
            const SizedBox(height: HayPetSpacing.lg),
            Center(
              child: FilledButton.tonalIcon(
                onPressed: () =>
                    ref.read(photoStateProvider.notifier).loadMore(),
                icon: const Icon(Icons.expand_more),
                label: Text(
                    '加载更多 (${displayedPhotos.length}/${filteredPhotos.length})'),
              ),
            ),
          ],
        ],
      ],
    );
  }

  void _syncPhotoState() {
    final pet = ref.read(petStateProvider).activePet;
    final petId = pet?.id;
    if (_loadedForPet && _loadedPetId == petId) return;
    _loadedForPet = true;
    _loadedPetId = petId;
    Future.microtask(() => ref.read(photoStateProvider.notifier).load(petId));
  }

  Future<void> _showUploadSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const Icon(Icons.photo_library_outlined),
                  title: const Text('从相册选择照片'),
                  onTap: () {
                    Navigator.of(context).pop();
                    _pickMedia(type: _MediaPickType.imageGallery);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.video_library_outlined),
                  title: const Text('从相册选择视频'),
                  onTap: () {
                    Navigator.of(context).pop();
                    _pickMedia(type: _MediaPickType.videoGallery);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.photo_camera_outlined),
                  title: const Text('拍摄照片'),
                  subtitle: const Text('Web 浏览器会请求摄像头权限，取决于浏览器支持'),
                  onTap: () {
                    Navigator.of(context).pop();
                    _pickMedia(type: _MediaPickType.imageCamera);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.videocam_outlined),
                  title: const Text('录制视频'),
                  subtitle: const Text('移动端浏览器支持更稳定，桌面 Web 取决于浏览器'),
                  onTap: () {
                    Navigator.of(context).pop();
                    _pickMedia(type: _MediaPickType.videoCamera);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _pickMedia({required _MediaPickType type}) async {
    final pet = ref.read(petStateProvider).activePet;
    if (pet == null) return;
    XFile? file;
    try {
      file = switch (type) {
        _MediaPickType.imageGallery => await ImagePicker().pickImage(
            source: ImageSource.gallery,
            imageQuality: 88,
            maxWidth: 1600,
          ),
        _MediaPickType.imageCamera => await ImagePicker().pickImage(
            source: ImageSource.camera,
            imageQuality: 88,
            maxWidth: 1600,
          ),
        _MediaPickType.videoGallery => await ImagePicker().pickVideo(
            source: ImageSource.gallery,
            maxDuration: const Duration(minutes: 3),
          ),
        _MediaPickType.videoCamera => await ImagePicker().pickVideo(
            source: ImageSource.camera,
            maxDuration: const Duration(minutes: 3),
          ),
      };
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('当前环境不支持此媒体入口：$error')),
      );
      return;
    }
    if (file == null) return;
    final bytes = await file.readAsBytes();
    final isVideo = type == _MediaPickType.videoGallery ||
        type == _MediaPickType.videoCamera ||
        (file.mimeType?.startsWith('video/') ?? false);
    final maxBytes = isVideo ? 50 * 1024 * 1024 : 10 * 1024 * 1024;
    if (bytes.length > maxBytes) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(isVideo ? '视频不能超过 50 MB' : '照片不能超过 10 MB')),
      );
      return;
    }
    final uploaded = await ref.read(photoRepositoryProvider).uploadMedia(
          pet.id,
          filename: file.name,
          bytes: bytes,
        );
    final mime = uploaded['mime_type'] as String? ??
        file.mimeType ??
        (isVideo ? 'video/mp4' : 'image/jpeg');
    final photo = PetPhoto(
      id: 'p-${DateTime.now().microsecondsSinceEpoch}',
      petId: pet.id,
      name: uploaded['name'] as String? ?? file.name,
      url: uploaded['url'] as String? ?? '',
      type: isVideo ? 'video' : 'image',
      source: 'manual',
      tags: const [],
      mimeType: mime,
      sizeBytes: uploaded['size_bytes'] as int? ?? bytes.length,
      storageKey: uploaded['storage_key'] as String?,
      metadata: {
        if (uploaded['thumbnail_url'] != null)
          'thumbnail_url': uploaded['thumbnail_url'],
        if (uploaded['thumbnail_storage_key'] != null)
          'thumbnail_storage_key': uploaded['thumbnail_storage_key'],
        if (uploaded['original_size_bytes'] != null)
          'original_size_bytes': uploaded['original_size_bytes'],
        if (uploaded['compressed'] != null)
          'compressed': uploaded['compressed'],
        if (uploaded['width'] != null) 'width': uploaded['width'],
        if (uploaded['height'] != null) 'height': uploaded['height'],
      },
      isFavorite: false,
      createdAt: DateTime.now(),
    );
    await ref.read(photoStateProvider.notifier).addPhoto(photo);
  }

  void _openLightbox(PetPhoto photo) {
    final taxonomy = TaxonomyResolver(ref.read(petConfigProvider).config);
    final photos = ref.read(photoStateProvider).filteredPhotos(taxonomy);
    final index = photos.indexWhere((item) => item.id == photo.id);
    showDialog<void>(
      context: context,
      barrierColor: Colors.black,
      builder: (_) => _PhotoLightbox(
        photos: photos,
        initialIndex: index < 0 ? 0 : index,
        onFavorite: _toggleFavorite,
        onDelete: _deletePhoto,
        onAddTag: _addTag,
        onRemoveTag: _removeTag,
      ),
    );
  }

  Future<void> _toggleFavorite(PetPhoto photo) async {
    await ref.read(photoStateProvider.notifier).toggleFavorite(photo);
  }

  Future<void> _deletePhoto(PetPhoto photo) async {
    await ref.read(photoStateProvider.notifier).deletePhoto(photo);
  }

  Future<void> _addTag(String photoId, String tag) async {
    await ref.read(photoStateProvider.notifier).addTag(photoId, tag);
  }

  Future<void> _removeTag(String photoId, String tag) async {
    await ref.read(photoStateProvider.notifier).removeTag(photoId, tag);
  }

  void _showTagManager() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => const _TagManagerSheet(),
    );
  }
}

enum _MediaPickType { imageGallery, imageCamera, videoGallery, videoCamera }

class _PhotoHero extends StatelessWidget {
  const _PhotoHero({
    required this.petName,
    required this.state,
    required this.onUpload,
    required this.onManageTags,
    required this.onViewModeChanged,
  });

  final String petName;
  final PhotoState state;
  final VoidCallback onUpload;
  final VoidCallback onManageTags;
  final ValueChanged<PhotoViewMode> onViewModeChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(HayPetSpacing.lg),
      decoration: BoxDecoration(
        color: HayPetSurface.card(context),
        borderRadius: BorderRadius.circular(HayPetRadius.lg),
        border: Border.all(color: HayPetBorder.card(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '相册',
                      style:
                          Theme.of(context).textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w900,
                                color: HayPetText.primary(context),
                              ),
                    ),
                    Text(
                      '$petName 的照片与记录附件',
                      style: TextStyle(color: HayPetText.secondary(context)),
                    ),
                  ],
                ),
              ),
              IconButton.filledTonal(
                onPressed: onManageTags,
                icon: const Icon(Icons.sell_outlined),
                tooltip: '管理标签',
              ),
              const SizedBox(width: HayPetSpacing.sm),
              IconButton.filled(
                onPressed: onUpload,
                icon: const Icon(Icons.add_a_photo_outlined),
                tooltip: '上传照片',
              ),
            ],
          ),
          const SizedBox(height: HayPetSpacing.lg),
          Row(
            children: [
              Expanded(
                  child:
                      _HeroMetric(label: '总数', value: '${state.totalCount}')),
              Expanded(
                  child: _HeroMetric(
                      label: '本月', value: '${state.thisMonthCount}')),
              Expanded(
                  child:
                      _HeroMetric(label: '视频', value: '${state.videoCount}')),
              Expanded(
                  child: _HeroMetric(
                      label: '收藏', value: '${state.favoriteCount}')),
            ],
          ),
          const SizedBox(height: HayPetSpacing.lg),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _ModeChip(
                  selected: state.viewMode == PhotoViewMode.grid,
                  icon: Icons.grid_view,
                  label: '网格',
                  onTap: () => onViewModeChanged(PhotoViewMode.grid),
                ),
                _ModeChip(
                  selected: state.viewMode == PhotoViewMode.timeline,
                  icon: Icons.view_agenda_outlined,
                  label: '时间线',
                  onTap: () => onViewModeChanged(PhotoViewMode.timeline),
                ),
                _ModeChip(
                  selected: state.viewMode == PhotoViewMode.waterfall,
                  icon: Icons.dashboard_outlined,
                  label: '瀑布',
                  onTap: () => onViewModeChanged(PhotoViewMode.waterfall),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ModeChip extends StatelessWidget {
  const _ModeChip({
    required this.selected,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final bool selected;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected
        ? Theme.of(context).colorScheme.onPrimaryContainer
        : HayPetText.primary(context);
    return Padding(
      padding: const EdgeInsets.only(right: HayPetSpacing.sm),
      child: Material(
        color: selected
            ? Theme.of(context).colorScheme.primaryContainer
            : HayPetSurface.elevated(context),
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          child: SizedBox(
            height: 44,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 18, color: color),
                  const SizedBox(width: 6),
                  Text(
                    label,
                    maxLines: 1,
                    softWrap: false,
                    style: TextStyle(
                      color: color,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ScopeChip extends StatelessWidget {
  const _ScopeChip({
    required this.selected,
    required this.label,
    required this.onTap,
  });

  final bool selected;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected
        ? Theme.of(context).colorScheme.onPrimaryContainer
        : HayPetText.primary(context);
    return Padding(
      padding: const EdgeInsets.only(right: HayPetSpacing.xs),
      child: Material(
        color: selected
            ? Theme.of(context).colorScheme.primaryContainer
            : Colors.transparent,
        shape: StadiumBorder(
          side: BorderSide(color: HayPetBorder.card(context)),
        ),
        child: InkWell(
          onTap: onTap,
          customBorder: const StadiumBorder(),
          child: SizedBox(
            height: 34,
            width: label.length > 1 ? 56 : 44,
            child: Center(
              child: Text(
                label,
                maxLines: 1,
                softWrap: false,
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HeroMetric extends StatelessWidget {
  const _HeroMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: TextStyle(
            color: HayPetText.primary(context),
            fontSize: 20,
            fontWeight: FontWeight.w900,
          ),
        ),
        Text(label, style: TextStyle(color: HayPetText.secondary(context))),
      ],
    );
  }
}

class _PhotoSearchAndFilters extends StatelessWidget {
  const _PhotoSearchAndFilters({
    required this.state,
    required this.tagInfos,
    required this.onSearch,
    required this.onSourceChanged,
    required this.onTagToggle,
    required this.onClearTags,
  });

  final PhotoState state;
  final List<PhotoTagInfo> tagInfos;
  final ValueChanged<String> onSearch;
  final ValueChanged<PhotoSourceFilter> onSourceChanged;
  final ValueChanged<String> onTagToggle;
  final VoidCallback onClearTags;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SearchBar(
          hintText: '搜索名称或标签',
          leading: const Icon(Icons.search),
          onChanged: onSearch,
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 16),
          ),
        ),
        const SizedBox(height: HayPetSpacing.sm),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _sourceChip(context, '全部', PhotoSourceFilter.all),
              _sourceChip(context, '手动上传', PhotoSourceFilter.manual),
              _sourceChip(context, '记录附件', PhotoSourceFilter.record),
              if (state.activeTags.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(left: HayPetSpacing.sm),
                  child: ActionChip(
                    avatar: Icon(
                      Icons.close,
                      size: 16,
                      color: HayPetText.primary(context),
                    ),
                    label: const Text('清除标签'),
                    labelStyle: TextStyle(color: HayPetText.primary(context)),
                    onPressed: onClearTags,
                  ),
                ),
            ],
          ),
        ),
        if (tagInfos.isNotEmpty) ...[
          const SizedBox(height: HayPetSpacing.sm),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final tag in tagInfos)
                  Padding(
                    padding: const EdgeInsets.only(right: HayPetSpacing.sm),
                    child: FilterChip(
                      selected: state.activeTags.contains(tag.name),
                      label: Text('${tag.label} ${tag.count}'),
                      labelStyle: TextStyle(
                        color: HayPetText.primary(context),
                        fontWeight: FontWeight.w700,
                      ),
                      avatar: CircleAvatar(
                        radius: 5,
                        backgroundColor: Color(tag.color),
                      ),
                      onSelected: (_) => onTagToggle(tag.name),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _sourceChip(
    BuildContext context,
    String label,
    PhotoSourceFilter source,
  ) {
    return Padding(
      padding: const EdgeInsets.only(right: HayPetSpacing.sm),
      child: FilterChip(
        selected: state.sourceFilter == source,
        label: Text(label),
        labelStyle: TextStyle(
          color: HayPetText.primary(context),
          fontWeight: FontWeight.w700,
        ),
        onSelected: (_) => onSourceChanged(source),
      ),
    );
  }
}

class _TimeScopeBar extends ConsumerWidget {
  const _TimeScopeBar({required this.state});

  final PhotoState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(photoStateProvider.notifier);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _ScopeChip(
            selected: state.timeScope == PhotoTimeScope.month,
            label: '月',
            onTap: () => notifier.setTimeScope(PhotoTimeScope.month),
          ),
          _ScopeChip(
            selected: state.timeScope == PhotoTimeScope.quarter,
            label: '季',
            onTap: () => notifier.setTimeScope(PhotoTimeScope.quarter),
          ),
          _ScopeChip(
            selected: state.timeScope == PhotoTimeScope.year,
            label: '年',
            onTap: () => notifier.setTimeScope(PhotoTimeScope.year),
          ),
          _ScopeChip(
            selected: state.timeScope == PhotoTimeScope.all,
            label: '全部',
            onTap: () => notifier.setTimeScope(PhotoTimeScope.all),
          ),
          const SizedBox(width: HayPetSpacing.sm),
          IconButton.filledTonal(
            onPressed: notifier.previousPeriod,
            icon: const Icon(Icons.chevron_left),
          ),
          const SizedBox(width: HayPetSpacing.xs),
          FilledButton.tonal(
            onPressed: notifier.goToLatest,
            child: Text(
              _periodLabel(state),
              style: TextStyle(
                color: HayPetText.primary(context),
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: HayPetSpacing.xs),
          IconButton.filledTonal(
            onPressed: notifier.nextPeriod,
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      ),
    );
  }
}

String _periodLabel(PhotoState state) {
  if (state.timeScope == PhotoTimeScope.all) return '全部';
  if (state.timeScope == PhotoTimeScope.year) return '${state.currentYear}';
  if (state.timeScope == PhotoTimeScope.quarter) {
    final quarter = ((state.currentMonth - 1) ~/ 3) + 1;
    return '${state.currentYear} Q$quarter';
  }
  return '${state.currentYear}-${state.currentMonth.toString().padLeft(2, '0')}';
}

class _PhotoGrid extends StatelessWidget {
  const _PhotoGrid({
    required this.photos,
    required this.waterfall,
    required this.onOpen,
    required this.onFavorite,
  });

  final List<PetPhoto> photos;
  final bool waterfall;
  final ValueChanged<PetPhoto> onOpen;
  final ValueChanged<PetPhoto> onFavorite;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      itemCount: photos.length,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: HayPetSpacing.md,
        crossAxisSpacing: HayPetSpacing.md,
        childAspectRatio: waterfall ? 0.78 : 1,
      ),
      itemBuilder: (context, index) {
        final photo = photos[index];
        return _PhotoTile(
          photo: photo,
          onOpen: () => onOpen(photo),
          onFavorite: () => onFavorite(photo),
        );
      },
    );
  }
}

class _PhotoTimeline extends StatelessWidget {
  const _PhotoTimeline({
    required this.photos,
    required this.onOpen,
    required this.onFavorite,
  });

  final List<PetPhoto> photos;
  final ValueChanged<PetPhoto> onOpen;
  final ValueChanged<PetPhoto> onFavorite;

  @override
  Widget build(BuildContext context) {
    final grouped = <String, List<PetPhoto>>{};
    for (final photo in photos) {
      final key = '${photo.createdAt.year}年${photo.createdAt.month}月';
      grouped.putIfAbsent(key, () => []).add(photo);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final entry in grouped.entries) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: HayPetSpacing.sm),
            child: Text(
              '${entry.key} · ${entry.value.length} 张',
              style: TextStyle(
                color: HayPetText.secondary(context),
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          GridView.builder(
            itemCount: entry.value.length,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: HayPetSpacing.sm,
              crossAxisSpacing: HayPetSpacing.sm,
              childAspectRatio: 1,
            ),
            itemBuilder: (context, index) {
              final photo = entry.value[index];
              return _PhotoTile(
                photo: photo,
                compact: true,
                onOpen: () => onOpen(photo),
                onFavorite: () => onFavorite(photo),
              );
            },
          ),
          const SizedBox(height: HayPetSpacing.lg),
        ],
      ],
    );
  }
}

class _PhotoTile extends StatelessWidget {
  const _PhotoTile({
    required this.photo,
    required this.onOpen,
    required this.onFavorite,
    this.compact = false,
  });

  final PetPhoto photo;
  final VoidCallback onOpen;
  final VoidCallback onFavorite;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: HayPetSurface.card(context),
      borderRadius: BorderRadius.circular(HayPetRadius.lg),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Stack(
          fit: StackFit.expand,
          children: [
            AlbumMedia(
              url: (photo.metadata['thumbnail_url'] as String?) ?? photo.url,
              fit: BoxFit.cover,
            ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.08),
                      Colors.black.withValues(alpha: compact ? 0.16 : 0.48),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: IconButton.filledTonal(
                visualDensity: VisualDensity.compact,
                onPressed: onFavorite,
                icon: Icon(
                  photo.isFavorite ? Icons.favorite : Icons.favorite_border,
                  color:
                      photo.isFavorite ? HayPetSemantic.error(context) : null,
                  size: 18,
                ),
              ),
            ),
            if (!compact)
              Positioned(
                left: 12,
                right: 12,
                bottom: 12,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      photo.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      children: [
                        if (photo.isRecordAttachment) const _MiniBadge('记录'),
                        for (final tag in photo.tags.take(2)) _MiniBadge(tag),
                      ],
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _MiniBadge extends StatelessWidget {
  const _MiniBadge(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.38),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _AlbumEmpty extends StatelessWidget {
  const _AlbumEmpty({required this.onUpload});

  final VoidCallback onUpload;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48),
      child: Column(
        children: [
          Icon(
            Icons.add_photo_alternate_outlined,
            size: 52,
            color: HayPetText.tertiary(context),
          ),
          const SizedBox(height: HayPetSpacing.md),
          Text(
            '还没有照片，上传第一张吧',
            style: TextStyle(
              color: HayPetText.primary(context),
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: HayPetSpacing.md),
          FilledButton.icon(
            onPressed: onUpload,
            icon: const Icon(Icons.add_a_photo_outlined),
            label: const Text('上传照片'),
          ),
        ],
      ),
    );
  }
}

class _PhotoLightbox extends ConsumerStatefulWidget {
  const _PhotoLightbox({
    required this.photos,
    required this.initialIndex,
    required this.onFavorite,
    required this.onDelete,
    required this.onAddTag,
    required this.onRemoveTag,
  });

  final List<PetPhoto> photos;
  final int initialIndex;
  final ValueChanged<PetPhoto> onFavorite;
  final ValueChanged<PetPhoto> onDelete;
  final Future<void> Function(String photoId, String tag) onAddTag;
  final Future<void> Function(String photoId, String tag) onRemoveTag;

  @override
  ConsumerState<_PhotoLightbox> createState() => _PhotoLightboxState();
}

class _PhotoLightboxState extends ConsumerState<_PhotoLightbox> {
  late final PageController _controller;
  late int _index;

  PetPhoto get _photo => widget.photos[_index];

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex;
    _controller = PageController(initialPage: _index);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final photoUserTags = {
      for (final tag in ref.watch(
        userTagsByScopeProvider(UserTagScope.photo),
      ))
        tag.id: tag,
    };
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          PageView.builder(
            controller: _controller,
            itemCount: widget.photos.length,
            onPageChanged: (value) => setState(() => _index = value),
            itemBuilder: (context, index) {
              return InteractiveViewer(
                minScale: 0.8,
                maxScale: 4,
                child: Center(
                  child: AlbumMedia(
                      url: widget.photos[index].url, fit: BoxFit.contain),
                ),
              );
            },
          ),
          SafeArea(
            child: Column(
              children: [
                Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close, color: Colors.white),
                    ),
                    const Spacer(),
                    Text(
                      '${_index + 1} / ${widget.photos.length}',
                      style: const TextStyle(
                          color: Colors.white, fontWeight: FontWeight.w800),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: () => widget.onFavorite(_photo),
                      icon: Icon(
                        _photo.isFavorite
                            ? Icons.favorite
                            : Icons.favorite_border,
                        color:
                            _photo.isFavorite ? Colors.redAccent : Colors.white,
                      ),
                    ),
                    if (!_photo.isRecordAttachment)
                      IconButton(
                        onPressed: () {
                          widget.onDelete(_photo);
                          Navigator.of(context).pop();
                        },
                        icon: const Icon(Icons.delete_outline,
                            color: Colors.white),
                      ),
                  ],
                ),
                const Spacer(),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Colors.black.withValues(alpha: 0.82),
                      ],
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _photo.name,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final tag in _photo.tags)
                            InputChip(
                              label: Text(photoUserTags[tag]?.name ?? tag),
                              labelStyle: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                              ),
                              backgroundColor:
                                  Colors.white.withValues(alpha: 0.14),
                              side: BorderSide(
                                color: Colors.white.withValues(alpha: 0.16),
                              ),
                              deleteIconColor: Colors.white70,
                              onDeleted: () =>
                                  widget.onRemoveTag(_photo.id, tag),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                              child: DropdownButtonFormField<String>(
                            dropdownColor: Colors.black87,
                            decoration:
                                const InputDecoration(labelText: '添加账号标签'),
                            items: ref
                                .watch(
                                    userTagsByScopeProvider(UserTagScope.photo))
                                .where((tag) => !_photo.tags.contains(tag.id))
                                .map((tag) => DropdownMenuItem(
                                    value: tag.id,
                                    child: Text(tag.name,
                                        style: const TextStyle(
                                            color: Colors.white))))
                                .toList(),
                            onChanged: (id) async {
                              if (id != null) {
                                await widget.onAddTag(_photo.id, id);
                              }
                            },
                          )),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TagManagerSheet extends ConsumerStatefulWidget {
  const _TagManagerSheet();

  @override
  ConsumerState<_TagManagerSheet> createState() => _TagManagerSheetState();
}

class _TagManagerSheetState extends ConsumerState<_TagManagerSheet> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(photoStateProvider);
    final taxonomy = TaxonomyResolver(ref.watch(petConfigProvider).config);
    final userTags = ref.watch(userTagsByScopeProvider(UserTagScope.photo));
    final tagInfos = state.tagsWithInfo(taxonomy, userTags);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('标签管理', style: HayPetTextStyles.title(context)),
          const SizedBox(height: HayPetSpacing.md),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _controller,
                  decoration: const InputDecoration(labelText: '新增标签'),
                  onSubmitted: (_) => _addTag(),
                ),
              ),
              const SizedBox(width: HayPetSpacing.sm),
              FilledButton(
                onPressed: _addTag,
                child: const Text('添加'),
              ),
            ],
          ),
          const SizedBox(height: HayPetSpacing.md),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final tag in tagInfos)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(backgroundColor: Color(tag.color)),
                    title: Text(tag.label),
                    subtitle: Text('${tag.count} 张照片'),
                    trailing: userTags.any((item) => item.id == tag.name)
                        ? IconButton(
                            onPressed: () => ref
                                .read(userTagsProvider.notifier)
                                .delete(tag.name),
                            icon: const Icon(Icons.delete_outline),
                          )
                        : const Icon(Icons.lock_outline, size: 18),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _addTag() async {
    final name = _controller.text.trim();
    if (name.isEmpty) return;
    await ref
        .read(userTagsProvider.notifier)
        .create(UserTagDraft(scope: UserTagScope.photo, name: name));
    _controller.clear();
  }
}

class AlbumMedia extends StatelessWidget {
  const AlbumMedia({super.key, required this.url, this.fit = BoxFit.cover});

  final String url;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    if (_isVideoUrl(url)) {
      return Container(
        color: HayPetSurface.elevated(context),
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.play_circle_outline,
              color: HayPetText.primary(context),
              size: fit == BoxFit.contain ? 64 : 36,
            ),
            if (fit == BoxFit.contain) ...[
              const SizedBox(height: HayPetSpacing.sm),
              Text(
                '视频预览',
                style: TextStyle(
                  color: HayPetText.secondary(context),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ],
        ),
      );
    }
    final bytes = _dataUrlBytes(url);
    if (bytes != null) {
      return Image.memory(
        bytes,
        fit: fit,
        errorBuilder: (_, __, ___) => _broken(context),
      );
    }
    return Image.network(
      resolveMediaUrl(url) ?? url,
      fit: fit,
      errorBuilder: (_, __, ___) => _broken(context),
    );
  }

  Widget _broken(BuildContext context) {
    return Container(
      color: HayPetSurface.elevated(context),
      alignment: Alignment.center,
      child: Icon(Icons.broken_image_outlined,
          color: HayPetText.tertiary(context)),
    );
  }
}

bool _isVideoUrl(String url) {
  final lower = url.toLowerCase();
  return lower.startsWith('data:video/') ||
      lower.endsWith('.mp4') ||
      lower.endsWith('.mov') ||
      lower.endsWith('.webm') ||
      lower.endsWith('.m4v');
}

Uint8List? _dataUrlBytes(String url) {
  if (!url.startsWith('data:')) return null;
  final index = url.indexOf(',');
  if (index == -1) return null;
  try {
    return base64Decode(url.substring(index + 1));
  } catch (_) {
    return null;
  }
}
