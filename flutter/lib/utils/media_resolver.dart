import 'package:flutter/foundation.dart';

import '../api/endpoints.dart';

String? resolveMediaUrl(String? value) {
  final url = value?.trim();
  if (url == null || url.isEmpty) return null;
  if (url.startsWith('/uploads/')) {
    final api = Uri.parse(hayPetApiBaseUrl);
    return api.replace(path: url, query: null, fragment: null).toString();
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
