import 'package:expenser/core/constants/app_icons.dart';
import 'package:expenser/core/utils/responsive/responsive.dart';
import 'package:expenser/core/utils/theme/app_motion.dart';
import 'package:expenser/core/utils/theme/app_palette.dart';
import 'package:expenser/core/utils/widgets/app_empty_state.dart';
import 'package:expenser/core/utils/widgets/brand_watermark_background.dart';
import 'package:expenser/models/financial_report.dart';
import 'package:expenser/viewmodels/report_viewmodel.dart';
import 'package:expenser/views/reports/widgets/cash_flow_chart.dart';
import 'package:expenser/views/reports/widgets/category_breakdown.dart';
import 'package:expenser/views/reports/widgets/report_budget_list.dart';
import 'package:expenser/views/reports/widgets/report_export_bar.dart';
import 'package:expenser/views/reports/widgets/report_metric_tiles.dart';
import 'package:expenser/views/reports/widgets/report_period_selector.dart';
import 'package:expenser/views/reports/widgets/report_savings_list.dart';
import 'package:expenser/views/reports/widgets/report_section.dart';
import 'package:expenser/views/reports/widgets/report_summary_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class ReportsScreen extends ConsumerWidget {
  const ReportsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final report = ref.watch(financialReportProvider);
    final isEmpty =
        !report.hasActivity && report.budgets.isEmpty && report.savings.isEmpty;

    return Scaffold(
      body: BrandWatermarkBackground(
        child: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _ReportsHeader(),
              const ReportPeriodSelector(),
              SizedBox(height: context.rs(8)),
              Expanded(
                child: AnimatedSwitcher(
                  duration:
                      AppMotion.reduced(context)
                          ? Duration.zero
                          : AppMotion.medium,
                  switchInCurve: AppMotion.enter,
                  switchOutCurve: AppMotion.exit,
                  child:
                      isEmpty
                          ? const AppEmptyState(
                            key: ValueKey('empty'),
                            icon: AppIcons.analytics,
                            title: 'Nothing to report yet',
                            message:
                                'Add transactions, budgets or savings goals '
                                'to see them summarised here.',
                          )
                          : _ReportBody(
                            key: ValueKey(report.range),
                            report: report,
                          ),
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: isEmpty ? null : const ReportExportBar(),
    );
  }
}

class _ReportsHeader extends StatelessWidget {
  const _ReportsHeader();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final gutter = context.contentGutter;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        gutter - context.rs(8),
        context.rs(8),
        gutter,
        context.rs(14),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Back',
            icon: Icon(AppIcons.arrowLeft, size: context.rs(22)),
            onPressed: () => context.pop(),
          ),
          SizedBox(width: context.rs(4)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Reports',
                  style: TextStyle(
                    fontSize: context.rs(24),
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.4,
                    color: palette.textPrimary,
                  ),
                ),
                Text(
                  'Spending, budgets and savings at a glance',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: context.rs(13),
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

class _ReportBody extends StatelessWidget {
  const _ReportBody({super.key, required this.report});

  final FinancialReport report;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: EdgeInsets.fromLTRB(
        context.contentGutter,
        context.rs(8),
        context.contentGutter,
        context.rs(24),
      ),
      children: [
        ReportSummaryCard(report: report),
        SizedBox(height: context.rs(12)),
        ReportMetricTiles(report: report),
        ReportSection(
          title: 'Cash flow',
          caption: report.cashFlow.length > 1 ? _bucketCaption : null,
          child:
              report.hasActivity
                  ? CashFlowChart(
                    points: report.cashFlow,
                    currency: report.currency,
                  )
                  : const ReportSectionEmpty('No income or spending yet'),
        ),
        ReportSection(
          title: 'Spending by category',
          caption: _countCaption(report.categories.length, 'category'),
          child: CategoryBreakdown(report: report),
        ),
        ReportSection(
          title: 'Budgets',
          caption: _countCaption(report.budgets.length, 'plan'),
          child: ReportBudgetList(budgets: report.budgets),
        ),
        ReportSection(
          title: 'Savings goals',
          caption: _countCaption(report.savings.length, 'goal'),
          child: ReportSavingsList(
            goals: report.savings,
            currency: report.currency,
          ),
        ),
      ],
    );
  }

  String get _bucketCaption => report.cashFlowByWeek ? 'By week' : 'By month';

  static String? _countCaption(int count, String noun) {
    if (count == 0) return null;
    final plural =
        noun.endsWith('y')
            ? '${noun.substring(0, noun.length - 1)}ies'
            : '${noun}s';
    return '$count ${count == 1 ? noun : plural}';
  }
}
