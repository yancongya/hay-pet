import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../widgets/common/media_image.dart';

import '../../models/photo.dart';
import '../../models/user_tag.dart';
import '../../providers/media_access_provider.dart';
import '../../providers/pet_providers.dart';
import '../../providers/photo_providers.dart';
import '../../providers/session_providers.dart';
import '../../providers/settings_providers.dart';
import '../../providers/user_tag_providers.dart';
import '../../services/media_use.dart';
import '../../theme/theme.dart';
import '../../theme/tokens.dart';
import '../../utils/media_resolver.dart';
import '../../utils/user_facing_error.dart';
import '../../widgets/common/app_empty.dart';
import '../../widgets/common/media_video_player.dart';

class PhotosScreen extends ConsumerStatefulWidget {
  const PhotosScreen({super.key});

  @override
  ConsumerState<PhotosScreen> createState() => _PhotosScreenState();
}

class _PhotosScreenState extends ConsumerState<PhotosScreen> {
  PhotoNotifier? _loadedNotifier;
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
    final taxonomy = ref.watch(photoTaxonomyProvider);
    final recordPhotos = ref.watch(recordAttachmentPhotosProvider);
    final displayedPhotos = state.displayedPhotos(taxonomy);
    final filteredPhotos = state.filteredPhotos(taxonomy);
    final tagInfos = state.tagsWithInfo(taxonomy);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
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
              onFavorite: _toggleFavoriteFromTile,
            )
          else
            _PhotoGrid(
              photos: displayedPhotos,
              waterfall: state.viewMode == PhotoViewMode.waterfall,
              onOpen: _openLightbox,
              onFavorite: _toggleFavoriteFromTile,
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
    if (!mounted) return;
    final pet = ref.read(petStateProvider).activePet;
    final petId = pet?.id;
    final notifier = ref.read(photoStateProvider.notifier);
    if (identical(_loadedNotifier, notifier) && _loadedPetId == petId) return;
    _loadedNotifier = notifier;
    _loadedPetId = petId;
    Future.microtask(() {
      if (mounted &&
          identical(ref.read(photoStateProvider.notifier), notifier) &&
          ref.read(petStateProvider).activePet?.id == petId) {
        return notifier.load(petId);
      }
    });
  }

  Future<void> _showUploadSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => Consumer(builder: (context, ref, _) {
        final allowVideo = ref.watch(settingsProvider).media.allowVideo;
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
                if (allowVideo)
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
                if (allowVideo)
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
      }),
    );
  }

  Future<void> _pickMedia({required _MediaPickType type}) async {
    if (!mounted) return;
    final session = ref.read(sessionProvider);
    if (session.loading) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('登录状态正在加载，请稍后重试')),
      );
      return;
    }
    final pet = ref.read(petStateProvider).activePet;
    if (pet == null) return;
    final repository = ref.read(photoRepositoryProvider);
    final notifier = ref.read(photoStateProvider.notifier);
    bool isCurrent() =>
        mounted &&
        identical(ref.read(sessionProvider), session) &&
        identical(ref.read(photoStateProvider.notifier), notifier) &&
        ref.read(petStateProvider).activePet?.id == pet.id;
    MediaUse? use;
    var failureMessage = '当前环境不支持此媒体入口，请重试';
    try {
      use = await ref.read(mediaAccessProvider).beginUse(MediaUseKind.draft);
      if (!isCurrent()) return;
      await use.run(() async {
        if (!isCurrent()) return;
        _checkMediaLimits(
            type == _MediaPickType.videoGallery ||
                type == _MediaPickType.videoCamera,
            0);
        final file = switch (type) {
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
        if (file == null || !isCurrent()) return;
        failureMessage = '上传失败，请检查网络后重试';
        final bytes = await file.readAsBytes();
        if (!isCurrent()) return;
        final isVideo = type == _MediaPickType.videoGallery ||
            type == _MediaPickType.videoCamera ||
            (file.mimeType?.startsWith('video/') ?? false) ||
            isVideoMedia(file.name);
        _checkMediaLimits(isVideo, bytes.length);
        final uploaded = await repository.uploadMedia(
          pet.id,
          filename: file.name,
          bytes: bytes,
        );
        if (!isCurrent()) return;
        _checkMediaLimits(isVideo, bytes.length);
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
        final created = await notifier.addPhoto(photo);
        if (!mounted || !isCurrent() || created == null) return;
        final warning = ref.read(photoStateProvider).error;
        if (warning != null) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(warning)));
        }
      });
    } catch (error) {
      if (!mounted || !isCurrent()) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(userFacingError(error, fallback: failureMessage)),
      ));
    } finally {
      try {
        await use?.close();
      } catch (error, stack) {
        FlutterError.reportError(FlutterErrorDetails(
          exception: error,
          stack: stack,
          context: ErrorDescription('closing album upload media use'),
        ));
      }
    }
  }

  void _checkMediaLimits(bool isVideo, int bytes) {
    final media = ref.read(settingsProvider).media;
    if (isVideo && !media.allowVideo) throw Exception('设置已禁止上传视频');
    final maxSize = isVideo ? media.maxVideoSize : media.maxAlbumSize;
    if (bytes > maxSize * 1024 * 1024) {
      throw Exception('${isVideo ? '视频' : '照片'}不能超过 $maxSize MB');
    }
  }

  void _openLightbox(PetPhoto photo) {
    final taxonomy = ref.read(photoTaxonomyProvider);
    final photos = ref.read(photoStateProvider).filteredPhotos(taxonomy);
    final index = photos.indexWhere((item) => item.id == photo.id);
    showDialog<void>(
      context: context,
      barrierColor: Colors.black,
      builder: (_) => Theme(
        data: HayPetTheme.dark,
        child: _PhotoLightbox(
          photos: photos,
          initialIndex: index < 0 ? 0 : index,
          onFavorite: _toggleFavorite,
          onDelete: _deletePhoto,
          onAddTag: _addTag,
          onRemoveTag: _removeTag,
        ),
      ),
    );
  }

  Future<void> _toggleFavorite(PetPhoto photo) async {
    await ref.read(photoStateProvider.notifier).toggleFavorite(photo);
  }

  Future<void> _toggleFavoriteFromTile(PetPhoto photo) async {
    try {
      await _toggleFavorite(photo);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(userFacingError(error, fallback: '收藏失败，请重试')),
      ));
    }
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
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(HayPetSpacing.lg),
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
            LayoutBuilder(builder: (context, constraints) {
              final large = MediaQuery.textScalerOf(context).scale(14) > 20;
              final cols = large && constraints.maxWidth < 420 ? 2 : 4;
              final width = constraints.maxWidth / cols;
              return Wrap(runSpacing: HayPetSpacing.md, children: [
                for (final metric in [
                  _HeroMetric(label: '总数', value: '${state.totalCount}'),
                  _HeroMetric(label: '本月', value: '${state.thisMonthCount}'),
                  _HeroMetric(label: '视频', value: '${state.videoCount}'),
                  _HeroMetric(label: '收藏', value: '${state.favoriteCount}'),
                ])
                  SizedBox(width: width, child: metric),
              ]);
            }),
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
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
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
          child: Container(
            constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
    return LayoutBuilder(
        builder: (context, constraints) => Column(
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
                      _sourceChip(context, '全部', PhotoSourceFilter.all,
                          constraints.maxWidth),
                      _sourceChip(context, '手动上传', PhotoSourceFilter.manual,
                          constraints.maxWidth),
                      _sourceChip(context, '记录附件', PhotoSourceFilter.record,
                          constraints.maxWidth),
                      if (state.activeTags.isNotEmpty)
                        Padding(
                          padding:
                              const EdgeInsets.only(left: HayPetSpacing.sm),
                          child: ActionChip(
                            avatar: Icon(
                              Icons.close,
                              size: 16,
                              color: HayPetText.primary(context),
                            ),
                            label: const Text('清除标签'),
                            labelStyle:
                                TextStyle(color: HayPetText.primary(context)),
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
                            padding:
                                const EdgeInsets.only(right: HayPetSpacing.sm),
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                  maxWidth: constraints.maxWidth),
                              child: FilterChip(
                                selected: state.activeTags.contains(tag.name),
                                label: Text('${tag.label} ${tag.count}',
                                    maxLines: 1,
                                    softWrap: false,
                                    overflow: TextOverflow.ellipsis),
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
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            ));
  }

  Widget _sourceChip(
    BuildContext context,
    String label,
    PhotoSourceFilter source,
    double maxWidth,
  ) {
    return Padding(
      padding: const EdgeInsets.only(right: HayPetSpacing.sm),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: FilterChip(
          selected: state.sourceFilter == source,
          label: Text(label,
              maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis),
          labelStyle: TextStyle(
            color: HayPetText.primary(context),
            fontWeight: FontWeight.w700,
          ),
          onSelected: (_) => onSourceChanged(source),
        ),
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
            tooltip: '上一个周期',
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
            tooltip: '下一个周期',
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

class _PhotoTile extends ConsumerWidget {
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
  Widget build(BuildContext context, WidgetRef ref) {
    final taxonomy = ref.watch(photoTaxonomyProvider);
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
              type: photo.metadata['thumbnail_url'] != null
                  ? 'image'
                  : photo.type,
              mimeType: photo.metadata['thumbnail_url'] != null
                  ? null
                  : photo.mimeType,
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
            if (photo.isVideo)
              const Positioned(
                top: 12,
                left: 12,
                child: Icon(Icons.play_circle_fill,
                    color: Colors.white, size: 28, semanticLabel: '视频'),
              ),
            Positioned(
              top: 8,
              right: 8,
              child: IconButton.filledTonal(
                tooltip: photo.isFavorite ? '取消收藏' : '收藏照片',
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
                      photoDisplayName(photo, taxonomy),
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
                        for (final tag in photo.tags
                            .map(taxonomy.photoTagId)
                            .toSet()
                            .take(2))
                          _MiniBadge(taxonomy.photoTagLabel(tag)),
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
  final Future<void> Function(PetPhoto) onFavorite;
  final Future<void> Function(PetPhoto) onDelete;
  final Future<void> Function(String photoId, String tag) onAddTag;
  final Future<void> Function(String photoId, String tag) onRemoveTag;

  @override
  ConsumerState<_PhotoLightbox> createState() => _PhotoLightboxState();
}

class _PhotoLightboxState extends ConsumerState<_PhotoLightbox> {
  late final PageController _controller;
  late int _index;
  bool _busy = false;
  bool _closing = false;
  String? _error;

  void _close() {
    if (!mounted || _closing) return;
    _closing = true;
    Navigator.of(context).pop();
  }

  PetPhoto? _resolvePhoto(PetPhoto original, List<PetPhoto> photos) {
    return photos.where((photo) => photo.id == original.id).firstOrNull ??
        (original.isRecordAttachment
            ? photos
                .where((photo) =>
                    photo.isRecordAttachment &&
                    recordAttachmentKey(photo) == recordAttachmentKey(original))
                .firstOrNull
            : null);
  }

  Future<bool> _mutate(Future<void> Function() action, String fallback) async {
    if (_busy) return false;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      return true;
    } catch (error) {
      if (mounted) {
        setState(() => _error = userFacingError(error, fallback: fallback));
      }
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmDelete(PetPhoto photo) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除照片？'),
        content: Text('确定删除“${photo.name}”吗？此操作无法撤销。'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('取消')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('删除')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final deleted = await _mutate(() => widget.onDelete(photo), '删除失败，请重试');
    if (deleted) _close();
  }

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
    final taxonomy = ref.watch(photoTaxonomyProvider);
    final photos = ref.watch(photoStateProvider).albumPhotos;
    final photo = _resolvePhoto(widget.photos[_index], photos);
    if (photo == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_busy) _close();
      });
      return const Scaffold(backgroundColor: Colors.black);
    }
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: '关闭预览',
                  onPressed: _close,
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
                  tooltip: photo.isFavorite ? '取消收藏' : '收藏照片',
                  onPressed: _busy
                      ? null
                      : () =>
                          _mutate(() => widget.onFavorite(photo), '收藏失败，请重试'),
                  icon: Icon(
                    photo.isFavorite ? Icons.favorite : Icons.favorite_border,
                    color: photo.isFavorite ? Colors.redAccent : Colors.white,
                  ),
                ),
                if (!photo.isRecordAttachment)
                  IconButton(
                    tooltip: '删除照片',
                    onPressed: _busy ? null : () => _confirmDelete(photo),
                    icon: const Icon(Icons.delete_outline, color: Colors.white),
                  ),
              ],
            ),
            Expanded(
              child: PageView.builder(
                controller: _controller,
                physics: _busy ? const NeverScrollableScrollPhysics() : null,
                itemCount: widget.photos.length,
                onPageChanged: (value) => setState(() {
                  _index = value;
                  _error = null;
                }),
                itemBuilder: (context, index) {
                  final photo = _resolvePhoto(widget.photos[index], photos);
                  if (photo == null) return const SizedBox.shrink();
                  if (isVideoMedia(photo.url,
                      type: photo.type, mimeType: photo.mimeType)) {
                    return MediaVideoPlayer(
                      key: ValueKey(photo.id),
                      url: photo.url,
                      active: index == _index,
                    );
                  }
                  return InteractiveViewer(
                    minScale: 0.8,
                    maxScale: 4,
                    child: Center(
                      child: AlbumMedia(
                          url: photo.url,
                          type: photo.type,
                          mimeType: photo.mimeType,
                          fit: BoxFit.contain),
                    ),
                  );
                },
              ),
            ),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.27,
              ),
              child: SingleChildScrollView(
                  child: Container(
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
                      photoDisplayName(photo, taxonomy),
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
                        for (final tag
                            in photo.tags.map(taxonomy.photoTagId).toSet())
                          Chip(
                            label: Text(taxonomy.photoTagLabel(tag)),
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
                            onDeleted: _busy || taxonomy.isFixedPhotoTag(tag)
                                ? null
                                : () => _mutate(
                                    () => widget.onRemoveTag(photo.id, tag),
                                    '标签保存失败，请重试'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                            child: DropdownButtonFormField<String>(
                          key: ValueKey('${photo.id}:${photo.tags.join(',')}'),
                          isExpanded: true,
                          dropdownColor: Colors.black87,
                          decoration: const InputDecoration(
                            labelText: '添加账号标签',
                            labelStyle: TextStyle(color: Colors.white70),
                          ),
                          items: ref
                              .watch(
                                  userTagsByScopeProvider(UserTagScope.photo))
                              .where((tag) => !photo.tags
                                  .map(taxonomy.photoTagId)
                                  .contains(tag.id))
                              .map((tag) => DropdownMenuItem(
                                  value: tag.id,
                                  child: Text(tag.name,
                                      style: const TextStyle(
                                          color: Colors.white))))
                              .toList(),
                          onChanged: _busy
                              ? null
                              : (id) async {
                                  if (id != null) {
                                    await _mutate(
                                        () => widget.onAddTag(photo.id, id),
                                        '标签保存失败，请重试');
                                  }
                                },
                        )),
                      ],
                    ),
                    if (_busy) const LinearProgressIndicator(),
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(_error!,
                            style: TextStyle(
                                color: Theme.of(context).colorScheme.error)),
                      ),
                  ],
                ),
              )),
            ),
          ],
        ),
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
  bool _busy = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(photoStateProvider);
    final taxonomy = ref.watch(photoTaxonomyProvider);
    final userTags = ref.watch(userTagsByScopeProvider(UserTagScope.photo));
    final tagInfos = state.tagsWithInfo(taxonomy);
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
                  enabled: !_busy,
                  decoration: const InputDecoration(labelText: '新增标签'),
                  onSubmitted: (_) => _addTag(),
                ),
              ),
              const SizedBox(width: HayPetSpacing.sm),
              FilledButton(
                onPressed: _busy ? null : _addTag,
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
                            onPressed: _busy
                                ? null
                                : () => _mutateTag(
                                    (notifier) => notifier.delete(tag.name)),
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
    if (_busy || name.isEmpty) return;
    await _mutateTag((notifier) async {
      await notifier
          .create(UserTagDraft(scope: UserTagScope.photo, name: name));
    }, clearInput: true);
  }

  Future<void> _mutateTag(
    Future<void> Function(UserTagNotifier) mutate, {
    bool clearInput = false,
  }) async {
    if (_busy) return;
    final notifier = ref.read(userTagsProvider.notifier);
    bool isCurrent() =>
        mounted && identical(ref.read(userTagsProvider.notifier), notifier);
    setState(() => _busy = true);
    try {
      await mutate(notifier);
      if (!mounted || !isCurrent()) return;
      if (clearInput) _controller.clear();
      final warning = notifier.mutationWarning;
      if (warning != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(warning)),
        );
      }
    } catch (error) {
      if (!mounted || !isCurrent()) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(userFacingError(error, fallback: '标签保存失败，请重试'))),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}

class AlbumMedia extends StatelessWidget {
  const AlbumMedia({
    super.key,
    required this.url,
    this.fit = BoxFit.cover,
    this.type,
    this.mimeType,
  });

  final String url;
  final BoxFit fit;
  final String? type;
  final String? mimeType;

  @override
  Widget build(BuildContext context) {
    if (isVideoMedia(url, type: type, mimeType: mimeType)) {
      return Container(
        color: HayPetSurface.elevated(context),
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.play_circle_outline,
              semanticLabel: '视频',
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
    return MediaImage(
      url,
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
