import 'package:expenser/models/user_profile_model.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final userProfileServiceProvider = Provider<UserProfileService>(
  (ref) => UserProfileService(),
);

class UserProfileService {
  DatabaseReference _profileRef(String uid) =>
      FirebaseDatabase.instance.ref('users/$uid/profile');

  /// Checks RTDB for an existing profile.
  /// - EXISTS  → updates mutable fields only; returns the stored profile + isNewUser: false
  /// - NEW     → writes the full profile with date_account_created; returns isNewUser: true
  Future<({UserProfileModel profile, bool isNewUser})> checkOrCreate(
    UserProfileModel candidate,
  ) async {
    final ref = _profileRef(candidate.uid);
    final snap = await ref.get();

    if (snap.exists && snap.value != null) {
      await ref.update({
        'displayName': candidate.displayName,
        if (candidate.photoUrl != null) 'photoUrl': candidate.photoUrl,
        'lastSignInAt': candidate.lastSignInAt,
      });
      final fetched = UserProfileModel.fromMap(
        Map<String, dynamic>.from(snap.value as Map),
      );
      return (profile: fetched, isNewUser: false);
    } else {
      await ref.set(candidate.toMap());
      return (profile: candidate, isNewUser: true);
    }
  }

  /// Writes whichever of country and currency are given.
  Future<void> updateLocale(
    String uid, {
    String? countryCode,
    String? currencyCode,
  }) => _profileRef(uid).update({
    if (countryCode != null) 'country': countryCode,
    if (currencyCode != null) 'currency': currencyCode,
  });

  Future<void> updateFcmToken(String uid, String token) async {
    await _profileRef(uid).update({'fcmToken': token});
  }

  /// Removes [token] from the profile unless another device replaced it.
  Future<void> clearFcmToken(String uid, String token) async {
    final ref = _profileRef(uid).child('fcmToken');
    final stored = await ref.get();
    if (stored.value == token) await ref.remove();
  }

  /// Whether the profile node exists, asked of the server (not a cache).
  Future<bool> exists(String uid) async =>
      (await _profileRef(uid).get()).exists;

  Future<UserProfileModel?> get(String uid) async {
    final snap = await _profileRef(uid).get();
    if (!snap.exists || snap.value == null) return null;
    return UserProfileModel.fromMap(
      Map<String, dynamic>.from(snap.value as Map),
    );
  }
}
