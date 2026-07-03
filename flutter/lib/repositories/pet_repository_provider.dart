import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/client.dart';
import '../providers/session_providers.dart';
import 'api_pet_repository.dart';
import 'in_memory_pet_repository.dart';
import 'pet_repository.dart';
import 'repository_source.dart';

PetRepository createPetRepository(Ref ref) {
  final source = repositorySourceForSession(ref.watch(sessionProvider).mode);
  if (source == RepositorySource.remote) {
    return ApiPetRepository(ApiClient());
  }
  return InMemoryPetRepository(seedMock: source == RepositorySource.mock);
}
