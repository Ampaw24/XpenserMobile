import 'package:expenser/core/utils/formatters/money.dart';
import 'package:expenser/core/utils/responsive/responsive.dart';
import 'package:expenser/core/utils/theme/app_palette.dart';
import 'package:expenser/models/financial_report.dart';
import 'package:flutter/material.dart';

/// Row of compact key figures under the summary card.
class ReportMetricTiles extends StatelessWidget {
  const ReportMetricTiles({super.key, required this.report});

  final FinancialReport report;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final gap = SizedBox(width: context.rs(10));

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _MetricTile(
            icon: Icons.calendar_today_rounded,
            color: palette.info,
            label: 'Daily average',
            value: formatMoney(report.averageDailyExpense, report.currency),
          ),
          gap,
          _MetricTile(
            icon: Icons.receipt_long_rounded,
            color: palette.accent,
            label: 'Transactions',
            value: '${report.transactionCount}',
          ),
          gap,
          _MetricTile(
            icon: Icons.savings_rounded,
            color: palette.success,
            label: 'Saved',
            value: formatMoney(report.savedInPeriod, report.currency),
          ),
        ],
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Expanded(
      child: Semantics(
        label: '$label: $value',
        excludeSemantics: true,
        child: Container(
          padding: EdgeInsets.all(context.rs(12)),
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(context.rs(18)),
            border: Border.all(color: palette.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: EdgeInsets.all(context.rs(7)),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(context.rs(10)),
                ),
                child: Icon(icon, size: context.rs(16), color: color),
              ),
              SizedBox(height: context.rs(10)),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: context.rs(11.5),
                  color: palette.textSecondary,
                ),
              ),
              SizedBox(height: context.rs(2)),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: context.rs(14),
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
