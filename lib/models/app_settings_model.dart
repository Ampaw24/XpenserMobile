import 'package:hive_flutter/hive_flutter.dart';

part 'app_settings_model.g.dart';

@HiveType(typeId: 6)
class AppSettingsModel extends HiveObject {
  @HiveField(0)
  bool isDarkMode;

  @HiveField(1)
  String preferredCurrency;

  @HiveField(2)
  bool notificationsEnabled;

  @HiveField(3)
  bool biometricEnabled;

  @HiveField(4)
  String userName;

  @HiveField(5)
  String? userAvatarPath;

  @HiveField(6)
  bool isFirstLaunch;

  @HiveField(7)
  bool isLoggedIn;

  @HiveField(8)
  String? uid;

  /// ISO 3166-1 alpha-2. Null until the signed-in user has set their
  /// country (and currency); the app asks before anything else.
  @HiveField(9)
  String? countryCode;

  /// Last time the server confirmed the signed-in account still exists and
  /// its session is valid. Bounds how long the app works offline unverified.
  @HiveField(10)
  DateTime? sessionVerifiedAt;

  AppSettingsModel({
    this.isDarkMode = false,
    this.preferredCurrency = 'GHS',
    this.notificationsEnabled = true,
    this.biometricEnabled = false,
    this.userName = '',
    this.userAvatarPath,
    this.isFirstLaunch = true,
    this.isLoggedIn = false,
    this.uid,
    this.countryCode,
    this.sessionVerifiedAt,
  });

  bool get hasLocale => countryCode != null;

  factory AppSettingsModel.defaults() => AppSettingsModel();

  AppSettingsModel copyWith({
    bool? isDarkMode,
    String? preferredCurrency,
    bool? notificationsEnabled,
    bool? biometricEnabled,
    String? userName,
    String? userAvatarPath,
    bool? isFirstLaunch,
    bool? isLoggedIn,
    String? uid,
    String? countryCode,
    DateTime? sessionVerifiedAt,
  }) {
    return AppSettingsModel(
      isDarkMode: isDarkMode ?? this.isDarkMode,
      preferredCurrency: preferredCurrency ?? this.preferredCurrency,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      biometricEnabled: biometricEnabled ?? this.biometricEnabled,
      userName: userName ?? this.userName,
      userAvatarPath: userAvatarPath ?? this.userAvatarPath,
      isFirstLaunch: isFirstLaunch ?? this.isFirstLaunch,
      isLoggedIn: isLoggedIn ?? this.isLoggedIn,
      uid: uid ?? this.uid,
      countryCode: countryCode ?? this.countryCode,
      sessionVerifiedAt: sessionVerifiedAt ?? this.sessionVerifiedAt,
    );
  }
}
