import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:home_widget/home_widget.dart';

/// Bridge to the native "Spending Pulse" home screen widgets.
class SpendingWidgetService {
  /// Shared with the iOS widget extension; must match both entitlements.
  static const appGroupId = 'group.com.ampaw.expenser';
  static const dataKey = 'spending_pulse';

  static const _iOSKinds = ['SpendingPulseWidget', 'TodaySpendWidget'];
  static const _androidProviders = [
    'com.example.expenser.widget.SpendingPulseWidget',
    'com.example.expenser.widget.TodaySpendWidget',
  ];

  /// Home screen widgets exist only on Android and iOS.
  bool get isSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> init() async {
    if (isSupported) await HomeWidget.setAppGroupId(appGroupId);
  }

  /// Stores [payload] and redraws every placed widget.
  Future<void> publish(String payload) async {
    if (!isSupported) return;
    await HomeWidget.saveWidgetData<String>(dataKey, payload);
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      for (final kind in _iOSKinds) {
        await HomeWidget.updateWidget(iOSName: kind);
      }
    } else {
      for (final provider in _androidProviders) {
        await HomeWidget.updateWidget(qualifiedAndroidName: provider);
      }
    }
  }

  /// The widget link the app was cold-started from, if any.
  Future<Uri?> initialLaunch() => isSupported
      ? HomeWidget.initiallyLaunchedFromHomeWidget()
      : Future.value();

  /// Widget links tapped while the app is running.
  Stream<Uri?> get launches =>
      isSupported ? HomeWidget.widgetClicked : const Stream.empty();
}

final spendingWidgetServiceProvider = Provider<SpendingWidgetService>(
  (_) => SpendingWidgetService(),
);
