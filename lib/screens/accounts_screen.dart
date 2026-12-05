import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/store.dart';
import '../theme/tokens.dart';
import '../widgets/charts.dart';
import '../widgets/chrome.dart';
import '../widgets/primitives.dart';
import '../widgets/tiles.dart';
import 'shell.dart';

enum _Range {
  m1('1M', 30),
  m3('3M', 90),
  m6('6M', 180),
  all('All', 730);

  const _Range(this.label, this.days);
  final String label;
  final int days;
}

class AccountsScreen extends StatefulWidget {
  const AccountsScreen({super.key});

  @override
  State<AccountsScreen> createState() => _AccountsScreenState();
}

class _AccountsScreenState extends State<AccountsScreen> {
  _Range _range = _Range.m3;

  @override
  Widget build(BuildContext context) {
    final store = MoneyScope.of(context);
    final c = context.c;
    final series = store.netWorthSeries(_range.days);
    final now = store.netWorth();
    final change = series.isEmpty ? 0 : now - series.first;
    final pct = (series.isEmpty || series.first == 0) ? 0.0 : change / series.first.abs() * 100;
    final up = change >= 0;

    return TabPage(children: [
      HeroGradientCard(
        tint: 1,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text('Net worth', style: T.body(c.muted, size: 16))),
                SegmentedPill<_Range>(
                  dense: true,
                  values: _Range.values,
                  selected: _range,
                  label: (r) => r.label,
                  onChanged: (r) => setState(() => _range = r),
                  background: c.surface.withValues(alpha: 0.85),
                ),
              ],
            ),
            const SizedBox(height: 14),
            HeroAmount(now, size: 60),
            const SizedBox(height: 8),
            Row(
              children: [
                AmountText(change,
                    sign: true,
                    style: T.body(up ? c.income : c.expense, size: 15, weight: FontWeight.w600)),
                Text(' (${up ? '+' : ''}${pct.toStringAsFixed(1)}%)',
                    style: T.body(up ? c.income : c.expense, size: 15, weight: FontWeight.w600)),
                Text('  past ${_range == _Range.all ? 'two years' : _range.label.replaceAll('M', ' months').replaceAll('1 months', '1 month')}',
                    style: T.body(c.muted, size: 15)),
              ],
            ),
            const SizedBox(height: 24),
            AreaChart(values: series),
            const SizedBox(height: 22),
            _Legend(items: [
              ('Cash and bank', c.chart, store.groupTotal('Cash and bank')),
              ('Savings', c.expense, store.groupTotal('Savings')),
              ('Investments', const Color(0xFFF2A36B), store.groupTotal('Investments')),
              ('Owed', const Color(0xFF3A3A44), store.groupTotal('Owed')),
            ]),
          ],
        ),
      ),
      SurfaceCard(
        onTap: () {},
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionHeader('Lent & borrowed', bold: true,
                trailing: Icon(Icons.chevron_right_rounded, color: c.muted)),
            const SizedBox(height: 8),
            Text('Money you lend or borrow, kept person by person.', style: T.body(c.faint, size: 15)),
          ],
        ),
      ),
      _AccountGroup(
        title: 'What you own',
        accounts: store.assets,
        empty: 'No accounts yet.',
        button: 'Add an account',
        onAdd: () => showAddAccount(context),
      ),
      _AccountGroup(
        title: 'What you owe',
        accounts: store.debts,
        empty: 'Nothing owed.',
        button: 'Add a card or loan',
        onAdd: () => showAddAccount(context, debt: true),
      ),
    ]);
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.items});
  final List<(String, Color, int)> items;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    Widget cell((String, Color, int) it) {
      final zero = it.$3 == 0;
      return Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Container(
                width: 11,
                height: 11,
                decoration: BoxDecoration(color: it.$2, borderRadius: BorderRadius.circular(3)),
              ),
              const SizedBox(width: 10),
              Text(it.$1, style: T.label(c.muted, size: 14)),
            ]),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.only(left: 21),
              child: AmountText(it.$3,
                  style: T.number(zero ? c.faint : c.ink, size: 17, weight: FontWeight.w600)),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        Row(children: [cell(items[0]), cell(items[1])]),
        const SizedBox(height: 16),
        Row(children: [cell(items[2]), cell(items[3])]),
      ],
    );
  }
}

