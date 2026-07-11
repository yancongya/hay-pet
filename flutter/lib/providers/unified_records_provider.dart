import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../utils/record_projection.dart';
import '../utils/taxonomy_resolver.dart';
import 'event_providers.dart';
import 'expense_providers.dart';
import 'pet_config_provider.dart';
import 'weight_providers.dart';

final unifiedRecordsProvider = Provider<List<UnifiedRecord>>((ref) {
  final weightState = ref.watch(weightStateProvider);
  final expenseState = ref.watch(expenseStateProvider);
  final eventState = ref.watch(eventStateProvider);
  final taxonomy = TaxonomyResolver(ref.watch(petConfigProvider).config);

  return buildUnifiedRecords(
    weightState: weightState,
    expenseState: expenseState,
    eventState: eventState,
    taxonomy: taxonomy,
  );
});
