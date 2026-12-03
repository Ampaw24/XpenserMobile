import 'dart:convert';

import 'package:expenser/models/account_model.dart';
import 'package:expenser/models/account_type.dart';
import 'package:expenser/models/app_settings_model.dart';
import 'package:expenser/models/budget_model.dart';
import 'package:expenser/models/category_model.dart';
import 'package:expenser/models/notification_record.dart';
import 'package:expenser/models/recurring_frequency.dart';
import 'package:expenser/models/recurring_rule_model.dart';
import 'package:expenser/models/savings_goal_model.dart';
import 'package:expenser/models/transaction_model.dart';
import 'package:expenser/models/transaction_type.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:hive_flutter/hive_flutter.dart';

/// Local storage. Every box is AES-256 encrypted; the key lives in the
/// Android Keystore / iOS Keychain and never leaves this device, so copied
/// or backed-up app files can't be read elsewhere.
class HiveService {
  static const String transactions = 'transactions';
  static const String accounts = 'accounts';
  static const String categories = 'categories';
  static const String budgets = 'budgets';
  static const String savingsGoals = 'savings_goals';
  static const String recurringRules = 'recurring_rules';
  static const String settings = 'settings';
  static const String notifications = 'notifications';
  static const String exchangeRates = 'exchange_rates';
  static const String budgetOutbox = 'budget_outbox';

  static const _keyName = 'hive_encryption_key_v1';

  static const _secureStorage = FlutterSecureStorage(
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
  );

  /// Copies make records loadable into a new box; Hive ties each stored
  /// object to the box it was read from.
  static final List<_BoxSpec<Object?>> _boxes = [
    _BoxSpec<TransactionModel>(transactions, (v) => v.copyWith()),
    _BoxSpec<AccountModel>(accounts, (v) => v.copyWith()),
    _BoxSpec<CategoryModel>(categories, (v) => v.copyWith()),
    _BoxSpec<BudgetModel>(budgets, (v) => v.copyWith()),
    _BoxSpec<SavingsGoalModel>(savingsGoals, (v) => v.copyWith()),
    _BoxSpec<RecurringRuleModel>(recurringRules, (v) => v.copyWith()),
    _BoxSpec<AppSettingsModel>(settings, (v) => v.copyWith()),
    _BoxSpec<NotificationRecord>(notifications, (v) => v.copyWith()),
    _BoxSpec<String>(exchangeRates, (v) => v),
    _BoxSpec<String>(budgetOutbox, (v) => v),
  ];

  static Future<void> init() async {
    await Hive.initFlutter();
    registerAdapters();
    await openBoxes(await _loadCipher());
  }

  @visibleForTesting
  static void registerAdapters() {
    Hive.registerAdapter(TransactionTypeAdapter());
    Hive.registerAdapter(AccountTypeAdapter());
    Hive.registerAdapter(RecurringFrequencyAdapter());
    Hive.registerAdapter(TransactionModelAdapter());
    Hive.registerAdapter(AccountModelAdapter());
    Hive.registerAdapter(CategoryModelAdapter());
    Hive.registerAdapter(BudgetModelAdapter());
    Hive.registerAdapter(SavingsGoalModelAdapter());
    Hive.registerAdapter(RecurringRuleModelAdapter());
    Hive.registerAdapter(AppSettingsModelAdapter());
    Hive.registerAdapter(NotificationRecordAdapter());
  }

  /// Opens every encrypted box, moving data from pre-encryption boxes first.
  @visibleForTesting
  static Future<void> openBoxes(HiveCipher cipher) async {
    for (final spec in _boxes) {
      await spec.open(cipher);
    }
  }

  static Box<T> box<T>(String name) => Hive.box<T>(_secureName(name));

  /// Opens one box under its storage name without encryption, for tests.
  @visibleForTesting
  static Future<Box<T>> openTestBox<T>(String name) =>
      Hive.openBox<T>(_secureName(name));

  static String _secureName(String name) => '${name}_secure';

  /// Reads the device key, or creates one. Without a readable key any
  /// existing encrypted data is unrecoverable, so it is discarded and the
  /// user signs in again to re-download their records.
  static Future<HiveCipher> _loadCipher() async {
    try {
      final stored = await _secureStorage.read(key: _keyName);
      if (stored != null) return HiveAesCipher(base64Url.decode(stored));
    } catch (error) {
      debugPrint('Storage key unreadable; resetting local data: $error');
    }
    await deleteEncryptedBoxes();
    final key = Hive.generateSecureKey();
    await _secureStorage.write(key: _keyName, value: base64UrlEncode(key));
    return HiveAesCipher(key);
  }

  @visibleForTesting
  static Future<void> deleteEncryptedBoxes() async {
    for (final spec in _boxes) {
      await Hive.deleteBoxFromDisk(_secureName(spec.name));
    }
  }
}

class _BoxSpec<T> {
  const _BoxSpec(this.name, this.copy);

  final String name;
  final T Function(T value) copy;

  /// Copies a legacy plain-text box into the encrypted one, then deletes it.
  /// Safe to interrupt: the plain box is only removed after the copy, and a
  /// rerun overwrites the same keys.
  Future<void> open(HiveCipher cipher) async {
    final secure = await Hive.openBox<T>(
      HiveService._secureName(name),
      encryptionCipher: cipher,
    );
    if (!await Hive.boxExists(name)) return;

    final legacy = await Hive.openBox<T>(name);
    if (legacy.isNotEmpty) {
      await secure.putAll({
        for (final entry in legacy.toMap().entries)
          entry.key: copy(entry.value),
      });
    }
    await legacy.deleteFromDisk();
  }
}
