import 'package:flutter/foundation.dart';

import '../api/endpoints.dart';

String? resolveMediaUrl(String? value) {
  final url = value?.trim();
  if (url == null || url.isEmpty) return null;
  if (url.startsWith('/uploads/')) {
    final api = Uri.parse(hayPetApiBaseUrl);
    return api.resolve(url).toString();
  }
  return url;
}

String? resolveDefaultAsset(String? value) {
  final url = value?.trim();
  if (url == null || url.isEmpty) return null;
  if (url.startsWith('/defaults/')) {
    return 'assets/images/${url.split('/').last}';
  }
  if (url.startsWith('assets/')) return url;
  return null;
}

bool shouldLoadAsNetworkImage(String value) {
  if (value.startsWith('mock://')) return false;
  if (value.startsWith('data:')) return true;
  if (value.startsWith('http://') || value.startsWith('https://')) return true;
  return kIsWeb && value.startsWith('/');
}

bool isVideoMedia(String url, {String? type, String? mimeType}) {
  if (type == 'video' || mimeType?.startsWith('video/') == true) return true;
  if (type == 'image' || mimeType?.startsWith('image/') == true) return false;
  final value = url.trim().toLowerCase();
  if (value.startsWith('data:')) return value.startsWith('data:video/');
  final path = Uri.tryParse(value)?.path ?? value;
  return const ['mp4', 'm4v', 'webm', 'ogg', 'ogv', 'mov', 'avi', 'mkv']
      .contains(path.split('.').last);
}
