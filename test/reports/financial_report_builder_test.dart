import 'package:expenser/models/account_model.dart';
import 'package:expenser/models/account_type.dart';
import 'package:expenser/models/budget_period.dart';
import 'package:expenser/models/category_model.dart';
import 'package:expenser/models/exchange_rates.dart';
import 'package:expenser/models/report_period.dart';
import 'package:expenser/models/transaction_model.dart';
import 'package:expenser/models/transaction_type.dart';
import 'package:expenser/services/reports/financial_report_builder.dart';
import 'package:flutter_test/flutter_test.dart';

AccountModel _account(String id, String currency) => AccountModel(
  id: id,
  name: id,
  type: AccountType.cash,
  initialBalance: 0,
  currencyCode: currency,
  colorHex: 'FF000000',
  iconCodePoint: 0,
  createdAt: DateTime(2026),
);

int _ids = 0;
TransactionModel _tx(
  TransactionType type,
  double amount,
  DateTime date, {
  String accountId = 'ghs',
  String categoryId = 'food',
}) => TransactionModel(
  id: '${_ids++}',
  amount: amount,
  type: type,
  categoryId: categoryId,
  accountId: accountId,
  date: date,
  createdAt: date,
);

final _food = CategoryModel(
  id: 'food',
  name: 'Food',
  iconCodePoint: 0,
  colorHex: 'FFEF5350',
  transactionType: TransactionType.expense,
);

final _rates = ExchangeRates(
  base: 'USD',
  rates: const {'GHS': 15.0},
  updatedAt: DateTime.utc(2026, 11),
  fetchedAt: DateTime.utc(2026, 11),
);

void main() {
  final now = DateTime(2026, 11, 18, 12);
  final november = ReportPeriod.thisMonth.rangeAt(now);

  FinancialReportBuilder builder({ExchangeRates? rates}) =>
      FinancialReportBuilder(
        currency: 'GHS',
        accounts: [_account('ghs', 'GHS'), _account('usd', 'USD')],
        categories: [_food],
        rates: rates,
      );

  test('totals, categories and previous-period comparison', () {
    final report = builder().build(
      period: ReportPeriod.thisMonth,
      range: november,
      now: now,
      transactions: [
        _tx(TransactionType.income, 1000, DateTime(2026, 11, 2)),
        _tx(TransactionType.expense, 300, DateTime(2026, 11, 5)),
        _tx(
          TransactionType.expense,
          100,
          DateTime(2026, 11, 6),
          categoryId: CategoryModel.savingsId,
        ),
        _tx(TransactionType.transfer, 500, DateTime(2026, 11, 7)),
        _tx(TransactionType.expense, 200, DateTime(2026, 10, 20)),
      ],
      budgetPlans: const [],
      goals: const [],
    );

    expect(report.income, 1000);
    expect(report.expense, 400);
    expect(report.net, 600);
    expect(report.savingsRate, closeTo(0.6, 1e-9));
    expect(report.previousExpense, 200);
    expect(report.expenseChange, closeTo(1.0, 1e-9));
    expect(report.savedInPeriod, 100);
    expect(report.transactionCount, 3);
    expect(report.categories.first.name, 'Food');
    expect(report.categories.last.name, 'Uncategorised');
    expect(report.cashFlowByWeek, isTrue);
    expect(report.averageDailyExpense, closeTo(400 / 18, 1e-9));
  });

  test('converts foreign accounts and reports missing rates', () {
    final transactions = [
      _tx(TransactionType.expense, 10, DateTime(2026, 11, 3), accountId: 'usd'),
    ];

    final converted = builder(rates: _rates).build(
      period: ReportPeriod.thisMonth,
      range: november,
      now: now,
      transactions: transactions,
      budgetPlans: const [],
      goals: const [],
    );
    expect(converted.expense, 150);
    expect(converted.isEstimate, isTrue);
    expect(converted.unconvertedCurrencies, isEmpty);

    final missing = builder().build(
      period: ReportPeriod.thisMonth,
      range: november,
      now: now,
      transactions: transactions,
      budgetPlans: const [],
      goals: const [],
    );
    expect(missing.expense, 0);
    expect(missing.unconvertedCurrencies, {'USD'});
  });

  test('long ranges bucket cash flow by month', () {
    final range = ReportPeriod.last6Months.rangeAt(now);
    final report = builder().build(
      period: ReportPeriod.last6Months,
      range: range,
      now: now,
      transactions: [
        _tx(TransactionType.expense, 50, DateTime(2026, 6, 15)),
        _tx(TransactionType.expense, 70, DateTime(2026, 11, 1)),
      ],
      budgetPlans: const [],
      goals: const [],
    );

    expect(range, BudgetDateRange(DateTime(2026, 6), DateTime(2026, 11, 30)));
    expect(report.cashFlowByWeek, isFalse);
    expect(report.cashFlow, hasLength(6));
    expect(report.cashFlow.first.expense, 50);
    expect(report.cashFlow.last.expense, 70);
  });

  test('previous range has the same length and ends the day before', () {
    final previous = previousRangeOf(november);
    expect(previous.end, DateTime(2026, 10, 31));
    expect(previous.lengthInDays, november.lengthInDays);
  });
}
