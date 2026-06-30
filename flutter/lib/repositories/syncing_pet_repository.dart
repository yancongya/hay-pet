import '../models/pet.dart';
import 'drift_pet_repository.dart';
import 'pet_repository.dart';

class SyncingPetRepository implements PetRepository {
  SyncingPetRepository({
    required DriftPetRepository local,
    required PetRepository remote,
    required Future<bool> Function() hasRemoteSession,
  })  : _local = local,
        _remote = remote,
        _hasRemoteSession = hasRemoteSession;

  final DriftPetRepository _local;
  final PetRepository _remote;
  final Future<bool> Function() _hasRemoteSession;

  @override
  Future<List<Pet>> listPets() async {
    final localPets = await _local.listPets();
    if (!await _canUseRemote()) return localPets;

    try {
      final remotePets = await _remote.listPets();
      await _local.replaceAll(remotePets);
      return remotePets;
    } catch (_) {
      return localPets;
    }
  }

  @override
  Future<Pet?> getPet(String id) async {
    if (await _canUseRemote()) {
      try {
        final remotePet = await _remote.getPet(id);
        if (remotePet != null) await _local.upsertPet(remotePet);
        return remotePet;
      } catch (_) {
        return _local.getPet(id);
      }
    }
    return _local.getPet(id);
  }

  @override
  Future<Pet> createPet(PetDraft draft) async {
    if (await _canUseRemote()) {
      try {
        final remotePet = await _remote.createPet(draft);
        await _local.upsertPet(remotePet);
        return remotePet;
      } catch (_) {
        return _local.createPet(draft);
      }
    }
    return _local.createPet(draft);
  }

  @override
  Future<Pet> updatePet(String id, PetDraft draft) async {
    if (await _canUseRemote()) {
      try {
        final remotePet = await _remote.updatePet(id, draft);
        await _local.upsertPet(remotePet);
        return remotePet;
      } catch (_) {
        return _local.updatePet(id, draft);
      }
    }
    return _local.updatePet(id, draft);
  }

  @override
  Future<void> deletePet(String id) async {
    if (await _canUseRemote()) {
      try {
        await _remote.deletePet(id);
      } catch (_) {
        await _local.deletePet(id);
        return;
      }
    }
    await _local.deletePet(id);
  }

  Future<bool> _canUseRemote() async {
    try {
      return _hasRemoteSession();
    } catch (_) {
      return false;
    }
  }
}
