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
  test('latest insight date excludes other pets and invalid dates', () {
    final now = DateTime(2026, 12, 28);
    WeightRecord weight(String id, String petId, String date) => WeightRecord(
        id: id,
        petId: petId,
        weight: 40,
        date: date,
        createdAt: now,
        updatedAt: now);
    final weights = WeightState(records: [
      weight('a', 'p', '2026-05-01'),
      weight('b', 'other', '2026-12-20'),
      weight('c', 'p', 'invalid')
    ]);
    final expenses = ExpenseState(records: [
      ExpenseRecord(
          id: 'e',
          petId: 'p',
          amount: 12,
          category: 'food',
          date: '2026-07-02',
          createdAt: now,
          updatedAt: now)
    ]);
    const events = EventState(records: []);
    expect(
        latestInsightRecordDate(
            weightState: weights,
            expenseState: expenses,
            eventState: events,
            petId: 'p'),
        DateTime(2026, 7, 2));
    expect(
        latestInsightRecordDate(
            weightState: weights,
            expenseState: expenses,
            eventState: events,
            petId: 'p',
            type: InsightType.weight),
        DateTime(2026, 5, 1));
    expect(
        latestInsightRecordDate(
            weightState: weights,
            expenseState: expenses,
            eventState: events,
            petId: 'missing'),
        isNull);
  });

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

  test('filters another pet and derives check-ins from the selected period',
      () {
    final now = DateTime(2026, 7, 10);
    final pet = Pet(
      id: 'pet-1',
      name: '小绿',
      type: 'parrot',
      species: 'budgerigar',
      createdAt: now,
      updatedAt: now,
    );
    WeightRecord weight(String id, String petId) => WeightRecord(
          id: id,
          petId: petId,
          weight: 40,
          date: '2026-07-02',
          createdAt: now,
          updatedAt: now,
        );
    ExpenseRecord expense(String id, String petId) => ExpenseRecord(
          id: id,
          petId: petId,
          amount: 50,
          category: 'food',
          date: '2026-07-03',
          createdAt: now,
          updatedAt: now,
        );
    EventRecord event({
      required String id,
      required String petId,
      required String date,
      String category = 'normal',
      String? parentTaskId,
      String? checkinDate,
      int totalCheckins = 0,
    }) =>
        EventRecord(
          id: id,
          petId: petId,
          recordType: 'checkin',
          description: id,
          date: date,
          eventCategory: category,
          parentTaskId: parentTaskId,
          checkinDate: checkinDate,
          totalCheckins: totalCheckins,
          createdAt: now,
          updatedAt: now,
        );

    final metrics = buildInsightMetrics(
      weightState: WeightState(
        records: [
          weight('own-weight', 'pet-1'),
          weight('other-weight', 'pet-2')
        ],
      ),
      expenseState: ExpenseState(
        records: [
          expense('own-expense', 'pet-1'),
          expense('other-expense', 'pet-2'),
        ],
      ),
      eventState: EventState(
        records: [
          event(id: 'own-event', petId: 'pet-1', date: '2026-07-04'),
          event(id: 'other-event', petId: 'pet-2', date: '2026-07-04'),
          event(
            id: 'in-period-checkin',
            petId: 'pet-1',
            date: '2026-08-05',
            category: 'checkin_record',
            parentTaskId: 'task-1',
            checkinDate: '2026-07-05',
          ),
          event(
            id: 'outside-checkin',
            petId: 'pet-1',
            date: '2026-07-06',
            category: 'checkin_record',
            parentTaskId: 'task-1',
            checkinDate: '2026-06-30',
          ),
          event(
            id: 'task-1',
            petId: 'pet-1',
            date: '2026-01-01',
            category: 'checkin_task',
            totalCheckins: 99,
          ),
        ],
      ),
      scope: InsightScope.month,
      focusDate: now,
      pet: pet,
    );

    expect(metrics.weight.records.map((record) => record.id), ['own-weight']);
    expect(metrics.expense.records.map((record) => record.id), ['own-expense']);
    expect(
      metrics.event.records.map((record) => record.id),
      ['in-period-checkin', 'own-event'],
    );
    expect(metrics.event.taskCount, 1);
    expect(metrics.event.totalCheckins, 1);
    expect(metrics.event.averageStreak, 1);
    expect(metrics.event.completionRate, isNull);
    expect(metrics.totalRecords, 4);
  });

  test('normalizes check-in streak dates across daylight-saving offsets', () {
    final now = DateTime(2026, 3, 10);
    final pet = Pet(
      id: 'pet-1',
      name: '小绿',
      type: 'parrot',
      species: 'budgerigar',
      createdAt: now,
      updatedAt: now,
    );
    EventRecord checkin(String id, String checkinDate) => EventRecord(
          id: id,
          petId: pet.id,
          recordType: 'checkin',
          description: id,
          date: checkinDate,
          eventCategory: 'checkin_record',
          parentTaskId: 'task-1',
          checkinDate: checkinDate,
          createdAt: now,
          updatedAt: now,
        );

    final metrics = buildInsightMetrics(
      weightState: const WeightState(),
      expenseState: const ExpenseState(),
      eventState: EventState(
        records: [
          checkin('before-dst', '2026-03-08T00:00:00-05:00'),
          checkin('after-dst', '2026-03-09T00:00:00-04:00'),
        ],
      ),
      scope: InsightScope.month,
      focusDate: now,
      pet: pet,
    );

    expect(metrics.event.totalCheckins, 2);
    expect(metrics.event.averageStreak, 2);
  });
}
