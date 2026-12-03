import 'package:expenser/models/user_profile_model.dart';
import 'package:expenser/services/user_profile_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_facebook_auth/flutter_facebook_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'auth_result.dart';
import 'i_auth_service.dart';

class FirebaseAuthService implements IAuthService {
  FirebaseAuthService({
    FirebaseAuth? auth,
    GoogleSignIn? googleSignIn,
    FacebookAuth? facebookAuth,
    UserProfileService? userProfileService,
  }) : _auth = auth ?? FirebaseAuth.instance,
       _googleSignIn = googleSignIn ?? GoogleSignIn(),
       _facebookAuth = facebookAuth ?? FacebookAuth.instance,
       _profileService = userProfileService ?? UserProfileService();

  final FirebaseAuth _auth;
  final GoogleSignIn _googleSignIn;
  final FacebookAuth _facebookAuth;
  final UserProfileService _profileService;

  @override
  Future<AuthResult> signInWithGoogle() async {
    try {
      final googleUser = await _googleSignIn.signIn();
      if (googleUser == null) return AuthResult.cancelled();

      final googleAuth = await googleUser.authentication;
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );
      return await _signInWithCredential(credential, 'google');
    } on PlatformException catch (e) {
      debugPrint('Google sign-in error: ${e.code} ${e.message}');
      if (e.code == GoogleSignIn.kSignInCanceledError) {
        return AuthResult.cancelled();
      }
      return AuthResult.failure(_googleErrorMessage(e));
    } on FirebaseAuthException catch (e) {
      debugPrint('Google Firebase auth error: ${e.code} ${e.message}');
      return AuthResult.failure(_firebaseErrorMessage(e, 'Google'));
    } catch (e) {
      debugPrint('Google sign-in error: $e');
      await _abandonSignIn();
      return AuthResult.failure('Google sign-in failed. Please try again.');
    }
  }

  @override
  Future<AuthResult> signInWithFacebook() async {
    try {
      final result = await _facebookAuth.login(
        permissions: const ['email', 'public_profile'],
      );
      switch (result.status) {
        case LoginStatus.cancelled:
          return AuthResult.cancelled();
        case LoginStatus.operationInProgress:
          return AuthResult.failure('Facebook sign-in is already in progress.');
        case LoginStatus.failed:
          debugPrint('Facebook sign-in error: ${result.message}');
          return AuthResult.failure(
            'Facebook sign-in failed. Please try again.',
          );
        case LoginStatus.success:
          final token = result.accessToken;
          if (token == null) {
            return AuthResult.failure(
              'Facebook sign-in failed. Please try again.',
            );
          }
          final credential = FacebookAuthProvider.credential(token.tokenString);
          return await _signInWithCredential(credential, 'facebook');
      }
    } on FirebaseAuthException catch (e) {
      debugPrint('Facebook Firebase auth error: ${e.code} ${e.message}');
      await _facebookAuth.logOut();
      return AuthResult.failure(_firebaseErrorMessage(e, 'Facebook'));
    } on MissingPluginException {
      debugPrint(
        'Facebook SDK unavailable: check facebook.appId in local.properties',
      );
      return AuthResult.failure(
        'Facebook sign-in is not configured for this app build.',
      );
    } catch (e) {
      debugPrint('Facebook sign-in error: $e');
      await _abandonSignIn();
      return AuthResult.failure('Facebook sign-in failed. Please try again.');
    }
  }

  Future<AuthResult> _signInWithCredential(
    AuthCredential credential,
    String provider,
  ) async {
    final result = await _auth.signInWithCredential(credential);
    final user = result.user!;

    final candidate = _buildProfile(user, provider);
    final checked = await _profileService.checkOrCreate(candidate);

    return AuthResult.success(
      uid: user.uid,
      userName: checked.profile.displayName,
      email: checked.profile.email,
      photoUrl: checked.profile.photoUrl,
      isNewUser: checked.isNewUser,
      countryCode: checked.profile.countryCode,
      currencyCode: checked.profile.currencyCode,
    );
  }

  String _googleErrorMessage(PlatformException e) {
    if (e.code == GoogleSignIn.kNetworkError) {
      return 'No internet connection. Check your network and try again.';
    }
    final message = e.message ?? '';
    if (message.contains('ApiException: 10')) {
      return 'Google sign-in is not configured for this app build.';
    }
    return 'Google sign-in failed. Please try again.';
  }

  String _firebaseErrorMessage(FirebaseAuthException e, String providerName) {
    switch (e.code) {
      case 'account-exists-with-different-credential':
        return 'An account already exists with this email. '
            'Sign in with the method you used before.';
      case 'network-request-failed':
        return 'No internet connection. Check your network and try again.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'operation-not-allowed':
        return '$providerName sign-in is not enabled for this app.';
      default:
        return '$providerName sign-in failed. Please try again.';
    }
  }

  /// Fixed messages per error code. Raw Firebase text is never shown, and
  /// wrong-email and wrong-password read the same so sign-in can't be used
  /// to discover which emails have accounts.
  String _emailErrorMessage(
    FirebaseAuthException e, {
    required String fallback,
  }) {
    switch (e.code) {
      case 'invalid-credential':
      case 'wrong-password':
      case 'user-not-found':
        return 'Incorrect email or password.';
      case 'invalid-email':
        return 'Enter a valid email address.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'too-many-requests':
        return 'Too many attempts. Wait a moment and try again.';
      case 'network-request-failed':
        return 'No internet connection. Check your network and try again.';
      case 'email-already-in-use':
        return 'An account already exists for this email. Try signing in.';
      case 'weak-password':
        return 'Choose a stronger password.';
      default:
        return fallback;
    }
  }

  /// Signed in to Firebase but the profile step failed: don't leave a
  /// Firebase session the app doesn't know about.
  Future<void> _abandonSignIn() async {
    try {
      await _auth.signOut();
    } catch (_) {}
  }

  @override
  Future<AuthResult> signInWithEmailPassword(
    String email,
    String password,
  ) async {
    try {
      final result = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = result.user!;

      final candidate = _buildProfile(user, 'email');
      final checked = await _profileService.checkOrCreate(candidate);

      return AuthResult.success(
        uid: user.uid,
        userName: checked.profile.displayName,
        email: checked.profile.email,
        isNewUser: checked.isNewUser,
        countryCode: checked.profile.countryCode,
        currencyCode: checked.profile.currencyCode,
      );
    } on FirebaseAuthException catch (e) {
      await _abandonSignIn();
      return AuthResult.failure(
        _emailErrorMessage(e, fallback: 'Login failed. Please try again.'),
      );
    } catch (_) {
      await _abandonSignIn();
      return AuthResult.failure('Login failed. Please try again.');
    }
  }

  @override
  Future<AuthResult> register(
    String name,
    String email,
    String password,
  ) async {
    try {
      final result = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      await result.user?.updateDisplayName(name.trim());
      await result.user?.reload();
      final user = _auth.currentUser!;

      final candidate = _buildProfile(user, 'email', overrideName: name.trim());
      final checked = await _profileService.checkOrCreate(candidate);

      return AuthResult.success(
        uid: user.uid,
        userName: checked.profile.displayName,
        email: checked.profile.email,
        isNewUser: checked.isNewUser,
        countryCode: checked.profile.countryCode,
        currencyCode: checked.profile.currencyCode,
      );
    } on FirebaseAuthException catch (e) {
      await _abandonSignIn();
      return AuthResult.failure(
        _emailErrorMessage(
          e,
          fallback: 'Registration failed. Please try again.',
        ),
      );
    } catch (_) {
      await _abandonSignIn();
      return AuthResult.failure('Registration failed. Please try again.');
    }
  }

  /// Firebase sign-out always runs, even if a provider SDK fails.
  @override
  Future<void> signOut() async {
    try {
      await Future.wait([_googleSignIn.signOut(), _facebookAuth.logOut()]);
    } finally {
      await _auth.signOut();
    }
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    await _auth.sendPasswordResetEmail(email: email.trim());
  }

  UserProfileModel _buildProfile(
    User user,
    String provider, {
    String? overrideName,
  }) {
    final now = DateTime.now().toIso8601String();
    return UserProfileModel(
      uid: user.uid,
      displayName:
          overrideName ??
          user.displayName ??
          user.email?.split('@').first ??
          'User',
      email: user.email ?? '',
      photoUrl: user.photoURL,
      provider: provider,
      dateAccountCreated: user.metadata.creationTime?.toIso8601String() ?? now,
      lastSignInAt: user.metadata.lastSignInTime?.toIso8601String() ?? now,
    );
  }
}
