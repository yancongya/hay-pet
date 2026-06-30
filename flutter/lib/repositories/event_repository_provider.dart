import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'event_repository.dart';
import 'in_memory_event_repository.dart';

EventRepository createEventRepository(Ref ref) {
  return InMemoryEventRepository();
}
