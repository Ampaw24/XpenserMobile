import 'dart:convert';

import 'package:expenser/models/daily_spending.dart';

/// JSON handed to the native home screen widgets. Kept in step with
/// `SpendingPulseData.kt` (Android) and `SpendingPulseData.swift` (iOS).
///
/// ```json
/// {"v":1,"currency":"GHS","days":{"2026-12-03":[124.5,3]}}
/// ```
/// Without `currency` the user is signed out or still setting up, and the
/// widget asks them to open the app. Totals are per local calendar day; the
/// widget works out "today" and "this week" itself so it stays correct past
/// midnight while the app is closed.
abstract final class SpendingWidgetPayload {
  static const version = 1;

  static String encode(DailySpending? spending) {
    if (spending == null) return jsonEncode({'v': version});

    final days = spending.days.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    return jsonEncode({
      'v': version,
      'currency': spending.currency,
      'days': {
        for (final entry in days)
          _dayKey(entry.key): [_round2(entry.value.total), entry.value.count],
      },
    });
  }

  static String _dayKey(DateTime day) =>
      '${day.year.toString().padLeft(4, '0')}-'
      '${day.month.toString().padLeft(2, '0')}-'
      '${day.day.toString().padLeft(2, '0')}';

  static double _round2(double value) => (value * 100).roundToDouble() / 100;
}
