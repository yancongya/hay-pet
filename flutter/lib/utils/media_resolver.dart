import 'package:flutter/foundation.dart';

String? resolveMediaUrl(String? value) {
  final url = value?.trim();
  if (url == null || url.isEmpty) return null;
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
