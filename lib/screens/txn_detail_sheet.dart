import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/models.dart';
import '../data/store.dart';
import '../theme/tokens.dart';
import '../utils/format.dart';
import '../widgets/primitives.dart';
import 'add_transaction_sheet.dart';

/// Opens the detail sheet for one transaction.
Future<void> showTxnDetails(BuildContext context, Txn t) {
  return showSmoothSheet(context, builder: (_) => _TxnDetails(id: t.id));
}

class _TxnDetails extends StatelessWidget {
  const _TxnDetails({required this.id});
  final String id;

  @override
  Widget build(BuildContext context) {
    final store = MoneyScope.of(context);
    final c = context.c;
    // Always read the live copy, so edits made from this sheet show instantly.
    final t = store.txnById(id);
    if (t == null) return const SizedBox(height: 120); // deleted while open

    final cat = t.category;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final isTransfer = t.type == TxnType.transfer;
    final from = store.accountById(t.accountId);
    final to = store.accountById(t.toAccountId);

    final signed = switch (t.type) {
      TxnType.expense => -t.amount,
      TxnType.income => t.amount,
      TxnType.transfer => t.amount,
    };
    final verb = switch (t.type) {
      TxnType.expense => 'Spent',
      TxnType.income => 'Received',
      TxnType.transfer => 'Moved',
    };

    // Tinted gradient from the category color (pastel in light, deep in dark).
    final tint = isTransfer ? const Color(0xFFDDE3F0) : cat.color;
    final base = dark ? Color.lerp(tint, Colors.black, 0.72)! : tint;
    final colors = [
      base,
      Color.lerp(base, dark ? c.surface : Colors.white, 0.35)!,
      Color.lerp(base, dark ? c.surface : Colors.white, 0.15)!,
      dark ? base : Color.lerp(base, const Color(0xFFF3F7C8), 0.45)!,
    ];
    final accent = HSLColor.fromColor(tint).withLightness(dark ? 0.7 : 0.32).withSaturation(0.55).toColor();

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Title + close
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 16),
            child: Row(
              children: [
                Expanded(
                  child: Text(t.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: T.title(c.ink, size: 22).copyWith(letterSpacing: -0.5)),
                ),
                Pressable(
                  onTap: () => Navigator.pop(context),
                  child: Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(color: c.surfaceMuted, shape: BoxShape.circle),
                    child: Icon(Icons.close_rounded, color: c.ink, size: 22),
                  ),
                ),
              ],
            ),
          ),

          // Hero card
          HeroGradientCard(
            colors: colors,
            padding: const EdgeInsets.fromLTRB(20, 26, 20, 24),
            child: Column(
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: (dark ? Colors.black : Colors.white).withValues(alpha: 0.65),
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: isTransfer
                      ? Icon(Icons.swap_horiz_rounded, color: accent, size: 32)
                      : Text(cat.emoji, style: const TextStyle(fontSize: 32)),
                ),
                const SizedBox(height: 22),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: AmountText(
                    signed,
                    sign: t.type == TxnType.income,
                    style: T.display(t.type == TxnType.income ? c.income : c.ink, size: 52),
                  ),
                ),
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                  decoration: BoxDecoration(
                    color: (dark ? Colors.black : Colors.white).withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(R.pill),
                  ),
                  child: Text('$verb ${_when(t.date)}',
                      style: T.body(c.ink.withValues(alpha: 0.8), size: 15)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Detail rows
          Container(
            decoration: BoxDecoration(
              color: dark ? c.surfaceMuted : const Color(0xFFF3F3F2),
              borderRadius: BorderRadius.circular(R.tile + 4),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: _divided(c, [
                if (isTransfer) ...[
                  _Row(
                    label: 'From',
                    value: from?.name ?? '—',
                    leading: from == null ? null : _Dot(from.color),
                    onTap: () => _pickAccount(context, t, toSide: false),
                  ),
                  _Row(
                    label: 'To',
                    value: to?.name ?? '—',
                    leading: to == null ? null : _Dot(to.color),
                    onTap: () => _pickAccount(context, t, toSide: true),
                  ),
                ] else ...[
                  _Row(
                    label: 'Category',
                    value: cat.name,
                    leading: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: dark ? c.surface : cat.color,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: Text(cat.emoji, style: const TextStyle(fontSize: 16)),
                    ),
                    onTap: () => _pickCategory(context, t),
                  ),
                  _Row(
                    label: t.type == TxnType.income ? 'Received in' : 'Paid from',
                    value: from?.name ?? '—',
                    leading: from == null ? null : _Dot(from.color),
                    onTap: () => _pickAccount(context, t, toSide: false),
                  ),
                ],
                _Row(
                  label: 'Date',
                  value: _dayLabel(t.date),
                  plain: true,
                  onTap: () => _pickDate(context, t),
                ),
                _Row(
                  label: 'Time',
                  value: _time(t.date),
                  plain: true,
                  onTap: () => _pickTime(context, t),
                ),
                _Row(
                  label: 'Note',
                  value: t.note.isEmpty ? 'None' : t.note,
                  plain: true,
                  faint: t.note.isEmpty,
                  onTap: () => _editNote(context, t),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 16),

          // Actions
          Row(
            children: [
              Expanded(
                child: Pressable(
                  scale: 0.97,
                  onTap: () => _delete(context, t),
                  child: Container(
                    height: 58,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: c.surfaceMuted,
                      borderRadius: BorderRadius.circular(R.pill),
                    ),
                    child: Text('Delete', style: T.body(c.expense, size: 17, weight: FontWeight.w600)),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: PrimaryButton(
                  label: 'Edit',
                  onTap: () => showAddTransaction(context, editing: t),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- helpers
  static String _time(DateTime d) => DateFormat('h:mm a').format(d).toLowerCase();

  static String _dayLabel(DateTime d) {
    final h = dayHeader(d);
    return h == 'Today' || h == 'Yesterday' ? h : DateFormat('d MMM yyyy').format(d);
  }

  /// "today at 2:35 pm" / "yesterday at …" / "on 4 Dec at …"
  static String _when(DateTime d) {
    final h = dayHeader(d);
    final day = switch (h) {
      'Today' => 'today',
      'Yesterday' => 'yesterday',
      _ => 'on ${DateFormat(d.year == DateTime.now().year ? 'd MMM' : 'd MMM yyyy').format(d)}',
    };
    return '$day at ${_time(d)}';
  }

  static List<Widget> _divided(AppColors c, List<Widget> rows) => [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) Divider(height: 1, thickness: 1, color: c.hairline),
          rows[i],
        ],
      ];

  /// Save a change; on failure tell the user (the store already rolled back).
  static Future<void> _apply(BuildContext context, Txn updated) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await MoneyScope.read(context).updateTxn(updated);
    } catch (_) {
      messenger.showSnackBar(const SnackBar(content: Text("Couldn't save. Please try again.")));
    }
  }

  Future<void> _pickCategory(BuildContext context, Txn t) async {
    final id = await showPickerSheet<String>(
      context,
      title: 'Category',
      options: Category.forType(t.type).map((c) => c.id).toList(),
      selected: t.categoryId,
      label: (id) => Category.byId(id).name,
      leading: (id) => Text(Category.byId(id).emoji, style: const TextStyle(fontSize: 20)),
    );
    if (id != null && id != t.categoryId && context.mounted) {
      await _apply(context, t.copyWith(categoryId: id));
    }
  }

  Future<void> _pickAccount(BuildContext context, Txn t, {required bool toSide}) async {
    final store = MoneyScope.read(context);
    final id = await showPickerSheet<String>(
      context,
      title: toSide ? 'To account' : (t.type == TxnType.income ? 'Received in' : 'Paid from'),
      options: store.accounts.map((a) => a.id).toList(),
      selected: toSide ? t.toAccountId : t.accountId,
      label: (id) => store.accountById(id)!.name,
      leading: (id) => _Dot(store.accountById(id)!.color),
    );
    if (id == null || !context.mounted) return;
    final other = toSide ? t.accountId : t.toAccountId;
    if (t.type == TxnType.transfer && id == other) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('From and To must be different accounts.')));
      return;
    }
    await _apply(context, toSide ? t.copyWith(toAccountId: () => id) : t.copyWith(accountId: id));
  }

  Future<void> _pickDate(BuildContext context, Txn t) async {
    final d = await showDatePicker(
      context: context,
      initialDate: t.date,
      firstDate: DateTime(2015),
      lastDate: DateTime.now(),
    );
    if (d != null && context.mounted) {
      await _apply(context,
          t.copyWith(date: DateTime(d.year, d.month, d.day, t.date.hour, t.date.minute)));
    }
  }

  Future<void> _pickTime(BuildContext context, Txn t) async {
    final tm = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(t.date));
    if (tm != null && context.mounted) {
      await _apply(context,
          t.copyWith(date: DateTime(t.date.year, t.date.month, t.date.day, tm.hour, tm.minute)));
    }
  }

  Future<void> _editNote(BuildContext context, Txn t) async {
    final ctrl = TextEditingController(text: t.note);
    final note = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Note'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(hintText: 'e.g. Biryani with friends'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, ctrl.text), child: const Text('Save')),
        ],
      ),
    );
    ctrl.dispose();
    if (note != null && note.trim() != t.note && context.mounted) {
      await _apply(context, t.copyWith(note: note.trim()));
    }
  }

  Future<void> _delete(BuildContext context, Txn t) async {
    final store = MoneyScope.read(context);
    final messenger = ScaffoldMessenger.of(context);
    final accent = context.c.accent;
    Navigator.pop(context);
    try {
      await store.deleteTxn(t);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: const Text('Transaction deleted'),
          action: SnackBarAction(label: 'Undo', textColor: accent, onPressed: () => store.undoDelete()),
        ));
    } catch (_) {
      messenger.showSnackBar(const SnackBar(content: Text("Couldn't delete. Please try again.")));
    }
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.label,
    required this.value,
    this.leading,
    this.onTap,
    this.plain = false,
    this.faint = false,
  });
  final String label;
  final String value;
  final Widget? leading;
  final VoidCallback? onTap;
  final bool plain; // date/time/note: muted value, no chevron (like the design)
  final bool faint;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Pressable(
      scale: 0.985,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 19),
        child: Row(
          children: [
            Text(label, style: T.body(c.ink, size: 17, weight: FontWeight.w500)),
            const SizedBox(width: 16),
            Expanded(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (leading != null) ...[leading!, const SizedBox(width: 12)],
                  Flexible(
                    child: Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.right,
                      style: T.body(faint ? c.faint : (plain ? c.muted : c.ink), size: 17),
                    ),
                  ),
                  if (!plain) ...[
                    const SizedBox(width: 8),
                    Icon(Icons.chevron_right_rounded, size: 22, color: c.muted),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot(this.color);
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        width: 14,
        height: 14,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      );
}
