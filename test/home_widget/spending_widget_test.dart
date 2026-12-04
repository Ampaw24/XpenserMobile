import 'dart:convert';

import 'package:expenser/core/router/route_guard.dart';
import 'package:expenser/models/account_model.dart';
import 'package:expenser/models/account_type.dart';
import 'package:expenser/models/daily_spending.dart';
import 'package:expenser/models/exchange_rates.dart';
import 'package:expenser/models/transaction_model.dart';
import 'package:expenser/models/transaction_type.dart';
import 'package:expenser/services/home_widget/spending_widget_payload.dart';
import 'package:expenser/services/home_widget/widget_action.dart';
import 'package:flutter_test/flutter_test.dart';

AccountModel _account(String id, String currency) => AccountModel(
  id: id,
  name: id,
  type: AccountType.cash,
  initialBalance: 0,
  currencyCode: currency,
  colorHex: '#000000',
  iconCodePoint: 0,
  createdAt: DateTime(2026),
);

var _seq = 0;
TransactionModel _tx(
  DateTime date,
  double amount, {
  TransactionType type = TransactionType.expense,
  String account = 'ghs',
}) => TransactionModel(
  id: 't${_seq++}',
  amount: amount,
  type: type,
  categoryId: 'c',
  accountId: account,
  toAccountId: type == TransactionType.transfer ? 'other' : null,
  date: date,
  createdAt: date,
);

final _rates = ExchangeRates(
  base: 'USD',
  rates: const {'GHS': 15.0},
  updatedAt: DateTime.utc(2026, 12),
  fetchedAt: DateTime.utc(2026, 12),
);

final _accounts = [_account('ghs', 'GHS'), _account('usd', 'USD')];

DailySpending _compute(
  List<TransactionModel> transactions, {
  ExchangeRates? rates,
}) => DailySpending.compute(
  transactions: transactions,
  accounts: _accounts,
  currency: 'GHS',
  rates: rates,
  from: DateTime(2026, 12, 1),
  to: DateTime(2026, 12, 7),
);

void main() {
  group('DailySpending.compute', () {
    test('groups expenses by local day with totals and counts', () {
      final spending = _compute([
        _tx(DateTime(2026, 12, 3, 8), 10),
        _tx(DateTime(2026, 12, 3, 23, 59), 5.5),
        _tx(DateTime(2026, 12, 4), 2),
      ]);

      expect(spending.days[DateTime(2026, 12, 3)]!.total, 15.5);
      expect(spending.days[DateTime(2026, 12, 3)]!.count, 2);
      expect(spending.days[DateTime(2026, 12, 4)]!.count, 1);
      expect(spending.days.length, 2);
    });

    test('ignores income and transfers', () {
      final spending = _compute([
        _tx(DateTime(2026, 12, 3), 100, type: TransactionType.income),
        _tx(DateTime(2026, 12, 3), 50, type: TransactionType.transfer),
      ]);
      expect(spending.days, isEmpty);
    });

    test('keeps only days inside the window, edges included', () {
      final spending = _compute([
        _tx(DateTime(2026, 11, 30, 23, 59), 1),
        _tx(DateTime(2026, 12, 1), 2),
        _tx(DateTime(2026, 12, 7, 23, 59), 3),
        _tx(DateTime(2026, 12, 8), 4),
      ]);
      expect(spending.days.keys, [DateTime(2026, 12, 1), DateTime(2026, 12, 7)]);
    });

    test('converts foreign-currency expenses into the display currency', () {
      final spending = _compute([
        _tx(DateTime(2026, 12, 3), 10, account: 'usd'),
        _tx(DateTime(2026, 12, 3), 5),
      ], rates: _rates);
      expect(spending.days[DateTime(2026, 12, 3)]!.total, 155);
    });

    test('leaves out expenses that have no exchange rate', () {
      final spending = _compute([
        _tx(DateTime(2026, 12, 3), 10, account: 'usd'),
        _tx(DateTime(2026, 12, 3), 5),
      ]);
      final day = spending.days[DateTime(2026, 12, 3)]!;
      expect(day.total, 5);
      expect(day.count, 1);
    });

    test('treats expenses of deleted accounts as display currency', () {
      final spending = _compute([
        _tx(DateTime(2026, 12, 3), 7, account: 'gone'),
      ]);
      expect(spending.days[DateTime(2026, 12, 3)]!.total, 7);
    });
  });

  group('SpendingWidgetPayload', () {
    test('signed-out payload carries no currency or days', () {
      expect(jsonDecode(SpendingWidgetPayload.encode(null)), {'v': 1});
    });

    test('encodes sorted ISO day keys with rounded totals', () {
      final payload = SpendingWidgetPayload.encode(
        DailySpending(
          currency: 'GHS',
          days: {
            DateTime(2026, 12, 4): const DaySpend(total: 2, count: 1),
            DateTime(2026, 1, 9): const DaySpend(total: 10.005, count: 2),
          },
        ),
      );
      final json = jsonDecode(payload) as Map<String, dynamic>;
      expect(json['currency'], 'GHS');
      expect((json['days'] as Map).keys, ['2026-01-09', '2026-12-04']);
      expect(json['days']['2026-01-09'], [10.01, 2]);
    });

    test('is stable for equal data so unchanged data is not re-sent', () {
      DailySpending build() => DailySpending(
        currency: 'GHS',
        days: {DateTime(2026, 12, 4): const DaySpend(total: 2, count: 1)},
      );
      expect(
        SpendingWidgetPayload.encode(build()),
        SpendingWidgetPayload.encode(build()),
      );
    });
  });

  group('WidgetAction.addTransactionType', () {
    test('reads each button link', () {
      for (final type in TransactionType.values) {
        final uri = Uri.parse(
          'xpenser://widget/add?type=${type.name}&homeWidget=1',
        );
        expect(WidgetAction.addTransactionType(uri), type);
      }
    });

    test('a plain open link or a foreign link asks for nothing', () {
      for (final link in [
        'xpenser://widget/open?homeWidget=1',
        'xpenser://widget/add?type=loan',
        'https://widget/add?type=expense',
        'xpenser://other/add?type=expense',
      ]) {
        expect(WidgetAction.addTransactionType(Uri.parse(link)), isNull);
      }
      expect(WidgetAction.addTransactionType(null), isNull);
    });
  });

  test('RouteGuard.isAppPath excludes entry screens', () {
    for (final path in ['/splash', '/login', '/onboarding', '/profile-setup']) {
      expect(RouteGuard.isAppPath(path), isFalse, reason: path);
    }
    for (final path in ['/shell/dashboard', '/transactions/add', '/reports']) {
      expect(RouteGuard.isAppPath(path), isTrue, reason: path);
    }
  });
}
