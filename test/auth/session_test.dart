import 'package:expenser/models/app_settings_model.dart';
import 'package:expenser/services/auth/auth_result.dart';
import 'package:expenser/services/auth/i_auth_service.dart';
import 'package:expenser/services/auth/session_validator.dart';
import 'package:expenser/services/notification/fcm_service.dart';
import 'package:expenser/services/notification/savings_reminder_service.dart';
import 'package:expenser/viewmodels/auth_viewmodel.dart';
import 'package:expenser/viewmodels/session_viewmodel.dart';
import 'package:expenser/viewmodels/settings_viewmodel.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAuthService extends Fake implements IAuthService {
  _FakeAuthService({this.failSignOut = false});

  final bool failSignOut;
  int signOuts = 0;

  @override
  Future<void> signOut() async {
    signOuts++;
    if (failSignOut) throw Exception('offline');
  }

  @override
  Future<AuthResult> signInWithEmailPassword(String e, String p) =>
      throw UnimplementedError();
}

class _FakeFcm extends Fake implements FcmService {
  String? signedOutUid;

  @override
  Future<void> signOut(String? uid) async => signedOutUid = uid;
}

class _FakeReminders extends Fake implements SavingsReminderService {
  @override
  Future<void> cancelAll() async {}
}

class _FakeSettings extends SettingsNotifier {
  int wipes = 0;

  @override
  AppSettingsModel build() =>
      AppSettingsModel(isFirstLaunch: false, isLoggedIn: true, uid: 'u1');

  @override
  Future<void> setLoggedIn(
    bool value, {
    String? userName,
    String? uid,
    String? photoUrl,
    bool isNewUser = false,
    String? countryCode,
    String? currencyCode,
  }) async {
    if (!value) {
      wipes++;
      state = AppSettingsModel(isFirstLaunch: false);
    }
  }
}

void main() {
  group('classifySessionError', () {
    test('deleted, disabled and revoked accounts are invalid', () {
      for (final code in [
        'user-not-found',
        'user-disabled',
        'user-token-expired',
        'invalid-user-token',
      ]) {
        expect(
          classifySessionError(FirebaseAuthException(code: code)),
          SessionStatus.invalid,
          reason: code,
        );
      }
    });

    test('database access denied is invalid', () {
      expect(
        classifySessionError(
          FirebaseException(
            plugin: 'firebase_database',
            code: 'permission-denied',
          ),
        ),
        SessionStatus.invalid,
      );
    });

    test('network trouble only means unverified', () {
      expect(
        classifySessionError(
          FirebaseAuthException(code: 'network-request-failed'),
        ),
        SessionStatus.unreachable,
      );
      expect(
        classifySessionError(FirebaseAuthException(code: 'too-many-requests')),
        SessionStatus.unreachable,
      );
      expect(
        classifySessionError(Exception('timeout')),
        SessionStatus.unreachable,
      );
    });
  });

  group('sessionMustEnd', () {
    final now = DateTime(2026, 11, 26);

    test('invalid always ends, valid never does', () {
      expect(
        sessionMustEnd(SessionStatus.invalid, verifiedAt: now, now: now),
        isTrue,
      );
      expect(
        sessionMustEnd(SessionStatus.valid, verifiedAt: null, now: now),
        isFalse,
      );
    });

    test('offline sessions last until the grace period runs out', () {
      final recent = now.subtract(const Duration(days: 3));
      final stale = now.subtract(
        sessionOfflineGrace + const Duration(hours: 1),
      );
      expect(
        sessionMustEnd(SessionStatus.unreachable, verifiedAt: recent, now: now),
        isFalse,
      );
      expect(
        sessionMustEnd(SessionStatus.unreachable, verifiedAt: stale, now: now),
        isTrue,
      );
    });
  });

  group('AuthNotifier.endSession', () {
    ProviderContainer container0({required IAuthService auth}) =>
        ProviderContainer(
          overrides: [
            authServiceProvider.overrideWithValue(auth),
            fcmServiceProvider.overrideWithValue(_FakeFcm()),
            savingsReminderServiceProvider.overrideWithValue(_FakeReminders()),
            settingsProvider.overrideWith(_FakeSettings.new),
          ],
        );

    test('expired session wipes local data and leaves a notice', () async {
      final container = container0(auth: _FakeAuthService());
      addTearDown(container.dispose);
      final fcm = container.read(fcmServiceProvider) as _FakeFcm;

      await container
          .read(authProvider.notifier)
          .endSession(SessionEndReason.expired);

      final settings =
          container.read(settingsProvider.notifier) as _FakeSettings;
      expect(settings.wipes, 1);
      expect(container.read(settingsProvider).isLoggedIn, isFalse);
      expect(fcm.signedOutUid, 'u1');
      expect(container.read(sessionNoticeProvider), isNotNull);
      expect(container.read(authProvider).isLoading, isFalse);
    });

    test('local data is wiped even when remote sign-out fails', () async {
      final auth = _FakeAuthService(failSignOut: true);
      final container = container0(auth: auth);
      addTearDown(container.dispose);

      await container.read(authProvider.notifier).logout();

      final settings =
          container.read(settingsProvider.notifier) as _FakeSettings;
      expect(auth.signOuts, 1);
      expect(settings.wipes, 1);
      expect(container.read(sessionNoticeProvider), isNull);
    });

    test('overlapping sign-outs run the cleanup once', () async {
      final auth = _FakeAuthService();
      final container = container0(auth: auth);
      addTearDown(container.dispose);
      final notifier = container.read(authProvider.notifier);

      await Future.wait([
        notifier.logout(),
        notifier.endSession(SessionEndReason.expired),
      ]);

      final settings =
          container.read(settingsProvider.notifier) as _FakeSettings;
      expect(auth.signOuts, 1);
      expect(settings.wipes, 1);
      // The user asked to sign out, so no "expired" message.
      expect(container.read(sessionNoticeProvider), isNull);
    });
  });
}
