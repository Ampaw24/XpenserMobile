import 'package:expenser/core/constants/icon_registry.dart';
import 'package:expenser/models/account_model.dart';
import 'package:expenser/models/budget_period.dart';
import 'package:expenser/models/category_model.dart';
import 'package:expenser/models/exchange_rates.dart';
import 'package:expenser/models/financial_report.dart';
import 'package:expenser/models/report_period.dart';
import 'package:expenser/models/savings_goal_model.dart';
import 'package:expenser/models/transaction_model.dart';
import 'package:expenser/models/transaction_type.dart';
import 'package:expenser/viewmodels/budget_viewmodel.dart';
import 'package:intl/intl.dart';

/// Aggregates raw app data into a [FinancialReport]. Pure and synchronous so
/// it can be unit-tested and reused by any caller.
class FinancialReportBuilder {
  const FinancialReportBuilder({
    required this.currency,
    required this.accounts,
    required this.categories,
    this.rates,
  });

  /// Currency every converted figure is expressed in.
  final String currency;
  final List<AccountModel> accounts;
  final List<CategoryModel> categories;
  final ExchangeRates? rates;

  static const _fallbackColorHex = 'FF78909C';
  static const _weeklyBucketMaxDays = 31;

  FinancialReport build({
    required ReportPeriod period,
    required BudgetDateRange range,
    required DateTime now,
    required List<TransactionModel> transactions,
    required List<BudgetPlan> budgetPlans,
    required List<SavingsGoalModel> goals,
  }) {
    final currencyByAccount = {for (final a in accounts) a.id: a.currencyCode};
    final unconverted = <String>{};
    var converted = false;

    double? toReportCurrency(TransactionModel t) {
      final code = currencyByAccount[t.accountId] ?? currency;
      if (code == currency) return t.amount;
      final rate = rates?.rate(code, currency);
      if (rate == null) {
        unconverted.add(code);
        return null;
      }
      converted = true;
      return t.amount * rate;
    }

    final previousRange = previousRangeOf(range);
    final buckets = _bucketsFor(range);
    final income = List<double>.filled(buckets.length, 0);
    final expense = List<double>.filled(buckets.length, 0);
    final spendByCategory = <String, double>{};
    final countByCategory = <String, int>{};
    var previousExpense = 0.0;
    var savedInPeriod = 0.0;
    var largestExpense = 0.0;
    var transactionCount = 0;

    for (final t in transactions) {
      if (t.type == TransactionType.transfer) continue;
      final inRange = range.contains(t.date);
      final inPrevious = previousRange.contains(t.date);
      if (!inRange && !inPrevious) continue;

      final amount = toReportCurrency(t);
      if (amount == null) continue;

      if (inPrevious) {
        if (t.type == TransactionType.expense) previousExpense += amount;
        continue;
      }

      transactionCount++;
      final bucket = _bucketIndex(buckets, t.date);
      if (t.type == TransactionType.income) {
        income[bucket] += amount;
        continue;
      }
      expense[bucket] += amount;
      spendByCategory.update(
        t.categoryId,
        (sum) => sum + amount,
        ifAbsent: () => amount,
      );
      countByCategory.update(t.categoryId, (c) => c + 1, ifAbsent: () => 1);
      if (amount > largestExpense) largestExpense = amount;
      if (t.categoryId == CategoryModel.savingsId) savedInPeriod += amount;
    }

    return FinancialReport(
      period: period,
      range: range,
      currency: currency,
      generatedAt: now,
      income: income.fold(0, (s, v) => s + v),
      expense: expense.fold(0, (s, v) => s + v),
      previousExpense: previousExpense,
      savedInPeriod: savedInPeriod,
      transactionCount: transactionCount,
      largestExpense: largestExpense,
      categories: _categorySpends(spendByCategory, countByCategory),
      cashFlow: [
        for (var i = 0; i < buckets.length; i++)
          CashFlowPoint(
            start: buckets[i].start,
            label: buckets[i].label,
            income: income[i],
            expense: expense[i],
          ),
      ],
      cashFlowByWeek: _isWeekly(range),
      budgets: _budgetItems(budgetPlans, range, now),
      savings: [
        for (final g in goals)
          SavingsReportItem(
            name: g.name,
            colorHex: g.colorHex,
            iconCodePoint: g.iconCodePoint,
            saved: g.savedAmount,
            target: g.targetAmount,
            targetDate: g.targetDate,
          ),
      ],
      unconvertedCurrencies: unconverted,
      isEstimate: converted,
    );
  }

  List<CategorySpend> _categorySpends(
    Map<String, double> amounts,
    Map<String, int> counts,
  ) {
    final byId = {for (final c in categories) c.id: c};
    return [
      for (final entry in amounts.entries)
        CategorySpend(
          categoryId: entry.key,
          name: byId[entry.key]?.name ?? 'Uncategorised',
          colorHex: byId[entry.key]?.colorHex ?? _fallbackColorHex,
          iconCodePoint:
              byId[entry.key]?.iconCodePoint ??
              IconRegistry.defaultCategory.codePoint,
          amount: entry.value,
          transactionCount: counts[entry.key] ?? 0,
        ),
    ]..sort((a, b) => b.amount.compareTo(a.amount));
  }

  List<BudgetReportItem> _budgetItems(
    List<BudgetPlan> plans,
    BudgetDateRange range,
    DateTime now,
  ) {
    final accountNames = {for (final a in accounts) a.id: a.name};
    final overlapping = plans.where(
      (p) =>
          !p.range.start.isAfter(range.end) &&
          !p.range.end.isBefore(range.start),
    );
    return [
      for (final plan in overlapping)
        BudgetReportItem(
          planId: plan.planId,
          title:
              '${plan.period.label} · '
              '${accountNames[plan.accountId] ?? 'All accounts'}',
          range: plan.range,
          currency: plan.currency,
          limit: plan.totalLimit,
          spent: plan.totalSpent,
          status: plan.status(now),
          alertThreshold: plan.alertThreshold,
        ),
    ]..sort((a, b) => b.range.start.compareTo(a.range.start));
  }

  static bool _isWeekly(BudgetDateRange range) =>
      range.lengthInDays <= _weeklyBucketMaxDays;

  /// Weekly buckets for ranges up to a month, monthly buckets otherwise.
  static List<_Bucket> _bucketsFor(BudgetDateRange range) {
    final buckets = <_Bucket>[];
    if (_isWeekly(range)) {
      final format = DateFormat.MMMd();
      var start = range.start;
      while (!start.isAfter(range.end)) {
        buckets.add(_Bucket(start, format.format(start)));
        start = DateTime(start.year, start.month, start.day + 7);
      }
      return buckets;
    }
    final spansYears = range.start.year != range.end.year;
    final format = spansYears ? DateFormat('MMM yy') : DateFormat.MMM();
    var month = DateTime(range.start.year, range.start.month);
    while (!month.isAfter(range.end)) {
      final start = month.isBefore(range.start) ? range.start : month;
      buckets.add(_Bucket(start, format.format(month)));
      month = DateTime(month.year, month.month + 1);
    }
    return buckets;
  }

  /// Last bucket starting on or before [date]; buckets are in date order.
  static int _bucketIndex(List<_Bucket> buckets, DateTime date) {
    for (var i = buckets.length - 1; i > 0; i--) {
      if (!date.isBefore(buckets[i].start)) return i;
    }
    return 0;
  }
}

class _Bucket {
  const _Bucket(this.start, this.label);

  final DateTime start;
  final String label;
}
