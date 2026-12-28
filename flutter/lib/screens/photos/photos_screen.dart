import 'dart:convert';
import '../../widgets/common/miuix_select.dart';
import '../../widgets/common/miuix_segmented_control.dart';
import '../../widgets/common/miuix_toolbar_search.dart';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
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
import '../../utils/picked_media_type.dart';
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
        _PhotoToolbar(
          key: ValueKey(pet.id),
          state: state,
          notifier: ref.read(photoStateProvider.notifier),
          onUpload: _showUploadSheet,
          onManageTags: _showTagManager,
          onFilterTags: _showTagFilters,
        ),
        const SizedBox(height: HayPetSpacing.md),
        if (state.loading)
          const Padding(
            padding: EdgeInsets.all(48),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (displayedPhotos.isEmpty)
          _AlbumEmpty(
              onUpload: _showUploadSheet, hasPhotos: state.totalCount > 0)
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
                Semantics(
                  identifier: 'media-source-album',
                  child: ListTile(
                    leading: const Icon(Icons.photo_library_outlined),
                    key: const ValueKey('media-source-album'),
                    title: const Text('相册'),
                    onTap: () {
                      Navigator.of(context).pop();
                      _pickMedia(type: _MediaPickType.gallery);
                    },
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.photo_camera_outlined),
                  title: const Text('拍照'),
                  subtitle:
                      kIsWeb ? const Text('Web 浏览器会请求摄像头权限，取决于浏览器支持') : null,
                  onTap: () {
                    Navigator.of(context).pop();
                    _pickMedia(type: _MediaPickType.imageCamera);
                  },
                ),
                if (allowVideo)
                  ListTile(
                    leading: const Icon(Icons.videocam_outlined),
                    title: const Text('录制视频'),
                    subtitle:
                        kIsWeb ? const Text('移动端浏览器支持更稳定，桌面 Web 取决于浏览器') : null,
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
        _checkMediaLimits(type == _MediaPickType.videoCamera, 0);
        final file = switch (type) {
          _MediaPickType.gallery => ref.read(settingsProvider).media.allowVideo
              ? await ImagePicker().pickMedia(imageQuality: 88, maxWidth: 1600)
              : await ImagePicker().pickImage(
                  source: ImageSource.gallery,
                  imageQuality: 88,
                  maxWidth: 1600),
          _MediaPickType.imageCamera => await ImagePicker().pickImage(
              source: ImageSource.camera,
              imageQuality: 88,
              maxWidth: 1600,
            ),
          _MediaPickType.videoCamera => await ImagePicker().pickVideo(
              source: ImageSource.camera,
              maxDuration: const Duration(minutes: 3),
            ),
        };
        if (file == null || !isCurrent()) return;
        failureMessage = '上传失败，请检查网络后重试';
        final isVideo = await pickedMediaIsVideo(file,
            cameraVideo: type == _MediaPickType.videoCamera);
        if (!isCurrent()) return;
        final length = await file.length();
        if (!isCurrent()) return;
        _checkMediaLimits(isVideo, length);
        final Map<String, dynamic> uploaded;
        int sizeBytes = length;
        if (session.isDemo) {
          // The demo repository is session-memory only. Keep the picker
          // session URL for actual preview, never upload or persist bytes.
          uploaded = {'name': file.name, 'url': file.path};
        } else {
          final bytes = await file.readAsBytes();
          if (!isCurrent()) return;
          sizeBytes = bytes.length;
          _checkMediaLimits(isVideo, sizeBytes);
          uploaded = await repository.uploadMedia(
            pet.id,
            filename: file.name,
            bytes: bytes,
          );
        }
        if (!isCurrent()) return;
        _checkMediaLimits(isVideo, sizeBytes);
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
          sizeBytes: uploaded['size_bytes'] as int? ?? sizeBytes,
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
    Navigator.of(context, rootNavigator: true).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => AnnotatedRegion<SystemUiOverlayStyle>(
          value: const SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: Brightness.light,
            statusBarBrightness: Brightness.dark,
            systemNavigationBarColor: Colors.transparent,
            systemNavigationBarIconBrightness: Brightness.light,
          ),
          child: Theme(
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

  void _showTagFilters() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => const _PhotoTagFilterSheet(),
    );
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

enum _MediaPickType { gallery, imageCamera, videoCamera }

enum _PhotoPeriodAction { month, quarter, year, all, latest }

enum _PhotoMenuAction { grid, timeline, waterfall, tags, clearTags }

/// The permanent controls occupy three compact rows. Search and the complete
/// tag list open only on demand, leaving the album tiles visible by default.
class _PhotoToolbar extends StatefulWidget {
  const _PhotoToolbar({
    super.key,
    required this.state,
    required this.notifier,
    required this.onUpload,
    required this.onManageTags,
    required this.onFilterTags,
  });

  final PhotoState state;
  final PhotoNotifier notifier;
  final VoidCallback onUpload;
  final VoidCallback onManageTags;
  final VoidCallback onFilterTags;

  @override
  State<_PhotoToolbar> createState() => _PhotoToolbarState();
}

class _PhotoToolbarState extends State<_PhotoToolbar> {
  late final TextEditingController _searchController;
  late bool _showSearch;
  final FocusNode _searchFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(text: widget.state.searchQuery);
    _showSearch = widget.state.searchQuery.isNotEmpty;
  }

  @override
  void didUpdateWidget(covariant _PhotoToolbar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.state.searchQuery != _searchController.text) {
      _searchController.value = TextEditingValue(
        text: widget.state.searchQuery,
        selection: TextSelection.collapsed(
          offset: widget.state.searchQuery.length,
        ),
      );
    }
    if (!identical(widget.notifier, oldWidget.notifier) ||
        widget.state.petId != oldWidget.state.petId) {
      _showSearch = widget.state.searchQuery.isNotEmpty;
      _searchFocus.unfocus();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _clearSearch() {
    _searchController.clear();
    widget.notifier.setSearchQuery('');
  }

  void _toggleSearch() {
    setState(() => _showSearch = !_showSearch);
    if (_showSearch) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _showSearch) _searchFocus.requestFocus();
      });
    } else {
      _searchFocus.unfocus();
      _clearSearch();
    }
  }

  void _showSummary(BuildContext context, PhotoState state) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('相册统计'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('总数 ${state.totalCount}'),
              Text('本月 ${state.thisMonthCount}'),
              Text('视频 ${state.videoCount}'),
              Text('收藏 ${state.favoriteCount}'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('完成'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final notifier = widget.notifier;
    final colors = Theme.of(context).colorScheme;
    final count = state.activeTags.length;
    return Semantics(
      label: '相册工具栏',
      container: true,
      child: Column(
        key: const ValueKey('photos-filter-toolbar'),
        children: [
          Row(
            children: [
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final concise =
                        MediaQuery.textScalerOf(context).scale(12) > 18 ||
                            constraints.maxWidth < 150;
                    return Tooltip(
                      message: '相册统计',
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => _showSummary(context, state),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 48),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text('相册',
                                        style: HayPetTextStyles.title(context)),
                                  ),
                                  const Icon(Icons.expand_more, size: 16),
                                ],
                              ),
                              Text(
                                concise
                                    ? '总数 ${state.totalCount}'
                                    : '总数 ${state.totalCount} · 本月 ${state.thisMonthCount}'
                                        ' · 视频 ${state.videoCount} · 收藏 ${state.favoriteCount}',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(
                                        color: HayPetText.secondary(context)),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              IconButton(
                onPressed: widget.onManageTags,
                icon: const Icon(Icons.sell_outlined),
                tooltip: '管理标签',
              ),
              IconButton(
                onPressed: widget.onUpload,
                icon: Icon(Icons.add_a_photo_outlined, color: colors.primary),
                tooltip: '添加到相册',
              ),
            ],
          ),
          Row(
            children: [
              IconButton(
                tooltip: '上一个周期',
                onPressed: state.timeScope == PhotoTimeScope.all
                    ? null
                    : notifier.previousPeriod,
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: HayPetSelect<_PhotoPeriodAction>(
                  tooltip: '选择时间范围',
                  value: switch (state.timeScope) {
                    PhotoTimeScope.month => _PhotoPeriodAction.month,
                    PhotoTimeScope.quarter => _PhotoPeriodAction.quarter,
                    PhotoTimeScope.year => _PhotoPeriodAction.year,
                    PhotoTimeScope.all => _PhotoPeriodAction.all,
                  },
                  onChanged: (action) {
                    switch (action) {
                      case _PhotoPeriodAction.month:
                        notifier.setTimeScope(PhotoTimeScope.month);
                      case _PhotoPeriodAction.quarter:
                        notifier.setTimeScope(PhotoTimeScope.quarter);
                      case _PhotoPeriodAction.year:
                        notifier.setTimeScope(PhotoTimeScope.year);
                      case _PhotoPeriodAction.all:
                        notifier.setTimeScope(PhotoTimeScope.all);
                      case _PhotoPeriodAction.latest:
                        notifier.goToLatest();
                    }
                  },
                  options: const [
                    HayPetSelectOption(_PhotoPeriodAction.month, '月'),
                    HayPetSelectOption(_PhotoPeriodAction.quarter, '季'),
                    HayPetSelectOption(_PhotoPeriodAction.year, '年'),
                    HayPetSelectOption(_PhotoPeriodAction.all, '全部时间'),
                    HayPetSelectOption(_PhotoPeriodAction.latest, '跳到最新月份',
                        isAction: true),
                  ],
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Center(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Flexible(
                            child: Text(
                              _periodLabel(state),
                              key: const ValueKey('photos-period-label'),
                              maxLines: 2,
                              textAlign: TextAlign.center,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                          ),
                          const Icon(Icons.expand_more, size: 18),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              IconButton(
                tooltip: '下一个周期',
                onPressed: state.timeScope == PhotoTimeScope.all
                    ? null
                    : notifier.nextPeriod,
                icon: const Icon(Icons.chevron_right),
              ),
              IconButton(
                tooltip: '搜索相册',
                isSelected: _showSearch,
                selectedIcon: Icon(Icons.search, color: colors.primary),
                onPressed: _toggleSearch,
                icon: const Icon(Icons.search),
              ),
              PopupMenuButton<_PhotoMenuAction>(
                tooltip: count == 0 ? '更多筛选' : '更多筛选，已选 $count 个标签',
                icon: Badge(
                  isLabelVisible: count > 0,
                  label: Text('$count'),
                  child: const Icon(Icons.tune),
                ),
                onSelected: (action) {
                  switch (action) {
                    case _PhotoMenuAction.grid:
                      notifier.setViewMode(PhotoViewMode.grid);
                    case _PhotoMenuAction.timeline:
                      notifier.setViewMode(PhotoViewMode.timeline);
                    case _PhotoMenuAction.waterfall:
                      notifier.setViewMode(PhotoViewMode.waterfall);
                    case _PhotoMenuAction.tags:
                      widget.onFilterTags();
                    case _PhotoMenuAction.clearTags:
                      notifier.clearTagFilter();
                  }
                },
                itemBuilder: (_) => [
                  for (final (action, mode, label) in const [
                    (_PhotoMenuAction.grid, PhotoViewMode.grid, '网格'),
                    (_PhotoMenuAction.timeline, PhotoViewMode.timeline, '时间线'),
                    (_PhotoMenuAction.waterfall, PhotoViewMode.waterfall, '瀑布'),
                  ])
                    CheckedPopupMenuItem(
                      value: action,
                      checked: state.viewMode == mode,
                      child: Text(label),
                    ),
                  const PopupMenuDivider(),
                  PopupMenuItem(
                    value: _PhotoMenuAction.tags,
                    child: Text(count == 0 ? '标签筛选' : '标签筛选（$count）'),
                  ),
                  if (count > 0)
                    const PopupMenuItem(
                      value: _PhotoMenuAction.clearTags,
                      child: Text('清除标签'),
                    ),
                ],
              ),
            ],
          ),
          HayPetSegmentedControl<PhotoSourceFilter>(
            compact: true,
            value: state.sourceFilter,
            onChanged: notifier.setSourceFilter,
            segments: const [
              ButtonSegment(value: PhotoSourceFilter.all, label: Text('全部')),
              ButtonSegment(
                  value: PhotoSourceFilter.manual, label: Text('手动上传')),
              ButtonSegment(
                  value: PhotoSourceFilter.record, label: Text('记录附件')),
            ],
            segmentKeys: {
              for (final source in PhotoSourceFilter.values)
                source: ValueKey('photos-source-${source.name}'),
            },
          ),
          if (_showSearch) ...[
            const SizedBox(height: HayPetSpacing.sm),
            HayPetToolbarSearch(
              fieldKey: const ValueKey('photos-search-input'),
              controller: _searchController,
              focusNode: _searchFocus,
              onChanged: notifier.setSearchQuery,
              onClear: _clearSearch,
              hint: '搜索媒体名称或标签',
              clearTooltip: '清除搜索',
            ),
          ],
        ],
      ),
    );
  }
}

class _PhotoTagFilterSheet extends ConsumerWidget {
  const _PhotoTagFilterSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(photoStateProvider);
    final taxonomy = ref.watch(photoTaxonomyProvider);
    final tags = state.tagsWithInfo(taxonomy);
    final notifier = ref.read(photoStateProvider.notifier);
    return FractionallySizedBox(
      heightFactor: 0.75,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: HayPetSpacing.lg),
            child: Row(
              children: [
                Expanded(
                  child: Text('标签筛选', style: HayPetTextStyles.title(context)),
                ),
                IconButton(
                  tooltip: '清除标签',
                  onPressed:
                      state.activeTags.isEmpty ? null : notifier.clearTagFilter,
                  icon: const Icon(Icons.clear_all),
                ),
                IconButton(
                  tooltip: '完成筛选',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.check),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              children: [
                for (final tag in tags)
                  CheckboxListTile(
                    key: ValueKey('photos-tag-${tag.name}'),
                    secondary: CircleAvatar(
                      radius: 6,
                      backgroundColor: Color(tag.color),
                    ),
                    title: Text(tag.label),
                    subtitle: Text('${tag.count} 张照片'),
                    value: state.activeTags.contains(tag.name),
                    onChanged: (_) => notifier.toggleTag(tag.name),
                  ),
              ],
            ),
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
    // A 48dp favorite target and doubled caption can otherwise overlap on
    // small square tiles. Keep ordinary grid density unchanged.
    final spaciousCaption = MediaQuery.sizeOf(context).width < 360 &&
        MediaQuery.textScalerOf(context).scale(14) > 21;
    return GridView.builder(
      itemCount: photos.length,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: HayPetSpacing.md,
        crossAxisSpacing: HayPetSpacing.md,
        childAspectRatio: waterfall ? 0.78 : (spaciousCaption ? 0.84 : 1),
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
    final tags = [
      if (photo.isRecordAttachment) '记录',
      ...photo.tags
          .map(taxonomy.photoTagId)
          .toSet()
          .take(2)
          .map(taxonomy.photoTagLabel),
    ];
    final largeText = MediaQuery.textScalerOf(context).scale(14) > 21;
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
                tooltip: photo.isFavorite ? '取消收藏' : '收藏',
                visualDensity: VisualDensity.standard,
                style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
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
                    Semantics(
                      label: tags.join('，'),
                      child: ExcludeSemantics(
                        child: Wrap(
                          spacing: 4,
                          runSpacing: 4,
                          children: [
                            for (final tag in largeText ? tags.take(1) : tags)
                              _MiniBadge(tag),
                          ],
                        ),
                      ),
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
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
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
  const _AlbumEmpty({required this.onUpload, required this.hasPhotos});

  final VoidCallback onUpload;
  final bool hasPhotos;

  @override
  Widget build(BuildContext context) {
    return AppEmpty(
      icon: Icons.photo_library_outlined,
      title: hasPhotos ? '没有符合当前筛选的内容' : '相册还是空的',
      actions: [
        FilledButton.icon(
          onPressed: onUpload,
          icon: const Icon(Icons.add_a_photo_outlined),
          label: const Text('添加到相册'),
        ),
      ],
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
    if (!mounted || _closing || ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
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
    return PopScope<void>(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) _closing = true;
      },
      child: Scaffold(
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
                    tooltip: photo.isFavorite ? '取消收藏' : '收藏',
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
                      icon:
                          const Icon(Icons.delete_outline, color: Colors.white),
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
                              child: HayPetSelect<String>(
                            key:
                                ValueKey('${photo.id}:${photo.tags.join(',')}'),
                            label: '添加账号标签',
                            tooltip: '添加账号标签',
                            value: null,
                            options: ref
                                .watch(
                                    userTagsByScopeProvider(UserTagScope.photo))
                                .where((tag) => !photo.tags
                                    .map(taxonomy.photoTagId)
                                    .contains(tag.id))
                                .map((tag) =>
                                    HayPetSelectOption(tag.id, tag.name))
                                .toList(),
                            onChanged: _busy
                                ? null
                                : (id) async {
                                    await _mutate(
                                        () => widget.onAddTag(photo.id, id),
                                        '标签保存失败，请重试');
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
