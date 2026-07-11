import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/models/event_record.dart';
import 'package:haypet_mobile/models/expense_record.dart';
import 'package:haypet_mobile/models/pet.dart';
import 'package:haypet_mobile/models/weight_record.dart';
import 'package:haypet_mobile/providers/event_providers.dart';
import 'package:haypet_mobile/providers/expense_providers.dart';
import 'package:haypet_mobile/providers/weight_providers.dart';
import 'package:haypet_mobile/repositories/default_pet_config.dart';
import 'package:haypet_mobile/utils/insights_metrics.dart';

void main() {
  test('buildInsightMetrics uses pet config baselines', () {
    final now = DateTime(2026, 7, 1);
    final metrics = buildInsightMetrics(
      weightState: WeightState(
        records: [
          WeightRecord(
            id: 'w1',
            petId: 'pet-1',
            weight: 43,
            date: '2026-07-02',
            createdAt: now,
            updatedAt: now,
          ),
        ],
      ),
      expenseState: ExpenseState(
        records: [
          ExpenseRecord(
            id: 'e1',
            petId: 'pet-1',
            amount: 120,
            category: 'food',
            date: '2026-07-02',
            createdAt: now,
            updatedAt: now,
          ),
        ],
      ),
      eventState: EventState(
        records: [
          EventRecord(
            id: 'ev1',
            petId: 'pet-1',
            recordType: 'bathing',
            description: '洗澡',
            date: '2026-07-02',
            createdAt: now,
            updatedAt: now,
          ),
        ],
      ),
      scope: InsightScope.month,
      focusDate: now,
      pet: Pet(
        id: 'pet-1',
        name: '小绿',
        type: 'parrot',
        species: 'budgerigar',
        birthDate: '2024-03-15',
        createdAt: now,
        updatedAt: now,
      ),
      petConfig: defaultPetConfig,
    );

    expect(metrics.weight.baseline, isNotNull);
    expect(metrics.weight.baseline!.rangeText, '30-40g');
    expect(metrics.weight.baseline!.inRange, isFalse);
    expect(metrics.expense.benchmark?.rangeText, '¥50-150');
    expect(metrics.event.commonEventHits, contains('洗澡'));
  });
}
