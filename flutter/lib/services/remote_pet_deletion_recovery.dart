class RemotePetRecoveryItem {
  const RemotePetRecoveryItem({
    required this.petId,
    required this.petName,
    required this.changeId,
    required this.discoveredAt,
    required this.pendingByType,
  });

  final String petId;
  final String petName;
  final int changeId;
  final DateTime discoveredAt;
  final Map<String, int> pendingByType;
  int get pendingCount => pendingByType.values.fold(0, (a, b) => a + b);
}

class RemotePetRecoveryDestination {
  const RemotePetRecoveryDestination.existing({
    required this.petId,
    required this.name,
  }) : createPet = false;

  const RemotePetRecoveryDestination.newPet({required this.name})
      : petId = null,
        createPet = true;

  final String? petId;
  final String name;
  final bool createPet;
}

class RemotePetRecoveryPreview {
  const RemotePetRecoveryPreview({
    required this.pendingCount,
    required this.restorableCount,
    required this.dependencyCount,
    required this.deletionCount,
    required this.hasPetChanges,
    required this.canCreatePet,
    this.destination,
    this.completedSteps = 0,
    this.lastError,
  });

  final int pendingCount;
  final int restorableCount;
  final int dependencyCount;
  final int deletionCount;
  final bool hasPetChanges;
  final bool canCreatePet;
  final RemotePetRecoveryDestination? destination;
  final int completedSteps;
  final String? lastError;
}

class RemotePetRecoveryProgress {
  const RemotePetRecoveryProgress({
    required this.message,
    required this.completed,
    required this.total,
  });

  final String message;
  final int completed;
  final int total;
}

class RemotePetRecoveryResult {
  const RemotePetRecoveryResult({
    required this.targetPetId,
    required this.recordCount,
    required this.deletionCount,
  });

  final String targetPetId;
  final int recordCount;
  final int deletionCount;
}

/// Web has no native outbox tree to preserve; its repositories remain API-first.
class RemotePetDeletionRecovery {
  const RemotePetDeletionRecovery();

  Future<int> prepare(
          {List<Map<String, dynamic>> incomingChanges = const []}) async =>
      0;
  Future<bool> isSuppressed(String petId) async => false;
  Future<List<RemotePetRecoveryItem>> list() async => const [];

  Future<RemotePetRecoveryPreview> preview(RemotePetRecoveryItem item) async =>
      throw UnsupportedError('当前客户端没有本机保留数据');

  Future<RemotePetRecoveryResult> restore(
    RemotePetRecoveryItem item,
    RemotePetRecoveryDestination destination, {
    bool restart = false,
    void Function(RemotePetRecoveryProgress progress)? onProgress,
  }) async =>
      throw UnsupportedError('当前客户端没有本机保留数据');

  Future<void> discard(RemotePetRecoveryItem item) async =>
      throw UnsupportedError('当前客户端没有本机保留数据');

  void cancel() {}
}
