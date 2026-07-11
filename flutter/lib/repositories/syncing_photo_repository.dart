import '../models/photo.dart';
import 'photo_repository.dart';

class SyncingPhotoRepository implements PhotoRepository {
  const SyncingPhotoRepository({
    required PhotoRepository local,
    required PhotoRepository remote,
    required Future<bool> Function() hasRemoteSession,
  })  : _local = local,
        _remote = remote,
        _hasRemoteSession = hasRemoteSession;

  final PhotoRepository _local;
  final PhotoRepository _remote;
  final Future<bool> Function() _hasRemoteSession;

  @override
  Future<Map<String, dynamic>> uploadMedia(
    String petId, {
    required String filename,
    required List<int> bytes,
  }) async {
    if (!await _hasRemoteSession()) {
      return _local.uploadMedia(petId, filename: filename, bytes: bytes);
    }
    try {
      return _remote.uploadMedia(petId, filename: filename, bytes: bytes);
    } catch (_) {
      return _local.uploadMedia(petId, filename: filename, bytes: bytes);
    }
  }

  @override
  Future<List<PetPhoto>> listPhotos(String petId) async {
    if (!await _hasRemoteSession()) {
      return _local.listPhotos(petId);
    }
    try {
      final remote = await _remote.listPhotos(petId);
      for (final photo in remote) {
        await _local.updatePhoto(petId, photo);
      }
      return remote;
    } catch (_) {
      return _local.listPhotos(petId);
    }
  }

  @override
  Future<PetPhoto> createPhoto(String petId, PetPhoto photo) async {
    final local = await _local.createPhoto(petId, photo);
    if (!await _hasRemoteSession()) return local;
    try {
      final remote = await _remote.createPhoto(petId, local);
      await _local.updatePhoto(petId, remote);
      return remote;
    } catch (_) {
      return local;
    }
  }

  @override
  Future<PetPhoto> updatePhoto(String petId, PetPhoto photo) async {
    final local = await _local.updatePhoto(petId, photo);
    if (!await _hasRemoteSession()) return local;
    try {
      final remote = await _remote.updatePhoto(petId, local);
      await _local.updatePhoto(petId, remote);
      return remote;
    } catch (_) {
      return local;
    }
  }

  @override
  Future<void> deletePhoto(String petId, String id) async {
    await _local.deletePhoto(petId, id);
    if (!await _hasRemoteSession()) return;
    try {
      await _remote.deletePhoto(petId, id);
    } catch (_) {
      // Local delete is kept; sync queue will retry through the account engine.
    }
  }
}
