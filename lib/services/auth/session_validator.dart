import 'package:expenser/services/user_profile_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum SessionStatus {
  /// The server confirmed the account and its session.
  valid,

  /// The server could not be reached; nothing was confirmed either way.
  unreachable,

  /// The account is gone, disabled, revoked or no longer ours.
  invalid,
}

/// Asks Firebase whether the locally signed-in account is still usable.
/// Every check goes to the server; cached auth state alone is never trusted.
class SessionValidator {
  SessionValidator({
    FirebaseAuth? auth,
    UserProfileService? profiles,
    this.timeout = const Duration(seconds: 6),
  }) : _auth = auth ?? FirebaseAuth.instance,
       _profiles = profiles ?? UserProfileService();

  final FirebaseAuth _auth;
  final UserProfileService _profiles;
  final Duration timeout;

  Future<SessionStatus> check(String uid) async {
    final user = _auth.currentUser;
    if (user == null || user.uid != uid) return SessionStatus.invalid;
    try {
      // Fails for deleted or disabled accounts.
      await user.reload().timeout(timeout);
      // Fails once refresh tokens are revoked (e.g. password changed).
      await user.getIdToken(true).timeout(timeout);
      // The account's data must still exist and be readable by this user.
      final hasProfile = await _profiles.exists(uid).timeout(timeout);
      return hasProfile ? SessionStatus.valid : SessionStatus.invalid;
    } catch (error) {
      final status = classifySessionError(error);
      debugPrint('Session check: $status ($error)');
      return status;
    }
  }
}

const _invalidAuthCodes = {
  'user-not-found',
  'user-disabled',
  'user-token-expired',
  'invalid-user-token',
  'user-mismatch',
  'invalid-credential',
};

/// Errors proving the session is dead end it; anything else (offline,
/// timeouts, rate limits, server hiccups) only means it couldn't be checked.
@visibleForTesting
SessionStatus classifySessionError(Object error) {
  if (error is FirebaseAuthException) {
    return _invalidAuthCodes.contains(error.code)
        ? SessionStatus.invalid
        : SessionStatus.unreachable;
  }
  if (error is FirebaseException && error.code == 'permission-denied') {
    return SessionStatus.invalid;
  }
  return SessionStatus.unreachable;
}

final sessionValidatorProvider = Provider<SessionValidator>(
  (_) => SessionValidator(),
);
