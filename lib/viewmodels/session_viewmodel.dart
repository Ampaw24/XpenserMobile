import 'dart:async';

import 'package:expenser/services/auth/session_validator.dart';
import 'package:expenser/services/notification/fcm_service.dart';
import 'package:expenser/viewmodels/auth_viewmodel.dart';
import 'package:expenser/viewmodels/settings_viewmodel.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Longest the app keeps working offline without the server confirming the
/// account. After this the user must sign in again (which needs a network).
const sessionOfflineGrace = Duration(days: 14);

/// Whether a check result means the local session must end now.
@visibleForTesting
bool sessionMustEnd(
  SessionStatus status, {
  required DateTime? verifiedAt,
  required DateTime now,
}) => switch (status) {
  SessionStatus.valid => false,
  SessionStatus.invalid => true,
  SessionStatus.unreachable =>
    verifiedAt != null && now.difference(verifiedAt) > sessionOfflineGrace,
};

/// Keeps the local session tied to a live Firebase account: verifies it on
/// launch and on resume, and ends it the moment Firebase drops the user.
class SessionGuard {
  SessionGuard(this._ref);

  final Ref _ref;

  static const _resumeInterval = Duration(minutes: 2);
  static const _launchTimeout = Duration(seconds: 12);

  StreamSubscription<User?>? _authSub;
  AppLifecycleListener? _lifecycle;
  Future<void>? _inFlight;
  DateTime? _lastCheckAt;

  void start() {
    _authSub = FirebaseAuth.instance.authStateChanges().listen(_onAuthUser);
    _lifecycle = AppLifecycleListener(onResume: () => verify());
  }

  void dispose() {
    _authSub?.cancel();
    _lifecycle?.dispose();
  }

  /// Checks the session with the server. Throttled unless [force]; never
  /// throws and never takes longer than the launch timeout.
  Future<void> verify({bool force = false}) {
    if (!_ref.read(settingsProvider).isLoggedIn) return Future.value();
    final last = _lastCheckAt;
    if (!force &&
        last != null &&
        DateTime.now().difference(last) < _resumeInterval) {
      return Future.value();
    }
    return _inFlight ??= _verify()
        .timeout(_launchTimeout, onTimeout: () {})
        .whenComplete(() => _inFlight = null);
  }

  Future<void> _verify() async {
    final uid = _ref.read(settingsProvider).uid;
    if (uid == null) return _end();

    final status = await _ref.read(sessionValidatorProvider).check(uid);
    final now = DateTime.now();
    _lastCheckAt = now;
    final settings = _ref.read(settingsProvider);
    // Signed out or switched account while the check ran.
    if (!settings.isLoggedIn || settings.uid != uid) return;

    if (sessionMustEnd(
      status,
      verifiedAt: settings.sessionVerifiedAt,
      now: now,
    )) {
      return _end();
    }
    if (status == SessionStatus.valid) {
      await _ref.read(settingsProvider.notifier).markSessionVerified(now);
      _startPush(uid);
    } else if (settings.sessionVerifiedAt == null) {
      // Sessions from before verification existed start their offline
      // allowance now instead of being signed out unannounced.
      await _ref.read(settingsProvider.notifier).markSessionVerified(now);
    }
  }

  /// Firebase dropped the user (deleted, disabled, revoked or signed out
  /// elsewhere) or now holds a different one: the local session is invalid.
  void _onAuthUser(User? user) {
    final settings = _ref.read(settingsProvider);
    if (!settings.isLoggedIn) return;
    if (user == null || user.uid != settings.uid) _end();
  }

  /// Restored sessions never went through sign-in, so push starts here.
  void _startPush(String uid) {
    _ref
        .read(fcmServiceProvider)
        .initialize(uid)
        .catchError((Object e) => debugPrint('Push setup failed: $e'));
  }

  Future<void> _end() =>
      _ref.read(authProvider.notifier).endSession(SessionEndReason.expired);
}

final sessionGuardProvider = Provider<SessionGuard>((ref) {
  final guard = SessionGuard(ref)..start();
  ref.onDispose(guard.dispose);
  return guard;
});
