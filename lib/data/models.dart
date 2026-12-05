import 'package:flutter/material.dart';

/// Money is stored as integer paise (₹1 = 100). Never use double for money.
typedef Paise = int;

enum TxnType { expense, income, transfer }

enum AccountKind {
  cash('Cash', 'Cash and bank', Icons.payments_rounded, isDebt: false),
  bank('Bank', 'Cash and bank', Icons.account_balance_rounded, isDebt: false),
  savings('Savings', 'Savings', Icons.savings_rounded, isDebt: false),
  investment('Investment', 'Investments', Icons.trending_up_rounded,
      isDebt: false),
  card('Credit card', 'Owed', Icons.credit_card_rounded, isDebt: true),
  loan('Loan', 'Owed', Icons.receipt_long_rounded, isDebt: true);

  const AccountKind(this.label, this.group, this.icon, {required this.isDebt});
  final String label;
  final String group;
  final IconData icon;
  final bool isDebt;
}

class Account {
  Account({
    required this.id,
    required this.name,
    required this.kind,
    required this.color,
    this.opening = 0,
  });

  final String id;
  final String name;
  final AccountKind kind;
  final Color color;
  final Paise opening;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'kind': kind.name,
        'color': colorToArgb(color),
        'opening': opening,
      };

  factory Account.fromJson(Map<String, dynamic> j) => Account(
        id: j['id'],
        name: j['name'],
        kind: AccountKind.values.byName(j['kind']),
        color: Color(j['color']),
        opening: j['opening'],
      );
}

/// Color → 0xAARRGGBB int (works on every recent Flutter version).
int colorToArgb(Color c) =>
    ((c.a * 255).round() << 24) |
    ((c.r * 255).round() << 16) |
    ((c.g * 255).round() << 8) |
    (c.b * 255).round();

class Category {
  const Category(this.id, this.name, this.emoji, this.color,
      {this.income = false});
  final String id;
  final String name;
  final String emoji;
  final Color color;
  final bool income;

  static const all = <Category>[
    Category('food', 'Food & drinks', '🍜', Color(0xFFFFE3D3)),
    Category('groceries', 'Groceries', '🥦', Color(0xFFDDF3DF)),
    Category('transport', 'Transport', '🚕', Color(0xFFFFF1C9)),
    Category('shopping', 'Shopping', '🛍️', Color(0xFFF6DDF1)),
    Category('bills', 'Bills', '💡', Color(0xFFDDE8FB)),
    Category('fun', 'Entertainment', '🎬', Color(0xFFE6DEFA)),
    Category('health', 'Health', '💊', Color(0xFFD8F1EE)),
    Category('other', 'Other', '✨', Color(0xFFECEBE8)),
    Category('salary', 'Salary', '💼', Color(0xFFD6F2E0), income: true),
    Category('gift', 'Gift', '🎁', Color(0xFFFBE0E0), income: true),
    Category('refund', 'Refund', '↩️', Color(0xFFE2ECF9), income: true),
    Category('transfer', 'Transfer', '⇄', Color(0xFFECEBE8)),
  ];

  static Category byId(String id) =>
      all.firstWhere((c) => c.id == id, orElse: () => all[7]);

  static List<Category> forType(TxnType t) => switch (t) {
        TxnType.expense => all.where((c) => !c.income && c.id != 'transfer').toList(),
        TxnType.income => all.where((c) => c.income).toList(),
        TxnType.transfer => [byId('transfer')],
      };
}

class Txn {
  Txn({
    required this.id,
    required this.type,
    required this.amount,
    required this.accountId,
    required this.categoryId,
    required this.date,
    this.toAccountId,
    this.note = '',
  });

  final String id;
  final TxnType type;
  final Paise amount; // always positive; `type` gives direction
  final String accountId;
  final String? toAccountId; // transfers only
  final String categoryId;
  final DateTime date;
  final String note;

  Txn copyWith({
    TxnType? type,
    Paise? amount,
    String? accountId,
    String? Function()? toAccountId, // a function, so it can be set to null
    String? categoryId,
    DateTime? date,
    String? note,
  }) =>
      Txn(
        id: id,
        type: type ?? this.type,
        amount: amount ?? this.amount,
        accountId: accountId ?? this.accountId,
        toAccountId: toAccountId != null ? toAccountId() : this.toAccountId,
        categoryId: categoryId ?? this.categoryId,
        date: date ?? this.date,
        note: note ?? this.note,
      );

  Category get category => Category.byId(categoryId);
  String get title => note.isNotEmpty ? note : category.name;

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'amount': amount,
        'accountId': accountId,
        'toAccountId': toAccountId,
        'categoryId': categoryId,
        'date': date.toIso8601String(),
        'note': note,
      };

  factory Txn.fromJson(Map<String, dynamic> j) => Txn(
        id: j['id'],
        type: TxnType.values.byName(j['type']),
        amount: j['amount'],
        accountId: j['accountId'],
        toAccountId: j['toAccountId'],
        categoryId: j['categoryId'],
        date: DateTime.parse(j['date']),
        note: j['note'] ?? '',
      );
}
