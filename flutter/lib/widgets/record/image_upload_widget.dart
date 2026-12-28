import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../providers/pet_providers.dart';
import '../../providers/photo_providers.dart';
import '../../providers/media_access_provider.dart';
import '../../providers/session_providers.dart';
import '../../providers/settings_providers.dart';
import '../../screens/photos/photos_screen.dart' show AlbumMedia;
import '../../services/media_access_service.dart';
import '../../services/media_use.dart';
import '../../theme/tokens.dart';
import '../../utils/media_resolver.dart';
import '../../utils/picked_media_type.dart';
import '../../utils/user_facing_error.dart';
import '../common/media_video_player.dart';

class ImageUploadWidget extends ConsumerStatefulWidget {
  const ImageUploadWidget({
    super.key,
    required this.images,
    this.onChanged,
    this.onBusyChanged,
    this.mediaUse,
    this.maxCount = 3,
    this.maxPhotoSize,
    this.maxVideoSize,
    this.allowVideo,
    this.disabled = false,
  });

  final List<String> images;
  final ValueChanged<List<String>>? onChanged;
  final ValueChanged<bool>? onBusyChanged;

  /// A borrowed editor draft. Only independently created drafts are closed here.
  final FutureOr<MediaUse>? mediaUse;
  final int maxCount;
  final int? maxPhotoSize;
  final int? maxVideoSize;
  final bool? allowVideo;
  final bool disabled;

  @override
  ConsumerState<ImageUploadWidget> createState() => _ImageUploadWidgetState();
}

class _ImageUploadWidgetState extends ConsumerState<ImageUploadWidget> {
  final _picker = ImagePicker();
  final _pickedVideoPaths = <String>{};
  bool _busy = false;
  late Future<MediaUse> _mediaUse;
  Completer<MediaUse>? _ownedMediaUse;
  SessionState? _mediaSession;
  String? _mediaPetId;

  @override
  void initState() {
    super.initState();
    _bindMediaUse();
    ref.listenManual(sessionProvider, (_, session) => _startMediaUse(session),
        fireImmediately: true);
  }

  void _bindMediaUse() {
    _mediaSession = null;
    _mediaPetId = null;
    final borrowed = widget.mediaUse;
    _ownedMediaUse = borrowed == null ? Completer<MediaUse>() : null;
    _mediaUse = borrowed == null
        ? _ownedMediaUse!.future
        : Future<MediaUse>.value(borrowed);
    // Uploads still await this future and report acquisition errors to the user.
    _mediaUse.ignore();
  }

  void _startMediaUse(SessionState session) {
    if (_mediaSession != null || session.loading) return;
    _mediaSession = session;
    _mediaPetId = ref.read(petStateProvider).activePet?.id;
    final owned = _ownedMediaUse;
    if (owned != null) {
      owned.complete(Future<MediaUse>.sync(
        () => ref
            .read(mediaAccessProvider)
            .beginUse(MediaUseKind.draft, sources: widget.images),
      ));
    }
  }

