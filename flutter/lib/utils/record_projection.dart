import 'package:flutter/material.dart';

import '../providers/event_providers.dart';
import '../providers/expense_providers.dart';
import '../providers/weight_providers.dart';
import '../utils/taxonomy_resolver.dart';
import '../utils/weight_units.dart';

class UnifiedRecord {
  const UnifiedRecord({
    required this.id,
    required this.type,
    required this.date,
    required this.title,
    required this.subtitle,
    required this.trailing,
    required this.icon,
    required this.iconColor,
    required this.titleColor,
    required this.raw,
    this.trailingSuffix,
    this.isSystemLog = false,
    this.images = const [],
    this.searchIndex = '',
  });

  final String id;
  final String type;
  final DateTime date;
  final String title;
  final String subtitle;
  final String trailing;
  final String? trailingSuffix;
  final IconData icon;
  final Color iconColor;
  final Color titleColor;
  final Object raw;
  final bool isSystemLog;
  final List<String> images;
  final String searchIndex;
}

List<UnifiedRecord> buildUnifiedRecords({
  required WeightState weightState,
  required ExpenseState expenseState,
  required EventState eventState,
  required TaxonomyResolver taxonomy,
}) {
  final records = <UnifiedRecord>[];

  for (final record in weightState.records) {
    final parsed = DateTime.tryParse(record.date);
    if (parsed == null) continue;
    final unit = _weightUnitLabel(record.unit);
    records.add(
      UnifiedRecord(
        id: record.id,
        type: 'weight',
        date: parsed,
        title: '体重',
        subtitle: _recordRemark(record.notes, fallback: '记录体重变化'),
        trailing: _formatCompactWeight(record.weight, weightState.unit),
        trailingSuffix: unit,
        icon: Icons.monitor_weight_outlined,
        iconColor: const Color(0xFF21A67A),
        titleColor: const Color(0xFF21A67A),
        raw: record,
        images: record.images,
        searchIndex: [
          record.weight.toString(),
          record.unit,
          record.notes ?? '',
          '体重',
        ].join(' '),
      ),
    );
  }

  for (final record in expenseState.sortedRecords) {
    final parsed = DateTime.tryParse(record.date);
    if (parsed == null) continue;
    final categoryLabel = taxonomy.expenseLabel(record.category);
    records.add(
      UnifiedRecord(
        id: record.id,
        type: 'expense',
        date: parsed,
        title: categoryLabel,
        subtitle: _recordRemark(record.notes, fallback: '花费记录'),
        trailing: '￥${record.amount.toStringAsFixed(2)}',
        icon: Icons.payments_outlined,
        iconColor: const Color(0xFF8B5CF6),
        titleColor: const Color(0xFF8B5CF6),
        raw: record,
        images: record.images,
        searchIndex: [
          record.amount.toString(),
          categoryLabel,
          record.notes ?? '',
        ].join(' '),
      ),
    );
  }

  for (final record in eventState.sortedRecords) {
    if (record.isCheckinTask) continue;
    final parsed = DateTime.tryParse(record.date);
    if (parsed == null) continue;
    final isCheckin = record.isCheckinRecord;
    final isSystem = record.isSystem;
    final typeLabel = taxonomy.eventLabel(record.recordType);
    final title = record.description.trim().isEmpty
        ? (isCheckin ? '打卡记录' : typeLabel)
        : record.description.trim();
    final fallback = switch ((isCheckin, isSystem)) {
      (true, _) => '打卡项目 · $typeLabel',
      (_, true) => '系统日志 · $typeLabel',
      _ => typeLabel,
    };
    final trailing = isCheckin ? '打卡' : typeLabel;
    final icon = switch (record.recordType) {
      'profile_change' => Icons.badge_outlined,
      'settings_change' => Icons.settings_outlined,
      'system' => Icons.history_outlined,
      _ when isCheckin => Icons.check_circle_outline,
      _ => Icons.article_outlined,
    };
    final color = switch ((isCheckin, isSystem)) {
      (true, _) => const Color(0xFFF28D34),
      (_, true) => const Color(0xFF64748B),
      _ => const Color(0xFF4B74C6),
    };
    records.add(
      UnifiedRecord(
        id: record.id,
        type: 'event',
        date: parsed,
        title: title,
        subtitle: _recordRemark(
          record.notes,
          fallback: fallback,
        ),
        trailing: trailing,
        icon: icon,
        iconColor: color,
        titleColor: color,
        raw: record,
        isSystemLog: isSystem,
        images: record.images,
        searchIndex: [
          record.description,
          record.recordType,
          record.eventCategory,
          record.notes ?? '',
          typeLabel,
          isCheckin ? '打卡' : '',
          isSystem ? '系统日志' : '',
        ].join(' '),
      ),
    );
  }

  records.sort((a, b) {
    final dateCompare = b.date.compareTo(a.date);
    if (dateCompare != 0) return dateCompare;
    return a.type.compareTo(b.type);
  });
  return records;
}

String _formatCompactWeight(double grams, WeightUnit unit) {
  final value = gramsToWeight(grams, unit);
  final decimals = unit == WeightUnit.gram ? 1 : 2;
  return '${value.toStringAsFixed(decimals)}${unit.label}';
}

String _weightUnitLabel(String unit) {
  return switch (unit) {
    'kg' => 'kg',
    'lb' => 'lb',
    _ => 'g',
  };
}

String _recordRemark(String? notes, {required String fallback}) {
  final value = notes?.trim();
  return value == null || value.isEmpty ? fallback : value;
}
