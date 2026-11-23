import 'package:expenser/models/budget_period.dart';

/// Reporting windows offered on the Reports screen.
enum ReportPeriod {
  thisMonth('This month'),
  lastMonth('Last month'),
  last3Months('3 months'),
  last6Months('6 months'),
  thisYear('This year'),
  custom('Custom');

  const ReportPeriod(this.label);

  final String label;

  /// Calendar range for this period relative to [now]; [custom] needs
  /// [customRange] and falls back to the current month without it.
  BudgetDateRange rangeAt(DateTime now, {BudgetDateRange? customRange}) {
    switch (this) {
      case ReportPeriod.thisMonth:
        return BudgetDateRange.forPeriod(BudgetPeriodType.monthly, now);
      case ReportPeriod.lastMonth:
        return BudgetDateRange.forPeriod(
          BudgetPeriodType.monthly,
          DateTime(now.year, now.month - 1),
        );
      case ReportPeriod.last3Months:
        return _trailingMonths(now, 3);
      case ReportPeriod.last6Months:
        return _trailingMonths(now, 6);
      case ReportPeriod.thisYear:
        return BudgetDateRange(DateTime(now.year), DateTime(now.year, 12, 31));
      case ReportPeriod.custom:
        return customRange ??
            BudgetDateRange.forPeriod(BudgetPeriodType.monthly, now);
    }
  }

  /// [months] whole months ending with the current one.
  static BudgetDateRange _trailingMonths(DateTime now, int months) =>
      BudgetDateRange(
        DateTime(now.year, now.month - months + 1),
        DateTime(now.year, now.month + 1, 0),
      );
}

/// The equally long range immediately before [range], for comparisons.
BudgetDateRange previousRangeOf(BudgetDateRange range) {
  final days = range.lengthInDays;
  final end = DateTime(
    range.start.year,
    range.start.month,
    range.start.day - 1,
  );
  return BudgetDateRange(
    DateTime(end.year, end.month, end.day - days + 1),
    end,
  );
}
