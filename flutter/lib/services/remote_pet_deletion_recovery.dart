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

/// Web has no native outbox tree to preserve; its repositories remain API-first.
class RemotePetDeletionRecovery {
  const RemotePetDeletionRecovery();

  Future<int> prepare(
          {List<Map<String, dynamic>> incomingChanges = const []}) async =>
      0;
  Future<bool> isSuppressed(String petId) async => false;
  Future<List<RemotePetRecoveryItem>> list() async => const [];
}
