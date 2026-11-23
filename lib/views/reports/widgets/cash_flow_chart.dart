import 'dart:math' as math;

import 'package:expenser/core/utils/formatters/money.dart';
import 'package:expenser/core/utils/responsive/responsive.dart';
import 'package:expenser/core/utils/theme/app_palette.dart';
import 'package:expenser/models/financial_report.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

/// Grouped income/spending bars per week or month.
class CashFlowChart extends StatelessWidget {
  const CashFlowChart({
    super.key,
    required this.points,
    required this.currency,
  });

  final List<CashFlowPoint> points;
  final String currency;

  static const _maxLabels = 6;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final maxY = points.fold<double>(
      0,
      (m, p) => math.max(m, math.max(p.income, p.expense)),
    );
    final labelEvery = (points.length / _maxLabels).ceil().clamp(1, 1 << 20);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _LegendDot(color: palette.success, label: 'Income'),
            SizedBox(width: context.rs(16)),
            _LegendDot(color: palette.danger, label: 'Spent'),
          ],
        ),
        SizedBox(height: context.rs(16)),
        AspectRatio(
          aspectRatio: 1.9,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final slot = constraints.maxWidth / math.max(points.length, 1);
              final rodWidth = (slot * 0.3).clamp(2.0, context.rs(14));
              return BarChart(
                BarChartData(
                  maxY: maxY > 0 ? maxY * 1.2 : 1,
                  alignment: BarChartAlignment.spaceAround,
                  borderData: FlBorderData(show: false),
                  gridData: FlGridData(
                    drawVerticalLine: false,
                    horizontalInterval: maxY > 0 ? maxY * 1.2 / 4 : 0.25,
                    getDrawingHorizontalLine:
                        (_) => FlLine(
                          color: palette.border.withValues(alpha: 0.6),
                          strokeWidth: 1,
                          dashArray: const [4, 4],
                        ),
                  ),
                  titlesData: FlTitlesData(
                    leftTitles: const AxisTitles(),
                    topTitles: const AxisTitles(),
                    rightTitles: const AxisTitles(),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: context.rs(26),
                        getTitlesWidget:
                            (value, _) =>
                                _axisLabel(context, value.toInt(), labelEvery),
                      ),
                    ),
                  ),
                  barTouchData: BarTouchData(
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipColor: (_) => palette.hero,
                      getTooltipItem:
                          (group, _, rod, rodIndex) => BarTooltipItem(
                            '${rodIndex == 0 ? 'Income' : 'Spent'}\n'
                            '${formatMoney(rod.toY, currency)}',
                            TextStyle(
                              color: palette.onHero,
                              fontSize: context.rs(11),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                    ),
                  ),
                  barGroups: [
                    for (var i = 0; i < points.length; i++)
                      BarChartGroupData(
                        x: i,
                        barsSpace: rodWidth * 0.3,
                        barRods: [
                          _rod(points[i].income, palette.success, rodWidth),
                          _rod(points[i].expense, palette.danger, rodWidth),
                        ],
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  BarChartRodData _rod(double value, Color color, double width) =>
      BarChartRodData(
        toY: value,
        color: color,
        width: width,
        borderRadius: BorderRadius.vertical(top: Radius.circular(width / 2)),
      );

  Widget _axisLabel(BuildContext context, int index, int every) {
    if (index < 0 || index >= points.length || index % every != 0) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: EdgeInsets.only(top: context.rs(8)),
      child: Text(
        points[index].label,
        style: TextStyle(
          fontSize: context.rs(10.5),
          color: context.palette.textSecondary,
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: context.rs(8),
          height: context.rs(8),
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        SizedBox(width: context.rs(6)),
        Text(
          label,
          style: TextStyle(
            fontSize: context.rs(12),
            color: context.palette.textSecondary,
          ),
        ),
      ],
    );
  }
}
