import '../models/photo.dart';
import 'photo_repository.dart';

class InMemoryPhotoRepository implements PhotoRepository {
  InMemoryPhotoRepository({bool seedMock = false}) {
    if (seedMock) {
      _photos.addAll(_mockPhotos);
    }
  }

  final List<PetPhoto> _photos = [];

  @override
  Future<Map<String, dynamic>> uploadMedia(
    String petId, {
    required String filename,
    required List<int> bytes,
  }) async {
    final extension = filename.split('.').last.toLowerCase();
    final type = const {'mp4', 'mov', 'webm'}.contains(extension)
        ? 'video'
        : const {'mp3', 'm4a', 'aac', 'wav', 'ogg', 'flac'}.contains(extension)
            ? 'audio'
            : 'image';
    return {
      'name': filename,
      'url': 'memory://$petId/$filename',
      'type': type,
      'mime_type': type == 'video'
          ? 'video/mp4'
          : type == 'audio'
              ? 'audio/mpeg'
              : 'image/jpeg',
      'size_bytes': bytes.length,
      'storage_key': 'memory/$petId/$filename',
    };
  }

  @override
  Future<List<PetPhoto>> listPhotos(String petId) async {
    if (_photos.where((photo) => photo.petId == petId).isEmpty &&
        _photos.isNotEmpty) {
      _photos.addAll(_mockPhotosForPet(petId));
    }
    final items = _photos.where((photo) => photo.petId == petId).toList();
    items.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return items;
  }

  @override
  Future<PetPhoto> createPhoto(String petId, PetPhoto photo) async {
    final created = photo.copyWith(
      id: photo.id.isEmpty
          ? 'p-${DateTime.now().microsecondsSinceEpoch}'
          : null,
      petId: petId,
      createdAt: photo.createdAt,
    );
    _photos.removeWhere((item) => item.id == created.id);
    _photos.insert(0, created);
    return created;
  }

  @override
  Future<PetPhoto> updatePhoto(String petId, PetPhoto photo) async {
    final index = _photos
        .indexWhere((item) => item.id == photo.id && item.petId == petId);
    if (index != -1) {
      _photos[index] = photo;
    }
    return photo;
  }

  @override
  Future<void> deletePhoto(String petId, String id) async {
    _photos.removeWhere((item) => item.id == id && item.petId == petId);
  }
}

final _mockPhotos = <PetPhoto>[
  ..._mockPhotosForPet('pet-001'),
  ..._mockPhotosForPet('pet-mango'),
  PetPhoto(
    id: 'p4',
    petId: 'pet-002',
    name: '彩虹的漂亮羽毛',
    url: 'https://picsum.photos/seed/conure1/600/480',
    category: 'daily',
    tags: const ['日常', '纪念日'],
    isFavorite: true,
    takenAt: '2023-08-20T08:55:00Z',
    createdAt: DateTime.parse('2023-08-20T09:00:00Z'),
  ),
  PetPhoto(
    id: 'p5',
    petId: 'pet-002',
    name: '彩虹玩耍',
    url: 'https://picsum.photos/seed/conure2/600/480',
    category: 'daily',
    tags: const ['日常'],
    createdAt: DateTime.parse('2023-09-01T13:00:00Z'),
  ),
  PetPhoto(
    id: 'p6',
    petId: 'pet-003',
    name: '灰灰说话',
    url: 'https://picsum.photos/seed/grey1/600/480',
    category: 'daily',
    tags: const ['日常', '说话'],
    isFavorite: true,
    takenAt: '2022-03-10T08:55:00Z',
    createdAt: DateTime.parse('2022-03-10T09:00:00Z'),
  ),
  PetPhoto(
    id: 'p7',
    petId: 'pet-003',
    name: '灰灰体检',
    url: 'https://picsum.photos/seed/grey2/600/480',
    source: 'record',
    recordId: 'ev11',
    recordType: 'event',
    category: 'medical',
    tags: const ['事件记录', '医疗', '体检'],
    createdAt: DateTime.parse('2026-06-15T10:00:00Z'),
  ),
];

List<PetPhoto> _mockPhotosForPet(String petId) {
  return [
    PetPhoto(
      id: '$petId-photo-1',
      petId: petId,
      name: '小绿刚到家',
      url: 'https://picsum.photos/seed/parrot1/600/480',
      category: 'daily',
      tags: const ['日常', '纪念日'],
      isFavorite: true,
      takenAt: '2024-04-01T08:55:00Z',
      createdAt: DateTime.parse('2024-04-01T09:00:00Z'),
    ),
    PetPhoto(
      id: '$petId-photo-2',
      petId: petId,
      name: '小绿晒太阳',
      url: 'https://picsum.photos/seed/parrot2/600/480',
      category: 'daily',
      tags: const ['日常'],
      createdAt: DateTime.parse('2024-04-10T13:00:00Z'),
    ),
    PetPhoto(
      id: '$petId-photo-3',
      petId: petId,
      name: '体检记录',
      url: 'https://picsum.photos/seed/parrot3/600/480',
      source: 'record',
      recordId: 'ev1',
      recordType: 'event',
      category: 'medical',
      tags: const ['事件记录', '医疗', '体检'],
      createdAt: DateTime.parse('2026-06-15T10:00:00Z'),
    ),
    PetPhoto(
      id: '$petId-photo-4',
      petId: petId,
      name: '晨间体重照片',
      url: 'https://picsum.photos/seed/parrot-weight/600/480',
      source: 'record',
      recordId: '$petId-weight-1',
      recordType: 'weight',
      category: 'weight',
      tags: const ['体重记录'],
      createdAt: DateTime.parse('2026-07-02T07:30:00Z'),
    ),
    PetPhoto(
      id: '$petId-photo-5',
      petId: petId,
      name: '主粮购物小票',
      url: 'https://picsum.photos/seed/parrot-expense/600/480',
      source: 'record',
      recordId: '$petId-expense-1',
      recordType: 'expense',
      category: 'food',
      tags: const ['花费记录', '食物'],
      createdAt: DateTime.parse('2026-07-01T12:20:00Z'),
    ),
  ];
}