  @override
  void didUpdateWidget(covariant ImageUploadWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.mediaUse, widget.mediaUse)) {
      _releaseOwnedMediaUse();
      _bindMediaUse();
      _startMediaUse(ref.read(sessionProvider));
    }
  }

  void _releaseOwnedMediaUse() {
    if (_ownedMediaUse != null && _mediaSession != null) {
      unawaited(_closeMediaUse(_mediaUse));
    }
  }

  Future<void> _closeMediaUse(Future<MediaUse> pending) async {
    final MediaUse use;
    try {
      use = await pending;
    } catch (_) {
      return; // The original future retains acquisition errors for uploads.
    }
    try {
      await use.close();
    } catch (error, stack) {
      FlutterError.reportError(FlutterErrorDetails(
        exception: error,
        stack: stack,
        context: ErrorDescription('closing attachment media use'),
      ));
    }
  }

  @override
  void dispose() {
    _releaseOwnedMediaUse();
    super.dispose();
  }

  int get _remaining => widget.maxCount - widget.images.length;
  bool get _canAdd => _remaining > 0 && !widget.disabled && !_busy;
  int get _maxPhotoSize =>
      widget.maxPhotoSize ??
      ref.read(settingsProvider).media.maxRecordPhotoSize;
  int get _maxVideoSize =>
      widget.maxVideoSize ?? ref.read(settingsProvider).media.maxVideoSize;
  bool get _allowVideo =>
      widget.allowVideo ?? ref.read(settingsProvider).media.allowVideo;

  void _checkMediaLimits(bool isVideo, int bytes) {
    if (isVideo && !_allowVideo) throw Exception('设置已禁止上传视频');
    final maxSize = isVideo ? _maxVideoSize : _maxPhotoSize;
    if (bytes > maxSize * 1024 * 1024) {
      throw Exception('${isVideo ? '视频' : '照片'}不能超过 $maxSize MB');
    }
  }

  void _emit(List<String> updated) {
    widget.onChanged?.call(updated);
  }

  Future<void> _pickAlbum() => _pickAttachments(
        () async {
          final remaining = _remaining;
          if (remaining <= 0) return [];
          // image_picker requires a multi-picker limit of at least two.
          if (remaining == 1) {
            final file = _allowVideo
                ? await _picker.pickMedia(imageQuality: 85)
                : await _picker.pickImage(
                    source: ImageSource.gallery, imageQuality: 85);
            return [if (file != null) file];
          }
          return _allowVideo
              ? _picker.pickMultipleMedia(imageQuality: 85, limit: remaining)
              : _picker.pickMultiImage(imageQuality: 85, limit: remaining);
        },
      );

  Future<void> _takePhoto() => _pickAttachments(() async {
        final file = await _picker.pickImage(
          source: ImageSource.camera,
          imageQuality: 85,
        );
        return [if (file != null) file];
      });

  Future<void> _recordVideo() => _pickAttachments(() async {
        final file = await _picker.pickVideo(source: ImageSource.camera);
        return [if (file != null) file];
      }, isVideo: true);

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  void _checkUploadContext(
      SessionState session, String? petId, Future<MediaUse> pending) {
    final current = ref.read(sessionProvider);
    if (current.loading ||
        !identical(current, session) ||
        !identical(session, _mediaSession) ||
        !identical(pending, _mediaUse) ||
        ((session.isReal || session.isDemo) && petId != _mediaPetId) ||
        ((session.isReal || session.isDemo) &&
            ref.read(petStateProvider).activePet?.id != petId)) {
      throw Exception('账号或宠物已切换，请重新选择附件');
    }
  }

  Future<void> _pickAttachments(
    Future<List<XFile>> Function() pick, {
    bool isVideo = false,
  }) async {
    if (!mounted || !_canAdd) return;
    if (isVideo && !_allowVideo) {
      _showError('设置已禁止上传视频');
      return;
    }
    final session = ref.read(sessionProvider);
    if (session.loading) {
      _showError('登录状态正在加载，请稍后重试');
      return;
    }
    final petId = session.isReal || session.isDemo
        ? ref.read(petStateProvider).activePet?.id
        : null;
    if ((session.isReal || session.isDemo) && petId == null) {
      _showError('请先选择宠物，再添加附件');
      return;
    }
    final pending = _mediaUse;

    setState(() => _busy = true);
    try {
      widget.onBusyChanged?.call(true);
      if (!mounted) return;
      _checkUploadContext(session, petId, pending);
      final repository = ref.read(photoRepositoryProvider);
      final media = ref.read(mediaAccessProvider);
      final use = await pending;
      if (!mounted || widget.disabled) return;
      _checkUploadContext(session, petId, pending);
      await use.run(() async {
        if (!mounted || widget.disabled) return;
        _checkUploadContext(session, petId, pending);
        final files = await pick();
        if (!mounted || files.isEmpty || widget.disabled || _remaining <= 0) {
          return;
        }
        _checkUploadContext(session, petId, pending);
        final urls = <String>[];
        final videoUrls = <String>{};
        final selectedFiles = <({XFile file, bool video, int bytes})>[];
        for (final file in files.take(_remaining)) {
          final video = await pickedMediaIsVideo(file, cameraVideo: isVideo);
          final size = await file.length();
          if (!mounted) return;
          _checkUploadContext(session, petId, pending);
          _checkMediaLimits(video, size);
          selectedFiles.add((file: file, video: video, bytes: size));
        }
        // Validate every selection before starting the first upload.
        for (final selected in selectedFiles) {
          final file = selected.file;
          final video = selected.video;
          _checkMediaLimits(video, selected.bytes);
          var url = file.path;
          if (session.isReal) {
            final bytes = await file.readAsBytes();
            if (!mounted) return;
            _checkUploadContext(session, petId, pending);
            _checkMediaLimits(video, bytes.length);
            final uploaded = await repository.uploadMedia(
              petId!,
              filename: file.name,
              bytes: bytes,
            );
            if (!mounted) return;
            _checkUploadContext(session, petId, pending);
            url = (uploaded['url'] as String?)?.trim() ?? '';
            final uri = Uri.tryParse(url);
            var isDurable = url.startsWith('/uploads/') ||
                (uri != null &&
                    (uri.scheme == 'https' || uri.scheme == 'http') &&
                    uri.host.isNotEmpty);
            if (!kIsWeb && isManagedLocalMedia(url)) {
              await media.readBytes(url);
              if (!mounted) return;
              _checkUploadContext(session, petId, pending);
              isDurable = true;
            }
            if (!isDurable) {
              throw Exception('附件上传未返回有效地址，请重试');
            }
          }
          urls.add(url);
          if (video) videoUrls.add(url);
        }
        if (!mounted || widget.disabled || urls.length > _remaining) return;
        _checkUploadContext(session, petId, pending);
        for (final selected in selectedFiles) {
          _checkMediaLimits(selected.video, selected.bytes);
        }
        // Commit the batch only after every upload has returned a durable URL.
        _pickedVideoPaths.addAll(videoUrls);
        _emit([...widget.images, ...urls]);
      });
    } catch (error) {
      if (mounted) {
        _showError(userFacingError(error, fallback: '附件上传失败，请重试'));
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        widget.onBusyChanged?.call(false);
      }
    }
  }

  void _deleteImage(int index) {
    if (_busy || widget.disabled) return;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除附件'),
        content: const Text('确定要删除这个照片或视频吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              final updated = [...widget.images];
              updated.removeAt(index);
              _emit(updated);
            },
            style: TextButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.error),
            child: const Text('删除'),
          ),
        ],
      ),
    );
  }

  void _showPreview(String path) {
    showDialog<void>(
      context: context,
      useSafeArea: false,
      builder: (context) => _PreviewOverlay(
        url: path,
        isVideo: _isVideo(path),
        onClose: () => Navigator.of(context).pop(),
      ),
    );
  }

  bool _isVideo(String path) {
    return _pickedVideoPaths.contains(path) || isVideoMedia(path);
  }

  void _showSourcePicker() {
    if (!_canAdd) return;
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) => Consumer(builder: (ctx, ref, _) {
        ref.watch(settingsProvider);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Semantics(
                  identifier: 'media-source-album',
                  child: ListTile(
                    leading: const Icon(LucideIcons.image),
                    key: const ValueKey('media-source-album'),
                    title: const Text('相册'),
                    onTap: () {
                      Navigator.of(ctx).pop();
                      _pickAlbum();
                    },
                  ),
                ),
                ListTile(
                  leading: const Icon(LucideIcons.camera),
                  title: const Text('拍照'),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _takePhoto();
                  },
                ),
                if (_allowVideo) ...[
                  ListTile(
                    leading: const Icon(LucideIcons.video),
                    title: const Text('录制视频'),
                    onTap: () {
                      Navigator.of(ctx).pop();
                      _recordVideo();
                    },
                  ),
                ],
              ],
            ),
          ),
        );
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(settingsProvider);
    final canAdd = _canAdd && !ref.watch(sessionProvider).loading;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.images.isEmpty && canAdd)
          _EmptyAttachmentButton(onTap: _showSourcePicker)
        else
          Wrap(
            spacing: HayPetSpacing.sm,
            runSpacing: HayPetSpacing.sm,
            children: [
              ...List.generate(widget.images.length, (index) {
                final path = widget.images[index];
                final isVideo = _isVideo(path);
                return _ImageThumbnail(
                  key: ValueKey('record-attachment-$index'),
                  path: path,
                  isVideo: isVideo,
                  onTap: () => _showPreview(path),
                  onDelete: () => _deleteImage(index),
                );
              }),
              if (canAdd)
                _AddButton(
                  remaining: _remaining,
                  onTap: _showSourcePicker,
                ),
            ],
          ),
        if (_busy)
          const Padding(
            key: ValueKey('record-attachment-uploading'),
            padding: EdgeInsets.symmetric(vertical: 8),
            child: LinearProgressIndicator(),
          ),
        const SizedBox(height: HayPetSpacing.xs),
        Text(
          '最多 ${widget.maxCount} 个附件，照片 $_maxPhotoSize MB 内${_allowVideo ? '，视频 $_maxVideoSize MB 内' : ''}',
          style: TextStyle(
            fontSize: 12,
            color: HayPetText.tertiary(context),
          ),
        ),
      ],
    );
  }
}

