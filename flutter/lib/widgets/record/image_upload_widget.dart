import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../theme/theme.dart';
import '../../theme/tokens.dart';

class ImageUploadWidget extends StatefulWidget {
  const ImageUploadWidget({
    super.key,
    required this.images,
    this.onChanged,
    this.maxCount = 3,
    this.maxPhotoSize = 10,
    this.maxVideoSize = 50,
    this.allowVideo = true,
    this.disabled = false,
  });

  final List<String> images;
  final ValueChanged<List<String>>? onChanged;
  final int maxCount;
  final int maxPhotoSize;
  final int maxVideoSize;
  final bool allowVideo;
  final bool disabled;

  @override
  State<ImageUploadWidget> createState() => _ImageUploadWidgetState();
}

class _ImageUploadWidgetState extends State<ImageUploadWidget> {
  final _picker = ImagePicker();
  bool _previewVisible = false;
  String _previewUrl = '';
  bool _previewIsVideo = false;

  int get _remaining => widget.maxCount - widget.images.length;
  bool get _canAdd => _remaining > 0 && !widget.disabled;

  void _emit(List<String> updated) {
    widget.onChanged?.call(updated);
  }

  Future<void> _pickImages() async {
    final files = await _picker.pickMultiImage(
      imageQuality: 85,
    );
    if (files.isEmpty) return;
    final newPaths = files.map((f) => f.path).toList();
    final merged = [
      ...widget.images,
      ...newPaths.take(_remaining),
    ];
    _emit(merged);
  }

  Future<void> _takePhoto() async {
    final file = await _picker.pickImage(
      source: ImageSource.camera,
      imageQuality: 85,
    );
    if (file == null) return;
    _emit([...widget.images, file.path]);
  }

  Future<void> _pickVideo() async {
    if (!widget.allowVideo) return;
    final file = await _picker.pickVideo(source: ImageSource.gallery);
    if (file == null) return;
    _emit([...widget.images, file.path]);
  }

  Future<void> _recordVideo() async {
    if (!widget.allowVideo) return;
    final file = await _picker.pickVideo(source: ImageSource.camera);
    if (file == null) return;
    _emit([...widget.images, file.path]);
  }

  void _deleteImage(int index) {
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
            style: TextButton.styleFrom(foregroundColor: HayPetColors.error),
            child: const Text('删除'),
          ),
        ],
      ),
    );
  }

  void _showPreview(String path) {
    setState(() {
      _previewUrl = path;
      _previewIsVideo = _isVideo(path);
      _previewVisible = true;
    });
  }

  bool _isVideo(String path) {
    final ext = path.split('.').last.toLowerCase();
    return ['mp4', 'webm', 'ogg', 'mov', 'avi'].contains(ext);
  }

  void _showSourcePicker() {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(LucideIcons.camera),
                title: const Text('拍照'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _takePhoto();
                },
              ),
              ListTile(
                leading: const Icon(LucideIcons.image),
                title: const Text('从相册选择照片'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _pickImages();
                },
              ),
              if (widget.allowVideo) ...[
                ListTile(
                  leading: const Icon(LucideIcons.film),
                  title: const Text('选择视频'),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _pickVideo();
                  },
                ),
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
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.images.isEmpty && _canAdd)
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
                  path: path,
                  isVideo: isVideo,
                  onTap: () => _showPreview(path),
                  onDelete: () => _deleteImage(index),
                );
              }),
              if (_canAdd)
                _AddButton(
                  remaining: _remaining,
                  onTap: _showSourcePicker,
                ),
            ],
          ),
        const SizedBox(height: HayPetSpacing.xs),
        Text(
          '最多 ${widget.maxCount} 个附件，照片 ${widget.maxPhotoSize} MB 内${widget.allowVideo ? '，视频 ${widget.maxVideoSize} MB 内' : ''}',
          style: const TextStyle(
            fontSize: 12,
            color: HayPetColors.textTertiary,
          ),
        ),
        if (_previewVisible)
          _PreviewOverlay(
            url: _previewUrl,
            isVideo: _previewIsVideo,
            onClose: () => setState(() => _previewVisible = false),
          ),
      ],
    );
  }
}

class _ImageThumbnail extends StatelessWidget {
  const _ImageThumbnail({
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
          border: Border.all(color: HayPetColors.border),
          boxShadow: HayPetShadows.card,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(HayPetRadius.sm - 1),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (isVideo)
                Container(
                  color: HayPetColors.bgSecondary,
                  child: const Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(LucideIcons.film,
                          size: 24, color: HayPetColors.textSecondary),
                      SizedBox(height: 2),
                      Text('视频',
                          style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: HayPetColors.textSecondary)),
                    ],
                  ),
                )
              else
                Image.file(
                  File(path),
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    color: HayPetColors.bgSecondary,
                    child: const Icon(LucideIcons.image,
                        color: HayPetColors.textTertiary),
                  ),
                ),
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
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(HayPetRadius.sm),
          border: Border.all(color: HayPetColors.border),
          color: HayPetColors.bgSecondary,
        ),
        child: const Row(
          children: [
            Icon(
              LucideIcons.imagePlus,
              size: 18,
              color: HayPetColors.textSecondary,
            ),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                '添加照片或视频',
                style: TextStyle(
                  fontSize: 14,
                  color: HayPetColors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Icon(
              LucideIcons.plus,
              size: 18,
              color: HayPetColors.textTertiary,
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
      onTap: onTap,
      child: Container(
        width: 80,
        height: 80,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(HayPetRadius.sm),
          border: Border.all(color: HayPetColors.border),
          color: HayPetColors.bgSecondary,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(LucideIcons.plus,
                size: 20, color: HayPetColors.textTertiary),
            const SizedBox(height: 4),
            Text(
              '还可 $remaining',
              style: const TextStyle(
                fontSize: 11,
                color: HayPetColors.textTertiary,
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
    return Stack(
      children: [
        GestureDetector(
          onTap: onClose,
          child: Container(
            color: Colors.black87,
            child: Center(
              child: GestureDetector(
                onTap: () {},
                child: isVideo
                    ? const Icon(LucideIcons.play,
                        size: 64, color: Colors.white)
                    : Image.file(
                        File(url),
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => const Icon(
                          LucideIcons.image,
                          size: 64,
                          color: Colors.white54,
                        ),
                      ),
              ),
            ),
          ),
        ),
        Positioned(
          top: MediaQuery.of(context).padding.top + 8,
          right: 16,
          child: GestureDetector(
            onTap: onClose,
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.25),
                shape: BoxShape.circle,
              ),
              child: const Icon(LucideIcons.x, size: 20, color: Colors.white),
            ),
          ),
        ),
      ],
    );
  }
}
