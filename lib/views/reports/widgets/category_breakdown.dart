import 'package:expenser/core/constants/icon_registry.dart';
import 'package:expenser/core/utils/extensions/color_extensions.dart';
import 'package:expenser/core/utils/formatters/money.dart';
import 'package:expenser/core/utils/formatters/report_labels.dart';
import 'package:expenser/core/utils/responsive/responsive.dart';
import 'package:expenser/core/utils/theme/app_motion.dart';
import 'package:expenser/core/utils/theme/app_palette.dart';
import 'package:expenser/models/financial_report.dart';
import 'package:expenser/views/budgets/widgets/budget_progress_bar.dart';
import 'package:expenser/views/reports/widgets/report_section.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

/// Donut of spending shares with a ranked, expandable category list.
class CategoryBreakdown extends StatefulWidget {
  const CategoryBreakdown({super.key, required this.report});

  final FinancialReport report;

  @override
  State<CategoryBreakdown> createState() => _CategoryBreakdownState();
}

class _CategoryBreakdownState extends State<CategoryBreakdown> {
  static const _collapsedCount = 5;

  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final report = widget.report;
    final categories = report.categories;
    if (categories.isEmpty) {
      return const ReportSectionEmpty('No spending in this period');
    }
    final visible =
        _expanded ? categories : categories.take(_collapsedCount).toList();
    final hiddenCount = categories.length - _collapsedCount;

    return AnimatedSize(
      duration: AppMotion.medium,
      curve: AppMotion.standard,
      alignment: Alignment.topCenter,
      child: Column(
        children: [
          _Donut(report: report),
          SizedBox(height: context.rs(20)),
          for (final category in visible)
            _CategoryRow(
              category: category,
              share: report.shareOf(category),
              currency: report.currency,
            ),
          if (hiddenCount > 0)
            TextButton(
              onPressed: () => setState(() => _expanded = !_expanded),
              child: Text(_expanded ? 'Show less' : 'Show $hiddenCount more'),
            ),
        ],
      ),
    );
  }
}

class _Donut extends StatelessWidget {
  const _Donut({required this.report});

  final FinancialReport report;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return FractionallySizedBox(
      widthFactor: 0.62,
      child: AspectRatio(
        aspectRatio: 1,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final size = constraints.maxWidth;
            return Stack(
              alignment: Alignment.center,
              children: [
                PieChart(
                  PieChartData(
                    centerSpaceRadius: size * 0.32,
                    sectionsSpace: context.rs(2),
                    startDegreeOffset: -90,
                    sections: [
                      for (final c in report.categories)
                        PieChartSectionData(
                          value: c.amount,
                          color: colorFromHex(
                            c.colorHex,
                            fallback: palette.accent,
                          ),
                          radius: size * 0.14,
                          showTitle: false,
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: EdgeInsets.all(size * 0.24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Total spent',
                        style: TextStyle(
                          fontSize: context.rs(11.5),
                          color: palette.textSecondary,
                        ),
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          formatMoney(report.expense, report.currency),
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: context.rs(16),
                            fontWeight: FontWeight.w700,
                            color: palette.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({
    required this.category,
    required this.share,
    required this.currency,
  });

  final CategorySpend category;
  final double share;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final color = colorFromHex(category.colorHex, fallback: palette.accent);
    final count = category.transactionCount;

    return Padding(
      padding: EdgeInsets.symmetric(vertical: context.rs(8)),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(context.rs(9)),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(context.rs(12)),
            ),
            child: Icon(
              IconRegistry.material(category.iconCodePoint),
              size: context.rs(18),
              color: color,
            ),
          ),
          SizedBox(width: context.rs(12)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        category.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: context.rs(14),
                          fontWeight: FontWeight.w600,
                          color: palette.textPrimary,
                        ),
                      ),
                    ),
                    Text(
                      formatMoney(category.amount, currency),
                      style: TextStyle(
                        fontSize: context.rs(13.5),
                        fontWeight: FontWeight.w700,
                        color: palette.textPrimary,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: context.rs(6)),
                BudgetProgressBar(
                  usage: share,
                  color: color,
                  height: context.rs(5),
                ),
                SizedBox(height: context.rs(4)),
                Text(
                  '${percentLabel(share)} · $count '
                  '${count == 1 ? 'transaction' : 'transactions'}',
                  style: TextStyle(
                    fontSize: context.rs(11.5),
                    color: palette.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
