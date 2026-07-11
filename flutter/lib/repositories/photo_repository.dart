import '../models/photo.dart';

abstract class PhotoRepository {
  Future<Map<String, dynamic>> uploadMedia(
    String petId, {
    required String filename,
    required List<int> bytes,
  });
  Future<List<PetPhoto>> listPhotos(String petId);
  Future<PetPhoto> createPhoto(String petId, PetPhoto photo);
  Future<PetPhoto> updatePhoto(String petId, PetPhoto photo);
  Future<void> deletePhoto(String petId, String id);
}
