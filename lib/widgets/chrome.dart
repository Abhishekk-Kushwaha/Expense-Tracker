import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/store.dart';
import '../screens/profile_screen.dart';
import '../theme/tokens.dart';
import 'primitives.dart';

/// Logo · month switcher · avatar. Shared by the three tabs.
class TopBar extends StatelessWidget {
  const TopBar({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Gap.page, 8, Gap.page, 20),
      child: Row(
        children: [
          Text.rich(
            TextSpan(children: [
              TextSpan(text: kAppName, style: T.display(c.ink, size: 30).copyWith(letterSpacing: -1.2)),
              TextSpan(text: '.', style: T.display(c.accent, size: 30)),
            ]),
          ),
          const Spacer(),
          const MonthSwitcher(),
          const SizedBox(width: 10),
          Pressable(
            onTap: () => Navigator.of(context).push(
              CupertinoPageRoute(builder: (_) => const ProfileScreen()),
            ),
            child: const Avatar(size: 52),
          ),
        ],
      ),
    );
  }
}

/// Initials avatar on a sunset gradient. Shared Hero → flies into Profile.
class Avatar extends StatelessWidget {
  const Avatar({super.key, this.size = 52});
  final double size;

  @override
  Widget build(BuildContext context) {
    final store = MoneyScope.of(context);
    final c = context.c;
    final initials = store.userName.trim().isEmpty
        ? '?'
        : store.userName.trim().split(RegExp(r'\s+')).take(2).map((w) => w[0].toUpperCase()).join();
    return Hero(
      tag: 'avatar',
      child: Container(
        width: size,
        height: size,
        padding: EdgeInsets.all(size * 0.06),
        decoration: BoxDecoration(color: c.surface, shape: BoxShape.circle, boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 12, offset: const Offset(0, 4)),
        ]),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFF7A55B), Color(0xFFC1440E), Color(0xFF3A1A10)],
            ),
          ),
          child: Center(
            child: Text(initials,
                style: T.title(Colors.white, size: size * 0.32).w(FontWeight.w700)),
          ),
        ),
      ),
    );
  }
}

/// ‹ Dec › — the label slides in the direction you navigate.
class MonthSwitcher extends StatefulWidget {
  const MonthSwitcher({super.key});

  @override
  State<MonthSwitcher> createState() => _MonthSwitcherState();
}

class _MonthSwitcherState extends State<MonthSwitcher> {
  int _dir = 1;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final store = MoneyScope.of(context);
    final m = store.month;
    final now = DateTime.now();
    final isCurrent = m.year == now.year && m.month == now.month;
    final label = m.year == now.year ? DateFormat('MMM').format(m) : DateFormat("MMM ''yy").format(m);

    Widget arrow(IconData icon, int delta, bool enabled) => Pressable(
          onTap: enabled
              ? () {
                  setState(() => _dir = delta);
                  store.shiftMonth(delta);
                }
              : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
            child: AnimatedOpacity(
              duration: Motion.fast,
              opacity: enabled ? 1 : 0.25,
              child: Icon(icon, size: 20, color: c.ink),
            ),
          ),
        );

    return Container(
      height: 52,
      decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(R.pill)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          arrow(Icons.chevron_left_rounded, -1, true),
          SizedBox(
            width: 52,
            child: ClipRect(
              child: AnimatedSwitcher(
                duration: Motion.med,
                switchInCurve: Motion.emphasized,
                switchOutCurve: Curves.easeIn,
                transitionBuilder: (child, anim) {
                  final incoming = child.key == ValueKey(label);
                  final dx = (incoming ? 0.6 : -0.6) * _dir;
                  return FadeTransition(
                    opacity: anim,
                    child: SlideTransition(
                      position: Tween(begin: Offset(dx, 0), end: Offset.zero).animate(anim),
                      child: child,
                    ),
                  );
                },
                child: Text(label,
                    key: ValueKey(label),
                    textAlign: TextAlign.center,
                    style: T.title(c.ink, size: 17)),
              ),
            ),
          ),
          arrow(Icons.chevron_right_rounded, 1, !isCurrent),
        ],
      ),
    );
  }
}

/// Floating capsule nav with a sliding highlight, plus the round + button.
class FloatingNav extends StatelessWidget {
  const FloatingNav({super.key, required this.index, required this.onChanged, required this.onAdd});
  final int index;
  final ValueChanged<int> onChanged;
  final VoidCallback onAdd;

  static const _items = [
    (Icons.pie_chart_outline_rounded, Icons.pie_chart_rounded, 'Overview'),
    (Icons.format_list_bulleted_rounded, Icons.view_list_rounded, 'Transactions'),
    (Icons.credit_card_outlined, Icons.credit_card_rounded, 'Accounts'),
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final shadow = [
      BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 30, offset: const Offset(0, 10)),
    ];
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 76,
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(R.pill),
              boxShadow: shadow,
            ),
            child: Stack(
              children: [
                Positioned.fill(
                  child: AnimatedAlign(
                    duration: Motion.med,
                    curve: Motion.emphasized,
                    alignment: Alignment(-1 + index.toDouble(), 0),
                    child: FractionallySizedBox(
                      widthFactor: 1 / 3,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: c.surfaceMuted,
                          borderRadius: BorderRadius.circular(R.pill),
                        ),
                      ),
                    ),
                  ),
                ),
                Row(
                  children: [
                    for (var i = 0; i < _items.length; i++)
                      Expanded(
                        child: Pressable(
                          scale: 0.92,
                          onTap: () => onChanged(i),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              AnimatedSwitcher(
                                duration: Motion.fast,
                                child: Icon(
                                  i == index ? _items[i].$2 : _items[i].$1,
                                  key: ValueKey(i == index),
                                  size: 26,
                                  color: c.ink,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(_items[i].$3,
                                  style: T.label(c.ink, size: 12).w(i == index ? FontWeight.w700 : FontWeight.w500)),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 14),
        Pressable(
          scale: 0.9,
          onTap: onAdd,
          child: Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(color: c.ink, shape: BoxShape.circle, boxShadow: shadow),
            child: Icon(Icons.add_rounded, color: c.inkInverse, size: 34),
          ),
        ),
      ],
    );
  }
}

/// Card header row: "Accounts ›" with an optional trailing widget.
class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.onTap, this.trailing, this.bold = false});
  final String title;
  final VoidCallback? onTap;
  final Widget? trailing;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Row(
      children: [
        Pressable(
          onTap: onTap,
          child: Row(children: [
            Text(title,
                style: bold ? T.title(c.ink, size: 18) : T.body(c.muted, size: 18, weight: FontWeight.w500)),
            if (onTap != null) ...[
              const SizedBox(width: 6),
              Icon(Icons.chevron_right_rounded, size: 20, color: c.muted),
            ],
          ]),
        ),
        const Spacer(),
        if (trailing != null) trailing!,
      ],
    );
  }
}
