import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/models/pet_config.dart';
import 'package:haypet_mobile/repositories/default_pet_config.dart';

void main() {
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
}