class _ImageThumbnail extends StatelessWidget {
  const _ImageThumbnail({
    super.key,
    required this.path,
    required this.isVideo,
    required this.onTap,
    required this.onDelete,
  });

  final String path;
  final bool isVideo;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 80,
        height: 80,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(HayPetRadius.sm),
          border: Border.all(color: HayPetBorder.input(context)),
          boxShadow: HayPetShadows.card,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(HayPetRadius.sm - 1),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (isVideo)
                Container(
                  color: HayPetSurface.cardSecondary(context),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(LucideIcons.film,
                          size: 24, color: HayPetText.secondary(context)),
                      const SizedBox(height: 2),
                      Text('视频',
                          style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: HayPetText.secondary(context))),
                    ],
                  ),
                )
              else
                _attachmentImage(path, fit: BoxFit.cover),
              Positioned(
                top: 4,
                right: 4,
                child: GestureDetector(
                  onTap: onDelete,
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: const BoxDecoration(
                      color: Colors.black45,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(LucideIcons.x,
                        size: 14, color: Colors.white),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyAttachmentButton extends StatelessWidget {
  const _EmptyAttachmentButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: const ValueKey('record-attachment-add'),
      borderRadius: HayPetRadius.smAll,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(HayPetRadius.sm),
          border: Border.all(color: HayPetBorder.input(context)),
          color: HayPetSurface.cardSecondary(context),
        ),
        child: Row(
          children: [
            Icon(
              LucideIcons.imagePlus,
              size: 18,
              color: HayPetText.secondary(context),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '添加照片或视频',
                style: TextStyle(
                  fontSize: 14,
                  color: HayPetText.secondary(context),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Icon(
              LucideIcons.plus,
              size: 18,
              color: HayPetText.tertiary(context),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddButton extends StatelessWidget {
  const _AddButton({
    required this.remaining,
    required this.onTap,
  });

  final int remaining;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: const ValueKey('record-attachment-add'),
      onTap: onTap,
      child: Container(
        width: 80,
        height: 80,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(HayPetRadius.sm),
          border: Border.all(color: HayPetBorder.input(context)),
          color: HayPetSurface.cardSecondary(context),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(LucideIcons.plus,
                size: 20, color: HayPetText.tertiary(context)),
            const SizedBox(height: 4),
            Text(
              '还可 $remaining',
              style: TextStyle(
                fontSize: 11,
                color: HayPetText.tertiary(context),
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PreviewOverlay extends StatelessWidget {
  const _PreviewOverlay({
    required this.url,
    required this.isVideo,
    required this.onClose,
  });

  final String url;
  final bool isVideo;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Dialog.fullscreen(
      key: const ValueKey('record-attachment-preview'),
      backgroundColor: Colors.black87,
      child: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            key: const ValueKey('record-attachment-preview-background'),
            // The accessible close button is the sole semantic dismiss action.
            // A fullscreen tappable semantics node would cover the media controls.
            excludeFromSemantics: true,
            behavior: HitTestBehavior.opaque,
            onTap: onClose,
            child: SafeArea(
              child: Center(
                child: GestureDetector(
                  excludeFromSemantics: true,
                  behavior: HitTestBehavior.opaque,
                  onTap: () {},
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: 80,
                      minHeight: 80,
                    ),
                    child: isVideo
                        ? Padding(
                            padding: const EdgeInsets.only(top: 48),
                            child: MediaVideoPlayer(url: url),
                          )
                        : InteractiveViewer(
                            minScale: 0.8,
                            maxScale: 4,
                            child: _attachmentImage(url, fit: BoxFit.contain),
                          ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: 0,
            right: 8,
            child: SafeArea(
              child: IconButton(
                tooltip: '关闭预览',
                onPressed: onClose,
                icon: const Icon(LucideIcons.x, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Widget _attachmentImage(String path, {required BoxFit fit}) {
  final url = path;
  final uri = Uri.tryParse(url);
  final isLocalFile = uri?.scheme == 'file' ||
      uri?.hasScheme == false ||
      RegExp(r'^[a-zA-Z]:[\\/]').hasMatch(url);
  if (!kIsWeb && isLocalFile && !path.startsWith('/uploads/')) {
    return Image.file(
      uri?.scheme == 'file' ? File.fromUri(uri!) : File(url),
      fit: fit,
      errorBuilder: (_, __, ___) => const Icon(
        Icons.broken_image_outlined,
        color: Colors.grey,
      ),
    );
  }
  return AlbumMedia(url: url, fit: fit);
}
