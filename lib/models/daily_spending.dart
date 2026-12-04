import 'package:expenser/models/account_model.dart';
import 'package:expenser/models/exchange_rates.dart';
import 'package:expenser/models/transaction_model.dart';
import 'package:expenser/models/transaction_type.dart';

/// Expenses recorded on one calendar day.
class DaySpend {
  const DaySpend({this.total = 0, this.count = 0});

  final double total;
  final int count;

  DaySpend add(double amount) =>
      DaySpend(total: total + amount, count: count + 1);
}

/// Expense totals per local calendar day, in one display currency.
///
/// Expenses in a currency with no exchange rate to [currency] are left out,
/// matching how the consolidated balance treats unconvertible accounts.
class DailySpending {
  const DailySpending({required this.currency, required this.days});

  final String currency;

  /// Keyed by local midnight; days without expenses are absent.
  final Map<DateTime, DaySpend> days;

  factory DailySpending.compute({
    required Iterable<TransactionModel> transactions,
    required Iterable<AccountModel> accounts,
    required String currency,
    required DateTime from,
    required DateTime to,
    ExchangeRates? rates,
  }) {
    final accountCurrency = {for (final a in accounts) a.id: a.currencyCode};
    final first = _dateOnly(from);
    final last = _dateOnly(to);
    final days = <DateTime, DaySpend>{};

    for (final t in transactions) {
      if (t.type != TransactionType.expense) continue;
      final day = _dateOnly(t.date);
      if (day.isBefore(first) || day.isAfter(last)) continue;

      final code = accountCurrency[t.accountId] ?? currency;
      final rate = code == currency ? 1.0 : rates?.rate(code, currency);
      if (rate == null) continue;

      final amount = t.amount * rate;
      days.update(
        day,
        (spend) => spend.add(amount),
        ifAbsent: () => const DaySpend().add(amount),
      );
    }
    return DailySpending(currency: currency, days: days);
  }

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);
}
