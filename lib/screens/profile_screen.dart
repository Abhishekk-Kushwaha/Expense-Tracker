import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/store.dart';
import '../theme/tokens.dart';
import '../widgets/chrome.dart';
import '../widgets/primitives.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = MoneyScope.of(context);
    final c = context.c;
    final hidden = store.hideAmounts;

    return Scaffold(
      backgroundColor: c.bg,
      body: CustomScrollView(
        slivers: [
          SliverSafeArea(
            bottom: false,
            sliver: SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                child: Row(
                  children: [
                    CircleIconButton(
                      icon: Icons.chevron_left_rounded,
                      size: 52,
                      onTap: () => Navigator.pop(context),
                    ),
                    Expanded(
                      child: Text('Profile', textAlign: TextAlign.center, style: T.title(c.ink, size: 18)),
                    ),
                    const SizedBox(width: 52),
                  ],
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(Gap.page, 0, Gap.page, MediaQuery.paddingOf(context).bottom + 40),
            sliver: SliverList.list(children: [
              // ---------------------------------------------------- hero
              HeroGradientCard(
                tint: 2,
                child: Column(
                  children: [
                    Row(
                      children: [
                        const Avatar(size: 96),
                        const SizedBox(width: 18),
                        Expanded(
                          child: Pressable(
                            scale: 0.98,
                            onTap: () => _editName(context),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(store.userName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: T.display(c.ink, size: 30).copyWith(letterSpacing: -1)),
                                const SizedBox(height: 4),
                                Text('Tap to edit your name', style: T.body(c.muted, size: 14)),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      decoration: BoxDecoration(
                        color: c.surface.withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(R.tile),
                      ),
                      child: IntrinsicHeight(
                        child: Row(
                          children: [
                            _MiniStat(
                              value: AmountText(store.netWorth(), style: T.number(c.ink, size: 22)),
                              label: 'Net worth',
                            ),
                            VerticalDivider(color: c.hairline, width: 1),
                            _MiniStat(
                              value: Text('${store.txns.length}', style: T.number(c.ink, size: 22)),
                              label: 'Logged',
                            ),
                            VerticalDivider(color: c.hairline, width: 1),
                            _MiniStat(
                              value: Text('${store.streak}', style: T.number(c.ink, size: 22)),
                              label: 'Day streak',
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // ---------------------------------------------------- prefs
              const _GroupTitle('Preferences'),
              _Group(children: [
                _Row(
                  icon: Icons.toll_outlined,
                  label: 'Currency',
                  trailing: const _ValueChip('INR'),
                ),
                _Row(
                  icon: Icons.calendar_today_outlined,
                  label: 'Week starts',
                  trailing: SegmentedPill<bool>(
                    dense: true,
                    background: c.surfaceMuted,
                    values: const [true, false],
                    selected: store.weekStartsMonday,
                    label: (v) => v ? 'Mon' : 'Sun',
                    onChanged: (v) => store.update((s) => s.weekStartsMonday = v),
                  ),
                ),
                _Row(
                  icon: Icons.show_chart_rounded,
                  label: 'Home chart',
                  trailing: SegmentedPill<bool>(
                    dense: true,
                    background: c.surfaceMuted,
                    values: const [false, true],
                    selected: store.homeChartMonth,
                    label: (v) => v ? 'Month' : 'Week',
                    onChanged: (v) => store.update((s) => s.homeChartMonth = v),
                  ),
                ),
                _Row(
                  icon: Icons.dark_mode_outlined,
                  label: 'Appearance',
                  trailing: _ValueChip(
                    switch (store.themeMode) {
                      ThemeMode.system => 'System',
                      ThemeMode.light => 'Light',
                      ThemeMode.dark => 'Dark',
                    },
                    onTap: () async {
                      final m = await showPickerSheet<ThemeMode>(
                        context,
                        title: 'Appearance',
                        options: ThemeMode.values,
                        selected: store.themeMode,
                        label: (m) => switch (m) {
                          ThemeMode.system => 'Match system',
                          ThemeMode.light => 'Light',
                          ThemeMode.dark => 'Dark',
                        },
                      );
                      if (m != null) store.update((s) => s.themeMode = m);
                    },
                  ),
                ),
                _Row(
                  icon: Icons.account_balance_wallet_outlined,
                  label: 'Default account',
                  trailing: _ValueChip(
                    store.accountById(store.defaultAccountId)?.name ?? 'Pick for me',
                    onTap: () async {
                      final id = await showPickerSheet<String>(
                        context,
                        title: 'Default account',
                        options: ['', ...store.accounts.map((a) => a.id)],
                        selected: store.defaultAccountId ?? '',
                        label: (id) => store.accountById(id)?.name ?? 'Pick for me',
                      );
                      if (id != null) store.update((s) => s.defaultAccountId = id.isEmpty ? null : id);
                    },
                  ),
                ),
                _Row(
                  icon: hidden ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                  label: 'Hide amounts',
                  trailing: SmoothSwitch(
                    value: hidden,
                    onChanged: (v) => store.update((s) => s.hideAmounts = v),
                  ),
                ),
                _Row(
                  icon: Icons.notifications_none_rounded,
                  label: 'Daily reminder',
                  trailing: SmoothSwitch(
                    value: store.dailyReminder,
                    onChanged: (v) => store.update((s) => s.dailyReminder = v),
                  ),
                ),
              ]),

              // ---------------------------------------------------- data
              const _GroupTitle('Your data'),
              _Group(children: [
                _Row(
                  icon: Icons.ios_share_rounded,
                  label: 'Export as CSV',
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: store.toCsv()));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('CSV copied to clipboard')),
                    );
                  },
                ),
                _Row(
                  icon: Icons.delete_outline_rounded,
                  label: 'Delete all data',
                  danger: true,
                  onTap: () async {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Delete everything?'),
                        content: const Text('All accounts and transactions on this device will be removed.'),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, true),
                            child: Text('Delete', style: TextStyle(color: c.expense)),
                          ),
                        ],
                      ),
                    );
                    if (ok == true) await store.wipe();
                  },
                ),
              ]),
              const SizedBox(height: 12),
              Text('Saved on this device in a local database. Export a CSV to back it up.',
                  style: T.label(c.faint, size: 13)),
              const SizedBox(height: 36),
              Center(
                child: Text.rich(TextSpan(children: [
                  TextSpan(text: kAppName, style: T.display(c.ink, size: 24).copyWith(letterSpacing: -1)),
                  TextSpan(text: '.', style: T.display(c.accent, size: 24)),
                ])),
              ),
              const SizedBox(height: 4),
              Center(child: Text('version 0.1', style: T.label(c.faint))),
            ]),
          ),
        ],
      ),
    );
  }

  Future<void> _editName(BuildContext context) async {
    final store = MoneyScope.read(context);
    final ctrl = TextEditingController(text: store.userName);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Your name'),
        content: TextField(controller: ctrl, autofocus: true, textCapitalization: TextCapitalization.words),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, ctrl.text), child: const Text('Save')),
        ],
      ),
    );
    ctrl.dispose();
    if (name != null && name.trim().isNotEmpty) store.update((s) => s.userName = name.trim());
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.value, required this.label});
  final Widget value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          FittedBox(fit: BoxFit.scaleDown, child: value),
          const SizedBox(height: 4),
          Text(label, style: T.label(context.c.muted, size: 14)),
        ],
      ),
    );
  }
}

