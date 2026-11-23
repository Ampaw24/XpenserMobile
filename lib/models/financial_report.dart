import 'package:expenser/models/budget_period.dart';
import 'package:expenser/models/report_period.dart';

/// Spending in one category over the report range.
class CategorySpend {
  const CategorySpend({
    required this.categoryId,
    required this.name,
    required this.colorHex,
    required this.iconCodePoint,
    required this.amount,
    required this.transactionCount,
  });

  final String categoryId;
  final String name;
  final String colorHex;
  final int iconCodePoint;
  final double amount;
  final int transactionCount;
}

/// Income and spending in one chart bucket (a week or a month).
class CashFlowPoint {
  const CashFlowPoint({
    required this.start,
    required this.label,
    required this.income,
    required this.expense,
  });

  final DateTime start;
  final String label;
  final double income;
  final double expense;
}

/// Snapshot of a budget plan that overlaps the report range.
class BudgetReportItem {
  const BudgetReportItem({
    required this.planId,
    required this.title,
    required this.range,
    required this.currency,
    required this.limit,
    required this.spent,
    required this.status,
    required this.alertThreshold,
  });

  final String planId;
  final String title;
  final BudgetDateRange range;

  /// Budgets are tracked in their account's currency, not converted.
  final String currency;
  final double limit;
  final double spent;
  final BudgetStatus status;
  final double alertThreshold;

  double get usage => limit > 0 ? spent / limit : 0;
  double get remaining => limit - spent;
  bool get isOverspent => limit > 0 && spent > limit;
}

/// Current progress of one savings goal.
class SavingsReportItem {
  const SavingsReportItem({
    required this.name,
    required this.colorHex,
    required this.iconCodePoint,
    required this.saved,
    required this.target,
    required this.targetDate,
  });

  final String name;
  final String colorHex;
  final int iconCodePoint;
  final double saved;
  final double target;
  final DateTime targetDate;

  double get progress => target > 0 ? (saved / target).clamp(0.0, 1.0) : 0;
  bool get isCompleted => target > 0 && saved >= target;
}

/// Everything shown on the Reports screen and in the exported PDF. Money
/// figures are in [currency] unless an item states its own.
class FinancialReport {
  const FinancialReport({
    required this.period,
    required this.range,
    required this.currency,
    required this.generatedAt,
    required this.income,
    required this.expense,
    required this.previousExpense,
    required this.savedInPeriod,
    required this.transactionCount,
    required this.largestExpense,
    required this.categories,
    required this.cashFlow,
    required this.cashFlowByWeek,
    required this.budgets,
    required this.savings,
    required this.unconvertedCurrencies,
    required this.isEstimate,
  });

  final ReportPeriod period;
  final BudgetDateRange range;
  final String currency;
  final DateTime generatedAt;

  final double income;
  final double expense;

  /// Spending in the equally long range before [range].
  final double previousExpense;

  /// Contributions to savings goals within [range].
  final double savedInPeriod;
  final int transactionCount;
  final double largestExpense;

  /// Sorted by amount, highest first.
  final List<CategorySpend> categories;
  final List<CashFlowPoint> cashFlow;

  /// [cashFlow] buckets are weeks; otherwise months.
  final bool cashFlowByWeek;
  final List<BudgetReportItem> budgets;
  final List<SavingsReportItem> savings;

  /// Account currencies with no exchange rate; their transactions are left out.
  final Set<String> unconvertedCurrencies;

  /// True when some amounts were converted with indicative rates.
  final bool isEstimate;

  double get net => income - expense;

  /// Share of income not spent; null without income.
  double? get savingsRate => income > 0 ? net / income : null;

  /// Change in spending against the previous range, as a fraction; null when
  /// there is nothing to compare with.
  double? get expenseChange =>
      previousExpense > 0
          ? (expense - previousExpense) / previousExpense
          : null;

  /// Spending per day over the days elapsed so far in [range].
  double get averageDailyExpense {
    final today = DateTime(
      generatedAt.year,
      generatedAt.month,
      generatedAt.day,
    );
    final end = today.isBefore(range.end) ? today : range.end;
    if (end.isBefore(range.start)) return 0;
    final days = BudgetDateRange(range.start, end).lengthInDays;
    return days > 0 ? expense / days : 0;
  }

  CategorySpend? get topCategory =>
      categories.isEmpty ? null : categories.first;

  double shareOf(CategorySpend category) =>
      expense > 0 ? category.amount / expense : 0;

  bool get hasActivity => transactionCount > 0;

  double get totalSaved => savings.fold(0, (sum, g) => sum + g.saved);
  double get totalSavingsTarget => savings.fold(0, (sum, g) => sum + g.target);
}
