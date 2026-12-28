import 'dart:math' as math;
import 'package:image_picker/image_picker.dart';
import 'media_resolver.dart';

/// Use a bounded content header before falling back to picker metadata.
/// Conflicting names are rejected, since durable record URLs are later
/// classified by extension.
Future<bool> pickedMediaIsVideo(XFile file, {bool cameraVideo = false}) async {
  final count = math.min(await file.length(), 64);
  final header = <int>[];
  if (count > 0) {
    await for (final bytes in file.openRead(0, count)) {
      header.addAll(bytes);
    }
  }
  final detected = sniffPickedMediaVideo(header);
  final mime = file.mimeType?.toLowerCase();
  final headerText = String.fromCharCodes(header);
  // The mixed chooser is for images and videos, not audio attachments.
  if (count == 0 ||
      mime?.startsWith('audio/') == true ||
      (headerText.startsWith('OggS') &&
          (headerText.contains('OpusHead') || headerText.contains('vorbis')))) {
    throw const FormatException('请选择有效的照片或视频');
  }
  final name = file.name.toLowerCase();
  final namedVideo = isVideoMedia(name);
  final namedImage = const [
    'jpg',
    'jpeg',
    'png',
    'gif',
    'webp',
    'bmp',
    'tif',
    'tiff',
    'heic',
    'heif',
    'avif',
    'ico'
  ].contains(name.split('.').last);
  if (detected != null) {
    if ((detected && (namedImage || mime?.startsWith('image/') == true)) ||
        (!detected && (namedVideo || mime?.startsWith('video/') == true))) {
      throw const FormatException('媒体内容与文件类型不一致，请重新选择');
    }
    return detected;
  }
  if (cameraVideo || mime?.startsWith('video/') == true || namedVideo) {
    return true;
  }
  if (mime?.startsWith('image/') == true || namedImage) return false;
  throw const FormatException('请选择有效的照片或视频');
}

/// Null means unrecognized header; server upload validation remains final.
bool? sniffPickedMediaVideo(List<int> bytes) {
  bool matches(int start, List<int> pattern) {
    if (start + pattern.length > bytes.length) return false;
    for (var i = 0; i < pattern.length; i++) {
      if (bytes[start + i] != pattern[i]) return false;
    }
    return true;
  }

  bool ascii(int start, String text) => matches(start, text.codeUnits);
  if (matches(0, [0xff, 0xd8, 0xff]) ||
      matches(0, [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]) ||
      ascii(0, 'GIF87a') ||
      ascii(0, 'GIF89a') ||
      ascii(0, 'BM') ||
      matches(0, [0x49, 0x49, 0x2a, 0x00]) ||
      matches(0, [0x4d, 0x4d, 0x00, 0x2a])) {
    return false;
  }
  if (ascii(0, 'RIFF')) {
    if (ascii(8, 'WEBP')) return false;
    if (ascii(8, 'AVI ')) return true;
  }
  if (matches(0, [0x1a, 0x45, 0xdf, 0xa3]) || ascii(0, 'OggS')) return true;
  if (ascii(4, 'ftyp') && bytes.length >= 12) {
    const images = [
      'avif',
      'avis',
      'heic',
      'heix',
      'hevc',
      'hevx',
      'mif1',
      'msf1'
    ];
    const videos = [
      'isom',
      'iso2',
      'iso5',
      'iso6',
      'mp41',
      'mp42',
      'avc1',
      'dash',
      'M4V ',
      'qt  ',
      '3gp4',
      '3gp5',
      '3g2a'
    ];
    final boxSize =
        bytes[0] * 0x1000000 + bytes[1] * 0x10000 + bytes[2] * 0x100 + bytes[3];
    bool hasBrand(List<String> brands) {
      if (brands.any((b) => ascii(8, b))) return true;
      for (var offset = 16;
          offset + 4 <= math.min(bytes.length, boxSize);
          offset += 4) {
        if (brands.any((b) => ascii(offset, b))) return true;
      }
      return false;
    }

    if (hasBrand(images)) return false;
    if (hasBrand(videos)) return true;
  }
  return null;
}
