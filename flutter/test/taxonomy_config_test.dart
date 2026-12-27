import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/models/expense_record.dart';
import 'package:haypet_mobile/models/pet_config.dart';
import 'package:haypet_mobile/models/photo.dart';
import 'package:haypet_mobile/providers/event_providers.dart';
import 'package:haypet_mobile/providers/expense_providers.dart';
import 'package:haypet_mobile/providers/photo_providers.dart';
import 'package:haypet_mobile/providers/weight_providers.dart';
import 'package:haypet_mobile/repositories/default_pet_config.dart';
import 'package:haypet_mobile/utils/insights_metrics.dart';
import 'package:haypet_mobile/utils/taxonomy_resolver.dart';

void main() {
  test('generated catalog preserves legacy names and complete color references',
      () {
    expect(defaultPetConfig.catalogRevision, 2);
    expect(defaultPetConfig.types, hasLength(7));
    expect(defaultPetConfig.breeds, hasLength(45));
    expect(defaultPetConfig.colors, hasLength(33));
    expect(defaultPetConfig.avatarPresets, hasLength(7));
    expect(defaultPetConfig.ageStages, hasLength(4));
    expect(defaultPetConfig.breedById('布偶猫')?.id, 'ragdoll');
    expect(defaultPetConfig.breedById('ragdoll')?.adultWeightRange, isNull);
    expect(defaultPetConfig.breedById('budgerigar')?.lifespanYears['min'], 5);
    final colors = defaultPetConfig.colors.map((item) => item.id).toSet();
    for (final breed in defaultPetConfig.breeds) {
      expect(colors.containsAll(breed.colors), isTrue, reason: breed.id);
    }
    final roundTrip = PetConfig.fromJson({
      ...defaultPetConfig.toJson(),
      'account_override_version': 9,
    });
    expect(roundTrip.accountOverrideVersion, 9);
    expect(roundTrip.toJson()['account_override_version'], 9);
    expect(roundTrip.breedById('布偶猫')?.id, 'ragdoll');
    expect(roundTrip.ageStages.last.maxMonths, isNull);
  });

  test('default pet config includes record taxonomy groups', () {
    expect(defaultPetConfig.taxonomyItems('expense').map((item) => item.id),
        contains('food'));
    expect(defaultPetConfig.taxonomyItems('event').map((item) => item.id),
        contains('vaccination'));
    expect(defaultPetConfig.taxonomyItems('photo_tags').map((item) => item.id),
        containsAll(['weight', 'expense', 'event']));
    expect(defaultPetConfig.taxonomyItemById('event', 'vaccine')?.id,
        'vaccination');
    expect(defaultPetConfig.taxonomyLabel('photo_tags', 'weight'), '体重记录');
  });

  test('pet config parses server taxonomy and sorts enabled items', () {
    final config = PetConfig.fromJson({
      'schema_version': '1.0.0',
      'version': 8,
      'updated_at': '2026-07-10T00:00:00Z',
      'units': {'weight': 'g', 'length': 'cm', 'currency': 'CNY'},
      'types': [],
      'breeds': [],
      'colors': [],
      'avatar_presets': [],
      'record_categories': {
        'expense': [
          {
            'id': 'medical',
            'label': '医疗',
            'icon': 'BriefcaseMedical',
            'color': '#ef4444',
            'sort': 20,
            'enabled': true,
          },
          {
            'id': 'food',
            'label': '口粮',
            'icon': 'Bowl',
            'color': '#8b5cf6',
            'sort': 10,
            'enabled': true,
            'aliases': ['bird_food'],
          },
          {
            'id': 'hidden',
            'label': '隐藏',
            'icon': 'EyeOff',
            'color': '#64748b',
            'sort': 5,
            'enabled': false,
          },
        ],
      },
    });

    expect(config.taxonomyItems('expense').map((item) => item.id),
        ['food', 'medical']);
    expect(config.taxonomyItems('expense', includeDisabled: true).first.id,
        'hidden');
    expect(config.taxonomyItemById('expense', 'bird_food')?.label, '口粮');
  });

  test('taxonomy resolver labels aliases and legacy photo tags', () {
    final resolver = TaxonomyResolver(defaultPetConfig);

    expect(resolver.expenseLabel('bird_food'), '食物');
    expect(resolver.eventLabel('vaccine'), '疫苗');
    expect(resolver.photoTagId('体重记录'), 'weight');
    expect(resolver.photoTagLabel('expense'), '花费记录');
  });

  test('photo tag summary reads fixed tags from taxonomy', () {
    final resolver = TaxonomyResolver(defaultPetConfig);
    final now = DateTime(2026, 7, 11);
    final state = PhotoState(
      photos: [
        PetPhoto(
          id: 'p1',
          petId: 'pet-1',
          name: 'old',
          url: '/tmp/old.jpg',
          tags: const ['体重记录'],
          createdAt: now,
        ),
        PetPhoto(
          id: 'p2',
          petId: 'pet-1',
          name: 'new',
          url: '/tmp/new.jpg',
          tags: const ['weight'],
          createdAt: now,
        ),
      ],
    );

    final weightTag =
        state.tagsWithInfo(resolver).singleWhere((tag) => tag.name == 'weight');

    expect(weightTag.label, '体重记录');
    expect(weightTag.count, 2);
  });

  test('insight metrics resolves expense category labels from taxonomy', () {
    final now = DateTime(2026, 7, 11);
    final config = PetConfig.fromJson({
      'schema_version': '1.0.0',
      'version': 9,
      'updated_at': '2026-07-11T00:00:00Z',
      'units': {'weight': 'g', 'length': 'cm', 'currency': 'CNY'},
      'types': [],
      'breeds': [],
      'colors': [],
      'avatar_presets': [],
      'record_categories': {
        'expense': [
          {
            'id': 'food',
            'label': '口粮',
            'icon': 'Bowl',
            'color': '#8b5cf6',
            'sort': 10,
            'enabled': true,
            'aliases': ['bird_food'],
          },
        ],
      },
    });

    final metrics = buildInsightMetrics(
      weightState: const WeightState(),
      expenseState: ExpenseState(
        records: [
          ExpenseRecord(
            id: 'e1',
            petId: 'pet-1',
            amount: 88,
            category: 'bird_food',
            date: '2026-07-11',
            createdAt: now,
            updatedAt: now,
          ),
        ],
      ),
      eventState: const EventState(),
      scope: InsightScope.month,
      focusDate: now,
      petConfig: config,
    );

    expect(metrics.expense.categoryRanking.single.label, '口粮');
    expect(metrics.expense.categoryRanking.single.count, 1);
  });
}
