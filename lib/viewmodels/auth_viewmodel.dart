import 'package:expenser/data/repositories/notification_repository.dart';
import 'package:expenser/services/auth/auth_result.dart';
import 'package:expenser/services/auth/firebase_auth_service.dart';
import 'package:expenser/services/auth/i_auth_service.dart';
import 'package:expenser/services/notification/fcm_service.dart';
import 'package:expenser/services/notification/savings_reminder_service.dart';
import 'package:expenser/viewmodels/settings_viewmodel.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class AuthState {
  final bool isLoading;
  final String? errorMessage;

  const AuthState({this.isLoading = false, this.errorMessage});

  AuthState copyWith({bool? isLoading, String? errorMessage}) => AuthState(
    isLoading: isLoading ?? this.isLoading,
    errorMessage: errorMessage,
  );
}

final authServiceProvider = Provider<IAuthService>(
  (ref) => FirebaseAuthService(),
);

enum SessionEndReason {
  /// The user chose to sign out.
  signedOut,

  /// The server rejected the session, or it went unverified for too long.
  expired,
}

/// One-shot message for the login screen after a forced sign-out.
final sessionNoticeProvider = StateProvider<String?>((_) => null);

class AuthNotifier extends Notifier<AuthState> {
  late IAuthService _authService;

  @override
  AuthState build() {
    _authService = ref.read(authServiceProvider);
    return const AuthState();
  }

  Future<void> signInWithGoogle() =>
      _socialSignIn(_authService.signInWithGoogle);

  Future<void> signInWithFacebook() =>
      _socialSignIn(_authService.signInWithFacebook);

  Future<void> _socialSignIn(Future<AuthResult> Function() signIn) async {
    if (state.isLoading) return;
    state = state.copyWith(isLoading: true, errorMessage: null);
    final result = await signIn();
    if (result.cancelled) {
      state = state.copyWith(isLoading: false);
      return;
    }
    if (!result.isSuccess) {
      state = state.copyWith(isLoading: false, errorMessage: result.error);
      return;
    }
    await _completeSignIn(result);
  }

  Future<void> login(String email, String password) async {
    if (state.isLoading) return;
    state = state.copyWith(isLoading: true, errorMessage: null);
    final result = await _authService.signInWithEmailPassword(email, password);
    if (!result.isSuccess) {
      state = state.copyWith(isLoading: false, errorMessage: result.error);
      return;
    }
    await _completeSignIn(result);
  }

  Future<void> register(String name, String email, String password) async {
    if (name.trim().isEmpty) {
      state = state.copyWith(errorMessage: 'Name is required');
      return;
    }
    state = state.copyWith(isLoading: true, errorMessage: null);
    final result = await _authService.register(name, email, password);
    if (!result.isSuccess) {
      state = state.copyWith(isLoading: false, errorMessage: result.error);
      return;
    }
    await _completeSignIn(result);
  }

  Future<void> _completeSignIn(AuthResult result) async {
    try {
      await ref
          .read(settingsProvider.notifier)
          .setLoggedIn(
            true,
            userName: result.userName!,
            uid: result.uid,
            photoUrl: result.photoUrl,
            isNewUser: result.isNewUser,
            countryCode: result.countryCode,
            currencyCode: result.currencyCode,
          );
    } catch (error) {
      // Never leave a half-loaded session behind.
      debugPrint('Sign-in data load failed: $error');
      await endSession(SessionEndReason.signedOut);
      state = state.copyWith(
        errorMessage:
            'Could not load your data. Check your connection and try again.',
      );
      return;
    }
    ref
        .read(fcmServiceProvider)
        .initialize(result.uid!)
        .catchError((Object e) => debugPrint('Push setup failed: $e'));
    if (!result.isNewUser) _warnIfLocaleMissing(result.uid!);
    state = const AuthState();
  }

  /// Existing accounts created before country and currency were required
  /// get a one-off notification; the setup screen then blocks the app.
  void _warnIfLocaleMissing(String uid) {
    if (ref.read(settingsProvider).hasLocale) return;
    final id = 'profile-locale-missing-$uid';
    if (ref.read(notificationRepositoryProvider).exists(id)) return;
    ref
        .read(fcmServiceProvider)
        .showLocalNotification(
          id: id,
          type: 'account',
          route: '/shell/dashboard',
          title: 'Add your country and currency',
          body:
              'Your account is missing your country and currency. '
              'Add them to keep using Xpenser.',
        )
        .catchError((Object e) => debugPrint('Locale reminder failed: $e'));
  }

  Future<void> logout() => endSession(SessionEndReason.signedOut);

  Future<void>? _ending;

  /// The single way a session ends. Concurrent calls (e.g. the auth listener
  /// reacting to this very sign-out) join the one already running.
  Future<void> endSession(SessionEndReason reason) =>
      _ending ??= _endSession(reason).whenComplete(() => _ending = null);

  Future<void> _endSession(SessionEndReason reason) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    final uid = ref.read(settingsProvider).uid;
    try {
      // Remote cleanup needs the still-valid credentials, so it runs first.
      await _bestEffort(
        'push',
        () => ref.read(fcmServiceProvider).signOut(uid),
      );
      await _bestEffort(
        'reminders',
        () => ref.read(savingsReminderServiceProvider).cancelAll(),
      );
      await _bestEffort('auth', _authService.signOut);
    } finally {
      // Local data is wiped even when a remote step failed.
      await ref.read(settingsProvider.notifier).setLoggedIn(false);
      if (reason == SessionEndReason.expired) {
        ref.read(sessionNoticeProvider.notifier).state =
            'Your session has expired. Please sign in again.';
      }
      state = const AuthState();
    }
  }

  Future<void> _bestEffort(String step, Future<void> Function() action) async {
    try {
      await action();
    } catch (e) {
      debugPrint('Sign-out step "$step" failed: $e');
    }
  }

  Future<void> forgotPassword(String email) async {
    if (!email.contains('@')) {
      state = state.copyWith(errorMessage: 'Enter a valid email address');
      return;
    }
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      await _authService.sendPasswordReset(email);
      state = const AuthState();
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Failed to send reset email.',
      );
    }
  }
}

final authProvider = NotifierProvider<AuthNotifier, AuthState>(
  AuthNotifier.new,
);
