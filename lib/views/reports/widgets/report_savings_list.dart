import 'package:expenser/core/constants/icon_registry.dart';
import 'package:expenser/core/utils/extensions/color_extensions.dart';
import 'package:expenser/core/utils/formatters/money.dart';
import 'package:expenser/core/utils/formatters/report_labels.dart';
import 'package:expenser/core/utils/theme/app_palette.dart';
import 'package:expenser/models/financial_report.dart';
import 'package:expenser/views/reports/widgets/report_progress_row.dart';
import 'package:expenser/views/reports/widgets/report_section.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

/// Progress of every savings goal.
class ReportSavingsList extends StatelessWidget {
  const ReportSavingsList({
    super.key,
    required this.goals,
    required this.currency,
  });

  final List<SavingsReportItem> goals;
  final String currency;

  @override
  Widget build(BuildContext context) {
    if (goals.isEmpty) {
      return const ReportSectionEmpty('No savings goals yet');
    }
    final palette = context.palette;
    final dates = DateFormat.yMMMd();

    return Column(
      children: [
        for (final g in goals)
          ReportProgressRow(
            icon: IconRegistry.savingsGoal(g.iconCodePoint),
            color: colorFromHex(g.colorHex, fallback: palette.accent),
            progressColor: g.isCompleted ? palette.success : null,
            title: g.name,
            subtitle:
                g.isCompleted
                    ? 'Completed'
                    : 'Target ${dates.format(g.targetDate)}',
            progress: g.progress,
            progressLabel: percentLabel(g.progress),
            detail:
                '${formatMoney(g.saved, currency)} of '
                '${formatMoney(g.target, currency)}',
            onTap: () => context.push('/savings'),
          ),
      ],
    );
  }
}
