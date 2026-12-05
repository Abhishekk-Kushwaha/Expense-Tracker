import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/format.dart';
import 'database.dart';
import 'models.dart';

/// The single source of truth. Screens read it with `MoneyScope.of(context)`
/// and rebuild automatically when it calls `notifyListeners()`.
///
/// Storage: everything is saved in an on-device SQLite database ([MoneyDb]).
/// The lists below are an in-memory copy so the UI can read synchronously.
/// Every mutation updates memory (instant UI), then writes to SQLite and
/// returns a Future that completes once the data is on disk. If the write
/// fails, the in-memory change is rolled back and the error is rethrown.
class MoneyStore extends ChangeNotifier {
  MoneyStore._(this._db);
  final MoneyDb _db;

  final List<Account> accounts = [];
  final List<Txn> txns = []; // kept newest first

  // Preferences
  String userName = 'You';
  ThemeMode themeMode = ThemeMode.system;
  bool weekStartsMonday = true;
  bool homeChartMonth = false;
  bool hideAmounts = false;
  bool dailyReminder = true;
  String? defaultAccountId;

  /// Month the header switcher points at (not saved: always opens on "now").
  DateTime month = DateTime(DateTime.now().year, DateTime.now().month);

  // ------------------------------------------------------------------ load
  /// Key the old shared_preferences version used. Its data is moved into
  /// SQLite once, then removed.
  static const legacyKey = 'penny.v1';

  /// Opens the database and reads everything into memory. Pass [db] in tests.
  static Future<MoneyStore> load({MoneyDb? db}) async {
    final store = MoneyStore._(db ?? await MoneyDb.open());
    await store._importLegacy();
    final prefs = await store._db.prefs();
    if (prefs['initialized'] == null) {
      await store._firstRun();
    }
    await store._readAll();
    return store;
  }

  Future<void> close() => _db.close();

  Future<void> _readAll() async {
    accounts
      ..clear()
      ..addAll(await _db.accounts());
    txns
      ..clear()
      ..addAll(await _db.txns());
    _applyPrefs(await _db.prefs());
  }

  /// Brand-new install: two empty accounts so you can log right away.
  Future<void> _firstRun() async {
    await _db.importAll([
      Account(id: _id(), name: 'Bank', kind: AccountKind.bank, color: _palette[0]),
      Account(id: _id(), name: 'Cash', kind: AccountKind.cash, color: _palette[1]),
    ], const []);
    await _db.putPrefs({..._prefsMap(), 'initialized': '1'});
  }

