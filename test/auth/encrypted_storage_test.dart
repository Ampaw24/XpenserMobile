import 'dart:convert';
import 'dart:io';

import 'package:expenser/data/datasources/hive_service.dart';
import 'package:expenser/models/account_model.dart';
import 'package:expenser/models/account_type.dart';
import 'package:expenser/models/app_settings_model.dart';
import 'package:expenser/models/transaction_model.dart';
import 'package:expenser/models/transaction_type.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';

void main() {
  late Directory dir;
  final cipher = HiveAesCipher(List<int>.generate(32, (i) => i));

  setUpAll(HiveService.registerAdapters);

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('hive_secure_test');
    Hive.init(dir.path);
  });

  tearDown(() async {
    await Hive.close();
    await dir.delete(recursive: true);
  });

  // A fresh object each time: Hive binds a stored object to one box.
  TransactionModel tx() => TransactionModel(
    id: 't1',
    amount: 42.5,
    type: TransactionType.expense,
    categoryId: 'food',
    accountId: 'a1',
    date: DateTime(2026, 11, 2),
    notes: 'Lunch',
    createdAt: DateTime(2026, 11, 2),
  );

  Future<void> seedLegacyBoxes() async {
    final txs = await Hive.openBox<TransactionModel>(HiveService.transactions);
    await txs.put('t1', tx());
    final accounts = await Hive.openBox<AccountModel>(HiveService.accounts);
    await accounts.put(
      'a1',
      AccountModel(
        id: 'a1',
        name: 'Cash',
        type: AccountType.cash,
        initialBalance: 10,
        currencyCode: 'GHS',
        colorHex: 'FF4CAF50',
        iconCodePoint: 1,
        createdAt: DateTime(2026),
      ),
    );
    final settings = await Hive.openBox<AppSettingsModel>(HiveService.settings);
    await settings.put(
      'app',
      AppSettingsModel(isLoggedIn: true, uid: 'u1', countryCode: 'GH'),
    );
    await Hive.close();
  }

  test('moves plain-text data into encrypted boxes and deletes it', () async {
    await seedLegacyBoxes();

    await HiveService.openBoxes(cipher);

    final txs = HiveService.box<TransactionModel>(HiveService.transactions);
    expect(txs.get('t1')!.toMap(), tx().toMap());
    expect(
      HiveService.box<AccountModel>(HiveService.accounts).get('a1')!.name,
      'Cash',
    );
    final settings =
        HiveService.box<AppSettingsModel>(HiveService.settings).get('app')!;
    expect(settings.uid, 'u1');
    expect(settings.isLoggedIn, isTrue);
    expect(settings.countryCode, 'GH');

    expect(await Hive.boxExists(HiveService.transactions), isFalse);
    final raw = File(
      '${dir.path}/transactions_secure.hive',
    ).readAsStringSync(encoding: latin1);
    expect(raw.contains('Lunch'), isFalse, reason: 'stored encrypted');
  });

  test('reopening is idempotent and keeps data', () async {
    await seedLegacyBoxes();
    await HiveService.openBoxes(cipher);
    await Hive.close();

    await HiveService.openBoxes(cipher);

    expect(
      HiveService.box<TransactionModel>(HiveService.transactions).length,
      1,
    );
  });

  test('deleteEncryptedBoxes removes every encrypted box', () async {
    await HiveService.openBoxes(cipher);
    await HiveService.box<TransactionModel>(
      HiveService.transactions,
    ).put('t1', tx());
    await Hive.close();

    await HiveService.deleteEncryptedBoxes();

    expect(await Hive.boxExists('transactions_secure'), isFalse);
  });
}
