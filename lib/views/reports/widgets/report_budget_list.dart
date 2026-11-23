import 'package:expenser/core/constants/app_icons.dart';
import 'package:expenser/core/utils/formatters/date_labels.dart';
import 'package:expenser/core/utils/formatters/money.dart';
import 'package:expenser/core/utils/formatters/report_labels.dart';
import 'package:expenser/core/utils/theme/app_palette.dart';
import 'package:expenser/models/financial_report.dart';
import 'package:expenser/views/budgets/widgets/budget_progress_bar.dart';
import 'package:expenser/views/reports/widgets/report_progress_row.dart';
import 'package:expenser/views/reports/widgets/report_section.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Budget plans overlapping the report period, with their usage.
class ReportBudgetList extends StatelessWidget {
  const ReportBudgetList({super.key, required this.budgets});

  final List<BudgetReportItem> budgets;

  @override
  Widget build(BuildContext context) {
    if (budgets.isEmpty) {
      return const ReportSectionEmpty('No budgets in this period');
    }
    final palette = context.palette;
    return Column(
      children: [
        for (final b in budgets)
          ReportProgressRow(
            icon: AppIcons.navBudgets,
            color: palette.accent,
            progressColor: budgetUsageColor(
              palette,
              usage: b.usage,
              warningAt: b.alertThreshold,
              normal: palette.accent,
            ),
            title: b.title,
            subtitle:
                '${budgetStatusName(b.status)} · '
                '${dateRangeLabel(b.range.start, b.range.end)}',
            progress: b.usage,
            progressLabel: percentLabel(b.usage),
            detail:
                b.isOverspent
                    ? '${formatMoney(-b.remaining, b.currency)} over '
                        '${formatMoney(b.limit, b.currency)}'
                    : '${formatMoney(b.spent, b.currency)} of '
                        '${formatMoney(b.limit, b.currency)}',
            onTap: () => context.push('/budgets/plan/${b.planId}'),
          ),
      ],
    );
  }
}
