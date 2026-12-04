import 'dart:async';

import 'package:expenser/core/providers/sync_version_provider.dart';
import 'package:expenser/data/repositories/transaction_repository.dart';
import 'package:expenser/models/daily_spending.dart';
import 'package:expenser/services/home_widget/spending_widget_payload.dart';
import 'package:expenser/services/home_widget/spending_widget_service.dart';
import 'package:expenser/viewmodels/account_viewmodel.dart';
import 'package:expenser/viewmodels/exchange_rates_viewmodel.dart';
import 'package:expenser/viewmodels/settings_viewmodel.dart';
import 'package:expenser/viewmodels/transaction_viewmodel.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Days of history sent to the widget. The widget derives "today" and "this
/// week" from the device clock, so this covers weeks of the app staying
/// closed before last week's comparison would be missing data.
const widgetHistoryDays = 42;

/// Future-dated expenses are included so they appear when their day comes.
const widgetFutureDays = 14;

/// Daily expense totals for the widget; null while signed out or before the
/// user has picked a currency.
final widgetSpendingProvider = Provider<DailySpending?>((ref) {
  ref.watch(syncVersionProvider);
  // Rebuilds on every add, edit and delete.
  ref.watch(transactionProvider);
  final ready = ref.watch(
    settingsProvider.select((s) => s.isLoggedIn && s.hasLocale),
  );
  if (!ready) return null;

  final currency = ref.watch(
    settingsProvider.select((s) => s.preferredCurrency),
  );
  final accounts = ref.watch(accountProvider.select((s) => s.accounts));
  final needsRates = accounts.any((a) => a.currencyCode != currency);
  final rates =
      needsRates
          ? ref.watch(exchangeRatesProvider.select((s) => s.rates))
          : null;

  final now = DateTime.now();
  return DailySpending.compute(
    transactions: ref.read(transactionRepositoryProvider).getAll(),
    accounts: accounts,
    currency: currency,
    rates: rates,
    from: now.subtract(const Duration(days: widgetHistoryDays)),
    to: now.add(const Duration(days: widgetFutureDays)),
  );
});

/// Pushes spending to the home screen widgets whenever it changes, and on
/// resume so the date window follows the clock.
class SpendingWidgetSync {
  SpendingWidgetSync(this._ref);

  final Ref _ref;

  static const _debounce = Duration(milliseconds: 400);

  ProviderSubscription<DailySpending?>? _sub;
  AppLifecycleListener? _lifecycle;
  Timer? _timer;
  String? _lastPublished;

  void start() {
    final service = _ref.read(spendingWidgetServiceProvider);
    if (!service.isSupported) return;
    service.init().catchError((Object e) => debugPrint('Widget init: $e'));

    _sub = _ref.listen<DailySpending?>(
      widgetSpendingProvider,
      (_, next) => _schedule(next),
      fireImmediately: true,
    );
    _lifecycle = AppLifecycleListener(
      onResume: () => _ref.invalidate(widgetSpendingProvider),
    );
  }

  void dispose() {
    _timer?.cancel();
    _sub?.close();
    _lifecycle?.dispose();
  }

  void _schedule(DailySpending? spending) {
    _timer?.cancel();
    _timer = Timer(_debounce, () => _publish(spending));
  }

  Future<void> _publish(DailySpending? spending) async {
    final payload = SpendingWidgetPayload.encode(spending);
    if (payload == _lastPublished) return;
    try {
      await _ref.read(spendingWidgetServiceProvider).publish(payload);
      _lastPublished = payload;
    } catch (e) {
      debugPrint('Widget publish failed: $e');
    }
  }
}

final spendingWidgetSyncProvider = Provider<SpendingWidgetSync>((ref) {
  final sync = SpendingWidgetSync(ref)..start();
  ref.onDispose(sync.dispose);
  return sync;
});
