import 'media_size_stub.dart' if (dart.library.io) 'media_size_io.dart'
    as media_size;

Future<int?> mediaSizeBytes(String pathOrUrl) {
  return media_size.mediaSizeBytes(pathOrUrl);
}
