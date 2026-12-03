import 'dart:async';

import 'package:expenser/core/router/app_router.dart';
import 'package:expenser/models/notification_record.dart';
import 'package:expenser/services/notification/notification_channel.dart';
import 'package:expenser/services/user_profile_service.dart';
import 'package:expenser/viewmodels/notification_history_viewmodel.dart';
import 'package:expenser/viewmodels/settings_viewmodel.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

final fcmServiceProvider = Provider<FcmService>((ref) => FcmService(ref));

class FcmService {
  FcmService(this._ref);

  final Ref _ref;
  final FirebaseMessaging _fcm = FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _localNotif =
      FlutterLocalNotificationsPlugin();

  StreamSubscription<RemoteMessage>? _foregroundSub;
  StreamSubscription<RemoteMessage>? _openedSub;
  StreamSubscription<String>? _tokenRefreshSub;
  Future<void>? _localInit;
  String? _activeUid;

  /// Starts push handling for [uid] after sign-in or a verified restored
  /// session. Repeat calls for the same user are ignored.
  Future<void> initialize(String uid) async {
    if (_activeUid == uid) return;
    dispose();
    _activeUid = uid;
    await ensureLocalNotificationsReady();
    await _requestPermission();
    await _registerToken(uid);

    // Token rotations — keep RTDB in sync.
    _tokenRefreshSub = _fcm.onTokenRefresh.listen(
      (token) => _saveToken(
        uid,
        token,
      ).catchError((Object e) => debugPrint('FCM token refresh save: $e')),
    );

    // Foreground: FCM does not show UI — we do it via local notifications.
    _foregroundSub = FirebaseMessaging.onMessage.listen(_onForeground);

    // Background tap: app was backgrounded and user tapped a notification.
    _openedSub = FirebaseMessaging.onMessageOpenedApp.listen(_handleTap);

    // Terminated tap: app was fully closed; check for a pending notification.
    final initial = await _fcm.getInitialMessage();
    if (initial != null) _handleTap(initial);
  }

  /// Stops listening for push events.
  void dispose() {
    _activeUid = null;
    _foregroundSub?.cancel();
    _openedSub?.cancel();
    _tokenRefreshSub?.cancel();
  }

  /// Sign-out cleanup: stops listeners, unlinks this device's token from
  /// [uid] so pushes for that account stop arriving here, rotates the token
  /// and clears shown notifications. Remote steps are best effort; they fail
  /// harmlessly when the account no longer exists.
  Future<void> signOut(String? uid) async {
    dispose();
    try {
      final token = await _fcm.getToken().timeout(_remoteTimeout);
      if (uid != null && token != null) {
        await UserProfileService()
            .clearFcmToken(uid, token)
            .timeout(_remoteTimeout);
      }
    } catch (e) {
      debugPrint('FCM token unlink skipped: $e');
    }
    try {
      await _fcm.deleteToken().timeout(_remoteTimeout);
    } catch (e) {
      debugPrint('FCM token delete skipped: $e');
    }
    await _localNotif.cancelAll();
  }

  static const _remoteTimeout = Duration(seconds: 5);

  /// Sets up local notifications once per app run. Safe to call before
  /// [initialize], e.g. when scheduling reminders on a restored session.
  Future<void> ensureLocalNotificationsReady() =>
      _localInit ??= _initLocalNotifications();

  // ---------------------------------------------------------------------------

  Future<void> _initLocalNotifications() async {
    const androidInit = AndroidInitializationSettings('@mipmap/launcher_icon');
    const iosInit = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    await _localNotif.initialize(
      const InitializationSettings(android: androidInit, iOS: iosInit),
      onDidReceiveNotificationResponse: _onLocalNotifTap,
    );

    final android =
        _localNotif
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();

    // Android 13+ (API 33) requires POST_NOTIFICATIONS at runtime.
    await android?.requestNotificationsPermission();

    // Create the channel (no-op if it already exists).
    await android?.createNotificationChannel(appNotificationChannel);
  }

  Future<void> _requestPermission() async {
    await _fcm.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      provisional: false,
    );
    // Deliver foreground notifications on iOS as banners.
    await _fcm.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );
  }

  Future<void> _registerToken(String uid) async {
    final token = await _fcm.getToken();
    if (token != null) await _saveToken(uid, token);
  }

  // Never log the token: it lets anyone holding it push to this device.
  Future<void> _saveToken(String uid, String token) =>
      UserProfileService().updateFcmToken(uid, token);

  // ---------------------------------------------------------------------------

  void _onForeground(RemoteMessage message) {
    final settings = _ref.read(settingsProvider);
    if (!settings.notificationsEnabled) return;

    final notification = message.notification;
    if (notification == null) return;

    final title = notification.title ?? '';
    final body = notification.body ?? '';
    final route = message.data['route'] as String?;

    _localNotif.show(
      notification.hashCode,
      title,
      body,
      appNotificationDetails(),
      payload: route,
    );

    final record = NotificationRecord(
      id: const Uuid().v4(),
      title: title,
      body: body,
      type: 'fcm',
      route: route,
      createdAt: DateTime.now(),
    );
    _ref.read(notificationHistoryProvider.notifier).add(record);
  }

  void _onLocalNotifTap(NotificationResponse response) {
    final route = response.payload;
    _navigate(route);
  }

  void _handleTap(RemoteMessage message) {
    _navigate(message.data['route'] as String?);
  }

  /// Show a local notification triggered by an in-app action (e.g. creating an
  /// account or savings goal). Persists to Hive + Firebase and respects the
  /// user's notification setting.
  /// Pass a stable [id] to record a one-off event so it can be de-duplicated.
  Future<void> showLocalNotification({
    required String title,
    required String body,
    required String type,
    String? route,
    String? id,
  }) async {
    final settings = _ref.read(settingsProvider);
    if (!settings.notificationsEnabled) return;

    await _localNotif.show(
      DateTime.now().millisecondsSinceEpoch ~/ 1000,
      title,
      body,
      appNotificationDetails(),
      payload: route,
    );

    final record = NotificationRecord(
      id: id ?? const Uuid().v4(),
      title: title,
      body: body,
      type: type,
      route: route,
      createdAt: DateTime.now(),
    );
    await _ref.read(notificationHistoryProvider.notifier).add(record);
  }

  void _navigate(String? route) {
    final context = rootNavigatorKey.currentContext;
    if (context == null) return;

    final destination = _resolveRoute(route);
    context.go(destination);
  }

  String _resolveRoute(String? route) {
    const valid = {
      '/shell/dashboard',
      '/shell/budgets',
      '/shell/transactions',
      '/shell/accounts',
      '/savings',
    };
    if (route != null && valid.contains(route)) return route;
    return '/shell/dashboard';
  }
}