  /// Moves data saved by the old shared_preferences version into SQLite.
  /// The old copy is deleted only after the import has been committed, so a
  /// crash half-way can never lose anything.
  Future<void> _importLegacy() async {
    final sp = await SharedPreferences.getInstance();
    final raw = sp.getString(legacyKey);
    if (raw == null) return;
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      final accs = (j['accounts'] as List).map((e) => Account.fromJson(e)).toList();
      final list = (j['txns'] as List).map((e) => Txn.fromJson(e)).toList();
      await _db.importAll(accs, list);
      final p = (j['prefs'] as Map?)?.cast<String, dynamic>() ?? {};
      _applyPrefs({for (final e in p.entries) e.key: e.value?.toString()});
      await _db.putPrefs({..._prefsMap(), 'initialized': '1'});
      await sp.remove(legacyKey);
    } catch (e, st) {
      // Keep the old copy so nothing is lost; try again next launch.
      debugPrint('Legacy import failed: $e\n$st');
    }
  }

  Map<String, String?> _prefsMap() => {
        'userName': userName,
        'themeMode': themeMode.name,
        'weekStartsMonday': '$weekStartsMonday',
        'homeChartMonth': '$homeChartMonth',
        'hideAmounts': '$hideAmounts',
        'dailyReminder': '$dailyReminder',
        'defaultAccountId': defaultAccountId,
      };

  void _applyPrefs(Map<String, String?> p) {
    bool b(String k, bool d) => p[k] == null ? d : p[k] == 'true';
    userName = p['userName'] ?? userName;
    themeMode = ThemeMode.values.asNameMap()[p['themeMode']] ?? ThemeMode.system;
    weekStartsMonday = b('weekStartsMonday', true);
    homeChartMonth = b('homeChartMonth', false);
    hideAmounts = b('hideAmounts', false);
    dailyReminder = b('dailyReminder', true);
    defaultAccountId = p['defaultAccountId'];
  }

  void _changed() {
    txns.sort((a, b) => b.date.compareTo(a.date));
    notifyListeners();
  }

  /// Apply [change] in memory, write with [write]; on failure run [rollback].
  Future<void> _save(void Function() change, Future<void> Function() write,
      {required void Function() rollback}) async {
    change();
    _changed();
    try {
      await write();
    } catch (e) {
      rollback();
      _changed();
      rethrow;
    }
  }

  static String _id() =>
      '${DateTime.now().microsecondsSinceEpoch}${Random().nextInt(9999)}';

  // ------------------------------------------------------------------ queries
  Account? accountById(String? id) {
    for (final a in accounts) {
      if (a.id == id) return a;
    }
    return null;
  }

  /// Signed effect of a transaction on one account.
  Paise _effect(Txn t, String accountId) {
    switch (t.type) {
      case TxnType.expense:
        return t.accountId == accountId ? -t.amount : 0;
      case TxnType.income:
        return t.accountId == accountId ? t.amount : 0;
      case TxnType.transfer:
        if (t.accountId == accountId) return -t.amount;
        if (t.toAccountId == accountId) return t.amount;
        return 0;
    }
  }

  /// Balance at the end of [at] (defaults to now). For debt accounts the
  /// balance is negative (money owed).
  Paise balanceOf(Account a, {DateTime? at}) {
    var b = a.kind.isDebt ? -a.opening : a.opening;
    for (final t in txns) {
      if (at != null && t.date.isAfter(at)) continue;
      b += _effect(t, a.id);
    }
    return b;
  }

  Paise netWorth({DateTime? at}) =>
      accounts.fold(0, (s, a) => s + balanceOf(a, at: at));

  Paise groupTotal(String group) => accounts
      .where((a) => a.kind.group == group)
      .fold(0, (s, a) => s + balanceOf(a));

  List<Account> get assets => accounts.where((a) => !a.kind.isDebt).toList();
  List<Account> get debts => accounts.where((a) => a.kind.isDebt).toList();

  Iterable<Txn> inRange(DateTime from, DateTime toExclusive) =>
      txns.where((t) => !t.date.isBefore(from) && t.date.isBefore(toExclusive));

  Paise sum(Iterable<Txn> list, TxnType type) =>
      list.where((t) => t.type == type).fold(0, (s, t) => s + t.amount);

  /// The day the overview is anchored to: today in the current month,
  /// otherwise the last day of the selected month.
  DateTime get anchorDay {
    final now = DateTime.now();
    if (month.year == now.year && month.month == now.month) return dateOnly(now);
    return DateTime(month.year, month.month + 1, 0);
  }

  /// Spending per day from [from], for [days] days.
  List<Paise> dailySpend(DateTime from, int days) {
    final out = List<Paise>.filled(days, 0);
    for (final t in txns) {
      if (t.type != TxnType.expense) continue;
      final i = dateOnly(t.date).difference(from).inDays;
      if (i >= 0 && i < days) out[i] += t.amount;
    }
    return out;
  }

  /// Average spend per day over the last 90 days.
  Paise get usualDay {
    final to = DateTime.now();
    final from = dateOnly(to.subtract(const Duration(days: 89)));
    final total = sum(inRange(from, to.add(const Duration(seconds: 1))), TxnType.expense);
    return (total / 90).round();
  }

  /// Consecutive days (ending today or yesterday) with at least one entry.
  int get streak {
    final days = txns.map((t) => dateOnly(t.date)).toSet();
    var d = dateOnly(DateTime.now());
    if (!days.contains(d)) d = d.subtract(const Duration(days: 1));
    var n = 0;
    while (days.contains(d)) {
      n++;
      d = d.subtract(const Duration(days: 1));
    }
    return n;
  }

  /// Net worth sampled at [points] evenly spaced moments over [days].
  List<Paise> netWorthSeries(int days, {int points = 40}) {
    final end = DateTime.now();
    final start = end.subtract(Duration(days: days));
    return List.generate(points, (i) {
      final at = start.add(Duration(
          milliseconds: (end.difference(start).inMilliseconds * i / (points - 1)).round()));
      return netWorth(at: at);
    });
  }

  // ------------------------------------------------------------------ mutations
  // All of these return a Future that completes when the data is on disk.

  Future<void> addTxn({
    required TxnType type,
    required Paise amount,
    required String accountId,
    String? toAccountId,
    required String categoryId,
    required DateTime date,
    String note = '',
  }) {
    final t = Txn(
      id: _id(),
      type: type,
      amount: amount,
      accountId: accountId,
      toAccountId: toAccountId,
      categoryId: categoryId,
      date: date,
      note: note.trim(),
    );
    return _save(() => txns.add(t), () => _db.putTxn(t),
        rollback: () => txns.removeWhere((x) => x.id == t.id));
  }

  Txn? txnById(String id) {
    for (final t in txns) {
      if (t.id == id) return t;
    }
    return null;
  }

  /// Saves changes to an existing transaction (matched by id).
  Future<void> updateTxn(Txn updated) {
    final old = txnById(updated.id);
    if (old == null) return Future.value();
    final cleaned = updated.copyWith(note: updated.note.trim());
    void put(Txn t) {
      final i = txns.indexWhere((x) => x.id == t.id);
      if (i >= 0) txns[i] = t;
    }
    return _save(() => put(cleaned), () => _db.putTxn(cleaned), rollback: () => put(old));
  }

  Txn? _lastDeleted;
  Future<void> deleteTxn(Txn t) {
    _lastDeleted = t;
    return _save(() => txns.removeWhere((x) => x.id == t.id), () => _db.deleteTxn(t.id),
        rollback: () => txns.add(t));
  }

  Future<void> undoDelete() async {
    final t = _lastDeleted;
    if (t == null) return;
    _lastDeleted = null;
    await _save(() => txns.add(t), () => _db.putTxn(t),
        rollback: () => txns.removeWhere((x) => x.id == t.id));
  }

  static const _palette = [
    Color(0xFF3B4BDB), Color(0xFF1E9A57), Color(0xFFE8552B),
    Color(0xFF9B51E0), Color(0xFF0E9AA7), Color(0xFFD4A017),
  ];

  Future<void> addAccount(String name, AccountKind kind, Paise opening) {
    final a = Account(
      id: _id(),
      name: name.trim().isEmpty ? kind.label : name.trim(),
      kind: kind,
      color: _palette[accounts.length % _palette.length],
      opening: opening,
    );
    return _save(() => accounts.add(a), () => _db.putAccount(a),
        rollback: () => accounts.removeWhere((x) => x.id == a.id));
  }

  void shiftMonth(int delta) {
    final next = DateTime(month.year, month.month + delta);
    final now = DateTime.now();
    if (next.isAfter(DateTime(now.year, now.month))) return; // no future months
    month = next;
    notifyListeners();
  }

  void setMonth(DateTime m) {
    month = DateTime(m.year, m.month);
    notifyListeners();
  }

  /// Change preferences, e.g. `store.update((s) => s.hideAmounts = true)`.
  Future<void> update(void Function(MoneyStore s) change) async {
    change(this);
    notifyListeners();
    try {
      await _db.putPrefs(_prefsMap());
    } catch (e) {
      debugPrint('Saving preferences failed: $e');
    }
  }

  /// Deletes every account and transaction (preferences are kept).
  Future<void> wipe() async {
    await _db.wipe();
    accounts.clear();
    txns.clear();
    defaultAccountId = null;
    _lastDeleted = null;
    await _db.putPrefs(_prefsMap());
    notifyListeners();
  }

  String toCsv() {
    final b = StringBuffer('date,type,amount,account,to_account,category,note\n');
    for (final t in txns) {
      final note = t.note.replaceAll('"', '""');
      b.writeln([
        t.date.toIso8601String(),
        t.type.name,
        (t.amount / 100).toStringAsFixed(2),
        accountById(t.accountId)?.name ?? '',
        accountById(t.toAccountId)?.name ?? '',
        t.category.name,
        '"$note"',
      ].join(','));
    }
    return b.toString();
  }
}

class MoneyScope extends InheritedNotifier<MoneyStore> {
  const MoneyScope({super.key, required MoneyStore store, required super.child})
      : super(notifier: store);

  static MoneyStore of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<MoneyScope>()!.notifier!;

  /// Read without subscribing to rebuilds (use inside callbacks).
  static MoneyStore read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<MoneyScope>()!.notifier!;
}