class _AccountGroup extends StatelessWidget {
  const _AccountGroup({
    required this.title,
    required this.accounts,
    required this.empty,
    required this.button,
    required this.onAdd,
  });
  final String title;
  final List<Account> accounts;
  final String empty;
  final String button;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final store = MoneyScope.of(context);
    final total = accounts.fold<int>(0, (s, a) => s + store.balanceOf(a));
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(title,
              bold: true, trailing: AmountText(total.abs(), style: T.number(c.ink, size: 16, weight: FontWeight.w600))),
          const SizedBox(height: 10),
          AnimatedSize(
            duration: Motion.med,
            curve: Motion.emphasized,
            alignment: Alignment.topCenter,
            child: Column(
              children: accounts.isEmpty
                  ? [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Text(empty, style: T.body(c.faint, size: 16)),
                        ),
                      ),
                    ]
                  : [for (final a in accounts) AccountRow(a)],
            ),
          ),
          const SizedBox(height: 14),
          SoftButton(label: button, onTap: onAdd),
        ],
      ),
    );
  }
}

/// Sheet to create an account / card / loan.
Future<void> showAddAccount(BuildContext context, {bool debt = false}) {
  return showSmoothSheet(context, builder: (_) => _AddAccountForm(debt: debt));
}

class _AddAccountForm extends StatefulWidget {
  const _AddAccountForm({required this.debt});
  final bool debt;

  @override
  State<_AddAccountForm> createState() => _AddAccountFormState();
}

class _AddAccountFormState extends State<_AddAccountForm> {
  late AccountKind _kind = widget.debt ? AccountKind.card : AccountKind.bank;
  final _name = TextEditingController();
  final _balance = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _balance.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final kinds = AccountKind.values.where((k) => k.isDebt == widget.debt).toList();

    InputDecoration deco(String hint, {String? prefix}) => InputDecoration(
          hintText: hint,
          prefixText: prefix,
          filled: true,
          fillColor: c.surfaceMuted,
          hintStyle: T.body(c.faint, size: 16),
          contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(R.tile), borderSide: BorderSide.none),
        );

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.debt ? 'Add a card or loan' : 'Add an account', style: T.title(c.ink, size: 22)),
          const SizedBox(height: 18),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final k in kinds)
                Pressable(
                  onTap: () => setState(() => _kind = k),
                  child: AnimatedContainer(
                    duration: Motion.med,
                    curve: Motion.out,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: k == _kind ? c.ink : c.surfaceMuted,
                      borderRadius: BorderRadius.circular(R.pill),
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(k.icon, size: 18, color: k == _kind ? c.inkInverse : c.ink),
                      const SizedBox(width: 8),
                      Text(k.label,
                          style: T.body(k == _kind ? c.inkInverse : c.ink, size: 15, weight: FontWeight.w600)),
                    ]),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(controller: _name, style: T.body(c.ink, size: 16), decoration: deco('Name (e.g. HDFC, Wallet)')),
          const SizedBox(height: 10),
          TextField(
            controller: _balance,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: T.body(c.ink, size: 16),
            decoration: deco(widget.debt ? 'Amount owed' : 'Current balance', prefix: '₹ '),
          ),
          const SizedBox(height: 20),
          PrimaryButton(
            label: 'Save',
            onTap: () async {
              final rupees = double.tryParse(_balance.text.replaceAll(',', '')) ?? 0;
              final messenger = ScaffoldMessenger.of(context);
              final navigator = Navigator.of(context);
              try {
                await MoneyScope.read(context).addAccount(_name.text, _kind, (rupees * 100).round());
                navigator.pop();
              } catch (_) {
                messenger.showSnackBar(const SnackBar(content: Text("Couldn't save. Please try again.")));
              }
            },
          ),
        ],
      ),
    );
  }
}
