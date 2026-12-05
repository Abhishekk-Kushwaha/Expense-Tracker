import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/models.dart';
import '../data/store.dart';
import '../theme/tokens.dart';
import '../utils/format.dart';
import '../widgets/chrome.dart';
import '../widgets/primitives.dart';
import '../widgets/tiles.dart';

enum _Filter { all, spending, income, transfers }

class TransactionsScreen extends StatefulWidget {
  const TransactionsScreen({super.key});

  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> {
  _Filter _filter = _Filter.all;
  String? _accountId;
  String? _categoryId;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final store = MoneyScope.of(context);
    final c = context.c;
    final m = store.month;
    final bottom = MediaQuery.paddingOf(context).bottom;

    final list = store.inRange(m, DateTime(m.year, m.month + 1)).where((t) {
      final typeOk = switch (_filter) {
        _Filter.all => true,
        _Filter.spending => t.type == TxnType.expense,
        _Filter.income => t.type == TxnType.income,
        _Filter.transfers => t.type == TxnType.transfer,
      };
      final accOk = _accountId == null || t.accountId == _accountId || t.toAccountId == _accountId;
      final catOk = _categoryId == null || t.categoryId == _categoryId;
      final q = _query.toLowerCase();
      final qOk = q.isEmpty ||
          t.note.toLowerCase().contains(q) ||
          t.category.name.toLowerCase().contains(q);
      return typeOk && accOk && catOk && qOk;
    }).toList();

    // Group by day → flat list of day headers and rows.
    final rows = <Object>[];
    DateTime? day;
    for (final t in list) {
      final d = dateOnly(t.date);
      if (d != day) {
        day = d;
        rows.add(d);
      }
      rows.add(t);
    }

    final filterKey = '$_filter$_accountId$_categoryId$_query${m.month}';

    return CustomScrollView(
      slivers: [
        const SliverSafeArea(bottom: false, sliver: SliverToBoxAdapter(child: TopBar())),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: Gap.page),
          sliver: SliverToBoxAdapter(
            child: Column(
              children: [
                SegmentedPill<_Filter>(
                  expand: true,
                  values: _Filter.values,
                  selected: _filter,
                  label: (f) => switch (f) {
                    _Filter.all => 'All',
                    _Filter.spending => 'Spending',
                    _Filter.income => 'Income',
                    _Filter.transfers => 'Transfers',
                  },
                  onChanged: (f) => setState(() => _filter = f),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _DropPill(
                        label: store.accountById(_accountId)?.name ?? 'Accounts',
                        active: _accountId != null,
                        onTap: () async {
                          // '' = "all"; null = sheet dismissed (keep as is).
                          final picked = await showPickerSheet<String>(
                            context,
                            title: 'Account',
                            options: ['', ...store.accounts.map((a) => a.id)],
                            selected: _accountId ?? '',
                            label: (id) => store.accountById(id)?.name ?? 'All accounts',
                          );
                          if (picked != null && mounted) {
                            setState(() => _accountId = picked.isEmpty ? null : picked);
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _DropPill(
                        label: _categoryId == null ? 'Categories' : Category.byId(_categoryId!).name,
                        active: _categoryId != null,
                        onTap: () async {
                          final picked = await showPickerSheet<String>(
                            context,
                            title: 'Category',
                            options: ['', ...Category.all.map((c) => c.id)],
                            selected: _categoryId ?? '',
                            label: (id) => id.isEmpty ? 'All categories' : Category.byId(id).name,
                            leading: (id) => Text(id.isEmpty ? '◎' : Category.byId(id).emoji,
                                style: const TextStyle(fontSize: 20)),
                          );
                          if (picked != null && mounted) {
                            setState(() => _categoryId = picked.isEmpty ? null : picked);
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    CircleIconButton(
                      icon: Icons.calendar_month_rounded,
                      size: 54,
                      onTap: () async {
                        final now = DateTime.now();
                        final d = await showDatePicker(
                          context: context,
                          initialDate: m.month == now.month && m.year == now.year ? now : m,
                          firstDate: DateTime(2015),
                          lastDate: now,
                          initialDatePickerMode: DatePickerMode.year,
                        );
                        if (d != null) store.setMonth(d);
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _SearchField(onChanged: (q) => setState(() => _query = q)),
                const SizedBox(height: 14),
              ],
            ),
          ),
        ),
        // The list card. AnimatedSwitcher cross-fades when filters change.
        SliverPadding(
          padding: EdgeInsets.fromLTRB(Gap.page, 0, Gap.page, bottom + 200),
          sliver: SliverToBoxAdapter(
            child: AnimatedSwitcher(
              duration: Motion.med,
              switchInCurve: Motion.emphasized,
              transitionBuilder: (child, a) => FadeTransition(
                opacity: a,
                child: SlideTransition(
                  position: Tween(begin: const Offset(0, 0.02), end: Offset.zero).animate(a),
                  child: child,
                ),
              ),
              child: SurfaceCard(
                key: ValueKey(filterKey),
                padding: const EdgeInsets.fromLTRB(Gap.card, Gap.card, Gap.card, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${list.length} transaction${list.length == 1 ? '' : 's'}',
                        style: T.title(c.ink, size: 18)),
                    const SizedBox(height: 8),
                    if (rows.isEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 18, bottom: 16),
                        child: Text('No transactions in ${DateFormat('MMMM').format(m)}.',
                            style: T.body(c.faint, size: 17)),
                      )
                    else
                      for (final r in rows)
                        if (r is DateTime)
                          _DayHeader(r, list.where((t) => dateOnly(t.date) == r))
                        else
                          TxnTile(r as Txn),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _DayHeader extends StatelessWidget {
  const _DayHeader(this.day, this.txns);
  final DateTime day;
  final Iterable<Txn> txns;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final net = txns.fold<int>(0, (s, t) => switch (t.type) {
          TxnType.expense => s - t.amount,
          TxnType.income => s + t.amount,
          TxnType.transfer => s,
        });
    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 2),
      child: Row(
        children: [
          Text(dayHeader(day), style: T.label(c.muted, size: 13).w(FontWeight.w600)),
          const Spacer(),
          AmountText(net, sign: true, style: T.label(c.muted, size: 13)),
        ],
      ),
    );
  }
}

class _DropPill extends StatelessWidget {
  const _DropPill({required this.label, required this.onTap, this.active = false});
  final String label;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Pressable(
      scale: 0.97,
      onTap: onTap,
      child: AnimatedContainer(
        duration: Motion.med,
        curve: Motion.out,
        height: 54,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(
          color: active ? c.ink : c.surface,
          borderRadius: BorderRadius.circular(R.pill),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: T.body(active ? c.inkInverse : c.muted, size: 16, weight: FontWeight.w600)),
            ),
            Icon(Icons.keyboard_arrow_down_rounded, color: active ? c.inkInverse : c.muted),
          ],
        ),
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.onChanged});
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      height: 58,
      decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(R.pill)),
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          Icon(Icons.search_rounded, color: c.muted),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              onChanged: onChanged,
              onTapOutside: (_) => FocusScope.of(context).unfocus(),
              style: T.body(c.ink, size: 16),
              decoration: InputDecoration(
                isCollapsed: true,
                border: InputBorder.none,
                hintText: 'Search payees and notes',
                hintStyle: T.body(c.faint, size: 16),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
