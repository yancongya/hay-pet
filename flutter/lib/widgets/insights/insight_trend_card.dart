import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../theme/tokens.dart';
import '../../utils/insights_metrics.dart';
import '../common/app_empty.dart';

class InsightTrendCard extends StatelessWidget {
  const InsightTrendCard({
    super.key,
    required this.title,
    required this.points,
    required this.color,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final List<InsightTrendPoint> points;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
            ),
            if (subtitle != null)
              Text(
                subtitle!,
                style: TextStyle(
                  color: HayPetText.tertiary(context),
                  fontWeight: FontWeight.w700,
                ),
              ),
          ],
        ),
        const SizedBox(height: HayPetSpacing.md),
        SizedBox(
          height: 190,
          child: points.length < 2
              ? const AppEmpty(icon: Icons.show_chart, title: '趋势数据不足')
              : LineChart(
                  LineChartData(
                    minY: _minY,
                    maxY: _maxY,
                    gridData: FlGridData(
                      show: true,
                      drawVerticalLine: false,
                      horizontalInterval: _interval,
                      getDrawingHorizontalLine: (_) => FlLine(
                        color: HayPetBorder.divider(context),
                        strokeWidth: 1,
                      ),
                    ),
                    titlesData: FlTitlesData(
                      topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      leftTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          interval: _bottomInterval,
                          reservedSize: 24,
                          getTitlesWidget: (value, meta) {
                            final index = value.toInt();
                            if (index < 0 || index >= points.length) {
                              return const SizedBox.shrink();
                            }
                            return Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                points[index].label,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: HayPetText.tertiary(context),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    borderData: FlBorderData(show: false),
                    lineTouchData: LineTouchData(
                      touchTooltipData: LineTouchTooltipData(
                        tooltipBgColor: HayPetSurface.elevated(context),
                        getTooltipItems: (spots) => [
                          for (final spot in spots)
                            LineTooltipItem(
                              spot.y.toStringAsFixed(spot.y % 1 == 0 ? 0 : 1),
                              TextStyle(
                                color: color,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                        ],
                      ),
                    ),
                    lineBarsData: [
                      LineChartBarData(
                        spots: [
                          for (var i = 0; i < points.length; i++)
                            FlSpot(i.toDouble(), points[i].value),
                        ],
                        isCurved: true,
                        barWidth: 3,
                        color: color,
                        dotData: FlDotData(show: points.length <= 8),
                        belowBarData: BarAreaData(
                          show: true,
                          color: color.withValues(alpha: 0.12),
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }

  double get _minY {
    final min =
        points.map((point) => point.value).reduce((a, b) => a < b ? a : b);
    if (min == 0) return 0;
    return min * 0.9;
  }

  double get _maxY {
    final max =
        points.map((point) => point.value).reduce((a, b) => a > b ? a : b);
    if (max == 0) return 1;
    return max * 1.12;
  }

  double get _interval {
    final span = (_maxY - _minY).abs();
    if (span <= 0) return 1;
    return span / 3;
  }

  double get _bottomInterval {
    if (points.length <= 6) return 1;
    return (points.length / 4).ceilToDouble();
  }
}
