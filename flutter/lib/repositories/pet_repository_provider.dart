import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'in_memory_pet_repository.dart';
import 'pet_repository.dart';

PetRepository createPetRepository(Ref ref) {
  return InMemoryPetRepository();
}
