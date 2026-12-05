import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../data/models.dart';
import '../data/store.dart';
import '../theme/tokens.dart';
import '../utils/format.dart';
import '../widgets/primitives.dart';

/// Opens the add sheet. Pass [editing] to edit an existing transaction
/// (same screen, pre-filled, saves over it).
Future<void> showAddTransaction(BuildContext context, {Txn? editing}) {
  return showSmoothSheet(context, builder: (_) => _AddTxnForm(editing: editing));
}

class _AddTxnForm extends StatefulWidget {
  const _AddTxnForm({this.editing});
  final Txn? editing;

  @override
  State<_AddTxnForm> createState() => _AddTxnFormState();
}

class _AddTxnFormState extends State<_AddTxnForm> {
  TxnType _type = TxnType.expense;
  String _amount = ''; // what the user typed, e.g. "249.5"
  String _categoryId = 'food';
  String? _accountId;
  String? _toAccountId;
  DateTime _date = DateTime.now();
  final _note = TextEditingController();
  int _shake = 0;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.editing;
    if (e != null) {
      _type = e.type;
      _amount = _typedFromPaise(e.amount);
      _categoryId = e.type == TxnType.transfer ? 'food' : e.categoryId;
      _accountId = e.accountId;
      _toAccountId = e.toAccountId;
      _date = e.date;
      _note.text = e.note;
    }
  }

  /// 24950 → "249.5", 1000 → "10" (what the keypad would have typed).
  static String _typedFromPaise(int p) {
    final whole = p ~/ 100, frac = p % 100;
    if (frac == 0) return '$whole';
    final f = frac.toString().padLeft(2, '0');
    return '$whole.${f.endsWith('0') ? f[0] : f}';
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final store = MoneyScope.read(context);
    if (_accountId == null && store.accounts.isNotEmpty) {
      _accountId = store.defaultAccountId ?? store.accounts.first.id;
      if (store.accountById(_accountId) == null) _accountId = store.accounts.first.id;
      _toAccountId = store.accounts.length > 1 ? store.accounts[1].id : null;
    }
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  int get _paise => ((double.tryParse(_amount) ?? 0) * 100).round();

  void _key(String k) {
    setState(() {
      if (k == '⌫') {
        if (_amount.isNotEmpty) _amount = _amount.substring(0, _amount.length - 1);
        return;
      }
      if (k == '.' && _amount.contains('.')) return _bump();
      final dot = _amount.indexOf('.');
      if (dot >= 0 && _amount.length - dot > 2) return _bump(); // max 2 decimals
      if (dot < 0 && k != '.' && _amount.replaceAll('.', '').length >= 9) return _bump();
      if (_amount == '0' && k != '.') _amount = '';
      _amount += (k == '.' && _amount.isEmpty) ? '0.' : k;
    });
  }

  void _bump() {
    HapticFeedback.heavyImpact();
    _shake++;
  }

  /// Saves to the database and closes the sheet only once the write is
  /// committed. If it fails, the sheet stays open with everything still typed.
  Future<void> _save() async {
    final store = MoneyScope.read(context);
    if (_accountId == null || _saving) return;
    if (_type == TxnType.transfer && (_toAccountId == null || _toAccountId == _accountId)) {
      _bump();
      setState(() {});
      return;
    }
    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      final categoryId = _type == TxnType.transfer ? 'transfer' : _categoryId;
      final toId = _type == TxnType.transfer ? _toAccountId : null;
      final e = widget.editing;
      if (e != null) {
        await store.updateTxn(e.copyWith(
          type: _type,
          amount: _paise,
          accountId: _accountId,
          toAccountId: () => toId,
          categoryId: categoryId,
          date: _date,
          note: _note.text,
        ));
      } else {
        await store.addTxn(
          type: _type,
          amount: _paise,
          accountId: _accountId!,
          toAccountId: toId,
          categoryId: categoryId,
          date: _date,
          note: _note.text,
        );
      }
      HapticFeedback.mediumImpact();
      navigator.pop();
    } catch (e) {
      if (mounted) setState(() => _saving = false);
      messenger.showSnackBar(const SnackBar(content: Text("Couldn't save. Please try again.")));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final store = MoneyScope.of(context);
    final cats = Category.forType(_type);
    final hasAccounts = store.accounts.isNotEmpty;

    final display = _amount.isEmpty ? '0' : _formatTyped(_amount);
    final amountColor = switch (_type) {
      TxnType.income => c.income,
      _ => c.ink,
    };

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
      child: Column(
        children: [
          SegmentedPill<TxnType>(
            expand: true,
            background: c.surfaceMuted,
            values: TxnType.values,
            selected: _type,
            label: (t) => switch (t) {
              TxnType.expense => 'Expense',
              TxnType.income => 'Income',
              TxnType.transfer => 'Transfer',
            },
            onChanged: (t) => setState(() {
              _type = t;
              final list = Category.forType(t);
              if (!list.any((x) => x.id == _categoryId)) _categoryId = list.first.id;
            }),
          ),
          const SizedBox(height: 26),

          // Amount: shakes when input is rejected, digits pop in.
          TweenAnimationBuilder<double>(
            key: ValueKey(_shake),
            tween: Tween(begin: 1, end: 0),
            duration: const Duration(milliseconds: 420),
            builder: (_, v, child) => Transform.translate(
              offset: Offset(v * 10 * (((v * 20).floor().isEven) ? 1 : -1), 0),
              child: child,
            ),
            child: SizedBox(
              height: 80,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 8, right: 4),
                    child: Text('₹', style: T.number(c.muted, size: 30, weight: FontWeight.w500)),
                  ),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 140),
                        transitionBuilder: (child, a) => ScaleTransition(
                          scale: Tween(begin: 0.92, end: 1.0).animate(a),
                          child: FadeTransition(opacity: a, child: child),
                        ),
                        child: Text(
                          display,
                          key: ValueKey(display),
                          style: T.display(_amount.isEmpty ? c.faint : amountColor, size: 72),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            width: 260,
            child: TextField(
              controller: _note,
              textAlign: TextAlign.center,
              style: T.body(c.ink, size: 16),
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                border: InputBorder.none,
                hintText: 'Add a note',
                hintStyle: T.body(c.faint, size: 16),
              ),
            ),
          ),
          const SizedBox(height: 8),

          // Categories (hidden for transfers).
          AnimatedSize(
            duration: Motion.med,
            curve: Motion.emphasized,
            child: _type == TxnType.transfer
                ? const SizedBox(width: double.infinity)
                : SizedBox(
                    height: 44,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: cats.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (_, i) {
                        final cat = cats[i];
                        final sel = cat.id == _categoryId;
                        return Pressable(
                          onTap: () => setState(() => _categoryId = cat.id),
                          child: AnimatedContainer(
                            duration: Motion.med,
                            curve: Motion.out,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            decoration: BoxDecoration(
                              color: sel ? c.ink : c.surfaceMuted,
                              borderRadius: BorderRadius.circular(R.pill),
                            ),
                            alignment: Alignment.center,
                            child: Text('${cat.emoji}  ${cat.name}',
                                style: T.body(sel ? c.inkInverse : c.ink, size: 14, weight: FontWeight.w600)),
                          ),
                        );
                      },
                    ),
                  ),
          ),
          const SizedBox(height: 10),

          // Account(s) + date.
          Row(
            children: [
              Expanded(
                child: _MetaChip(
                  icon: Icons.account_balance_wallet_outlined,
                  label: store.accountById(_accountId)?.name ?? 'No account',
                  onTap: !hasAccounts
                      ? null
                      : () async {
                          final id = await _pickAccount(context, 'From account', _accountId);
                          if (id != null) setState(() => _accountId = id);
                        },
                ),
              ),
              if (_type == TxnType.transfer) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: _MetaChip(
                    icon: Icons.arrow_forward_rounded,
                    label: store.accountById(_toAccountId)?.name ?? 'To…',
                    onTap: !hasAccounts
                        ? null
                        : () async {
                            final id = await _pickAccount(context, 'To account', _toAccountId);
                            if (id != null) setState(() => _toAccountId = id);
                          },
                  ),
                ),
              ],
              const SizedBox(width: 8),
              Expanded(
                child: _MetaChip(
                  icon: Icons.event_outlined,
                  label: dateOnly(_date) == dateOnly(DateTime.now())
                      ? 'Today'
                      : DateFormat('d MMM').format(_date),
                  onTap: () async {
                    final now = DateTime.now();
                    final d = await showDatePicker(
                      context: context,
                      initialDate: _date,
                      firstDate: DateTime(2015),
                      lastDate: now,
                    );
                    if (d != null) {
                      setState(() => _date = DateTime(d.year, d.month, d.day, now.hour, now.minute));
                    }
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          _Keypad(onKey: _key),
          const SizedBox(height: 14),
          PrimaryButton(
            label: !hasAccounts
                ? 'Add an account first'
                : _saving
                    ? 'Saving…'
                    : widget.editing != null
                        ? 'Save changes'
                        : switch (_type) {
                    TxnType.expense => 'Add expense',
                    TxnType.income => 'Add income',
                    TxnType.transfer => 'Move money',
                  },
            onTap: (_paise > 0 && hasAccounts && !_saving) ? _save : null,
          ),
        ],
      ),
    );
  }

  Future<String?> _pickAccount(BuildContext context, String title, String? selected) {
    final store = MoneyScope.read(context);
    return showPickerSheet<String>(
      context,
      title: title,
      options: store.accounts.map((a) => a.id).toList(),
      selected: selected,
      label: (id) => store.accountById(id)!.name,
    );
  }

  /// "123456.5" → "1,23,456.5" while typing (keeps the trailing dot/zeros).
  String _formatTyped(String s) {
    final parts = s.split('.');
    final whole = int.tryParse(parts[0]) ?? 0;
    final grouped = NumberFormat.decimalPattern('en_IN').format(whole);
    return parts.length > 1 ? '$grouped.${parts[1]}' : grouped;
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({required this.icon, required this.label, this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Pressable(
      onTap: onTap,
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          border: Border.all(color: c.hairline),
          borderRadius: BorderRadius.circular(R.pill),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 17, color: c.muted),
            const SizedBox(width: 6),
            Flexible(
              child: Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: T.body(c.ink, size: 14, weight: FontWeight.w600)),
            ),
          ],
        ),
      ),
    );
  }
}

class _Keypad extends StatelessWidget {
  const _Keypad({required this.onKey});
  final ValueChanged<String> onKey;

  static const _keys = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '.', '0', '⌫'];

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: 2.1,
      children: [
        for (final k in _keys)
          Pressable(
            scale: 0.9,
            onTap: () => onKey(k),
            onLongPress: k == '⌫' ? () => onKey('⌫') : null,
            child: Container(
              decoration: BoxDecoration(
                color: c.surfaceMuted.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(R.tile),
              ),
              alignment: Alignment.center,
              child: k == '⌫'
                  ? Icon(Icons.backspace_outlined, color: c.ink, size: 22)
                  : Text(k, style: T.number(c.ink, size: 26, weight: FontWeight.w600)),
            ),
          ),
      ],
    );
  }
}
