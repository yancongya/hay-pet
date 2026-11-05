import '../api/client.dart';
import '../utils/api_timestamp.dart';

/// Server evidence, not permission to remove local work or move a cursor.
class PetDeletionEvidence {
  PetDeletionEvidence({
    required this.petId,
    required this.changeId,
    required DateTime updatedAt,
  }) : updatedAt = updatedAt.toUtc() {
    if (!_isValidPetId(petId)) {
      throw ArgumentError.value(petId, 'petId', '宠物标识无效');
    }
    if (changeId <= 0) {
      throw ArgumentError.value(changeId, 'changeId', '删除凭证序号必须为正数');
    }
    if (this.updatedAt.year < 1 || this.updatedAt.year > 9999) {
      throw ArgumentError.value(updatedAt, 'updatedAt', '删除凭证时间无效');
    }
  }

  final String petId;
  final int changeId;
  final DateTime updatedAt;

  factory PetDeletionEvidence.fromJson(Map<String, dynamic> json) {
    final petId = json['entity_id'];
    final changeId = json['change_id'];
    if (json['entity_type'] != 'pet' ||
        json['action'] != 'delete' ||
        !json.containsKey('data') ||
        json['data'] != null ||
        petId is! String ||
        !_isValidPetId(petId) ||
        changeId is! int ||
        changeId <= 0) {
      throw const FormatException('宠物删除凭证格式无效，请重试');
    }
    return PetDeletionEvidence(
      petId: petId,
      changeId: changeId,
      updatedAt: _parseEvidenceTimestamp(json['updated_at']),
    );
  }

  /// Persist the same minimal envelope that [fromJson] validates.
  Map<String, dynamic> toJson() => {
        'entity_type': 'pet',
        'entity_id': petId,
        'action': 'delete',
        'data': null,
        'change_id': changeId,
        'updated_at': updatedAt.toIso8601String(),
      };
}

class PetDeletionEvidenceApi {
  const PetDeletionEvidenceApi({
    required ApiClient apiClient,
    required bool Function() isCurrentSession,
  })  : _apiClient = apiClient,
        _isCurrentSession = isCurrentSession;

  final ApiClient _apiClient;
  final bool Function() _isCurrentSession;

  /// The caller supplies its captured account-bound client and session guard.
  /// Missing IDs have no proof; HTTP, session and format errors always throw.
  Future<List<PetDeletionEvidence>> lookup(Iterable<String> petIds) async {
    _checkSession();
    final uniqueIds = <String>{};
    // Validate the whole input before any HTTP, including later batches.
    for (final petId in petIds) {
      if (!_isValidPetId(petId)) {
        throw ArgumentError.value(petId, 'petIds', '宠物标识无效');
      }
      uniqueIds.add(petId);
    }
    _checkSession();
    final requested = uniqueIds.toList(growable: false);
    final evidenceById = <String, PetDeletionEvidence>{};
    for (var start = 0; start < requested.length; start += 100) {
      final end =
          start + 100 < requested.length ? start + 100 : requested.length;
      final batch = requested.sublist(start, end);
      final batchIds = batch.toSet();
      final path = Uri(
        path: '/sync/pet-deletions',
        queryParameters: {'pet_id': batch},
      ).toString();
      final Object? response;
      _checkSession();
      try {
        response = await _apiClient.get(path);
      } finally {
        // Late failures must also be rejected as belonging to an old session.
        _checkSession();
      }
      if (response is! Map<String, dynamic> || response['deletions'] is! List) {
        throw const FormatException('宠物删除凭证响应无效，请重试');
      }
      for (final raw in response['deletions'] as List) {
        if (raw is! Map<String, dynamic>) {
          throw const FormatException('宠物删除凭证条目无效，请重试');
        }
        final evidence = PetDeletionEvidence.fromJson(raw);
        if (!batchIds.contains(evidence.petId)) {
          throw const FormatException('删除凭证包含未请求的宠物，已停止操作');
        }
        if (evidenceById.containsKey(evidence.petId)) {
          throw const FormatException('宠物删除凭证重复，已停止操作');
        }
        evidenceById[evidence.petId] = evidence;
      }
    }
    _checkSession();
    return List<PetDeletionEvidence>.unmodifiable(
      requested.map((id) => evidenceById[id]).whereType<PetDeletionEvidence>(),
    );
  }

  void _checkSession() {
    if (!_isCurrentSession()) {
      throw StateError('登录账号已变更，请重试');
    }
  }
}

bool _isValidPetId(String value) =>
    value.isNotEmpty && value.trim() == value && value.runes.length <= 200;

final _evidenceTimestampPattern = RegExp(
  r'^(\d{4})-(\d{2})-(\d{2})[Tt ](\d{2}):(\d{2}):(\d{2})'
  r'(?:\.\d{1,6})?(?:[Zz]|[+-](\d{2}):(\d{2}))?$',
);

DateTime _parseEvidenceTimestamp(Object? value) {
  if (value is! String || value.trim() != value) {
    throw const FormatException('宠物删除凭证时间无效，请重试');
  }
  final match = _evidenceTimestampPattern.firstMatch(value);
  if (match == null) {
    throw const FormatException('宠物删除凭证时间无效，请重试');
  }
  final year = int.parse(match[1]!);
  final month = int.parse(match[2]!);
  final day = int.parse(match[3]!);
  final hour = int.parse(match[4]!);
  final minute = int.parse(match[5]!);
  final second = int.parse(match[6]!);
  final offsetHour = int.parse(match[7] ?? '0');
  final offsetMinute = int.parse(match[8] ?? '0');
  // DateTime.parse normalizes overflows, which must not become valid evidence.
  if (year < 1 ||
      month < 1 ||
      month > 12 ||
      day < 1 ||
      day > DateTime.utc(year, month + 1, 0).day ||
      hour > 23 ||
      minute > 59 ||
      second > 59 ||
      offsetHour > 23 ||
      offsetMinute > 59) {
    throw const FormatException('宠物删除凭证时间无效，请重试');
  }
  final parsed = parseApiTimestamp(value);
  if (parsed.year < 1 || parsed.year > 9999) {
    throw const FormatException('宠物删除凭证时间无效，请重试');
  }
  return parsed;
}
