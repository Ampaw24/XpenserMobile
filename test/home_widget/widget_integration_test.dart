import 'dart:async';
import 'dart:convert';

import 'package:expenser/core/router/app_router.dart';
import 'package:expenser/core/router/widget_launch_handler.dart';
import 'package:expenser/models/app_settings_model.dart';
import 'package:expenser/models/daily_spending.dart';
import 'package:expenser/services/home_widget/spending_widget_service.dart';
import 'package:expenser/viewmodels/settings_viewmodel.dart';
import 'package:expenser/viewmodels/spending_widget_viewmodel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

class _FakeWidgetService extends SpendingWidgetService {
  final links = StreamController<Uri?>.broadcast();
  final published = <String>[];
  Uri? initial;

  @override
  bool get isSupported => true;

  @override
  Future<void> init() async {}

  @override
  Future<void> publish(String payload) async => published.add(payload);

  @override
  Future<Uri?> initialLaunch() async => initial;

  @override
  Stream<Uri?> get launches => links.stream;
}

class _FakeSettings extends SettingsNotifier {
  _FakeSettings(this._initial);

  final AppSettingsModel _initial;

  @override
  AppSettingsModel build() => _initial;
}

AppSettingsModel _settings({bool loggedIn = true}) => AppSettingsModel(
  isFirstLaunch: false,
  isLoggedIn: loggedIn,
  uid: loggedIn ? 'u1' : null,
  countryCode: loggedIn ? 'GH' : null,
);

Uri _link(String type) =>
    Uri.parse('xpenser://widget/add?type=$type&homeWidget=1');

GoRouter _router(String initialLocation) => GoRouter(
  initialLocation: initialLocation,
  routes: [
    for (final path in ['/splash', '/shell/dashboard', '/transactions/add'])
      GoRoute(path: path, builder: (_, state) => Text(state.uri.toString())),
  ],
);

void main() {
  group('WidgetLaunchHandler', () {
    late _FakeWidgetService service;
    late GoRouter router;

    Future<ProviderContainer> start(
      WidgetTester tester, {
      String at = '/shell/dashboard',
      bool loggedIn = true,
    }) async {
      router = _router(at);
      final container = ProviderContainer(
        overrides: [
          appRouterProvider.overrideWithValue(router),
          spendingWidgetServiceProvider.overrideWithValue(service),
          settingsProvider.overrideWith(
            () => _FakeSettings(_settings(loggedIn: loggedIn)),
          ),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      container.read(widgetLaunchHandlerProvider);
      await tester.pumpAndSettle();
      return container;
    }

    String location() => router.state.uri.toString();

    setUp(() => service = _FakeWidgetService());

    testWidgets('a tap while running opens the requested form', (
      tester,
    ) async {
      await start(tester);
      service.links.add(_link('income'));
      await tester.pumpAndSettle();

      expect(location(), '/transactions/add?type=income');
      router.pop();
      await tester.pumpAndSettle();
      expect(location(), '/shell/dashboard');
    });

    testWidgets('a cold-start tap waits for splash, then opens once', (
      tester,
    ) async {
      service.initial = _link('expense');
      await start(tester, at: '/splash');
      expect(location(), '/splash');

      // iOS may report the same cold-start tap on the click stream too.
      service.links.add(_link('expense'));
      await tester.pumpAndSettle();
      router.go('/shell/dashboard');
      await tester.pumpAndSettle();

      expect(location(), '/transactions/add?type=expense');
      router.pop();
      await tester.pumpAndSettle();
      expect(location(), '/shell/dashboard');
      expect(router.canPop(), isFalse);
    });

    testWidgets('a second button replaces an open form instead of stacking', (
      tester,
    ) async {
      await start(tester);
      service.links.add(_link('expense'));
      await tester.pumpAndSettle();
      service.links.add(_link('transfer'));
      await tester.pumpAndSettle();

      expect(location(), '/transactions/add?type=transfer');
      router.pop();
      await tester.pumpAndSettle();
      expect(location(), '/shell/dashboard');
    });

    testWidgets('plain open links and signed-out taps open no form', (
      tester,
    ) async {
      await start(tester, loggedIn: false);
      service.links.add(_link('expense'));
      await tester.pumpAndSettle();
      expect(location(), '/shell/dashboard');
    });

    testWidgets('an "open the app" link opens no form', (tester) async {
      await start(tester);
      service.links.add(Uri.parse('xpenser://widget/open?homeWidget=1'));
      await tester.pumpAndSettle();
      expect(location(), '/shell/dashboard');
    });
  });

  group('SpendingWidgetSync', () {
    final source = StateProvider<DailySpending?>((_) => null);

    DailySpending spending(double total) => DailySpending(
      currency: 'GHS',
      days: {DateTime(2026, 12, 4): DaySpend(total: total, count: 1)},
    );

    testWidgets('publishes after a pause, skipping unchanged and '
        'superseded data', (tester) async {
      final service = _FakeWidgetService();
      final container = ProviderContainer(
        overrides: [
          spendingWidgetServiceProvider.overrideWithValue(service),
          widgetSpendingProvider.overrideWith((ref) => ref.watch(source)),
        ],
      );
      addTearDown(container.dispose);
      container.read(spendingWidgetSyncProvider);

      await tester.pump(const Duration(milliseconds: 500));
      expect(service.published.map(jsonDecode), [
        {'v': 1},
      ]);

      container.read(source.notifier).state = spending(5);
      await tester.pump(const Duration(milliseconds: 100));
      container.read(source.notifier).state = spending(9);
      await tester.pump(const Duration(milliseconds: 500));
      expect(service.published, hasLength(2));
      expect(jsonDecode(service.published.last)['days'], {
        '2026-12-04': [9, 1],
      });

      container.read(source.notifier).state = spending(9);
      await tester.pump(const Duration(milliseconds: 500));
      expect(service.published, hasLength(2));
    });
  });
}
