import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/store.dart';
import '../theme/tokens.dart';
import '../screens/txn_detail_sheet.dart';
import 'primitives.dart';

/// One transaction row. Swipe left to delete (with undo).
class TxnTile extends StatelessWidget {
  const TxnTile(this.t, {super.key});
  final Txn t;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final store = MoneyScope.of(context);
    final acc = store.accountById(t.accountId);
    final to = store.accountById(t.toAccountId);
    final cat = t.category;
    final (sign, color) = switch (t.type) {
      TxnType.expense => (-1, c.ink),
      TxnType.income => (1, c.income),
      TxnType.transfer => (0, c.muted),
    };
    final subtitle = t.type == TxnType.transfer
        ? '${acc?.name ?? '—'} → ${to?.name ?? '—'}'
        : '${cat.name} · ${acc?.name ?? '—'}';

    return Dismissible(
      key: ValueKey(t.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(
          color: c.expense.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(R.tile),
        ),
        child: Icon(Icons.delete_outline_rounded, color: c.expense),
      ),
      onDismissed: (_) {
        final s = MoneyScope.read(context);
        final messenger = ScaffoldMessenger.of(context);
        void failed(Object _) => messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(const SnackBar(
              content: Text("Couldn't update. Please try again.")));
        s.deleteTxn(t).catchError(failed);
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(
            content: const Text('Transaction deleted'),
            action: SnackBarAction(
              label: 'Undo',
              textColor: c.accent,
              onPressed: () => s.undoDelete().catchError(failed),
            ),
          ));
      },
      child: Pressable(
        scale: 0.98,
        onTap: () => showTxnDetails(context, t),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: Theme.of(context).brightness == Brightness.dark
                      ? c.surfaceMuted
                      : cat.color,
                  borderRadius: BorderRadius.circular(16),
                ),
                alignment: Alignment.center,
                child: Text(cat.emoji, style: const TextStyle(fontSize: 21)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(t.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style:
                            T.body(c.ink, size: 16, weight: FontWeight.w600)),
                    const SizedBox(height: 2),
                    Text(subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: T.label(c.muted, size: 13)),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              AmountText(sign == 0 ? t.amount : sign * t.amount,
                  sign: sign > 0,
                  style: T.number(color, size: 17, weight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Square account tile used in the Overview's horizontal list.
class AccountChipTile extends StatelessWidget {
  const AccountChipTile(this.a, {super.key});
  final Account a;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final store = MoneyScope.of(context);
    return Container(
      width: 150,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        border: Border.all(color: c.hairline),
        borderRadius: BorderRadius.circular(R.tile),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AccountDot(a.color),
          const Spacer(),
          Text(a.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: T.body(c.muted, size: 15)),
          const SizedBox(height: 4),
          AmountText(store.balanceOf(a), style: T.number(c.ink, size: 20)),
        ],
      ),
    );
  }
}

/// The soft halo dot that marks an account.
class AccountDot extends StatelessWidget {
  const AccountDot(this.color, {super.key, this.size = 40});
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
          color: color.withValues(alpha: 0.18), shape: BoxShape.circle),
      alignment: Alignment.center,
      child: Container(
        width: size * 0.4,
        height: size * 0.4,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
    );
  }
}

/// Row inside "What you own / owe".
class AccountRow extends StatelessWidget {
  const AccountRow(this.a, {super.key});
  final Account a;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final store = MoneyScope.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(color: a.color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(a.name,
                    style: T.body(c.ink, size: 16, weight: FontWeight.w600)),
                Text(a.kind.group, style: T.label(c.muted, size: 13)),
              ],
            ),
          ),
          AmountText(store.balanceOf(a), style: T.number(c.ink, size: 17)),
        ],
      ),
    );
  }
}
