import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../theme/theme.dart';
import '../../theme/tokens.dart';

class DateTimePickerWidget extends StatelessWidget {
  const DateTimePickerWidget({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final String value;
  final ValueChanged<String> onChanged;

  String _formatDisplay(String iso) {
    if (iso.isEmpty) return '';
    try {
      final dt = DateTime.parse(iso);
      return DateFormat('yyyy年MM月dd日 HH:mm', 'zh').format(dt);
    } catch (_) {
      return iso;
    }
  }

  @override
  Widget build(BuildContext context) {
    final display = _formatDisplay(value);
    return GestureDetector(
      onTap: () async {
        final now = value.isNotEmpty ? DateTime.parse(value) : DateTime.now();
        final date = await showDatePicker(
          context: context,
          initialDate: now,
          firstDate: DateTime(2000),
          lastDate: DateTime(2100),
          helpText: '选择日期',
          cancelText: '取消',
          confirmText: '下一步',
        );
        if (date == null || !context.mounted) return;

        final time = await showTimePicker(
          context: context,
          initialTime: TimeOfDay.fromDateTime(now),
          helpText: '选择时间',
          cancelText: '取消',
          confirmText: '确定',
        );
        if (time == null || !context.mounted) return;

        final dt = DateTime(
          date.year,
          date.month,
          date.day,
          time.hour,
          time.minute,
        );
        onChanged(DateFormat("yyyy-MM-dd'T'HH:mm").format(dt));
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(HayPetRadius.sm),
          border: Border.all(color: HayPetColors.border),
          color: HayPetColors.bgSecondary,
        ),
        child: Row(
          children: [
            Icon(
              LucideIcons.clock,
              size: 16,
              color: value.isEmpty
                  ? HayPetColors.textTertiary
                  : HayPetColors.textSecondary,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                display.isEmpty ? '选择日期和时间' : display,
                style: TextStyle(
                  fontSize: 14,
                  color: display.isEmpty
                      ? HayPetColors.textTertiary
                      : HayPetColors.text,
                ),
              ),
            ),
            if (value.isNotEmpty)
              GestureDetector(
                onTap: () => onChanged(''),
                child: const Icon(
                  LucideIcons.x,
                  size: 16,
                  color: HayPetColors.textTertiary,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
