import 'dart:ui' show Color;

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'models.dart';

/// On-device SQLite database. Every write is a real transaction: once a
/// method's Future completes, the data is on disk and survives the app being
/// killed, the phone restarting, or an update.
///
/// Tables
///   accounts(id, name, kind, color, opening, created_at)
///   txns(id, type, amount, account_id, to_account_id, category_id, date, note)
///   prefs(key, value)
class MoneyDb {
  MoneyDb._(this._db);
  final Database _db;

  static const _version = 1;

  /// Opens (or creates) the database file. Tests pass their own [factory]
  /// and [path]; the app uses the defaults.
  static Future<MoneyDb> open({DatabaseFactory? factory, String? path}) async {
    final f = factory ?? databaseFactory;
    final file = path ?? p.join(await f.getDatabasesPath(), 'penny.db');
    final db = await f.openDatabase(
      file,
      options: OpenDatabaseOptions(
        version: _version,
        onCreate: (db, version) => _migrate(db, 0, version),
        onUpgrade: _migrate,
      ),
    );
    return MoneyDb._(db);
  }

  /// Schema migrations. When you change the schema later, bump [_version]
  /// and add an `if (from < 2) { ... }` block. Never edit an old block:
  /// people's phones already ran it.
  static Future<void> _migrate(Database db, int from, int to) async {
    final b = db.batch();
    if (from < 1) {
      b.execute('''
        CREATE TABLE accounts(
          id TEXT PRIMARY KEY,
          name TEXT NOT NULL,
          kind TEXT NOT NULL,
          color INTEGER NOT NULL,
          opening INTEGER NOT NULL DEFAULT 0,
          created_at INTEGER NOT NULL
        )''');
      b.execute('''
        CREATE TABLE txns(
          id TEXT PRIMARY KEY,
          type TEXT NOT NULL,
          amount INTEGER NOT NULL,
          account_id TEXT NOT NULL,
          to_account_id TEXT,
          category_id TEXT NOT NULL,
          date INTEGER NOT NULL,
          note TEXT NOT NULL DEFAULT ''
        )''');
      b.execute('CREATE INDEX idx_txns_date ON txns(date)');
      b.execute('''
        CREATE TABLE prefs(
          key TEXT PRIMARY KEY,
          value TEXT
        )''');
    }
    await b.commit(noResult: true);
  }

  Future<void> close() => _db.close();

  // ------------------------------------------------------------------ reads
  Future<List<Account>> accounts() async {
    final rows = await _db.query('accounts', orderBy: 'created_at');
    return rows.map(_accountFromRow).toList();
  }

  Future<List<Txn>> txns() async {
    final rows = await _db.query('txns', orderBy: 'date DESC');
    return rows.map(_txnFromRow).toList();
  }

  Future<Map<String, String?>> prefs() async {
    final rows = await _db.query('prefs');
    return {for (final r in rows) r['key'] as String: r['value'] as String?};
  }

  // ------------------------------------------------------------------ writes
  Future<void> putAccount(Account a) => _db.insert('accounts', _accountToRow(a),
      conflictAlgorithm: ConflictAlgorithm.replace);

  Future<void> putTxn(Txn t) =>
      _db.insert('txns', _txnToRow(t), conflictAlgorithm: ConflictAlgorithm.replace);

  Future<void> deleteTxn(String id) => _db.delete('txns', where: 'id = ?', whereArgs: [id]);

  Future<void> putPrefs(Map<String, String?> values) async {
    final b = _db.batch();
    values.forEach((k, v) => b.insert('prefs', {'key': k, 'value': v},
        conflictAlgorithm: ConflictAlgorithm.replace));
    await b.commit(noResult: true);
  }

  /// Bulk insert in ONE transaction: all rows are saved, or none are.
  Future<void> importAll(List<Account> accounts, List<Txn> txns) async {
    await _db.transaction((tx) async {
      final b = tx.batch();
      for (final a in accounts) {
        b.insert('accounts', _accountToRow(a), conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final t in txns) {
        b.insert('txns', _txnToRow(t), conflictAlgorithm: ConflictAlgorithm.replace);
      }
      await b.commit(noResult: true);
    });
  }

  /// Deletes every account and transaction (preferences are kept).
  Future<void> wipe() async {
    await _db.transaction((tx) async {
      await tx.delete('txns');
      await tx.delete('accounts');
    });
  }

  // ------------------------------------------------------------------ mapping
  static Map<String, Object?> _accountToRow(Account a) => {
        'id': a.id,
        'name': a.name,
        'kind': a.kind.name,
        'color': colorToArgb(a.color),
        'opening': a.opening,
        'created_at': DateTime.now().millisecondsSinceEpoch,
      };

  static Account _accountFromRow(Map<String, Object?> r) => Account(
        id: r['id'] as String,
        name: r['name'] as String,
        kind: AccountKind.values.byName(r['kind'] as String),
        color: Color(r['color'] as int),
        opening: r['opening'] as int,
      );

  static Map<String, Object?> _txnToRow(Txn t) => {
        'id': t.id,
        'type': t.type.name,
        'amount': t.amount,
        'account_id': t.accountId,
        'to_account_id': t.toAccountId,
        'category_id': t.categoryId,
        'date': t.date.millisecondsSinceEpoch,
        'note': t.note,
      };

  static Txn _txnFromRow(Map<String, Object?> r) => Txn(
        id: r['id'] as String,
        type: TxnType.values.byName(r['type'] as String),
        amount: r['amount'] as int,
        accountId: r['account_id'] as String,
        toAccountId: r['to_account_id'] as String?,
        categoryId: r['category_id'] as String,
        date: DateTime.fromMillisecondsSinceEpoch(r['date'] as int),
        note: (r['note'] as String?) ?? '',
      );
}
