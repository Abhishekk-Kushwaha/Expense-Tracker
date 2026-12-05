import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:penny/data/database.dart';
import 'package:penny/data/models.dart';
import 'package:penny/data/store.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// These tests use a REAL SQLite file on disk. "Restart" = close the database
/// and build a brand-new store from the same file, exactly like reopening the app.
void main() {
  late Directory dir;
  late String path;

  setUpAll(sqfliteFfiInit);

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('penny_test');
    path = '${dir.path}/penny.db';
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() => dir.delete(recursive: true));

  Future<MoneyStore> openApp() async =>
      MoneyStore.load(db: await MoneyDb.open(factory: databaseFactoryFfi, path: path));

  test('first launch starts clean: Bank + Cash, no fake transactions', () async {
    final store = await openApp();
    expect(store.accounts.map((a) => a.name), ['Bank', 'Cash']);
    expect(store.txns, isEmpty);
    await store.close();

    // Reopening must not create the default accounts again.
    final again = await openApp();
    expect(again.accounts.length, 2);
    await again.close();
  });

  test('a saved transaction survives an app restart', () async {
    var store = await openApp();
    final bank = store.accounts.first;
    final when = DateTime(2026, 12, 4, 13, 30);
    await store.addTxn(
      type: TxnType.expense,
      amount: 24950, // ₹249.50
      accountId: bank.id,
      categoryId: 'food',
      date: when,
      note: 'Biryani',
    );
    await store.addTxn(
      type: TxnType.income,
      amount: 5000000,
      accountId: bank.id,
      categoryId: 'salary',
      date: when,
    );
    await store.close();

    store = await openApp(); // ← restart
    expect(store.txns.length, 2);
    final biryani = store.txns.firstWhere((t) => t.note == 'Biryani');
    expect(biryani.amount, 24950);
    expect(biryani.type, TxnType.expense);
    expect(biryani.categoryId, 'food');
    expect(biryani.date, when);
    expect(store.balanceOf(store.accounts.first), 5000000 - 24950);
    await store.close();
  });

  test('accounts, deletes, undo and preferences survive a restart', () async {
    var store = await openApp();
    await store.addAccount('HDFC Savings', AccountKind.savings, 1500000);
    await store.addAccount('Credit card', AccountKind.card, 320000);
    final cash = store.accounts[1];
    await store.addTxn(type: TxnType.expense, amount: 1000, accountId: cash.id,
        categoryId: 'transport', date: DateTime(2026, 12, 1));
    await store.addTxn(type: TxnType.expense, amount: 2000, accountId: cash.id,
        categoryId: 'food', date: DateTime(2026, 12, 2));
    await store.deleteTxn(store.txns.firstWhere((t) => t.amount == 1000));
    await store.deleteTxn(store.txns.firstWhere((t) => t.amount == 2000));
    await store.undoDelete(); // brings back the ₹20 one
    await store.update((s) {
      s.userName = 'Abhishek';
      s.hideAmounts = true;
      s.weekStartsMonday = false;
      s.themeMode = ThemeMode.dark;
    });
    await store.close();

    store = await openApp(); // ← restart
    expect(store.accounts.map((a) => a.name), ['Bank', 'Cash', 'HDFC Savings', 'Credit card']);
    expect(store.groupTotal('Savings'), 1500000);
    expect(store.groupTotal('Owed'), -320000);
    expect(store.txns.map((t) => t.amount), [2000]);
    expect(store.userName, 'Abhishek');
    expect(store.hideAmounts, isTrue);
    expect(store.weekStartsMonday, isFalse);
    expect(store.themeMode, ThemeMode.dark);
    await store.close();
  });

  test('editing a transaction survives a restart', () async {
    var store = await openApp();
    final bank = store.accounts[0], cash = store.accounts[1];
    await store.addTxn(type: TxnType.expense, amount: 1000, accountId: bank.id,
        categoryId: 'food', date: DateTime(2026, 12, 5, 14, 35));
    final t = store.txns.single;
    await store.updateTxn(t.copyWith(
      amount: 24950,
      accountId: cash.id,
      categoryId: 'shopping',
      date: DateTime(2026, 12, 4, 9, 10),
      note: '  Online order ',
    ));
    expect(store.txns.single.note, 'Online order'); // trimmed
    await store.close();

    store = await openApp(); // ← restart
    final e = store.txns.single;
    expect(e.id, t.id); // same row, not a copy
    expect(e.amount, 24950);
    expect(e.accountId, cash.id);
    expect(e.categoryId, 'shopping');
    expect(e.date, DateTime(2026, 12, 4, 9, 10));
    expect(e.note, 'Online order');
    expect(store.balanceOf(store.accounts[0]), 0);
    expect(store.balanceOf(store.accounts[1]), -24950);
    await store.close();
  });

  test('delete all data stays deleted after a restart', () async {
    var store = await openApp();
    await store.addTxn(type: TxnType.expense, amount: 500, accountId: store.accounts.first.id,
        categoryId: 'food', date: DateTime(2026, 12, 3));
    await store.wipe();
    await store.close();

    store = await openApp();
    expect(store.accounts, isEmpty);
    expect(store.txns, isEmpty);
    await store.close();
  });

  test('data from the old shared_preferences version is moved over once', () async {
    final legacy = {
      'accounts': [
        Account(id: 'b1', name: 'SBI', kind: AccountKind.bank, color: const Color(0xFF3B4BDB),
                opening: 10100)
            .toJson(),
      ],
      'txns': [
        Txn(id: 't1', type: TxnType.expense, amount: 4000, accountId: 'b1', categoryId: 'food',
                date: DateTime(2026, 11, 30), note: 'Chai')
            .toJson(),
      ],
      'prefs': {'userName': 'Old user', 'hideAmounts': true},
    };
    SharedPreferences.setMockInitialValues({MoneyStore.legacyKey: jsonEncode(legacy)});

    var store = await openApp();
    expect(store.accounts.single.name, 'SBI'); // no default Bank/Cash added on top
    expect(store.txns.single.note, 'Chai');
    expect(store.userName, 'Old user');
    expect(store.hideAmounts, isTrue);
    expect((await SharedPreferences.getInstance()).getString(MoneyStore.legacyKey), isNull);
    await store.close();

    store = await openApp(); // a second launch must not duplicate anything
    expect(store.accounts.length, 1);
    expect(store.txns.length, 1);
    await store.close();
  });
}
