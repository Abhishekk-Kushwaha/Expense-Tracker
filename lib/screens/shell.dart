import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../theme/tokens.dart';
import '../widgets/chrome.dart';
import '../widgets/primitives.dart';
import 'accounts_screen.dart';
import 'add_transaction_sheet.dart';
import 'overview_screen.dart';
import 'transactions_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  /// Switch tabs from anywhere below the shell, e.g. `HomeShell.goTo(context, 2)`.
  static void goTo(BuildContext context, int tab) =>
      context.findAncestorStateOfType<_HomeShellState>()?._select(tab);

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;
  bool _chromeVisible = true;

  static const _pages = [OverviewScreen(), TransactionsScreen(), AccountsScreen()];

  void _select(int i) => setState(() {
        _tab = i;
        _chromeVisible = true;
      });

  bool _onScroll(UserScrollNotification n) {
    // Hide the "Scan & pay" pill while scrolling down, bring it back on up.
    if (n.direction == ScrollDirection.reverse && _chromeVisible) {
      setState(() => _chromeVisible = false);
    } else if (n.direction == ScrollDirection.forward && !_chromeVisible) {
      setState(() => _chromeVisible = true);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      backgroundColor: c.bg,
      body: NotificationListener<UserScrollNotification>(
        onNotification: _onScroll,
        child: Stack(
          children: [
            // All tabs stay alive (scroll position is kept). The active one
            // fades + lifts in; the others are frozen with TickerMode.
            for (var i = 0; i < _pages.length; i++)
              _TabLayer(active: i == _tab, child: _pages[i]),

            // Soft fade at the bottom so content dissolves under the nav.
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 140 + bottomInset,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [c.bg.withValues(alpha: 0), c.bg.withValues(alpha: 0.95)],
                    ),
                  ),
                ),
              ),
            ),

            // Scan & pay pill.
            Positioned(
              left: 0,
              right: 0,
              bottom: bottomInset + 104,
              child: Center(
                child: AnimatedSlide(
                  duration: Motion.med,
                  curve: Motion.emphasized,
                  offset: _chromeVisible ? Offset.zero : const Offset(0, 0.8),
                  child: AnimatedOpacity(
                    duration: Motion.fast,
                    opacity: _chromeVisible ? 1 : 0,
                    child: IgnorePointer(
                      ignoring: !_chromeVisible,
                      child: const _ScanPill(),
                    ),
                  ),
                ),
              ),
            ),

            Positioned(
              left: Gap.page,
              right: Gap.page,
              bottom: bottomInset + 14,
              child: FloatingNav(
                index: _tab,
                onChanged: _select,
                onAdd: () => showAddTransaction(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TabLayer extends StatelessWidget {
  const _TabLayer({required this.active, required this.child});
  final bool active;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // Note the order: the fade runs OUTSIDE TickerMode, otherwise freezing
    // the hidden tab would also freeze its fade-out half-way.
    return IgnorePointer(
      ignoring: !active,
      child: HeroMode(
        enabled: active, // only the visible tab's avatar can fly to Profile
        child: AnimatedOpacity(
          duration: active ? Motion.med : Motion.fast,
          curve: Motion.out,
          opacity: active ? 1 : 0,
          child: AnimatedSlide(
            duration: Motion.med,
            curve: Motion.emphasized,
            offset: active ? Offset.zero : const Offset(0, 0.02),
            child: TickerMode(
              enabled: active,
              child: ExcludeSemantics(excluding: !active, child: child),
            ),
          ),
        ),
      ),
    );
  }
}

class _ScanPill extends StatelessWidget {
  const _ScanPill();

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: () => ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Scan & pay: hook up mobile_scanner + a UPI intent here')),
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 16),
        decoration: BoxDecoration(
          color: Theme.of(context).brightness == Brightness.dark
              ? const Color(0xFF2E2F35)
              : const Color(0xFF1C1D22),
          borderRadius: BorderRadius.circular(R.pill),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 24, offset: const Offset(0, 10)),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.qr_code_scanner_rounded, color: Colors.white, size: 22),
            const SizedBox(width: 12),
            Text('Scan & pay', style: T.body(Colors.white, size: 17, weight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

/// Shared page scaffold: SafeArea + TopBar + bouncing list of cards with
/// room at the bottom for the floating nav.
class TabPage extends StatelessWidget {
  const TabPage({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return CustomScrollView(
      slivers: [
        SliverSafeArea(bottom: false, sliver: const SliverToBoxAdapter(child: TopBar())),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(Gap.page, 0, Gap.page, bottom + 200),
          // A plain Column (not a lazy list) so each card's entrance
          // animation plays once, not every time it scrolls back into view.
          sliver: SliverToBoxAdapter(
            child: Column(
              children: [
                for (var i = 0; i < children.length; i++) ...[
                  if (i > 0) const SizedBox(height: Gap.between),
                  EnterAnimation(delay: Duration(milliseconds: 60 * i), child: children[i]),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
