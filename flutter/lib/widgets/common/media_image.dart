import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../providers/media_access_provider.dart';
import '../../services/media_access_service.dart';
import '../../utils/media_resolver.dart';
import 'avatar_svg.dart';

class MediaImage extends StatelessWidget {
  const MediaImage(this.url,
      {super.key,
      this.fit = BoxFit.cover,
      this.width,
      this.height,
      this.errorBuilder});

  final String url;
  final BoxFit fit;
  final double? width;
  final double? height;
  final ImageErrorWidgetBuilder? errorBuilder;

  Widget _error(BuildContext context, Object error, StackTrace? stack) =>
      errorBuilder?.call(context, error, stack) ??
      const Center(child: Icon(Icons.broken_image_outlined));

  bool get _svg =>
      Uri.tryParse(url)?.path.toLowerCase().endsWith('.svg') == true;

  Widget _bytes(BuildContext context, Uint8List bytes, {bool svg = false}) =>
      svg || _svg
          ? AvatarSvg(
              url: url,
              bytes: bytes,
              fit: fit,
              fallback:
                  _error(context, const FormatException('Invalid SVG'), null))
          : Image.memory(bytes, fit: fit, errorBuilder: _error);

  @override
  Widget build(BuildContext context) {
    Widget content;
    final asset = resolveDefaultAsset(url);
    final uri = Uri.tryParse(url);
    if (asset != null) {
      content = asset.toLowerCase().endsWith('.svg')
          ? SvgPicture.asset(asset, fit: fit, errorBuilder: _error)
          : Image.asset(asset, fit: fit, errorBuilder: _error);
    } else if (url.startsWith('data:')) {
      try {
        final data = UriData.parse(url);
        content = _bytes(context, data.contentAsBytes(),
            svg: data.mimeType == 'image/svg+xml');
      } catch (error, stack) {
        content = _error(context, error, stack);
      }
    } else if (isManagedLocalMedia(url) ||
        url.startsWith('/uploads/') ||
        shouldLoadAsNetworkImage(url)) {
      content = _ResolvedMediaImage(image: this);
    } else if (url.startsWith('blob:')) {
      content = _publicNetwork(context);
    } else if (!kIsWeb &&
        uri != null &&
        (uri.scheme == 'file' ||
            !uri.hasScheme ||
            RegExp(r'^[a-zA-Z]:[\\/]').hasMatch(url))) {
      content = Image.file(uri.scheme == 'file' ? File.fromUri(uri) : File(url),
          fit: fit, errorBuilder: _error);
    } else {
      content = _error(context, const FormatException('Invalid image'), null);
    }
    return SizedBox(width: width, height: height, child: content);
  }

  Widget _publicNetwork(BuildContext context) {
    final uri = Uri.tryParse(url);
    if (uri?.queryParameters.containsKey('access') == true ||
        uri?.userInfo.isNotEmpty == true) {
      return _error(context, const FormatException('Foreign grant'), null);
    }
    return _svg
        ? AvatarSvg(
            url: url,
            fit: fit,
            fallback:
                _error(context, const FormatException('Invalid SVG'), null))
        : Image.network(url, fit: fit, errorBuilder: _error);
  }
}

class _ResolvedMediaImage extends ConsumerStatefulWidget {
  const _ResolvedMediaImage({required this.image});
  final MediaImage image;

  @override
  ConsumerState<_ResolvedMediaImage> createState() =>
      _ResolvedMediaImageState();
}

class _ResolvedMediaImageState extends ConsumerState<_ResolvedMediaImage> {
  MediaAccessService? _service;
  String? _original;
  Future<Uint8List>? _bytes;

  @override
  Widget build(BuildContext context) {
    final image = widget.image;
    final service = ref.watch(mediaAccessProvider);
    try {
      // Managed references are not private HTTP uploads or filesystem paths.
      if (!isManagedLocalMedia(image.url) &&
          !service.isPrivateMedia(image.url)) {
        return image._publicNetwork(context);
      }
      if (!identical(service, _service) || _original != image.url) {
        _service = service;
        _original = image.url;
        _bytes = service.readBytes(image.url);
      }
    } catch (error, stack) {
      return image._error(context, error, stack);
    }
    return FutureBuilder<Uint8List>(
      key: ObjectKey(_bytes),
      future: _bytes,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return image._error(context, snapshot.error!, snapshot.stackTrace);
        }
        if (!service.isCurrentSession || snapshot.data == null) {
          return const SizedBox.shrink();
        }
        return image._bytes(context, snapshot.data!);
      },
    );
  }
}
