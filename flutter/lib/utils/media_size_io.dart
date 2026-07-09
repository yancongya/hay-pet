import 'dart:convert';
import 'dart:io';

Future<int?> mediaSizeBytes(String pathOrUrl) async {
  final value = pathOrUrl.trim();
  if (value.isEmpty) return null;
  if (value.startsWith('data:')) {
    final comma = value.indexOf(',');
    if (comma == -1) return null;
    final payload = value.substring(comma + 1);
    if (value.substring(0, comma).contains(';base64')) {
      return base64Decode(payload).length;
    }
    return utf8.encode(Uri.decodeComponent(payload)).length;
  }
  final uri = Uri.tryParse(value);
  if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')) {
    return null;
  }
  final filePath =
      uri != null && uri.scheme == 'file' ? uri.toFilePath() : value;
  final file = File(filePath);
  if (!await file.exists()) return null;
  return file.length();
}
