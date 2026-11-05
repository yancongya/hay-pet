import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import '../api/client.dart';
import '../models/photo.dart';
import '../services/record_creation_sync.dart';
import '../services/sync_change_store.dart';
import '../utils/uuid.dart';
import 'photo_repository.dart';

class ApiPhotoRepository implements PhotoRepository {
  ApiPhotoRepository(this._apiClient);

  final ApiClient _apiClient;
  String get backendUrl => _apiClient.baseUrl;
  final Map<String, String> _pendingUploads = {};

  Future<PetPhoto> runCreation(
          SyncChangeStore store, Future<PetPhoto> Function(PushCreation) create,
          {bool Function()? isCurrentSession}) =>
      runRecordCreation(_apiClient, store, create,
          isCurrentSession: isCurrentSession);

  @override
  Future<Map<String, dynamic>> uploadMedia(
    String petId, {
    required String filename,
    required List<int> bytes,
    String? uploadKey,
  }) async {
    const chunkThreshold = 8 * 1024 * 1024;
    if (bytes.length > chunkThreshold || uploadKey != null) {
      return uploadInChunks(petId,
          filename: filename, bytes: bytes, uploadKey: uploadKey);
    }
    return await _apiClient.uploadBytes(
      '/pets/$petId/media/upload',
      fieldName: 'file',
      filename: filename,
      bytes: bytes,
    ) as Map<String, dynamic>;
  }

  /// A pending transfer reuses its key after a lost reply. Durable callers can
  /// supply a persisted task key; this adapter does not persist local files.
  Future<Map<String, dynamic>> uploadInChunks(
    String petId, {
    required String filename,
    required List<int> bytes,
    String? uploadKey,
    Future<void> Function()? beforeSend,
  }) async {
    if (!RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(petId) ||
        filename.trim().isEmpty ||
        bytes.isEmpty ||
        bytes.length > 100 * 1024 * 1024 ||
        (uploadKey != null && !RegExp(r'^[a-f0-9]{64}$').hasMatch(uploadKey))) {
      throw const FormatException('媒体文件无效或超过允许的大小');
    }
    // Callers may reuse picker buffers during the asynchronous request.
    final content = Uint8List.fromList(bytes);
    final inputHash = sha256.convert(content).toString();
    const contentType = 'application/octet-stream';
    final fingerprint = sha256
        .convert(utf8.encode(jsonEncode([
          'media-v2',
          petId,
          filename,
          contentType,
          content.length,
          inputHash
        ])))
        .toString();
    final key = uploadKey ??
        _pendingUploads.putIfAbsent(fingerprint,
            () => sha256.convert(utf8.encode(uuidV4())).toString());
    void forget() {
      if (uploadKey == null && _pendingUploads[fingerprint] == key) {
        _pendingUploads.remove(fingerprint);
      }
    }

    try {
      final result = await _transfer(petId, filename, content, inputHash, key,
          beforeSend: beforeSend);
      forget();
      return result;
    } on ApiException catch (error) {
      if (const {400, 401, 403, 404, 409, 413, 422}
          .contains(error.statusCode)) {
        forget();
      }
      rethrow;
    }
  }

  Future<Map<String, dynamic>> _transfer(String petId, String filename,
      Uint8List content, String inputHash, String uploadKey,
      {Future<void> Function()? beforeSend}) async {
    final response = await _apiClient.post(
      '/pets/$petId/media/upload-sessions',
      body: {
        'filename': filename,
        'content_type': 'application/octet-stream',
        'size_bytes': content.length,
        'upload_key': uploadKey,
        'sha256': inputHash,
      },
      beforeSend: beforeSend,
    );
    if (response is! Map<String, dynamic>) throw _invalidUploadReceipt();
    final id = response['id'];
    final chunkSize = response['chunk_size'];
    final received = response['received'];
    final state = response['state'];
    if (id is! String ||
        !RegExp(r'^[A-Za-z0-9_-]{1,128}$').hasMatch(id) ||
        chunkSize is! int ||
        chunkSize < 1 ||
        chunkSize > 5 * 1024 * 1024 ||
        received is! List ||
        response['upload_key'] != uploadKey ||
        response['sha256'] != inputHash ||
        response['size_bytes'] != content.length ||
        !const {'uploading', 'completed'}.contains(state)) {
      throw _invalidUploadReceipt();
    }
    final count = (content.length + chunkSize - 1) ~/ chunkSize;
    if (received.any((index) => index is! int || index < 0 || index >= count) ||
        received.toSet().length != received.length) {
      throw _invalidUploadReceipt();
    }
    if (state == 'completed') {
      return validateUploadResult(response['result'], petId, inputHash);
    }
    final present = received.toSet();
    for (var index = 0; index < count; index++) {
      if (present.contains(index)) continue;
      final start = index * chunkSize;
      final end = start + chunkSize < content.length
          ? start + chunkSize
          : content.length;
      await _apiClient.putBytes(
        '/pets/$petId/media/upload-sessions/$id/chunks/$index',
        Uint8List.sublistView(content, start, end),
        beforeSend: beforeSend,
      );
    }
    final result = await _apiClient.post(
      '/pets/$petId/media/upload-sessions/$id/complete',
      beforeSend: beforeSend,
    );
    return validateUploadResult(result, petId, inputHash);
  }

  static Map<String, dynamic> validateUploadResult(
      dynamic result, String petId, String inputHash) {
    if (result is! Map<String, dynamic>) throw _invalidUploadReceipt();
    final key = result['storage_key'];
    final storedHash = result['stored_sha256'];
    final size = result['size_bytes'];
    final mimeType = result['mime_type'];
    if (key is! String ||
        !RegExp(r'^[A-Za-z0-9_-]+/[A-Za-z0-9_-]+/[A-Za-z0-9_.-]+$')
            .hasMatch(key) ||
        key.split('/')[1] != petId ||
        const {'.', '..'}.contains(key.split('/').last) ||
        result['url'] != '/uploads/$key' ||
        result['input_sha256'] != inputHash ||
        storedHash is! String ||
        !RegExp(r'^[a-f0-9]{64}$').hasMatch(storedHash) ||
        size is! int ||
        size <= 0 ||
        size > 100 * 1024 * 1024 ||
        mimeType is! String ||
        mimeType.isEmpty ||
        !const {'image', 'video', 'audio'}.contains(result['type'])) {
      throw _invalidUploadReceipt();
    }
    return result;
  }

  static FormatException _invalidUploadReceipt() =>
      const FormatException('上传会话或回执无效，请升级服务器后重试');

  @override
  Future<List<PetPhoto>> listPhotos(String petId) async {
    final response =
        await _apiClient.get('/pets/$petId/photos') as List<dynamic>;
    return response
        .map((item) => PetPhoto.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<PetPhoto> createPhoto(String petId, PetPhoto photo) async {
    final response = await _apiClient.post(
      '/pets/$petId/photos',
      body: photo.toApiJson(),
    ) as Map<String, dynamic>;
    return PetPhoto.fromJson(response);
  }

  @override
  Future<PetPhoto> updatePhoto(String petId, PetPhoto photo) async {
    final response = await _apiClient.put(
      '/pets/$petId/photos/${photo.id}',
      body: {
        'name': photo.name,
        'tags': photo.tags,
        'is_favorite': photo.isFavorite,
        'metadata': photo.metadata,
      },
    ) as Map<String, dynamic>;
    return PetPhoto.fromJson(response);
  }

  @override
  Future<void> deletePhoto(String petId, String id) async {
    await _apiClient.delete('/pets/$petId/photos/$id');
  }
}