class _GroupTitle extends StatelessWidget {
  const _GroupTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(6, 34, 0, 14),
        child: Text(text, style: T.title(context.c.ink, size: 22).copyWith(letterSpacing: -0.6)),
      );
}

class _Group extends StatelessWidget {
  const _Group({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) =>
      SurfaceCard(padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8), child: Column(children: children));
}

class _Row extends StatelessWidget {
  const _Row({required this.icon, required this.label, this.trailing, this.onTap, this.danger = false});
  final IconData icon;
  final String label;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final color = danger ? c.expense : c.ink;
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Icon(icon, color: danger ? c.expense : c.muted, size: 24),
          const SizedBox(width: 16),
          Expanded(child: Text(label, style: T.body(color, size: 16, weight: FontWeight.w500))),
          if (trailing != null) trailing!,
        ],
      ),
    );
    return onTap == null ? row : Pressable(scale: 0.98, onTap: onTap, child: row);
  }
}

class _ValueChip extends StatelessWidget {
  const _ValueChip(this.text, {this.onTap});
  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Pressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(color: c.surfaceMuted, borderRadius: BorderRadius.circular(R.pill)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(text, style: T.body(c.ink, size: 15, weight: FontWeight.w600)),
            if (onTap != null) ...[
              const SizedBox(width: 6),
              Icon(Icons.unfold_more_rounded, size: 16, color: c.muted),
            ],
          ],
        ),
      ),
    );
  }
}
