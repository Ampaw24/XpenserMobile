import 'package:expenser/core/providers/sync_version_provider.dart';
import 'package:expenser/data/repositories/category_repository.dart';
import 'package:expenser/data/repositories/transaction_repository.dart';
import 'package:expenser/models/budget_period.dart';
import 'package:expenser/models/financial_report.dart';
import 'package:expenser/models/report_period.dart';
import 'package:expenser/services/reports/financial_report_builder.dart';
import 'package:expenser/services/reports/report_delivery_service.dart';
import 'package:expenser/services/reports/report_pdf_service.dart';
import 'package:expenser/viewmodels/account_viewmodel.dart';
import 'package:expenser/viewmodels/budget_viewmodel.dart';
import 'package:expenser/viewmodels/exchange_rates_viewmodel.dart';
import 'package:expenser/viewmodels/savings_goal_viewmodel.dart';
import 'package:expenser/viewmodels/settings_viewmodel.dart';
import 'package:expenser/viewmodels/transaction_viewmodel.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ReportFilter {
  const ReportFilter({this.period = ReportPeriod.thisMonth, this.customRange});

  final ReportPeriod period;
  final BudgetDateRange? customRange;

  BudgetDateRange rangeAt(DateTime now) =>
      period.rangeAt(now, customRange: customRange);
}

class ReportFilterNotifier extends AutoDisposeNotifier<ReportFilter> {
  @override
  ReportFilter build() => const ReportFilter();

  void selectPeriod(ReportPeriod period) {
    if (period == ReportPeriod.custom && state.customRange == null) return;
    state = ReportFilter(period: period, customRange: state.customRange);
  }

  void setCustomRange(BudgetDateRange range) =>
      state = ReportFilter(period: ReportPeriod.custom, customRange: range);
}

final reportFilterProvider =
    NotifierProvider.autoDispose<ReportFilterNotifier, ReportFilter>(
      ReportFilterNotifier.new,
    );

/// Live report for the selected period; rebuilds when any source data changes.
final financialReportProvider = Provider.autoDispose<FinancialReport>((ref) {
  ref.watch(syncVersionProvider);
  ref.watch(transactionProvider.select((s) => s.transactions));
  final filter = ref.watch(reportFilterProvider);
  final accounts = ref.watch(accountProvider.select((s) => s.accounts));
  final plans = ref.watch(budgetProvider.select((s) => s.plans));
  final goals = ref.watch(savingsGoalProvider);
  final currency = ref.watch(
    settingsProvider.select((s) => s.preferredCurrency),
  );
  final needsRates = accounts.any((a) => a.currencyCode != currency);
  final rates =
      needsRates
          ? ref.watch(exchangeRatesProvider.select((s) => s.rates))
          : null;

  final now = DateTime.now();
  return FinancialReportBuilder(
    currency: currency,
    accounts: accounts,
    categories: ref.read(categoryRepositoryProvider).getAll(),
    rates: rates,
  ).build(
    period: filter.period,
    range: filter.rangeAt(now),
    now: now,
    transactions: ref.read(transactionRepositoryProvider).getAll(),
    budgetPlans: plans,
    goals: goals,
  );
});

enum ReportExportAction { email, share, preview }

enum ReportExportResult { done, sharedInstead, failed }

/// The export currently running, or null when idle.
class ReportExportNotifier extends AutoDisposeNotifier<ReportExportAction?> {
  @override
  ReportExportAction? build() => null;

  ReportDeliveryService get _delivery =>
      ref.read(reportDeliveryServiceProvider);

  Future<ReportExportResult> run(ReportExportAction action) async {
    if (state != null) return ReportExportResult.failed;
    state = action;
    try {
      final report = ref.read(financialReportProvider);
      final document = await ref
          .read(reportPdfServiceProvider)
          .build(report, ownerName: ref.read(settingsProvider).userName);
      switch (action) {
        case ReportExportAction.email:
          final sent = await _delivery.email(document);
          if (!sent) {
            await _delivery.share(document);
            return ReportExportResult.sharedInstead;
          }
        case ReportExportAction.share:
          await _delivery.share(document);
        case ReportExportAction.preview:
          await _delivery.preview(document);
      }
      return ReportExportResult.done;
    } catch (error, stack) {
      debugPrint('Report export failed: $error\n$stack');
      return ReportExportResult.failed;
    } finally {
      state = null;
    }
  }
}

final reportExportProvider =
    NotifierProvider.autoDispose<ReportExportNotifier, ReportExportAction?>(
      ReportExportNotifier.new,
    );
