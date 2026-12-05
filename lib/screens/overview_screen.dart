import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/store.dart';
import '../theme/tokens.dart';
import '../utils/format.dart';
import '../widgets/charts.dart';
import '../widgets/chrome.dart';
import '../widgets/primitives.dart';
import '../widgets/tiles.dart';
import 'accounts_screen.dart';
import 'shell.dart';

class OverviewScreen extends StatelessWidget {
  const OverviewScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = MoneyScope.of(context);
    final c = context.c;
    final recent = store
        .inRange(store.month, DateTime(store.month.year, store.month.month + 1))
        .take(5)
        .toList();

    return TabPage(children: [
      const _SpendHero(),
      SurfaceCard(
        padding: const EdgeInsets.fromLTRB(Gap.card, Gap.card, 0, Gap.card),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(right: Gap.card),
              child: SectionHeader(
                'Accounts',
                onTap: () => HomeShell.goTo(context, 2),
                trailing: Tooltip(
                  message: 'Balances include every transaction up to today.',
                  triggerMode: TooltipTriggerMode.tap,
                  child: Icon(Icons.info_outline_rounded, color: c.muted, size: 22),
                ),
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              height: 150,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.only(right: Gap.card),
                children: [
                  for (final a in store.accounts) ...[
                    AccountChipTile(a),
                    const SizedBox(width: 12),
                  ],
                  Pressable(
                    onTap: () => showAddAccount(context),
                    child: Container(
                      width: 120,
                      decoration: BoxDecoration(
                        border: Border.all(color: c.hairline),
                        borderRadius: BorderRadius.circular(R.tile),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(color: c.surfaceMuted, shape: BoxShape.circle),
                            child: Icon(Icons.add_rounded, color: c.ink),
                          ),
                          const SizedBox(height: 12),
                          Text('Add', style: T.body(c.muted)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      SurfaceCard(
        onTap: () {},
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionHeader('Lent & borrowed',
                trailing: Icon(Icons.chevron_right_rounded, color: c.muted)),
            const SizedBox(height: 10),
            Text('Money you lend or borrow, kept person by person.',
                style: T.body(c.faint, size: 16)),
          ],
        ),
      ),
      SurfaceCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SectionHeader('Recent', bold: true),
            const SizedBox(height: 6),
            if (recent.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text('Nothing logged yet. Tap + to add your first one.',
                    style: T.body(c.faint, size: 16)),
              )
            else
              for (final t in recent) TxnTile(t),
          ],
        ),
      ),
    ]);
  }
}

/// "Spent this week" gradient card with Week/Month toggle and bar chart.
class _SpendHero extends StatelessWidget {
  const _SpendHero();

  @override
  Widget build(BuildContext context) {
    final store = MoneyScope.of(context);
    final c = context.c;
    final month = store.homeChartMonth;
    final anchor = store.anchorDay;

    late DateTime from;
    late int days;
    late List<String> labels;
    late int highlight;
    if (month) {
      from = DateTime(store.month.year, store.month.month);
      days = daysInMonth(from);
      labels = List.generate(days, (i) => (i % 7 == 0) ? '${i + 1}' : '');
      highlight = anchor.day - 1;
    } else {
      from = startOfWeek(anchor, monday: store.weekStartsMonday);
      days = 7;
      final names = store.weekStartsMonday
          ? ['M', 'T', 'W', 'T', 'F', 'S', 'S']
          : ['S', 'M', 'T', 'W', 'T', 'F', 'S'];
      labels = names;
      highlight = anchor.difference(from).inDays;
    }
    final to = from.add(Duration(days: days));
    final range = store.inRange(from, to);
    final spent = store.sum(range, TxnType.expense);
    final income = store.sum(range, TxnType.income);

    return HeroGradientCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: AnimatedSwitcher(
                  duration: Motion.med,
                  child: Text(
                    month ? 'Spent this month' : 'Spent this week',
                    key: ValueKey(month),
                    style: T.body(c.muted, size: 17),
                  ),
                ),
              ),
              SegmentedPill<bool>(
                values: const [false, true],
                selected: month,
                label: (v) => v ? 'Month' : 'Week',
                onChanged: (v) => store.update((s) => s.homeChartMonth = v),
                background: c.surface.withValues(alpha: 0.85),
              ),
            ],
          ),
          const SizedBox(height: 18),
          HeroAmount(spent, size: 76),
          const SizedBox(height: 28),
          SpendBarChart(values: store.dailySpend(from, days), labels: labels, highlight: highlight),
          const SizedBox(height: 18),
          Divider(color: c.ink.withValues(alpha: 0.08), height: 1),
          const SizedBox(height: 18),
          IntrinsicHeight(
            child: Row(
              children: [
                _Stat('Income', income, color: c.income),
                VerticalDivider(color: c.ink.withValues(alpha: 0.08), width: 24),
                _Stat('A usual day', store.usualDay,
                    info: 'Your average daily spending over the last 90 days.'),
                VerticalDivider(color: c.ink.withValues(alpha: 0.08), width: 24),
                _Stat('Net worth', store.netWorth()),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value, {this.color, this.info});
  final String label;
  final int value;
  final Color? color;
  final String? info;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final title = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(label, maxLines: 1, style: T.body(c.muted, size: 15)),
          ),
        ),
        if (info != null) ...[
          const SizedBox(width: 4),
          Icon(Icons.info_outline_rounded, size: 15, color: c.muted),
        ],
      ],
    );
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          info == null
              ? title
              : Tooltip(message: info!, triggerMode: TooltipTriggerMode.tap, child: title),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: AmountText(value, style: T.number(color ?? c.ink, size: 22)),
          ),
        ],
      ),
    );
  }
}
