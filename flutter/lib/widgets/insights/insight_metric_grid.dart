import 'package:flutter/material.dart';

import '../../theme/tokens.dart';

class InsightMetric {
  const InsightMetric({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.caption,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final String? caption;
}

class InsightMetricGrid extends StatelessWidget {
  const InsightMetricGrid({
    super.key,
    required this.metrics,
  });

  final List<InsightMetric> metrics;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
        final columns = constraints.maxWidth >= 680 && scale < 1.5
            ? 4
            : (constraints.maxWidth < 380 && scale > 1.3 ? 1 : 2);
        final width =
            (constraints.maxWidth - (columns - 1) * HayPetSpacing.sm) / columns;
        return Wrap(
          spacing: HayPetSpacing.sm,
          runSpacing: HayPetSpacing.sm,
          children: [
            for (final metric in metrics)
              SizedBox(width: width, child: _MetricTile(metric: metric))
          ],
        );
      },
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({required this.metric});

  final InsightMetric metric;

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    return Card(
      child: ConstrainedBox(
        constraints:
            BoxConstraints(minHeight: 106 + (scale - 1).clamp(0, 2) * 54),
        child: Padding(
          padding: const EdgeInsets.all(HayPetSpacing.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(metric.icon, size: 20, color: metric.color),
                  const SizedBox(width: 8),
                  if (metric.caption != null)
                    Expanded(
                        child: Text(metric.caption!,
                            style: TextStyle(
                                fontSize: 12,
                                color: metric.color,
                                fontWeight: FontWeight.w600))),
                ],
              ),
              const SizedBox(height: HayPetSpacing.sm),
              Text(metric.value,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0,
                        color: HayPetText.primary(context),
                      )),
              const SizedBox(height: 2),
              Text(metric.label,
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: HayPetText.secondary(context))),
            ],
          ),
        ),
      ),
    );
  }
}
