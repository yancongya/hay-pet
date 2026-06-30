import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'in_memory_weight_repository.dart';
import 'weight_repository.dart';

WeightRepository createWeightRepository(Ref ref) {
  return InMemoryWeightRepository();
}
