import 'dart:async';

import 'package:expenser/core/router/app_router.dart';
import 'package:expenser/core/router/route_guard.dart';
import 'package:expenser/models/transaction_type.dart';
import 'package:expenser/services/home_widget/spending_widget_service.dart';
import 'package:expenser/services/home_widget/widget_action.dart';
import 'package:expenser/viewmodels/settings_viewmodel.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Opens the transaction form a home screen widget button asks for. On a
/// cold start the request waits until splash has finished and the user is
/// inside the app.
class WidgetLaunchHandler {
  WidgetLaunchHandler(this._ref);

  final Ref _ref;

  /// iOS can report one cold-start tap both as the initial link and on the
  /// click stream; repeats inside this window are the same tap.
  static const _repeatWindow = Duration(seconds: 3);
  static const _addPath = '/transactions/add';

  late final GoRouter _router;
  StreamSubscription<Uri?>? _sub;
  TransactionType? _pending;
  String? _lastLink;
  DateTime? _lastLinkAt;

  void start() {
    final service = _ref.read(spendingWidgetServiceProvider);
    if (!service.isSupported) return;
    _router = _ref.read(appRouterProvider);
    _router.routerDelegate.addListener(_flush);
    _sub = service.launches.listen(
      _onLink,
      onError: (Object e) => debugPrint('Widget link: $e'),
    );
    service.initialLaunch().then(_onLink).catchError((Object e) {
      debugPrint('Widget initial link: $e');
    });
  }

  void dispose() {
    _sub?.cancel();
    if (_sub != null) _router.routerDelegate.removeListener(_flush);
  }

  void _onLink(Uri? uri) {
    if (uri == null || _isRepeat(uri)) return;
    final type = WidgetAction.addTransactionType(uri);
    // A signed-out widget only offers "open the app".
    if (type == null || !_ref.read(settingsProvider).isLoggedIn) return;
    _pending = type;
    _flush();
  }

  bool _isRepeat(Uri uri) {
    final link = uri.toString();
    final now = DateTime.now();
    final last = _lastLinkAt;
    final repeat =
        link == _lastLink && last != null && now.difference(last) < _repeatWindow;
    _lastLink = link;
    _lastLinkAt = now;
    return repeat;
  }

  void _flush() {
    final type = _pending;
    if (type == null) return;
    final settings = _ref.read(settingsProvider);
    if (!settings.isLoggedIn || !settings.hasLocale) return;
    if (_router.routerDelegate.currentConfiguration.isEmpty) return;
    final path = _router.state.uri.path;
    if (!RouteGuard.isAppPath(path)) return;

    _pending = null;
    final location = '$_addPath?type=${type.name}';
    // Runs after the router has finished notifying its listeners.
    scheduleMicrotask(() {
      // Swap an open form for the requested one instead of stacking forms.
      if (path == _addPath) {
        _router.pushReplacement(location);
      } else {
        _router.push(location);
      }
    });
  }
}

final widgetLaunchHandlerProvider = Provider<WidgetLaunchHandler>((ref) {
  final handler = WidgetLaunchHandler(ref)..start();
  ref.onDispose(handler.dispose);
  return handler;
});
