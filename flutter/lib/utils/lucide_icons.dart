import 'package:flutter/material.dart';

final Map<String, IconData> lucideIconMap = {
  'Scale': Icons.monitor_weight_outlined,
  'DollarSign': Icons.attach_money,
  'ClipboardList': Icons.list_alt_outlined,
  'X': Icons.close,
  'Plus': Icons.add,
  'UtensilsCrossed': Icons.restaurant,
  'Stethoscope': Icons.medical_services_outlined,
  'Scissors': Icons.content_cut,
  'Package': Icons.inventory_2_outlined,
  'Box': Icons.inbox_outlined,
  'Footprints': Icons.pets,
  'Syringe': Icons.vaccines_outlined,
  'HeartPulse': Icons.favorite_border,
  'Bug': Icons.bug_report_outlined,
  'Thermometer': Icons.thermostat_outlined,
  'Pill': Icons.medication_outlined,
  'Sparkles': Icons.auto_awesome,
  'Dumbbell': Icons.fitness_center_outlined,
  'Home': Icons.home_outlined,
  'Car': Icons.directions_car_outlined,
  'Film': Icons.movie_outlined,
  'ShoppingBag': Icons.shopping_bag_outlined,
  'BookOpen': Icons.book_outlined,
  'Coffee': Icons.coffee_outlined,
  'Music': Icons.music_note_outlined,
  'Camera': Icons.camera_alt_outlined,
  'Gift': Icons.card_giftcard,
  'TreePine': Icons.forest_outlined,
  'Droplets': Icons.water_drop_outlined,
  'Zap': Icons.bolt,
  'Shield': Icons.shield_outlined,
  'Clock': Icons.access_time,
  'Tag': Icons.sell_outlined,
  'Repeat': Icons.repeat,
  'CalendarCheck': Icons.calendar_month_outlined,
  'Eye': Icons.visibility_outlined,
  'Trash2': Icons.delete_outline,
  'CheckCircle': Icons.check_circle_outlined,
  'AlertCircle': Icons.error_outline,
  'Image': Icons.image_outlined,
  'Play': Icons.play_circle_outline,
  'ChevronDown': Icons.keyboard_arrow_down,
};

IconData resolveIcon(String name) {
  return lucideIconMap[name] ?? Icons.inbox_outlined;
}

final List<String> allIconNames = lucideIconMap.keys.toList();

const List<String> defaultExpenseCategoryIcons = [
  'UtensilsCrossed', 'Stethoscope', 'Scissors', 'Footprints', 'Package', 'Box',
];

const List<String> defaultEventTypeIcons = [
  'Syringe', 'Stethoscope', 'Bug', 'Thermometer', 'Scissors', 'Box',
];
