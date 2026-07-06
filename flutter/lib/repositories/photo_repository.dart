import '../models/photo.dart';

abstract class PhotoRepository {
  Future<List<PetPhoto>> listPhotos(String petId);
  Future<PetPhoto> createPhoto(String petId, PetPhoto photo);
  Future<PetPhoto> updatePhoto(String petId, PetPhoto photo);
  Future<void> deletePhoto(String petId, String id);
}
