import 'package:expenser/models/budget_period.dart';
import 'package:expenser/models/financial_report.dart';
import 'package:intl/intl.dart';

/// "42%" from a fraction.
String percentLabel(double fraction) =>
    '${(fraction * 100).toStringAsFixed(fraction.abs() < 0.1 ? 1 : 0)}%';

/// "12% more than the previous period" style comparison; null when there is
/// no previous spending to compare with.
String? expenseChangeLabel(FinancialReport report) {
  final change = report.expenseChange;
  if (change == null) return null;
  if (change.abs() < 0.005) return 'Same as the previous period';
  final direction = change > 0 ? 'more' : 'less';
  return '${percentLabel(change.abs())} $direction than the previous period';
}

String budgetStatusName(BudgetStatus status) => switch (status) {
  BudgetStatus.upcoming => 'Upcoming',
  BudgetStatus.active => 'Active',
  BudgetStatus.ended => 'Ended',
  BudgetStatus.closed => 'Closed',
};

/// Note shown under totals when conversion was estimated or incomplete.
String? reportCurrencyNote(FinancialReport report) {
  if (report.unconvertedCurrencies.isNotEmpty) {
    final codes = report.unconvertedCurrencies.join(', ');
    return 'Excludes $codes transactions: no exchange rate available.';
  }
  if (report.isEstimate) {
    return 'Other currencies converted to ${report.currency} at indicative rates.';
  }
  return null;
}

/// File-safe name, e.g. "xpenser-report-2026-11-01-to-2026-11-30.pdf".
String reportFileName(FinancialReport report) {
  final format = DateFormat('yyyy-MM-dd');
  return 'xpenser-report-${format.format(report.range.start)}'
      '-to-${format.format(report.range.end)}.pdf';
}
